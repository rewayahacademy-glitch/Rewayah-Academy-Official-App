import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/app_mouvement.dart';
import 'mouvement.dart';

/// Une zone dont les elements changent de place sous un geste (la grille
/// devient une liste) : chacun **glisse de sa place d'avant a sa nouvelle
/// place**, au lieu de sauter.
///
/// - le geste passe par [autour] ; un changement qui n'en vient pas (une
///   preference relue, un document qui arrive) se pose sans mouvement ;
/// - ce qui glisse est un [Glisse], reconnu par son nom ; le reste de
///   l'element (son titre, sa carte) apparait dans un [FonduDePlace] ;
/// - ce qui glisse se peint au-dessus du reste : une couverture ne passe jamais
///   sous la carte de sa voisine ;
/// - rien ne bouge dans la mise en page : l'ecran est deja a sa place finale,
///   un toucher et un lecteur d'ecran la trouvent la.
///
/// **Mouvement reduit : changement immediat**, rien n'est peint ailleurs.
class Reagencement extends StatefulWidget {
  /// Cree la zone.
  const Reagencement({required this.child, super.key});

  /// La zone et ses elements.
  final Widget child;

  /// Fait [geste], et emmene chaque [Glisse] de la zone de sa place d'avant a
  /// la nouvelle.
  static void autour(BuildContext context, VoidCallback geste) {
    final _ReagencementEtat? zone = context
        .findAncestorStateOfType<_ReagencementEtat>();
    if (zone == null || Mouvement.reduit(context)) {
      geste();
      return;
    }
    zone._partir(geste);
  }

  /// Ou [element], pose dans un [Glisse], se peint a cet instant, a l'ecran ;
  /// `null` hors d'une zone.
  @visibleForTesting
  static Rect? placePeinte(RenderObject element) {
    RenderObject? rendu = element;
    while (rendu != null && rendu is! _RenduGlisse) {
      rendu = rendu.parent;
    }
    RenderObject? zone = rendu;
    while (zone != null && zone is! _RenduZone) {
      zone = zone.parent;
    }
    if (rendu is! _RenduGlisse || zone is! _RenduZone) return null;
    return MatrixUtils.transformRect(
      zone.getTransformTo(null),
      zone._trajets.vue(rendu, zone),
    );
  }

  /// Vrai des que la zone a ete reagencee une fois : ses elements n'ont plus a
  /// refaire leur apparition.
  static bool dejaFait(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_PorteeReagencement>()
          ?.dejaFait ??
      false;

  @override
  State<Reagencement> createState() => _ReagencementEtat();
}

class _ReagencementEtat extends State<Reagencement>
    with SingleTickerProviderStateMixin {
  late final AnimationController _course = AnimationController(
    vsync: this,
    duration: Mouvement.maximum,
    value: 1,
  );
  late final _Trajets _trajets = _Trajets(
    // Part vite, se pose sans a-coup, ne depasse jamais sa place.
    CurvedAnimation(parent: _course, curve: AppMouvement.ressortDeplacement),
  );
  late final CurvedAnimation _fondu = CurvedAnimation(
    parent: _course,
    curve: const Interval(0.3, 1, curve: Mouvement.entree),
  );
  final GlobalKey _zone = GlobalKey();
  bool _dejaFait = false;

  @override
  void initState() {
    super.initState();
    _course.addStatusListener((AnimationStatus s) {
      if (s.isCompleted) _trajets.finir();
    });
  }

  void _partir(VoidCallback geste) {
    final RenderObject? zone = _zone.currentContext?.findRenderObject();
    if (zone is RenderBox && zone.hasSize) _trajets.partir(zone);
    if (!_dejaFait) setState(() => _dejaFait = true);
    geste();
    _course.forward(from: 0);
  }

  @override
  void dispose() {
    _fondu.dispose();
    _trajets.course.dispose();
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PorteeReagencement(
    trajets: _trajets,
    fondu: _fondu,
    dejaFait: _dejaFait,
    child: _ZoneReagencement(
      key: _zone,
      trajets: _trajets,
      child: widget.child,
    ),
  );
}

/// Un element qui glisse de sa place d'avant a la nouvelle, reconnu par son
/// [nom] : un seul par nom dans la zone. Sans zone, il ne fait rien.
class Glisse extends SingleChildRenderObjectWidget {
  /// Cree l'element.
  const Glisse({required this.nom, required Widget super.child, super.key});

  /// Le nom de l'element, le meme avant et apres.
  final Object nom;

  static _Trajets? _de(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_PorteeReagencement>()
      ?.trajets;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduGlisse(nom, _de(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenduGlisse)
      ..nom = nom
      ..trajets = _de(context);
  }
}

/// Ce qui accompagne un [Glisse] sans avoir de place d'avant (une carte, un
/// titre) : il apparait doucement a la nouvelle place.
class FonduDePlace extends StatelessWidget {
  /// Cree le fondu.
  const FonduDePlace({required this.child, super.key});

  /// Le contenu.
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity:
        context
            .dependOnInheritedWidgetOfExactType<_PorteeReagencement>()
            ?.fondu ??
        kAlwaysCompleteAnimation,
    child: child,
  );
}

class _PorteeReagencement extends InheritedWidget {
  const _PorteeReagencement({
    required this.trajets,
    required this.fondu,
    required this.dejaFait,
    required super.child,
  });

  final _Trajets trajets;
  final Animation<double> fondu;
  final bool dejaFait;

  @override
  bool updateShouldNotify(_PorteeReagencement ancien) =>
      ancien.trajets != trajets ||
      ancien.fondu != fondu ||
      ancien.dejaFait != dejaFait;
}

/// Les places d'avant, et ou en est le trajet vers les nouvelles.
class _Trajets {
  _Trajets(this.course);

  final CurvedAnimation course;
  final Set<_RenduGlisse> glisses = <_RenduGlisse>{};
  Map<Object, Rect> _departs = const <Object, Rect>{};

  /// L'origine de la zone a l'ecran, avant ; la page a pu defiler avec le
  /// changement (une liste plus courte que la grille).
  Offset? _origine;
  Offset _defilement = Offset.zero;

  /// Vrai pour un element qui est en route.
  bool enRoute(_RenduGlisse g) => _departs.containsKey(g.nom);

  /// Retient ou est chaque element, tel qu'il se voit a cet instant : un
  /// second geste pendant le mouvement repart de la.
  void partir(RenderBox zone) {
    final Map<Object, Rect> departs = <Object, Rect>{
      for (final _RenduGlisse g in glisses)
        if (g.attached && g.hasSize) g.nom: vue(g, zone),
    };
    _departs = departs;
    _origine = zone.localToGlobal(Offset.zero);
    _defilement = Offset.zero;
    _repeindre();
  }

  /// Chacun est arrive : chacun se peint de nouveau a sa place.
  void finir() {
    if (_departs.isEmpty) return;
    _departs = const <Object, Rect>{};
    _repeindre();
  }

  /// La page a defile d'un coup sous la zone : on part quand meme de la ou
  /// chaque element se voyait.
  void recaler(RenderBox zone) {
    final Offset? avant = _origine;
    if (avant == null) return;
    _origine = null;
    _defilement = avant - zone.localToGlobal(Offset.zero);
  }

  /// Ou [g] se voit a cet instant, dans le repere de la zone.
  Rect vue(_RenduGlisse g, RenderBox zone) {
    final Rect place = MatrixUtils.transformRect(
      g.getTransformTo(zone),
      Offset.zero & g.size,
    );
    final Rect? depart = _departs[g.nom];
    return depart == null
        ? place
        : Rect.lerp(depart.shift(_defilement), place, course.value)!;
  }

  void _repeindre() {
    for (final _RenduGlisse g in glisses) {
      if (g.attached) g.markNeedsPaint();
    }
  }
}

class _ZoneReagencement extends SingleChildRenderObjectWidget {
  const _ZoneReagencement({
    required this.trajets,
    required super.child,
    super.key,
  });

  final _Trajets trajets;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenduZone(trajets);
}

/// La zone : elle se peint, puis peint par-dessus ce qui est en route.
class _RenduZone extends RenderProxyBox {
  _RenduZone(this._trajets);

  final _Trajets _trajets;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _trajets.course.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _trajets.course.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    _trajets.recaler(this);
    for (final _RenduGlisse g in _trajets.glisses) {
      if (g.attached && _trajets.enRoute(g)) {
        g._peindreEnRoute(context, offset, this);
      }
    }
  }
}

class _RenduGlisse extends RenderProxyBox {
  _RenduGlisse(this.nom, this._trajets);

  Object nom;

  _Trajets? _trajets;
  set trajets(_Trajets? valeur) {
    if (valeur == _trajets) return;
    if (attached) _trajets?.glisses.remove(this);
    _trajets = valeur;
    if (attached) _trajets?.glisses.add(this);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _trajets?.glisses.add(this);
  }

  @override
  void detach() {
    _trajets?.glisses.remove(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // En route : la zone le peint, a sa place du moment.
    if (_trajets?.enRoute(this) ?? false) return;
    super.paint(context, offset);
  }

  void _peindreEnRoute(
    PaintingContext context,
    Offset origine,
    RenderBox zone,
  ) {
    if (size.isEmpty) return;
    final Rect vue = _trajets!.vue(this, zone);
    final double echelle = vue.width / size.width;
    context.pushTransform(
      needsCompositing,
      origine,
      Matrix4.identity()
        ..translateByDouble(vue.left, vue.top, 0, 1)
        ..scaleByDouble(echelle, echelle, 1, 1),
      super.paint,
    );
  }
}
