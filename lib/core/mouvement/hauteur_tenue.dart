import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Garde a [child] la plus grande hauteur qu'il a deja prise, tant que [tenir]
/// est vrai : ce qui est dessous ne remonte pas, et la page ne glisse pas sous
/// le doigt.
///
/// - `tenir` pendant une lecture : ce qu'on relit garde sa place, puis prend
/// celle de son nouveau contenu ;
/// - `tenir` toujours : la page ne raccourcit jamais. Le vide est sous le
/// contenu, qui garde son dessin.
///
/// Une autre largeur (un telephone qu'on tourne) repart de la hauteur du
/// contenu.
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

/// Le rendu de [HauteurTenue].
class RenduHauteurTenue extends RenderProxyBox {
  /// Voir [HauteurTenue.tenir].
  RenduHauteurTenue(this._tenir);

  bool _tenir;

  /// Vrai : la hauteur ne diminue pas.
  set tenir(bool valeur) {
    if (valeur == _tenir) return;
    _tenir = valeur;
    markNeedsLayout();
  }

  Size _derniere = Size.zero;

  Size _tenue(Size contenu) => Size(
    contenu.width,
    _tenir && contenu.width == _derniere.width
        ? math.max(contenu.height, _derniere.height)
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
