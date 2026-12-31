// Un doigt tourne une page, et une seule.
//
// Directeur, 26/12/2026, sur son iPad : « Il y a toujours des pages qui sont
// sautees. Et sur l'iPad, le toucher pour changer de page de gauche a droite
// marche parfois et parfois ca ne marche pas. » Rejoue au doigt dans
// l'application construite, les livres et le Coran, aux tailles de l'iPad :
// sept causes.
//
// 1. Un glisse plus long que la page en tournait deux.
// 2. Seule la page se tournait : un doigt pose dans la marge, sur la colonne
//    d'une fleche ou sur le menu de cote ne faisait rien. Sur un grand iPad
//    couche, 41 % de la largeur seulement ; et c'est de ce cote, a gauche, que
//    commence le geste de la page suivante.
// 3. Un doigt lent, ou arrete avant de se lever, devait passer la moitie de la
//    page.
// 4. Un second geste pendant un tour comptait depuis l'endroit ou la page
//    passait, pas depuis celle ou elle allait : il se perdait. Un simple
//    toucher la ramenait.
// 5. Un pouce pose sur la page (on tient la tablette) retenait celui qui
//    glissait ; et deux doigts qui pincent tournaient une page.
// 6. Une image lente a se dessiner juste avant que le doigt se leve annulait sa
//    vitesse : le geste court et vif se perdait, de temps en temps.
// 7. Un doigt qui montait ou descendait tournait une page des qu'il derivait un
//    peu.
//
// La lecture du doigt est ecrite ici, une fois ([SousLeDoigt]), pour les livres
// de classe et le Coran ([Feuilletage]) et pour la page de la salle
// (`GlisserPage`).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';

import '../router/retour_bureau.dart' show FlecheDePage;
import '../theme/app_defilement.dart';
import '../theme/app_mouvement.dart';

/// Quand un doigt a-t-il tourne la page ?
abstract final class GesteDePage {
  /// La part de la page a parcourir, meme lentement ; [assez] sur une grande : le
  /// doigt, lui, ne grandit pas (deux centimetres sur un iPad).
  static const double part = 0.18;
  static const double assez = 100;

  /// L'elan qui la tourne sur un geste court (points par seconde).
  static const double elan = 100;

  /// L'elan contraire qui la laisse : le doigt a change d'avis. En dessous,
  /// c'est lui qui roule un peu en se levant.
  static const double regret = 320;

  /// 1 : la page tourne du cote de [chemin] positif ; -1 : de l'autre ; 0 : elle
  /// revient a sa place.
  static int tourne({
    required double chemin,
    required double vitesse,
    required double largeur,
  }) {
    // Un toucher qui a tremble.
    if (chemin.abs() <= kTouchSlop) return 0;
    final double dansLeSens = vitesse * chemin.sign;
    if (dansLeSens <= -regret) return 0;
    return dansLeSens >= elan || chemin.abs() >= math.min(largeur * part, assez)
        ? chemin.sign.toInt()
        : 0;
  }
}

/// Ce qu'un doigt qui glisse emmene : les feuillets d'un livre, la page de la
/// salle. Lu par [DoigtQuiGlisse]. Tout compte vers la droite.
mixin SousLeDoigt {
  _Doigt? _meneur;

  /// Un doigt se met a glisser ; faux : pas maintenant, il ne comptera pas.
  bool prendre();

  /// La page le suit, de [dx].
  void suivre(double dx);

  /// Il se leve apres [chemin], a [vitesse] (points par seconde).
  void lacher(double chemin, double vitesse);

  /// La page lui echappe : une fleche, « Aller a ». Il ne la reprend pas.
  void echapper() => _meneur?._perdre();
}

/// Lit les doigts qui glissent sur [child], au profit de [sous].
///
/// Chacun compte seul : un pouce qui tient la tablette ne mene rien et n'empeche
/// rien. Deux doigts qui s'ecartent pincent : rien ne tourne.
class DoigtQuiGlisse extends StatelessWidget {
  /// Enveloppe [child].
  const DoigtQuiGlisse({
    required this.sous,
    required this.child,
    this.souris = false,
    super.key,
  });

  /// Ce que le doigt emmene ; `null` : rien a tourner, le geste n'existe pas.
  final ValueGetter<SousLeDoigt?> sous;

  /// Vrai : la souris glisse aussi.
  final bool souris;

  /// Ce que le doigt touche.
  final Widget child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.translucent,
    // Les fleches et les touches portent le tour pour un lecteur d'ecran.
    excludeFromSemantics: true,
    gestures: <Type, GestureRecognizerFactory>{
      _DoigtsSepares: GestureRecognizerFactoryWithHandlers<_DoigtsSepares>(
        _DoigtsSepares.new,
        (_DoigtsSepares d) => d
          ..sous = sous
          ..supportedDevices = <PointerDeviceKind>{
            PointerDeviceKind.touch,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.unknown,
            if (souris) PointerDeviceKind.mouse,
          },
      ),
    },
    child: child,
  );
}

/// Chaque doigt entre seul dans l'arene des gestes : un bouton pose sous lui
/// garde son toucher, une page qui defile garde son defilement.
class _DoigtsSepares extends GestureRecognizer {
  _DoigtsSepares()
    : super(allowedButtonsFilter: (int boutons) => boutons == kPrimaryButton);

  ValueGetter<SousLeDoigt?>? sous;
  final Map<int, _Doigt> _poses = <int, _Doigt>{};

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      sous?.call() != null && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _poses[event.pointer] = _Doigt(
      sous!,
      event,
      GestureBinding.instance.gestureArena.add(event.pointer, this),
    );
    GestureBinding.instance.pointerRouter.addRoute(event.pointer, _lire);
  }

  void _lire(PointerEvent event) {
    final _Doigt doigt = _poses[event.pointer]!;
    switch (event) {
      case PointerMoveEvent():
        doigt.bouger(event);
      case PointerUpEvent():
        _oublier(event.pointer);
        doigt.lever(event.timeStamp);
      case PointerCancelEvent():
        _oublier(event.pointer);
        doigt.renoncer();
      default:
    }
  }

  @override
  void acceptGesture(int pointer) => _poses[pointer]?.reconnu = true;

  @override
  void rejectGesture(int pointer) => _oublier(pointer);

  void _oublier(int pointer) {
    final _Doigt? doigt = _poses.remove(pointer);
    if (doigt == null) return;
    GestureBinding.instance.pointerRouter.removeRoute(pointer, _lire);
    doigt.arene.resolve(GestureDisposition.rejected);
  }

  @override
  void dispose() {
    for (final MapEntry<int, _Doigt>(:int key, :_Doigt value)
        in _poses.entries.toList()) {
      _oublier(key);
      // La page ne reste pas entre deux, une fois l'ecran refait.
      SchedulerBinding.instance.addPostFrameCallback(
        (Duration _) => value.renoncer(),
      );
    }
    super.dispose();
  }

  @override
  String get debugDescription => 'un doigt tourne la page';
}

/// Un doigt pose. Il ne mene la page qu'une fois qu'il glisse.
class _Doigt {
  _Doigt(this._sous, PointerDownEvent pose, this.arene) {
    _noter(pose);
  }

  final ValueGetter<SousLeDoigt?> _sous;
  final GestureArenaEntry arene;

  /// Vrai quand aucun autre geste ne le reclame.
  bool reconnu = false;

  /// Un doigt pose tremble un peu.
  static const double _tremble = 4;

  /// Ce qu'il mene ; `null` tant qu'il ne glisse pas.
  SousLeDoigt? _la;
  double _chemin = 0;
  double _hauteur = 0;
  bool _fini = false;

  bool get _glisse => _chemin.abs() > kTouchSlop;

  /// Il monte ou descend, en derivant peut-etre un peu : il ne tourne rien. En
  /// biais, il tourne encore.
  bool get _monte => _hauteur.abs() > 2 * _chemin.abs();

  /// Ou il est passe depuis un dixieme de seconde, a l'heure ou il y etait.
  final List<({int quand, double ou})> _passages = <({int quand, double ou})>[];
  static const int _memoire = 100000;

  void _noter(PointerEvent e) {
    final int quand = e.timeStamp.inMicroseconds;
    _passages
      ..removeWhere((({int quand, double ou}) p) => p.quand < quand - _memoire)
      ..add((quand: quand, ou: e.position.dx));
  }

  /// Sa vitesse quand il se leve ; arrete avant, elle est nulle. L'heure est la
  /// sienne : une image lente a se dessiner ne l'annule pas.
  double _vitesse(int leve) {
    for (final ({int quand, double ou}) p in _passages) {
      if (p.quand >= leve - _memoire && p.quand < leve) {
        return clampDouble(
          (_passages.last.ou - p.ou) *
              Duration.microsecondsPerSecond /
              (leve - p.quand),
          -kMaxFlingVelocity,
          kMaxFlingVelocity,
        );
      }
    }
    return 0;
  }

  void bouger(PointerMoveEvent e) {
    _noter(e);
    final double dx = e.delta.dx;
    _chemin += dx;
    _hauteur += e.delta.dy;
    if (_fini) return;
    if (_la case final SousLeDoigt la) return la.suivre(dx);
    if (_monte) return;

    // Seul sous le doigt, la page le suit des qu'il bouge ; sinon des qu'il
    // glisse, sans sauter : ce qu'il a deja parcouru compte pour la tourner.
    final bool seul = reconnu;
    if (!seul) {
      if (!_glisse) return;
      arene.resolve(GestureDisposition.accepted);
      if (!reconnu) return;
    }
    final SousLeDoigt? la = _sous();
    if (la == null) return;
    final _Doigt? autre = la._meneur;
    if (autre != null && autre._glisse) {
      if (!_glisse) return;
      _fini = true;
      if (_chemin.sign != autre._chemin.sign) autre.renoncer();
      return;
    }
    // Un pouce qui tremble cede la page a celui qui glisse.
    if (autre == null ? _chemin.abs() <= _tremble : !_glisse) return;
    autre?._perdre();
    if (!la.prendre()) {
      _fini = true;
      return;
    }
    _la = la.._meneur = this;
    if (seul) la.suivre(_chemin);
  }

  void lever(Duration quand) =>
      _monte ? renoncer() : _rendre(_chemin, _vitesse(quand.inMicroseconds));

  /// Le systeme reprend le doigt, il montait, ou l'on pince : la page revient.
  void renoncer() => _rendre(0, 0);

  void _rendre(double chemin, double vitesse) {
    final SousLeDoigt? la = _la;
    if (_fini || la == null) return;
    _perdre();
    la.lacher(chemin, vitesse);
  }

  void _perdre() {
    _fini = true;
    if (_la?._meneur == this) _la!._meneur = null;
  }
}

/// Un doigt mene la page d'un livre : il n'est plus a personne d'autre. Le retour
/// depuis le bord de l'ecran (la coquille) l'ecoute ; sans cela, a la derniere
/// page, qui ne bouge pas sous le doigt sur Android, il fermait le livre.
class PageAuDoigt extends Notification {
  /// Cree la notification.
  const PageAuDoigt();
}

/// Les feuillets d'un livre, et celui ou l'on va : au milieu d'un tour, le geste
/// suivant compte a partir de la.
class Feuillets extends PageController {
  /// S'ouvre a [initialPage].
  Feuillets({super.initialPage});

  int? _but;

  /// Le tour en cours, tant qu'il mene a [_but].
  Object? _tour;
  bool _parFleche = false;

  /// Le feuillet montre, ou celui ou mene le tour en cours.
  int get but => _but ?? page!.round();

  /// Une fleche, « Aller a », la classe : va a [feuillet], en [duree] quand il
  /// est a cote, tout de suite sinon ; meme au milieu d'un tour.
  void aller(int feuillet, {Duration duree = Duration.zero}) {
    final bool anime = duree > Duration.zero && (feuillet - page!).abs() <= 1;
    final Object tour = _commencer(feuillet, parFleche: anime);
    if (!anime) {
      jumpToPage(feuillet);
      _finir(tour);
      return;
    }
    unawaited(
      animateToPage(
        feuillet,
        duration: duree,
        curve: AppMouvement.entree,
      ).whenComplete(() => _finir(tour)),
    );
  }

  /// Le doigt a lache la page : elle finit sa course jusqu'a [feuillet], avec
  /// son elan ([vitesse], en points par seconde), a la maniere du systeme.
  void _lacher(int feuillet, double vitesse) {
    final ScrollPositionWithSingleContext la =
        position as ScrollPositionWithSingleContext;
    final double fin = feuillet * la.viewportDimension;
    final Object tour = _commencer(feuillet);
    la.beginActivity(
      _Tour(
        la,
        ScrollSpringSimulation(
          la.physics.spring,
          la.pixels,
          fin,
          // Un elan qui s'eloigne de la page a montrer ne l'emmene pas.
          vitesse * (fin - la.pixels) > 0 ? vitesse : 0,
          tolerance: la.physics.toleranceFor(la),
        ),
        la.context.vsync,
        surTaille: (double reste) => _lacher(feuillet, reste),
        surFin: () => _finir(tour),
      ),
    );
  }

  /// Un doigt prend la page, ou qu'elle soit : plus aucun tour ne la mene. Rend
  /// le feuillet d'ou compte ce geste.
  int _prendre() {
    final int depuis = but;
    _but = _tour = null;
    return depuis;
  }

  Object _commencer(int feuillet, {bool parFleche = false}) {
    _but = feuillet;
    _parFleche = parFleche;
    return _tour = Object();
  }

  void _finir(Object tour) {
    if (identical(tour, _tour)) _but = _tour = null;
  }
}

/// La fin de course d'une page lachee.
class _Tour extends BallisticScrollActivity {
  _Tour(
    ScrollActivityDelegate la,
    Simulation course,
    TickerProvider vsync, {
    required this.surTaille,
    required this.surFin,
  }) : super(la, course, vsync, true);

  /// La tablette pivote pendant le tour : il mene toujours a la meme page.
  final ValueChanged<double> surTaille;
  final VoidCallback surFin;

  @override
  void applyNewDimensions() => surTaille(velocity);

  @override
  void dispose() {
    surFin();
    super.dispose();
  }
}

/// Des feuillets qui se tournent au doigt, de la droite vers la gauche comme un
/// livre arabe, en toute langue : la page suivante arrive de la gauche.
///
/// Un geste tourne une page au plus. Un toucher sans glisser ne change rien a un
/// tour en cours.
class Feuilletage extends StatefulWidget {
  /// Cree le feuilletage.
  const Feuilletage({
    required this.feuillets,
    required this.nombre,
    required this.onTourne,
    required this.feuillet,
    super.key,
  });

  /// Ou l'on en est.
  final Feuillets feuillets;

  /// Le nombre de feuillets.
  final int nombre;

  /// Le feuillet ou l'on va, des que le doigt se leve ; appele aussi pour celui
  /// ou l'on est deja.
  final ValueChanged<int> onTourne;

  /// Le feuillet de ce rang ; il se lit de droite a gauche, sauf a le redire.
  final IndexedWidgetBuilder feuillet;

  @override
  State<Feuilletage> createState() => _FeuilletageEtat();
}

class _FeuilletageEtat extends State<Feuilletage> with SousLeDoigt {
  /// Ceux qui sont montes, le plus recent a la fin.
  static final List<_FeuilletageEtat> _montes = <_FeuilletageEtat>[];

  /// Celui que l'on a sous les yeux ; `null` : aucun livre n'est ouvert a
  /// l'ecran, ou une feuille est posee dessus.
  static _FeuilletageEtat? aLEcran() {
    for (final _FeuilletageEtat f in _montes.reversed) {
      if (FlecheDePage.aLEcran(f.context)) return f;
    }
    return null;
  }

  Feuillets get _feuillets => widget.feuillets;

  /// Le feuillet d'ou compte le geste, et ce que tire le doigt.
  late int _depuis;
  late Drag _tire;
  double? _largeur;

  @override
  void initState() {
    super.initState();
    _montes.add(this);
  }

  @override
  void dispose() {
    _montes.remove(this);
    super.dispose();
  }

  @override
  bool prendre() {
    if (!_feuillets.hasClients) return false;
    const PageAuDoigt().dispatch(context);
    _depuis = _feuillets._prendre();
    _tire = _feuillets.position.drag(
      DragStartDetails(kind: PointerDeviceKind.touch),
      echapper,
    );
    return true;
  }

  /// La page suit le doigt jusqu'a sa voisine, pas plus loin.
  @override
  void suivre(double dx) {
    final ScrollPosition p = _feuillets.position;
    final double largeur = p.viewportDimension;
    // Au bout du livre, le bord est celui du systeme.
    final double vise = (p.pixels + dx).clamp(
      _depuis == 0 ? double.negativeInfinity : (_depuis - 1) * largeur,
      _depuis == widget.nombre - 1 ? double.infinity : (_depuis + 1) * largeur,
    );
    final double reste = vise - p.pixels;
    if (reste == 0) return;
    _tire.update(
      DragUpdateDetails(
        globalPosition: Offset.zero,
        delta: Offset(reste, 0),
        primaryDelta: reste,
      ),
    );
  }

  @override
  void lacher(double chemin, double vitesse) {
    if (!mounted || !_feuillets.hasClients) return;
    final int cote = GesteDePage.tourne(
      chemin: chemin,
      vitesse: vitesse,
      largeur: _feuillets.position.viewportDimension,
    );
    _feuillets._lacher((_depuis + cote).clamp(0, widget.nombre - 1), vitesse);
    _dire();
  }

  void _dire() => widget.onTourne(_feuillets.but);

  /// La tablette pivote ou la fenetre change pendant le tour d'une fleche : il
  /// visait un endroit de l'ancienne largeur. La page demandee se montre tout de
  /// suite.
  bool _mesurer(ScrollMetricsNotification n) {
    if (n.depth != 0) return false;
    final double largeur = n.metrics.viewportDimension;
    if (largeur == _largeur) return false;
    _largeur = largeur;
    if (_feuillets._tour != null && _feuillets._parFleche) {
      _feuillets.aller(_feuillets.but);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => DoigtQuiGlisse(
    sous: () => this,
    child: AppDefilement.feuilletage(
      context,
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (ScrollEndNotification n) {
          if (n.depth == 0) _dire();
          return false;
        },
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: _mesurer,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Builder(
              builder: (BuildContext context) => PageView.builder(
                controller: _feuillets,
                // Les pages voisines sont pretes avant le geste.
                allowImplicitScrolling: true,
                // Le doigt est lu ici ([DoigtQuiGlisse]) ; la molette et le pave
                // tactile restent a la page.
                scrollBehavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: false,
                  dragDevices: const <PointerDeviceKind>{
                    PointerDeviceKind.trackpad,
                  },
                ),
                itemCount: widget.nombre,
                // Les feuillets traverses en route ne se disent pas.
                onPageChanged: (int rang) {
                  if (rang == _feuillets.but) _dire();
                },
                itemBuilder: widget.feuillet,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Un doigt qui glisse sur [child] tourne la page du livre ouvert a l'ecran : les
/// marges, les fleches, le menu de cote. Sans livre ouvert, rien ne change ; un
/// toucher reste a ce qu'il touche.
class TourneLaPage extends StatelessWidget {
  /// Enveloppe [child].
  const TourneLaPage({required this.child, super.key});

  /// Ce que le doigt touche.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      DoigtQuiGlisse(sous: _FeuilletageEtat.aLEcran, child: child);
}
