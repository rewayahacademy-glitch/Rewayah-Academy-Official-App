import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'mouvement.dart';

/// Changement d'etat fluide (chargement, contenu, erreur) : un fondu court
/// entre deux enfants chaque fois que [etat] change. Duree nulle quand les
/// animations sont reduites.
///
/// Pendant le fondu, l'etat sortant reste pose avec les memes contraintes que
/// l'entrant, peint et touchable (comme une pile). La hauteur, elle, ne chute
/// jamais d'un coup (R-35-SAUT, 03/12/2026) : quand l'etat entrant est plus
/// bas (un squelette plus haut que le contenu), elle descend en douceur de la
/// hauteur affichee a celle de l'entrant sur la duree du fondu ; quand il est
/// plus haut, elle le suit tout de suite, pour qu'il soit entier et touchable.
class BasculeEtat extends StatefulWidget {
  /// Cree la bascule ; [etat] identifie l'etat affiche.
  const BasculeEtat({
    super.key,
    required this.etat,
    required this.child,
    this.duree = Mouvement.moyen,
  });

  /// Identifiant de l'etat courant (une enum, une chaine...).
  final Object etat;

  /// Le contenu de l'etat courant.
  final Widget child;

  /// Duree du fondu.
  final Duration duree;

  @override
  State<BasculeEtat> createState() => _BasculeEtatState();
}

class _BasculeEtatState extends State<BasculeEtat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hauteur = AnimationController(
    vsync: this,
    value: 1,
  );
  late final CurvedAnimation _progres = CurvedAnimation(
    parent: _hauteur,
    curve: Mouvement.entree,
  );
  bool _relancer = false;

  @override
  void didUpdateWidget(BasculeEtat ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.etat != widget.etat) _relancer = true;
  }

  @override
  void dispose() {
    _progres.dispose();
    _hauteur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Duration duree = Mouvement.duree(context, widget.duree);
    _hauteur.duration = duree;
    if (_relancer) {
      _relancer = false;
      if (duree == Duration.zero) {
        _hauteur.value = 1;
      } else {
        _hauteur.forward(from: 0);
      }
    }
    final TextDirection sens = Directionality.maybeOf(context) ??
        TextDirection.ltr;
    return RepaintBoundary(
      child: AnimatedSwitcher(
        duration: duree,
        switchInCurve: Mouvement.entree,
        switchOutCurve: Mouvement.sortie,
        layoutBuilder: (Widget? courant, List<Widget> precedents) =>
            _PileBascule(
              progres: _progres,
              sens: sens,
              children: <Widget>[...precedents, ?courant],
            ),
        child: KeyedSubtree(
          key: ValueKey<Object>(widget.etat),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Pile du fondu : le dernier enfant est l'etat entrant, les autres sortent.
class _PileBascule extends MultiChildRenderObjectWidget {
  const _PileBascule({
    required this.progres,
    required this.sens,
    super.children,
  });

  final Animation<double> progres;
  final TextDirection sens;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduPileBascule(progres, sens);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenduPileBascule renderObject,
  ) {
    renderObject
      ..progres = progres
      ..sens = sens;
  }
}

class _DonneesPile extends ContainerBoxParentData<RenderBox> {}

class _RenduPileBascule extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DonneesPile>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DonneesPile> {
  _RenduPileBascule(this._progres, this._sens);

  Animation<double> _progres;
  set progres(Animation<double> valeur) {
    if (identical(valeur, _progres)) return;
    if (attached) _progres.removeListener(_auProgres);
    _progres = valeur;
    if (attached) _progres.addListener(_auProgres);
    markNeedsLayout();
  }

  TextDirection _sens;
  set sens(TextDirection valeur) {
    if (valeur == _sens) return;
    _sens = valeur;
    markNeedsLayout();
  }

  /// Hauteur affichee quand le fondu a commence ; null hors fondu.
  double? _depart;
  double _dernierProgres = 1;
  bool _deborde = false;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  void _auProgres() {
    final double p = _progres.value;
    // Un fondu qui repart de zero : la hauteur part de celle affichee.
    if (p < _dernierProgres) _depart = null;
    _dernierProgres = p;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DonneesPile) child.parentData = _DonneesPile();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _dernierProgres = _progres.value;
    _progres.addListener(_auProgres);
  }

  @override
  void detach() {
    _progres.removeListener(_auProgres);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  // Intrinseques et pose a sec : comme une pile (le plus grand enfant).
  double _maxIntrinseque(double Function(RenderBox) mesure) {
    double m = 0;
    RenderBox? enfant = firstChild;
    while (enfant != null) {
      m = math.max(m, mesure(enfant));
      enfant = childAfter(enfant);
    }
    return m;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _maxIntrinseque((RenderBox e) => e.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _maxIntrinseque((RenderBox e) => e.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _maxIntrinseque((RenderBox e) => e.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _maxIntrinseque((RenderBox e) => e.getMaxIntrinsicHeight(width));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final BoxConstraints souples = constraints.loosen();
    double largeur = 0;
    double hauteur = 0;
    RenderBox? enfant = firstChild;
    while (enfant != null) {
      final Size s = enfant.getDryLayout(souples);
      largeur = math.max(largeur, s.width);
      hauteur = math.max(hauteur, s.height);
      enfant = childAfter(enfant);
    }
    if (lastChild != null) hauteur = lastChild!.getDryLayout(souples).height;
    return constraints.constrain(Size(largeur, hauteur));
  }

  @override
  void performLayout() {
    // Memes contraintes que la pile d'origine (Stack, fit loose) pour tous
    // les enfants, l'etat sortant compris.
    final BoxConstraints souples = constraints.loosen();
    double largeur = 0;
    double plusHaut = 0;
    RenderBox? enfant = firstChild;
    while (enfant != null) {
      enfant.layout(souples, parentUsesSize: true);
      largeur = math.max(largeur, enfant.size.width);
      plusHaut = math.max(plusHaut, enfant.size.height);
      enfant = childAfter(enfant);
    }
    final RenderBox? entrant = lastChild;
    final double cible = entrant?.size.height ?? plusHaut;
    final double p = _progres.value.clamp(0.0, 1.0);
    double hauteur;
    if (p >= 1 || childCount < 2) {
      hauteur = cible;
      _depart = null;
    } else {
      _depart ??= hasSize ? size.height : plusHaut;
      final double glisse = _depart! + (cible - _depart!) * p;
      // Jamais sous l'entrant : il reste entier et touchable.
      hauteur = math.max(cible, glisse);
    }
    size = constraints.constrain(Size(largeur, hauteur));

    _deborde = false;
    enfant = firstChild;
    while (enfant != null) {
      final _DonneesPile donnees = enfant.parentData! as _DonneesPile;
      final double x = _sens == TextDirection.rtl
          ? size.width - enfant.size.width
          : 0;
      donnees.offset = Offset(x, 0);
      if (enfant.size.height > size.height + 0.01 ||
          enfant.size.width > size.width + 0.01) {
        _deborde = true;
      }
      enfant = donnees.nextSibling;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_deborde) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        defaultPaint,
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      defaultPaint(context, offset);
    }
  }
}
