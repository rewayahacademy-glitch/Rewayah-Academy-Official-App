import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_elevation.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import 'carte_groupee.dart';

/// UNE carte de lignes (`SettingRow`, `ConfigLigne...`) separees par des
/// filets fins : le groupe d'un meme sujet (K-55, contenus lies).
///
/// Les lignes se posent a l'interieur d'une surface unique, au rayon de
/// `AppCard`. Une [SettingRow] pose dans ce groupe se rend a plat (sans fond
/// ni rayon propres, voir [LigneDansCarte]) : la carte porte la surface, la
/// ligne ne porte que son contenu. Pour des rubriques decrites par donnees
/// (`LigneRubrique`), `GroupeReglages` reste le composant.
class CarteLignes extends StatelessWidget {
  /// Cree le groupe.
  const CarteLignes({required this.lignes, super.key});

  /// Les lignes, de haut en bas.
  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);

    return DecoratedBox(
      decoration: AppElevation.avecFilet(
        surface: palette.surfaceRaised,
        filet: palette.contourCarte,
        ombre: palette.ombre,
        arrondi: AppRadius.arrondiMd,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.arrondiMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < lignes.length; i++) ...<Widget>[
              if (i > 0) const FiletCarte(),
              // H7 : chaque ligne sait si un filet la precede ([FondDeLigne]).
              // La cle de la ligne suit la ligne (ordre change, etat garde).
              LigneDansCarte(
                key: switch (lignes[i].key) {
                  final Key cle => ValueKey<Key>(cle),
                  null => null,
                },
                apresFilet: i > 0,
                child: lignes[i],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dit aux lignes qu'elles sont posees dans une [CarteLignes] : elles se
/// rendent a plat, la surface est celle de la carte.
class LigneDansCarte extends InheritedWidget {
  /// Cree la marque.
  const LigneDansCarte({
    required super.child,
    this.apresFilet = false,
    super.key,
  });

  /// Vrai quand un [FiletCarte] precede la ligne : il est peint dans le haut
  /// de sa place (un filet n'a pas de hauteur propre).
  final bool apresFilet;

  /// Vrai quand [context] est a l'interieur d'une [CarteLignes].
  static bool de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LigneDansCarte>() != null;

  /// Vrai quand la ligne de [context] suit un filet de sa carte.
  static bool apresFiletDe(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<LigneDansCarte>()
          ?.apresFilet ??
      false;

  @override
  bool updateShouldNotify(LigneDansCarte ancien) =>
      apresFilet != ancien.apresFilet;
}

/// Le fond plein d'une ligne posee dans une carte (H7, traits fugitifs du
/// 17/12/2026).
///
/// Un [FiletCarte] n'a pas de hauteur : il se peint dans le haut de la ligne
/// qui le suit. Une ligne qui peint son propre fond (la couleur de la carte,
/// ou celle du survol) le recouvre, mais son bord du haut et le bord du filet
/// tombent sur le meme pixel : a un rapport de pixels non entier (2,625 ou
/// 2,75 sur les telephones), ce pixel melange les deux couches et le filet
/// reparait un instant, en trait fin, a chaque position du defilement ou la
/// ligne ne tombe pas juste sur un pixel. Ce fond deborde donc d'un pixel
/// physique au-dessus de la ligne quand un filet la precede : le pixel
/// partage est couvert en entier et le filet reste cache a toutes les
/// positions, comme il l'est quand la ligne tombe juste. Hors d'une
/// [CarteLignes], ou en premiere ligne, il peint exactement sa place, comme
/// un `ColoredBox`.
class FondDeLigne extends SingleChildRenderObjectWidget {
  /// Cree le fond de [couleur] sous [child].
  const FondDeLigne({required this.couleur, super.child, super.key});

  /// La couleur du fond.
  final Color couleur;

  /// Ce que le fond deborde au-dessus de sa ligne, en points logiques.
  static double debordPour(BuildContext context) =>
      LigneDansCarte.apresFiletDe(context)
      ? 1 / MediaQuery.devicePixelRatioOf(context)
      : 0;

  @override
  RenderFondDeLigne createRenderObject(BuildContext context) =>
      RenderFondDeLigne(couleur, debordPour(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderFondDeLigne renderObject,
  ) {
    renderObject
      ..couleur = couleur
      ..debord = debordPour(context);
  }
}

/// Le rendu de [FondDeLigne]. Public pour que les tests lisent le debord.
class RenderFondDeLigne extends RenderProxyBox {
  /// Cree le rendu de la couleur et du debord donnes.
  RenderFondDeLigne(this._couleur, this._debord);

  Color _couleur;

  /// La couleur du fond.
  Color get couleur => _couleur;
  set couleur(Color valeur) {
    if (valeur == _couleur) return;
    _couleur = valeur;
    markNeedsPaint();
  }

  double _debord;

  /// Ce que le fond deborde au-dessus de la ligne.
  double get debord => _debord;
  set debord(double valeur) {
    if (valeur == _debord) return;
    _debord = valeur;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size > Size.zero) {
      context.canvas.drawRect(
        Rect.fromLTRB(
          offset.dx,
          offset.dy - _debord,
          offset.dx + size.width,
          offset.dy + size.height,
        ),
        Paint()..color = _couleur,
      );
    }
    super.paint(context, offset);
  }
}

/// UNE ligne d'une carte a lignes fines construite **ligne a ligne** (liste
/// longue, `ListView.builder`) : chacune peint son morceau de la carte blanche
/// (MESSAGERIE-COULEURS, directeur, 16/11/2026 : « le directeur a des centaines
/// de conversations, il a exige la performance »). Coins arrondis en haut pour
/// la [premiere], en bas pour la [derniere], filet entre deux lignes : l'aspect
/// de [CarteLignes], sans perdre la construction a la demande.
class LigneDeCarte extends StatelessWidget {
  /// Cree le morceau de carte portant [child].
  const LigneDeCarte({
    required this.child,
    required this.premiere,
    required this.derniere,
    super.key,
  });

  /// Le contenu de la ligne.
  final Widget child;

  /// Vrai pour la premiere ligne de la carte : coins du haut arrondis.
  final bool premiere;

  /// Vrai pour la derniere ligne de la carte : coins du bas arrondis.
  final bool derniere;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    const Radius coin = Radius.circular(AppRadius.md);
    final BorderRadius arrondi = BorderRadius.vertical(
      top: premiere ? coin : Radius.zero,
      bottom: derniere ? coin : Radius.zero,
    );
    return CustomPaint(
      painter: FeuilleDeCarte(
        fond: palette.surfaceRaised.background,
        filet: palette.contourCarte.asBorderSide().color,
        rayon: AppRadius.md,
        premiere: premiere,
        derniere: derniere,
      ),
      child: ClipRRect(
        borderRadius: arrondi,
        child: LigneDansCarte(child: child),
      ),
    );
  }
}

/// Le fond et le contour d'un morceau de carte : fond blanc, filets des deux
/// cotes, trait du haut (premiere) ou filet de separation (autres), trait du
/// bas (derniere), coins arrondis seulement aux extremites de la carte.
/// Public pour que les tests de rendu lisent la couleur du fond.
class FeuilleDeCarte extends CustomPainter {
  /// Cree le peintre.
  const FeuilleDeCarte({
    required this.fond,
    required this.filet,
    required this.rayon,
    required this.premiere,
    required this.derniere,
  });

  /// La couleur du fond.
  final Color fond;

  /// La couleur du filet.
  final Color filet;

  /// Le rayon des coins aux extremites de la carte.
  final double rayon;

  /// Premiere ligne de la carte.
  final bool premiere;

  /// Derniere ligne de la carte.
  final bool derniere;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Offset.zero & size;
    final Radius coin = Radius.circular(rayon);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        r,
        topLeft: premiere ? coin : Radius.zero,
        topRight: premiere ? coin : Radius.zero,
        bottomLeft: derniere ? coin : Radius.zero,
        bottomRight: derniere ? coin : Radius.zero,
      ),
      Paint()..color = fond,
    );
    final Paint trait = Paint()
      ..color = filet
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // Le trait est trace a l'interieur : un demi-point de retrait.
    const double g = 0.5;
    final double d = size.width - g;
    final double b = size.height - (derniere ? g : 0);
    final double h = premiere ? g : 0;
    final Path p = Path();
    // Cote de debut, du bas vers le haut.
    p.moveTo(g, derniere ? b - rayon : size.height);
    p.lineTo(g, premiere ? h + rayon : 0);
    if (premiere) {
      p.arcToPoint(Offset(g + rayon, h), radius: coin, clockwise: true);
      p.lineTo(d - rayon, h);
      p.arcToPoint(Offset(d, h + rayon), radius: coin, clockwise: true);
    } else {
      p.moveTo(d, 0);
    }
    // Cote de fin, vers le bas.
    p.lineTo(d, derniere ? b - rayon : size.height);
    if (derniere) {
      p.arcToPoint(Offset(d - rayon, b), radius: coin, clockwise: true);
      p.lineTo(g + rayon, b);
      p.arcToPoint(Offset(g, b - rayon), radius: coin, clockwise: true);
    }
    canvas.drawPath(p, trait);
    if (!premiere) {
      // Le filet entre deux lignes.
      canvas.drawLine(const Offset(0, g), Offset(size.width, g), trait);
    }
  }

  @override
  bool shouldRepaint(FeuilleDeCarte ancien) =>
      fond != ancien.fond ||
      filet != ancien.filet ||
      rayon != ancien.rayon ||
      premiere != ancien.premiere ||
      derniere != ancien.derniere;
}
