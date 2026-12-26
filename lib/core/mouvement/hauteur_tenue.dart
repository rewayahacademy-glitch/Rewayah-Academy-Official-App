import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Garde a [child] la plus grande hauteur qu'il a deja prise, tant que [tenir]
/// est vrai : pendant une lecture, ce qu'on relit garde sa place, puis prend
/// celle de son nouveau contenu.
///
/// Le vide est sous le contenu, qui garde son dessin. Une autre largeur (un
/// telephone qu'on tourne) repart de la hauteur du contenu.
class HauteurTenue extends SingleChildRenderObjectWidget {
  /// Tient la hauteur de [child].
  const HauteurTenue({required this.tenir, required super.child, super.key});

  /// Vrai : la hauteur ne diminue pas.
  final bool tenir;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenduHauteurTenue(tenir);

  @override
  void updateRenderObject(
    BuildContext context,
    RenduHauteurTenue renderObject,
  ) => renderObject.tenir = tenir;
}

/// Garde a [child] juste la hauteur qu'il faut pour que la page reste ou la
/// personne l'a laissee.
///
/// Quand [child] raccourcit et que la page est lue vers le bas, elle remonte de
/// force : la fleche qu'on touche glisse sous le doigt. Le vide qui l'evite est
/// sous le contenu, et pas un point de plus. Il s'en va quand on remonte, une
/// fois le doigt leve.
class HauteurUtile extends SingleChildRenderObjectWidget {
  /// Tient la page en place quand [child] raccourcit.
  const HauteurUtile({required super.child, super.key});

  static ScrollPosition? _page(BuildContext context) =>
      Scrollable.maybeOf(context, axis: Axis.vertical)?.position;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenduHauteurUtile(_page(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenduHauteurUtile renderObject,
  ) => renderObject.page = _page(context);
}

/// Une boite qui peut etre plus haute que son contenu.
abstract class _RenduAuMoins extends RenderProxyBox {
  Size _derniere = Size.zero;

  /// La hauteur a garder, quand la largeur n'a pas change.
  double get _auMoins;

  Size _tenue(Size contenu) => Size(
    contenu.width,
    contenu.width == _derniere.width
        ? math.max(contenu.height, _auMoins)
        : contenu.height,
  );

  @override
  void performLayout() {
    final RenderBox contenu = child!
      ..layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    _derniere = _tenue(contenu.size);
    size = constraints.constrain(_derniere);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _tenue(child!.getDryLayout(constraints.copyWith(minHeight: 0))),
  );
}

/// Le rendu de [HauteurTenue].
class RenduHauteurTenue extends _RenduAuMoins {
  /// Voir [HauteurTenue.tenir].
  RenduHauteurTenue(this._tenir);

  bool _tenir;

  /// Vrai : la hauteur ne diminue pas.
  set tenir(bool valeur) {
    if (valeur == _tenir) return;
    _tenir = valeur;
    markNeedsLayout();
  }

  @override
  double get _auMoins => _tenir ? _derniere.height : 0;
}

/// Le rendu de [HauteurUtile].
class RenduHauteurUtile extends _RenduAuMoins {
  /// La page qui defile, s'il y en a une.
  RenduHauteurUtile(this._page);

  ScrollPosition? _page;

  /// La fin de la page a la derniere mise en page, et ce qu'elle compte en
  /// dehors de cette boite.
  double? _fin;
  double _autour = 0;

  /// La page qui defile, s'il y en a une.
  set page(ScrollPosition? valeur) {
    if (identical(valeur, _page)) return;
    if (attached) _page?.isScrollingNotifier.removeListener(_arret);
    _page = valeur;
    if (attached) _page?.isScrollingNotifier.addListener(_arret);
    _fin = null;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _page?.isScrollingNotifier.addListener(_arret);
  }

  @override
  void detach() {
    _page?.isScrollingNotifier.removeListener(_arret);
    super.detach();
  }

  /// Le doigt est leve et la page s'est arretee : le vide devenu inutile part.
  void _arret() {
    if (_page!.isScrollingNotifier.value) return;
    if (_derniere.height <= (child?.size.height ?? 0)) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // La page s'est arretee pendant sa propre mise en page.
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        if (attached) markNeedsLayout();
      });
      return;
    }
    markNeedsLayout();
  }

  @override
  double get _auMoins {
    final ScrollPosition? page = _page;
    final double? fin = _fin;
    if (page == null || fin == null || page.pixels <= page.minScrollExtent) {
      return 0;
    }
    return math.min(page.pixels, fin) - _autour;
  }

  @override
  void performLayout() {
    final ScrollPosition? page = _page;
    // Une page peut se mettre en page deux fois de suite : ce qui entoure la
    // boite ne se remesure que sur une fin nouvelle.
    if (page != null &&
        page.hasContentDimensions &&
        page.maxScrollExtent != _fin) {
      _fin = page.maxScrollExtent;
      _autour = page.maxScrollExtent - _derniere.height;
    }
    super.performLayout();
  }
}
