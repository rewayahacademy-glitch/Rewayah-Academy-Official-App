// Les pages d'une liste imprimee : le tableau, et la fiche d'une personne. Les
// deux portent l'en-tete du papier de l'academie, la date et le rang de la
// page ; un papier egare dit d'ou il vient et de quand il date.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/documents/carte_membre.dart' show EspaceCarte;
import '../../core/documents/format_page.dart';
import '../../core/documents/liste_imprimee.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../carte_membre/dessin_carte.dart';
import '../carte_membre/textes_carte.dart' show mentionCarte;
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';

/// Ce que portent toutes les pages d'une meme liste.
@immutable
class DessinListe {
  /// Cree le dessin.
  const DessinListe({
    required this.titre,
    required this.donnees,
    required this.lignes,
    required this.date,
    required this.arabe,
    required this.espace,
    this.precision,
    this.enteteNom,
    this.avecPhotos = false,
    this.photos = const <String, ui.Image>{},
    this.fiches = false,
  });

  /// Le titre (« Élèves »).
  final String titre;

  /// Ce que la vue retient, et le nombre de personnes.
  final String? precision;

  /// L'en-tete de la premiere colonne ; « Nom » sans autre mot.
  final String? enteteNom;

  /// Les donnees montrees.
  final List<DonneeListe> donnees;

  /// Les personnes.
  final List<LigneListe> lignes;

  /// La date, en toutes lettres.
  final String date;

  /// Les mots sont en arabe.
  final bool arabe;

  /// La robe de la porte d'une fiche.
  final EspaceCarte espace;

  /// Vrai : une photo devant chaque nom.
  final bool avecPhotos;

  /// Les photos decodees, par [LigneListe.id].
  final Map<String, ui.Image> photos;

  /// Vrai : une page par personne ; faux : un tableau.
  final bool fiches;

  /// Au-dela, le tableau se couche.
  static const int donneesDebout = 4;

  /// La hauteur d'une ligne du tableau : 11 mm.
  static const double hauteurLigne = 66;

  /// La hauteur de la porte d'une fiche.
  static const double hautPorte = MesuresCarte.porte * 1.25;

  /// La marge des cotes : 12 mm.
  static const double marge = 72;

  /// Le papier.
  FormatPage get format => !fiches && donnees.length > donneesDebout
      ? FormatPage.a4Couchee
      : FormatPage.a4;

  /// Les lignes d'une page du tableau.
  int get parPage =>
      ((format.taille.height -
                  EntetePapier.hauteur -
                  _titre -
                  _entete -
                  _pied) /
              hauteurLigne)
          .floor();

  /// Le nombre de pages.
  int get pages =>
      fiches ? lignes.length : (lignes.length / parPage).ceil().clamp(1, 1000);

  static const double _titre = 200;
  static const double _entete = 60;
  static const double _pied = 90;

  /// La page [i], a partir de 0.
  Widget page(int i) => _Page(dessin: this, rang: i);
}

class _Page extends StatelessWidget {
  const _Page({required this.dessin, required this.rang});

  final DessinListe dessin;
  final int rang;

  @override
  Widget build(BuildContext context) {
    final DessinListe d = dessin;
    final StylesCarte s = StylesCarte(arabe: d.arabe);
    const double m = DessinListe.marge;
    final TextStyle petit = AppPaletteFiche.papier.applyTo(s.corps(18));
    return Directionality(
      textDirection: d.arabe ? TextDirection.rtl : TextDirection.ltr,
      child: SizedBox.fromSize(
        size: d.format.taille,
        child: ColoredBox(
          color: AppPaletteFiche.papier.background,
          child: Stack(
            children: <Widget>[
              if (d.fiches)
                const PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: DessinListe._pied,
                  height: 640,
                  child: SilhouetteMosquee(
                    teinte: AppPaletteFiche.silhouettePapier,
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  EntetePapier(date: d.date, styleDate: s.corps(22), marge: m),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: m),
                      child: d.fiches
                          ? _Fiche(dessin: d, ligne: d.lignes[rang], styles: s)
                          : _Tableau(dessin: d, rang: rang, styles: s),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: m),
                    child: SizedBox(
                      height: DessinListe._pied,
                      child: Column(
                        children: <Widget>[
                          LigneMicro(
                            'REWAYAH ACADEMY LTD',
                            style: StylesCarte.latin(9),
                            couleur: AppPaletteFiche.encreViolette,
                          ),
                          Expanded(
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: TexteMele(
                                    mentionCarte(t),
                                    style: petit,
                                  ),
                                ),
                                Ecart.hLg,
                                RepereArc(
                                  couleur: AppPaletteFiche.encreViolette
                                      .asBorderSide()
                                      .color,
                                  hauteur: 20,
                                ),
                                Ecart.hSm,
                                TexteMele(
                                  t.listesImprimees.page(
                                    page: '${rang + 1}',
                                    pages: '${d.pages}',
                                  ),
                                  style: petit,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le titre de la liste et ce qu'elle retient.
class _Titre extends StatelessWidget {
  const _Titre({required this.dessin, required this.styles});

  final DessinListe dessin;
  final StylesCarte styles;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: DessinListe._titre,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TexteMele(
          dessin.titre,
          maxLines: 1,
          style: AppPaletteFiche.encreProfonde.applyTo(styles.titre(48)),
        ),
        if (dessin.precision case final String p) ...<Widget>[
          Ecart.vSm,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: BandeSituation(
              texte: p,
              style: styles.valeur(24),
              surPapier: true,
            ),
          ),
        ],
      ],
    ),
  );
}

class _Tableau extends StatelessWidget {
  const _Tableau({
    required this.dessin,
    required this.rang,
    required this.styles,
  });

  final DessinListe dessin;
  final int rang;
  final StylesCarte styles;

  @override
  Widget build(BuildContext context) {
    final DessinListe d = dessin;
    final int debut = rang * d.parPage;
    final List<LigneListe> lignes = d.lignes
        .skip(debut)
        .take(d.parPage)
        .toList(growable: false);
    final TextStyle tete = AppPaletteFiche.lavande.applyTo(styles.valeur(19));
    final TextStyle encre = AppPaletteFiche.papier.applyTo(styles.corps(19));
    Widget cellule(Widget w, {double hauteur = DessinListe.hauteurLigne}) =>
        SizedBox(
          height: hauteur,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Align(alignment: AlignmentDirectional.centerStart, child: w),
          ),
        );
    Widget entete(String mot) => cellule(
      TexteMele(mot, maxLines: 2, overflow: TextOverflow.ellipsis, style: tete),
      hauteur: DessinListe._entete,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Titre(dessin: d, styles: styles),
        Table(
          columnWidths: <int, TableColumnWidth>{
            0: const FixedColumnWidth(72),
            1: const FlexColumnWidth(3),
            for (final (int i, DonneeListe x) in d.donnees.indexed)
              i + 2: FlexColumnWidth(x.poids),
          },
          children: <TableRow>[
            TableRow(
              decoration: AppPaletteFiche.lavande.decoration(
                borderRadius: AppRadius.arrondiSm,
              ),
              children: <Widget>[
                entete(t.listesImprimees.col.rang),
                entete(d.enteteNom ?? t.listesImprimees.col.nom),
                for (final DonneeListe x in d.donnees) entete(x.titre),
              ],
            ),
            for (final (int i, LigneListe l) in lignes.indexed)
              TableRow(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: AppPaletteFiche.lavande.background,
                      width: 2,
                    ),
                  ),
                ),
                children: <Widget>[
                  cellule(
                    TexteMele(
                      '${debut + i + 1}',
                      style: AppPaletteFiche.papier.applyTo(
                        StylesCarte.latin(18, fort: false),
                      ),
                    ),
                  ),
                  cellule(
                    Row(
                      children: <Widget>[
                        if (d.avecPhotos) ...<Widget>[
                          _Portrait(image: d.photos[l.id]),
                          Ecart.hMd,
                        ],
                        Expanded(
                          child: TexteMele(
                            l.nom,
                            reduit: true,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppPaletteFiche.papier.applyTo(
                              styles.valeur(20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final DonneeListe x in d.donnees)
                    cellule(_valeur(l, x, encre)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

Widget _valeur(LigneListe l, DonneeListe x, TextStyle encre) {
  final String v = l.valeurs[x.cle] ?? '';
  return TexteMele(
    v.isEmpty ? '-' : v,
    reduit: true,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    textDirection: x.latine && v.isNotEmpty ? TextDirection.ltr : null,
    style: encre,
  );
}

/// La photo devant un nom ; sans photo, le rond lavande garde l'alignement.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.image});

  final ui.Image? image;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: 52,
      child: ColoredBox(
        color: AppPaletteFiche.lavande.background,
        child: image == null ? null : RawImage(image: image, fit: BoxFit.cover),
      ),
    ),
  );
}

/// La fiche d'une personne : son nom, sa porte, ses donnees.
class _Fiche extends StatelessWidget {
  const _Fiche({
    required this.dessin,
    required this.ligne,
    required this.styles,
  });

  final DessinListe dessin;
  final LigneListe ligne;
  final StylesCarte styles;

  @override
  Widget build(BuildContext context) {
    final DessinListe d = dessin;
    final TextStyle cle = AppPaletteFiche.encreProfonde.applyTo(
      styles.corps(24),
    );
    final TextStyle encre = AppPaletteFiche.papier.applyTo(styles.valeur(28));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ecart.vRespiration,
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TexteMele(d.titre, style: cle),
                  Ecart.vSm,
                  TexteMele(
                    ligne.nom,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppPaletteFiche.papier.applyTo(
                      styles.nom(ligne.nom, 60),
                    ),
                  ),
                ],
              ),
            ),
            if (d.avecPhotos) ...<Widget>[
              Ecart.hXxl,
              SizedBox(
                width: MesuresCarte.porte,
                height: DessinListe.hautPorte,
                child: PorteCarte(
                  robe: RobeCarte.de(d.espace),
                  photo: d.photos[ligne.id],
                ),
              ),
            ],
          ],
        ),
        Divider(
          height: AppSpacing.md,
          thickness: AppSpacing.sm,
          color: AppPaletteFiche.violet.background,
        ),
        Ecart.vLg,
        for (final DonneeListe x in d.donnees)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: AppPaletteFiche.lavande.background,
                  width: 2,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  Expanded(flex: 2, child: TexteMele(x.titre, style: cle)),
                  Expanded(flex: 3, child: _valeur(ligne, x, encre)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
