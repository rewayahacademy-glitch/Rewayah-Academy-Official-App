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
import '../../core/widgets/avatar_tile.dart' show initialesDe;
import '../carte_membre/dessin_carte.dart';
import '../carte_membre/textes_carte.dart' show mentionCarte;
import '../fiche_partage/bandeau_papier.dart';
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
    this.infos = const <(String, String)>[],
    this.interne = false,
    this.gravure = '',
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

  /// Qui a fait la liste, quand, et ce qu'elle compte : sous le bandeau.
  final List<(String, String)> infos;

  /// Vrai : le pied rappelle que le papier porte des donnees personnelles.
  final bool interne;

  /// Le jour, grave autour de la porte ([BandeauPapier.jourGrave]).
  final String gravure;

  /// Au-dela, le tableau se couche.
  static const int donneesDebout = 4;

  /// La hauteur d'une ligne du tableau : 11 mm.
  static const double hauteurLigne = 66;

  /// La marge des cotes : 12 mm.
  static const double marge = 72;

  /// Le papier.
  FormatPage get format => !fiches && donnees.length > donneesDebout
      ? FormatPage.a4Couchee
      : FormatPage.a4;

  double get _bandeau =>
      BandeauPapier.hauteur(rappelsMontres: infos.isNotEmpty) + AppSpacing.xxl;

  /// Les lignes de la premiere page du tableau, sous le bandeau.
  int get parPremiere =>
      ((format.taille.height - _bandeau - _entete - _pied) / hauteurLigne)
          .floor();

  /// Les lignes d'une page suivante, sous l'en-tete court.
  int get parSuite =>
      ((format.taille.height -
                  EntetePapier.hauteur -
                  _titre -
                  _entete -
                  _pied) /
              hauteurLigne)
          .floor();

  /// Le nombre de pages.
  int get pages => fiches
      ? lignes.length
      : lignes.length <= parPremiere
      ? 1
      : 1 + ((lignes.length - parPremiere) / parSuite).ceil();

  /// La premiere ligne de la page [i] du tableau.
  int debut(int i) => i == 0 ? 0 : parPremiere + (i - 1) * parSuite;

  static const double _titre = 84;
  static const double _entete = 60;
  static const double _pied = 90;

  /// Le numero grave autour de la porte d'une fiche : son matricule.
  String? numeroDe(LigneListe l) =>
      l.valeurs['matricule'] ?? l.valeurs['reference'];

  /// La bande d'une fiche : ou en est la personne.
  String bandeDe(LigneListe l) {
    final String? v = l.valeurs['situation'] ?? l.valeurs['fonction'];
    return v == null || v.isEmpty ? titre : v;
  }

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
    final LigneListe? personne = d.fiches ? d.lignes[rang] : null;
    final bool tete = d.fiches || rang == 0;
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
                  if (tete) ...<Widget>[
                    BandeauPapier(
                      espace: d.espace,
                      textes: t,
                      styles: s,
                      marge: m,
                      titre: personne?.nom ?? d.titre,
                      nom: personne != null,
                      bande: personne == null
                          ? d.precision
                          : d.bandeDe(personne),
                      gravure: personne == null
                          ? d.gravure
                          : d.numeroDe(personne) ?? d.gravure,
                      date: d.infos.isEmpty ? d.date : null,
                      infos: d.infos,
                      photo: switch (d.photos[personne?.id]) {
                        final ui.Image i when d.avecPhotos => RawImage(
                          image: i,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.high,
                        ),
                        _ => null,
                      },
                    ),
                    Ecart.vXxl,
                  ] else ...<Widget>[
                    EntetePapier(
                      date: d.date,
                      styleDate: s.corps(22),
                      marge: m,
                    ),
                    SizedBox(
                      height: DessinListe._titre,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: m),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TexteMele(
                            <String>[d.titre, ?d.precision].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppPaletteFiche.encreProfonde.applyTo(
                              s.valeur(24),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: m),
                      child: personne == null
                          ? _Tableau(dessin: d, rang: rang, styles: s)
                          : _Fiche(dessin: d, ligne: personne, styles: s),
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
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      TexteMele(mentionCarte(t), style: petit),
                                      if (d.interne)
                                        TexteMele(
                                          t.listesImprimees.interne,
                                          style: petit,
                                        ),
                                    ],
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
    final int debut = d.debut(rang);
    final List<LigneListe> lignes = d.lignes
        .skip(debut)
        .take(rang == 0 ? d.parPremiere : d.parSuite)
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
                          _Portrait(
                            image: d.photos[l.id],
                            nom: l.nom,
                            styles: styles,
                          ),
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

/// La photo devant un nom ; sans photo, ses initiales, comme dans les listes de
/// l'application.
class _Portrait extends StatelessWidget {
  const _Portrait({
    required this.image,
    required this.nom,
    required this.styles,
  });

  final ui.Image? image;
  final String nom;
  final StylesCarte styles;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: 52,
      child: ColoredBox(
        color: AppPaletteFiche.lavande.background,
        child: image == null
            ? Center(
                child: Text(
                  initialesDe(nom),
                  style: AppPaletteFiche.encreProfonde.applyTo(
                    styles.nom(nom, 20),
                  ),
                ),
              )
            : RawImage(image: image, fit: BoxFit.cover),
      ),
    ),
  );
}

/// La fiche d'une personne : ses donnees, sous le bandeau qui la nomme.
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
        // La situation (ou la fonction) est deja dans la bande, sous le nom.
        for (final DonneeListe x in d.donnees)
          if (x.cle != 'situation' && x.cle != 'fonction')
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
