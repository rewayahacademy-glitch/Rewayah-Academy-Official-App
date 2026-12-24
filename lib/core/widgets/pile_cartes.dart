import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_gabarit.dart';
import '../theme/app_spacing.dart';

/// Une pile de cartes independantes : l'ecart des jetons entre chacune, jamais
/// moins que [AppSpacing.lg].
///
/// **Cartes jamais collees.** Un contenu independant a sa propre carte,
/// detachee des autres par `Ecart.vLg` (16), l'ecart des ecrans du tuteur. Pour
/// des contenus lies, on ne rapproche pas des cartes : on les met dans UNE
/// seule carte, `CarteGroupee` (sections a filets) ou `GroupeReglages`
/// (rubriques a filets).
///
/// Le composant impose l'ecart : un ecran qui empile des cartes ne choisit pas
/// la distance, il passe ses enfants. `tool/verifier_revue.dart`
/// (`cartes-collees`) refuse toute liste de cartes sans ecart minimum ; ce
/// composant est la parade.
class PileCartes extends StatelessWidget {
  /// Cree une pile verticale (ou horizontale avec [axe]).
  const PileCartes({
    required this.children,
    super.key,
    this.ecart = AppSpacing.lg,
    this.axe = Axis.vertical,
    this.alignement = CrossAxisAlignment.stretch,
  }) : assert(
         ecart >= AppSpacing.lg,
         'Deux cartes se separent de 16 au moins (K-55).',
       );

  /// Les cartes, dans l'ordre d'affichage.
  final List<Widget> children;

  /// L'espace entre deux cartes : 16 au moins.
  final double ecart;

  /// Le sens de la pile.
  final Axis axe;

  /// L'alignement dans l'autre sens : toute la largeur par defaut.
  final CrossAxisAlignment alignement;

  @override
  Widget build(BuildContext context) => Flex(
    direction: axe,
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: alignement,
    spacing: ecart,
    children: children,
  );
}

/// Des cartes en colonnes : la [PileCartes] des grands ecrans.
///
/// Le nombre de colonnes vient de la place RECUE ([AppGabarit.colonnes]) : une
/// seule sur un telephone, ou la grille est une pile ; deux ou trois sur une
/// tablette et un ordinateur, ou une carte seule sur sa rangee s'etirait sur
/// toute la page. Toutes les cartes ont la meme largeur, la derniere rangee
/// comprise : une carte seule ne s'etire pas. Sur une rangee, toutes ont la
/// hauteur de la plus haute. L'ordre de lecture est celui des rangees.
///
/// Aucune hauteur fixe, aucun defilement a elle : la page defile. Une longue
/// liste prend [SliverGrilleCartes], qui construit ses rangees a la demande.
class GrilleCartes extends MultiChildRenderObjectWidget {
  /// Cree une grille.
  const GrilleCartes({
    required super.children,
    super.key,
    this.largeurMinimale = AppGabarit.largeurMinCarte,
    this.colonnesMax = AppGabarit.colonnesMaxCartes,
    this.ecartRangees = AppSpacing.lg,
    this.suitTexte = true,
  }) : assert(
         ecartRangees >= AppSpacing.lg,
         'Deux cartes se separent de 16 au moins (K-55).',
       );

  /// La largeur sous laquelle une carte ne partage plus sa rangee, a texte
  /// 100 %.
  final double largeurMinimale;

  /// Le nombre de colonnes au plus.
  final int colonnesMax;

  /// L'espace entre deux rangees : 16 au moins. Entre deux colonnes, 16.
  final double ecartRangees;

  /// Vrai : une carte s'elargit avec le texte de l'usager, quitte a en ranger
  /// moins. Faux pour des couvertures, dont la taille ne tient pas au texte.
  final bool suitTexte;

  TextScaler _texte(BuildContext context) =>
      suitTexte ? MediaQuery.textScalerOf(context) : TextScaler.noScaling;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGrilleCartes(
    largeurMinimale: largeurMinimale,
    colonnesMax: colonnesMax,
    ecartRangees: ecartRangees,
    texte: _texte(context),
    sens: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderGrilleCartes)
      ..largeurMinimale = largeurMinimale
      ..colonnesMax = colonnesMax
      ..ecartRangees = ecartRangees
      ..texte = _texte(context)
      ..sens = Directionality.of(context);
  }
}

/// La [GrilleCartes] d'une longue liste, dans un `CustomScrollView` : ses
/// rangees se construisent quand l'ecran les montre.
class SliverGrilleCartes extends StatelessWidget {
  /// Cree la grille de [nombre] cartes.
  const SliverGrilleCartes({
    required this.nombre,
    required this.constructeur,
    super.key,
    this.largeurMinimale = AppGabarit.largeurMinCarte,
    this.colonnesMax = AppGabarit.colonnesMaxCartes,
  });

  /// Le nombre de cartes.
  final int nombre;

  /// La carte de rang [index].
  final Widget Function(BuildContext context, int index) constructeur;

  /// Voir [GrilleCartes.largeurMinimale].
  final double largeurMinimale;

  /// Voir [GrilleCartes.colonnesMax].
  final int colonnesMax;

  @override
  Widget build(BuildContext context) {
    final TextScaler texte = MediaQuery.textScalerOf(context);
    return SliverLayoutBuilder(
      builder: (BuildContext _, SliverConstraints contraintes) {
        final int colonnes = AppGabarit.colonnes(
          contraintes.crossAxisExtent,
          texte,
          minimum: largeurMinimale,
          maximum: colonnesMax,
        );
        return SliverList.separated(
          itemCount: (nombre / colonnes).ceil(),
          separatorBuilder: (BuildContext _, int _) => Ecart.vLg,
          itemBuilder: (BuildContext contexte, int rangee) {
            final int debut = rangee * colonnes;
            return GrilleCartes(
              largeurMinimale: largeurMinimale,
              colonnesMax: colonnesMax,
              children: <Widget>[
                for (int i = debut; i < math.min(debut + colonnes, nombre); i++)
                  constructeur(contexte, i),
              ],
            );
          },
        );
      },
    );
  }
}

class _ParentGrilleCartes extends ContainerBoxParentData<RenderBox> {}

class _RenderGrilleCartes extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ParentGrilleCartes>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ParentGrilleCartes> {
  _RenderGrilleCartes({
    required this._largeurMinimale,
    required this._colonnesMax,
    required this._ecartRangees,
    required this._texte,
    required this._sens,
  });

  /// L'espace entre deux colonnes.
  static const double ecartColonnes = AppSpacing.lg;

  double _largeurMinimale;
  set largeurMinimale(double valeur) {
    if (valeur == _largeurMinimale) return;
    _largeurMinimale = valeur;
    markNeedsLayout();
  }

  int _colonnesMax;
  set colonnesMax(int valeur) {
    if (valeur == _colonnesMax) return;
    _colonnesMax = valeur;
    markNeedsLayout();
  }

  double _ecartRangees;
  set ecartRangees(double valeur) {
    if (valeur == _ecartRangees) return;
    _ecartRangees = valeur;
    markNeedsLayout();
  }

  TextScaler _texte;
  set texte(TextScaler valeur) {
    if (valeur == _texte) return;
    _texte = valeur;
    markNeedsLayout();
  }

  TextDirection _sens;
  set sens(TextDirection valeur) {
    if (valeur == _sens) return;
    _sens = valeur;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ParentGrilleCartes) {
      child.parentData = _ParentGrilleCartes();
    }
  }

  int _colonnesDans(double largeur) => AppGabarit.colonnes(
    largeur,
    _texte,
    minimum: _largeurMinimale,
    maximum: _colonnesMax,
  );

  double _largeurCarte(double largeur, int colonnes) =>
      (largeur - ecartColonnes * (colonnes - 1)) / colonnes;

  /// Pose les cartes rangee par rangee dans [largeur] et rend la hauteur
  /// totale. [mesurer] rend la hauteur d'une carte pour une largeur ; [poser],
  /// s'il est donne, recoit chaque carte, sa place et la hauteur de sa rangee.
  double _parRangees(
    double largeur, {
    required double Function(RenderBox carte, double largeur) mesurer,
    void Function(RenderBox carte, Offset place, double hauteur)? poser,
  }) {
    final int colonnes = _colonnesDans(largeur);
    final double cellule = _largeurCarte(largeur, colonnes);
    double haut = 0;
    RenderBox? debut = firstChild;
    while (debut != null) {
      if (debut != firstChild) haut += _ecartRangees;
      double hauteur = 0;
      RenderBox? carte = debut;
      for (int i = 0; i < colonnes && carte != null; i++) {
        hauteur = math.max(hauteur, mesurer(carte, cellule));
        carte = childAfter(carte);
      }
      final RenderBox? suivante = carte;
      if (poser != null) {
        carte = debut;
        for (int i = 0; carte != suivante; i++) {
          final double depart = i * (cellule + ecartColonnes);
          poser(
            carte!,
            Offset(
              _sens == TextDirection.ltr ? depart : largeur - depart - cellule,
              haut,
            ),
            hauteur,
          );
          carte = childAfter(carte);
        }
      }
      haut += hauteur;
      debut = suivante;
    }
    return haut;
  }

  @override
  void performLayout() {
    assert(
      constraints.hasBoundedWidth,
      'Une grille de cartes se range dans une largeur : jamais dans une rangee '
      'qui defile.',
    );
    final double largeur = constraints.maxWidth;
    final double hauteur = _parRangees(
      largeur,
      mesurer: (RenderBox carte, double cellule) {
        carte.layout(
          BoxConstraints.tightFor(width: cellule),
          parentUsesSize: true,
        );
        return carte.size.height;
      },
      poser: (RenderBox carte, Offset place, double hauteur) {
        // Une hauteur minimale, jamais une hauteur imposee : une carte dont le
        // texte grandit ensuite previent sa rangee au lieu de deborder.
        if (carte.size.height < hauteur) {
          carte.layout(
            BoxConstraints(
              minWidth: carte.size.width,
              maxWidth: carte.size.width,
              minHeight: hauteur,
            ),
            parentUsesSize: true,
          );
        }
        (carte.parentData! as _ParentGrilleCartes).offset = place;
      },
    );
    size = constraints.constrain(Size(largeur, hauteur));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(
        Size(
          constraints.maxWidth,
          _parRangees(
            constraints.maxWidth,
            mesurer: (RenderBox carte, double cellule) => carte
                .getDryLayout(BoxConstraints.tightFor(width: cellule))
                .height,
          ),
        ),
      );

  @override
  double computeMinIntrinsicHeight(double width) => _parRangees(
    width,
    mesurer: (RenderBox carte, double cellule) =>
        carte.getMinIntrinsicHeight(cellule),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _parRangees(
    width,
    mesurer: (RenderBox carte, double cellule) =>
        carte.getMaxIntrinsicHeight(cellule),
  );

  @override
  double computeMinIntrinsicWidth(double height) {
    double plusLarge = 0;
    RenderBox? carte = firstChild;
    while (carte != null) {
      plusLarge = math.max(plusLarge, carte.getMinIntrinsicWidth(height));
      carte = childAfter(carte);
    }
    return plusLarge;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    double plusLarge = 0;
    RenderBox? carte = firstChild;
    while (carte != null) {
      plusLarge = math.max(plusLarge, carte.getMaxIntrinsicWidth(height));
      carte = childAfter(carte);
    }
    return plusLarge;
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
