// H7 (17/12/2026) : un ilot pour ce qui se redessine a chaque image.
//
// Cause prouvee (docs/current/HARMONISATION-2026-12-17/H7-DIAGNOSTIC.md) :
// un widget qui se reconstruit a chaque image (Praxis eveille, l'eau qui
// respire, la lumiere qui tourne) sous un `LayoutBuilder` (le bento du tableau
// de bord, la coquille des pages) oblige ce `LayoutBuilder` a se remettre en
// page a chaque image. La mise en page remonte jusqu'a la premiere frontiere
// de mise en page, et tout ce qui se trouve sur ce chemin se repeint : tout le
// contenu de la page, a chaque image, meme a l'arret.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Isole un enfant qui se reconstruit a chaque image, sans rien changer a
/// l'ecran.
///
/// L'ilot donne a son enfant :
/// - sa propre portee de construction (un `LayoutBuilder` a lui) : quand
///   l'enfant se reconstruit, seul l'ilot se remet en page ;
/// - une taille qui ne depend pas de l'enfant ([taille], ou toute la place
///   recue avec [IlotVivant.remplit]) : la mise en page de l'ilot ne remonte
///   pas plus haut ;
/// - sa propre couche : son dessin ne fait repeindre rien d'autre.
///
/// L'enfant doit deja avoir cette taille (Praxis a sa largeur et sa hauteur,
/// l'eau et la lumiere remplissent leur cadre) : l'ilot ne deplace et ne
/// redimensionne rien. Il repond lui-meme aux mesures (intrinseques, mise en
/// page a blanc) comme le faisait l'enfant : la taille fixe, ou rien pour
/// celui qui remplit.
class IlotVivant extends StatelessWidget {
  /// Un ilot de taille fixe, celle de l'enfant.
  const IlotVivant({required Size this.taille, required this.child, super.key});

  /// Un ilot qui prend toute la place recue, pour un enfant qui la remplit
  /// deja (l'eau d'une case, une lumiere posee en `Positioned.fill`).
  const IlotVivant.remplit({required this.child, super.key}) : taille = null;

  /// La taille de l'enfant, ou `null` : toute la place recue.
  final Size? taille;

  /// Ce qui se reconstruit a chaque image.
  final Widget child;

  @override
  Widget build(BuildContext context) => _Ilot(
    taille: taille,
    child: LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) => child,
    ),
  );
}

class _Ilot extends SingleChildRenderObjectWidget {
  const _Ilot({required this.taille, super.child});

  final Size? taille;

  @override
  RenduIlot createRenderObject(BuildContext context) => RenduIlot(taille);

  @override
  void updateRenderObject(BuildContext context, RenduIlot renderObject) {
    renderObject.taille = taille;
  }
}

/// Le rendu de [IlotVivant] : une frontiere de mise en page (sa taille ne
/// vient que des contraintes recues) et de dessin (sa propre couche).
class RenduIlot extends RenderProxyBox {
  /// Cree le rendu, de [taille] fixe ou remplissant la place recue.
  RenduIlot(this._taille);

  Size? _taille;

  /// La taille fixe, ou `null` : toute la place recue.
  Size? get taille => _taille;
  set taille(Size? valeur) {
    if (valeur == _taille) return;
    _taille = valeur;
    markNeedsLayout();
  }

  @override
  bool get sizedByParent => true;

  @override
  bool get isRepaintBoundary => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => switch (_taille) {
    final Size t => constraints.constrain(t),
    null => constraints.biggest,
  };

  @override
  void performLayout() {
    // La taille est deja posee (sizedByParent) : l'enfant la recoit, serree,
    // et l'ilot ne lit pas la sienne en retour.
    child?.layout(BoxConstraints.tight(size));
  }

  @override
  double computeMinIntrinsicWidth(double height) => _taille?.width ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _taille?.width ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) => _taille?.height ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) => _taille?.height ?? 0;

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => null;
}
