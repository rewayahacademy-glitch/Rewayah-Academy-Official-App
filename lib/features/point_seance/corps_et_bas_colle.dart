import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Un corps, puis ce qui le suit ([bas], un bouton). Tant que la fin du corps
/// est sous l'ecran, [bas] reste en bas de l'ecran, au-dessus du corps ; il
/// reprend sa place des qu'on y arrive. La page seule defile.
///
/// [bas] couvre la fin de l'ecran : [corps] le lit dans `viewPadding`, comme la
/// barre de `NavShell`, et un rond tire jusque-la fait avancer la page.
class CorpsEtBasColle extends StatefulWidget {
  /// Cree l'ensemble.
  const CorpsEtBasColle({
    required this.corps,
    required this.bas,
    this.couvre = true,
    super.key,
  });

  /// Ce qui defile avec la page.
  final Widget corps;

  /// Ce qui reste a portee.
  final Widget bas;

  /// Faux quand [bas] est a cote de ce qui se touche.
  final bool couvre;

  @override
  State<CorpsEtBasColle> createState() => _EtatCorpsEtBas();
}

class _EtatCorpsEtBas extends State<CorpsEtBasColle> {
  final GlobalKey _bas = GlobalKey();
  double _hauteur = 0;

  void _mesurer() {
    final double? h = _bas.currentContext?.size?.height;
    if (mounted && h != null && h != _hauteur) setState(() => _hauteur = h);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _mesurer());
    final MediaQueryData ecran = MediaQuery.of(context);
    final EdgeInsets bords = ecran.viewPadding;
    return _CorpsEtBas(
      position: Scrollable.maybeOf(context, axis: Axis.vertical)?.position,
      encart: ecran.padding.bottom,
      children: <Widget>[
        MediaQuery(
          data: ecran.copyWith(
            viewPadding: bords.copyWith(
              bottom: bords.bottom + (widget.couvre ? _hauteur : 0),
            ),
          ),
          child: widget.corps,
        ),
        KeyedSubtree(key: _bas, child: widget.bas),
      ],
    );
  }
}

class _CorpsEtBas extends MultiChildRenderObjectWidget {
  const _CorpsEtBas({
    required this.position,
    required this.encart,
    required super.children,
  });

  final ScrollPosition? position;
  final double encart;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduCorpsEtBas(position, encart);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenduCorpsEtBas rendu,
  ) => rendu
    ..position = position
    ..encart = encart;
}

class _Place extends ContainerBoxParentData<RenderBox> {}

class _RenduCorpsEtBas extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  _RenduCorpsEtBas(this._position, this._encart);

  /// Un ecran trop bas (zoom, paysage) garde sa place au contenu.
  static const double _partMax = 0.35;

  ScrollPosition? _position;
  set position(ScrollPosition? p) {
    if (p == _position) return;
    if (attached) _position?.removeListener(markNeedsPaint);
    _position = p;
    if (attached) p?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  double _encart;
  set encart(double e) {
    if (e == _encart) return;
    _encart = e;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _position?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Place) child.parentData = _Place();
  }

  @override
  void performLayout() {
    final RenderBox corps = firstChild!, bas = lastChild!;
    corps.layout(constraints, parentUsesSize: true);
    bas.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(
        math.max(corps.size.width, bas.size.width),
        corps.size.height + bas.size.height,
      ),
    );
    (bas.parentData! as _Place).offset = Offset(0, corps.size.height);
  }

  /// Pose [CorpsEtBasColle.bas] : a sa place, ou au bas de ce qui se voit.
  void _poser() {
    final RenderBox bas = lastChild!;
    final double place = firstChild!.size.height;
    double y = place;
    final RenderObject? vue = RenderAbstractViewport.maybeOf(this);
    if (vue is RenderBox && bas.size.height <= vue.size.height * _partMax) {
      final double fin =
          globalToLocal(vue.localToGlobal(Offset(0, vue.size.height))).dy -
          _encart;
      y = math.max(0, math.min(place, fin - bas.size.height));
    }
    (bas.parentData! as _Place).offset = Offset(0, y);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _poser();
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    _poser();
    return defaultHitTestChildren(result, position: position);
  }
}
