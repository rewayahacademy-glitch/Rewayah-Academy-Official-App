// Le haut de tout papier de l'academie : la frise, puis un bandeau aux couleurs
// de l'espace (celles de la carte de membre) ou se tient la porte, le nom de
// l'academie grave autour. On sait de loin de qui parle le papier ; de pres, qui
// l'a fait et quand. Ce que dit le pied de page (contacts, immatriculation) ne se
// repete jamais ici.
library;

import 'package:flutter/material.dart';

import '../../core/documents/carte_membre.dart' show EspaceCarte;
import '../../core/i18n/strings.g.dart';
import '../../core/marque/ornement_traces.g.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../carte_membre/dessin_carte.dart';
import '../partage_offre/textes_carte.dart' show signatureArabe;
import 'decor_fiche.dart';
import 'decor_papier.dart';

/// Le bandeau d'un papier A4.
class BandeauPapier extends StatelessWidget {
  /// Cree le bandeau.
  const BandeauPapier({
    required this.espace,
    required this.textes,
    required this.styles,
    required this.titre,
    required this.gravure,
    required this.marge,
    this.nom = false,
    this.bande,
    this.precision,
    this.date,
    this.photo,
    this.infos = const <(String, String)>[],
    this.cleTitre = clePapier,
    super.key,
  });

  /// L'espace dont parle le papier.
  final EspaceCarte espace;

  /// Les mots, dans la langue du papier.
  final Traductions textes;

  /// Les styles.
  final StylesCarte styles;

  /// Le titre, ou le nom de la personne.
  final String titre;

  /// Vrai : [titre] est un nom, dans la police de son ecriture.
  final bool nom;

  /// Ce qui se grave autour de la porte, apres le nom de l'academie.
  final String gravure;

  /// La bande inclinee (« En classe », « N° 7K2M-9QXR-4TBD »).
  final String? bande;

  /// La phrase a cote de la bande.
  final String? precision;

  /// La date, a la fin de la ligne de la bande.
  final String? date;

  /// La personne, debout dans la porte.
  final Widget? photo;

  /// Ce que la ligne du dessous rappelle : intitule et valeur.
  final List<(String, String)> infos;

  /// La cle du titre, pour les tests d'un papier.
  final Key cleTitre;

  /// La marge du papier.
  final double marge;

  /// La hauteur du bandeau de couleur.
  static const double panneau = 276;

  /// La hauteur de la porte.
  static const double porte = 224;

  /// La hauteur du logo.
  static const double logo = EntetePapier.logo;

  /// La hauteur de la ligne des rappels.
  static const double rappels = 108;

  /// La hauteur du tout, avec ou sans rappels.
  static double hauteur({required bool rappelsMontres}) =>
      EntetePapier.frise + panneau + (rappelsMontres ? rappels : 0);

  /// La cle du titre.
  static const Key clePapier = ValueKey<String>('papier-titre');

  /// La cle de la ligne des rappels.
  static const Key cleRappels = ValueKey<String>('papier-rappels');

  /// Le jour grave autour de la porte, le meme dans toutes les langues.
  static String jourGrave(DateTime d) {
    String deux(int n) => n.toString().padLeft(2, '0');
    return '${deux(d.day)}.${deux(d.month)}.${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    // L'equipe a une carte blanche : sur le papier, elle prend l'encre.
    final RobeCarte robe = RobeCarte.de(
      espace == EspaceCarte.equipe ? EspaceCarte.direction : espace,
    );
    final AppInkColor doux = AppInkColor(robe.bande.background);
    final double avantLaPorte =
        marge + porte * ornementPlein.proportion + AppSpacing.section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FrisePortes(hauteur: EntetePapier.frise, marge: marge),
        SizedBox(
          height: panneau,
          child: ColoredBox(
            color: robe.fond.background,
            child: Stack(
              children: <Widget>[
                PositionedDirectional(
                  end: marge - AppSpacing.xxl,
                  bottom: photo == null ? AppSpacing.md : 0,
                  child: SceauPorte(
                    texte: 'REWAYAH ACADEMY $gravure'.trim(),
                    style: AppTypography.microDePorte(StylesCarte.latin(12)),
                    hauteur: porte,
                    fond: robe.logo,
                    encre: doux,
                    photo: photo,
                  ),
                ),
                PositionedDirectional(
                  start: marge,
                  end: avantLaPorte,
                  top: AppSpacing.xxl,
                  bottom: AppSpacing.xxl,
                  child: _Mots(bandeau: this, robe: robe, doux: doux),
                ),
              ],
            ),
          ),
        ),
        if (infos.isNotEmpty) _Rappels(bandeau: this),
      ],
    );
  }
}

class _Mots extends StatelessWidget {
  const _Mots({required this.bandeau, required this.robe, required this.doux});

  final BandeauPapier bandeau;
  final RobeCarte robe;
  final AppInkColor doux;

  /// La bande inclinee et ce qui la suit.
  static const double _ligneBande = 52;

  @override
  Widget build(BuildContext context) {
    final BandeauPapier b = bandeau;
    final StylesCarte s = b.styles;
    Widget tient(Widget w) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: w,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: BandeauPapier.logo,
          child: Row(
            children: <Widget>[
              LogoCale(hauteur: BandeauPapier.logo, fond: robe.logo),
              const Spacer(),
              Text(
                signatureArabe,
                textDirection: TextDirection.rtl,
                style: doux.applyTo(StylesCarte(arabe: true).titre(30)),
              ),
            ],
          ),
        ),
        const Spacer(),
        TitreAjuste(
          b.titre,
          key: b.cleTitre,
          lignes: 1,
          hauteurMax: 84,
          styles: <TextStyle>[
            for (final double t in const <double>[60, 52, 44, 36, 28, 24])
              robe.fond.applyTo(b.nom ? s.nom(b.titre, t) : s.titre(t)),
          ],
        ),
        SizedBox(height: s.arabe ? AppSpacing.lg : AppSpacing.sm),
        SizedBox(
          height: _ligneBande,
          child: Row(
            children: <Widget>[
              Expanded(
                child: tient(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (b.bande case final String bande)
                        BandeSituation(
                          texte: bande,
                          style: s.valeur(24),
                          couleur: robe.bande,
                          surPapier: true,
                        ),
                      if (b.precision case final String p) ...<Widget>[
                        if (b.bande != null) Ecart.hXl,
                        TexteMele(p, style: robe.fond.applyTo(s.corps(22))),
                      ],
                    ],
                  ),
                ),
              ),
              if (b.date case final String d) ...<Widget>[
                Ecart.hXl,
                TexteMele(d, style: robe.fond.applyTo(s.corps(20))),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Qui a fait le papier, quand, et ce qu'il contient : une ligne d'intitules et
/// de valeurs sous le bandeau.
class _Rappels extends StatelessWidget {
  const _Rappels({required this.bandeau});

  final BandeauPapier bandeau;

  @override
  Widget build(BuildContext context) {
    final StylesCarte s = bandeau.styles;
    return SizedBox(
      key: BandeauPapier.cleRappels,
      height: BandeauPapier.rappels,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: bandeau.marge),
        child: Row(
          children: <Widget>[
            for (final (int i, (String, String) x)
                in bandeau.infos.indexed) ...<Widget>[
              if (i > 0) Ecart.hXl,
              // La derniere valeur (le resume) est la plus longue.
              Expanded(
                flex: i == bandeau.infos.length - 1 && i > 0 ? 2 : 1,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        RepereArc(
                          couleur: AppPaletteFiche.encreViolette
                              .asBorderSide()
                              .color,
                          hauteur: 16,
                        ),
                        Ecart.hSm,
                        Expanded(
                          child: TexteMele(
                            x.$1,
                            maxLines: 1,
                            style: AppPaletteFiche.encreProfonde.applyTo(
                              s.corps(20),
                            ),
                          ),
                        ),
                      ],
                    ),
                    TexteMele(
                      x.$2,
                      reduit: true,
                      maxLines: 2,
                      style: AppPaletteFiche.papier.applyTo(s.valeur(20)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
