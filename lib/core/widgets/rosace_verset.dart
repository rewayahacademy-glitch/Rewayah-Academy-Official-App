import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Le dessin qui porte un numero.
enum FormeNumero {
  /// Le cercle simple : le numero de page.
  rond,

  /// La rosace a huit lobes, chacun une petite arche.
  rosace,

  /// Le rond, une petite arche pleine en haut et en bas.
  medaillon,
}

/// La marque de fin de verset, partout ou le Coran s'affiche (24/12/2026 : le
/// directeur a choisi l'en-tete, le pilote la rosace). **Le seul endroit a
/// changer** pour en prendre une autre.
const FormeNumero formeNumeroVerset = FormeNumero.rosace;

/// Le numero d'un verset, dans la rosace qui le porte sur un mushaf.
///
/// **Dessine, jamais tire d'un glyphe de la police.** Unicode reserve U+06DD
/// (`ARABIC END OF AYAH`) exactement a cet usage, et c'est la solution la plus
/// courte -- mais toutes les polices ne le portent pas, et un carre vide au
/// milieu du texte coranique serait pire que tout. Un cercle et un chiffre se
/// rendent partout, avec la meme police que le texte.
///
/// **Les chiffres sont arabo-indiens**, ceux du mushaf imprime : un « 255 » en
/// chiffres latins au milieu d'une page uthmanie se verrait immediatement.
///
/// Le composant est **muet pour les technologies d'assistance** : c'est un
/// repere de mise en page, pas du texte a lire. Un lecteur d'ecran doit lire le
/// verset, pas epeler son numero au milieu de la phrase -- c'est a l'ecran qui
/// l'emploie de l'envelopper dans un `ExcludeSemantics`, ou de porter lui-meme
/// la reference dans son etiquette.
class RosaceVerset extends StatelessWidget {
  /// Cree la rosace d'un numero de verset.
  const RosaceVerset({
    required this.numero,
    super.key,
    this.echelle = 1,
    this.encre,
    this.forme = formeNumeroVerset,
  });

  /// Le dessin. Un numero de verset garde [formeNumeroVerset] ; seul le numero de
  /// page demande le cercle.
  final FormeNumero forme;

  /// Le rang du verset dans sa sourate.
  final int numero;

  /// Le grossissement courant du texte, pour que la rosace suive.
  ///
  /// Une rosace de taille fixe au milieu d'un texte grossi deux fois se
  /// verrait comme une coquille, et briserait la ligne de base.
  final double echelle;

  /// Pour [FormeNumero.rond] seulement : l'encre du cercle, quand la page en
  /// choisit une autre que celle des reperes ; par defaut, le jeton de repere.
  ///
  /// MUSHAF-FLUIDE (directeur, 10/12/2026 : « les bornes qui contiennent les
  /// numeros de versets ou de pages en violet, toujours difficiles a lire ») :
  /// avec une [encre] de page (la borne violette du mushaf), le chiffre ne
  /// prend plus cette encre. Il est ecrit dans l'encre forte du texte
  /// ([AppPalette.inkStrong], la meme que les versets), en gras et plus grand
  /// ([tailleChiffre]) ; seul le cercle garde la couleur de la marque. Sans
  /// encre (rosaces grises des autres rendus), rien ne change : chiffre de 12
  /// a l'encre douce, dont le contraste passe deja.
  final AppInkColor? encre;

  /// Le corps du chiffre d'une borne violette a l'echelle 1, dans un cercle de
  /// `AppSpacing.xl` : 14.
  static const double tailleChiffre = 14;

  /// Les chiffres arabo-indiens, de zero a neuf.
  static const List<String> _chiffres = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];

  /// Ecrit un entier positif en chiffres arabo-indiens.
  static String enChiffresArabes(int valeur) {
    if (valeur < 0) {
      return '';
    }
    final StringBuffer sortie = StringBuffer();
    for (final int unite in valeur.toString().codeUnits) {
      final int rang = unite - 0x30;
      sortie.write(rang >= 0 && rang <= 9 ? _chiffres[rang] : '');
    }
    return sortie.toString();
  }

  /// Le corps du chiffre, en part du diametre : 286 tient comme 7.
  static double _partChiffre(int chiffres) => switch (chiffres) {
    <= 1 => 0.74,
    2 => 0.64,
    _ => 0.56,
  };

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final double diametre = AppSpacing.xl * echelle;
    if (forme != FormeNumero.rond) {
      final String chiffres = enChiffresArabes(numero);
      // La meme place que le cercle dans la ligne (il prend la largeur offerte) :
      // aucun texte ne bouge quand le dessin change.
      return Container(
        constraints: BoxConstraints(minWidth: diametre, minHeight: diametre),
        alignment: Alignment.center,
        child: CustomPaint(
          size: Size.square(diametre),
          painter: _PeintreMarque(
            forme: forme,
            couleur: palette.surfacePrimary.background,
          ),
          // Le dessin a une taille fixe : le chiffre la suit, jamais l'inverse.
          child: SizedBox.square(
            dimension: diametre,
            child: OverflowBox(
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Text(
                chiffres,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: palette.inkStrong.applyTo(
                  AppTypography.graisse(
                    AppTypography.document(
                      taille: diametre * _partChiffre(chiffres.length),
                      interligne: 1.1,
                    ),
                    FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      constraints: BoxConstraints(minWidth: diametre, minHeight: diametre),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs / 2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.fromBorderSide(
          (encre ?? palette.borderResting).asBorderSide(),
        ),
      ),
      child: Text(
        enChiffresArabes(numero),
        textAlign: TextAlign.center,
        style: encre == null
            ? palette.inkMuted.applyTo(
                AppTypography.document(taille: 12 * echelle, interligne: 1.1),
              )
            : palette.inkStrong.applyTo(
                AppTypography.graisse(
                  AppTypography.document(
                    taille: tailleChiffre * echelle,
                    interligne: 1.1,
                  ),
                  FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

class _PeintreMarque extends CustomPainter {
  _PeintreMarque({required this.forme, required this.couleur});

  final FormeNumero forme;
  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) {
    final double c = size.shortestSide;
    final Offset o = size.center(Offset.zero);
    final Paint trait = Paint()
      ..color = couleur
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(1, c * 0.055);
    if (forme == FormeNumero.rosace) {
      const int lobes = 8;
      final double rayon = c * 0.435;
      Offset creux(int i) {
        final double a = -math.pi / 2 + (2 * i + 1) * math.pi / lobes;
        return o + Offset(math.cos(a), math.sin(a)) * rayon;
      }

      final Path tour = Path()..moveTo(creux(0).dx, creux(0).dy);
      for (int i = 1; i <= lobes; i++) {
        tour.arcToPoint(creux(i), radius: Radius.circular(rayon * 0.46));
      }
      canvas.drawPath(tour..close(), trait);
      return;
    }
    final double rayon = c * 0.47;
    canvas.drawCircle(o, rayon, trait);
    final Paint plein = Paint()
      ..color = couleur
      ..isAntiAlias = true;
    for (final double s in <double>[-1, 1]) {
      canvas.drawPath(
        Path()
          ..addArc(
            Rect.fromCircle(center: o + Offset(0, s * rayon), radius: c * 0.13),
            s < 0 ? math.pi : 0,
            math.pi,
          )
          ..close(),
        plein,
      );
    }
  }

  @override
  bool shouldRepaint(_PeintreMarque ancien) =>
      ancien.forme != forme || ancien.couleur != couleur;
}
