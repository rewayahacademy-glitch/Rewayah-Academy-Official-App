// LOT 7 (inventaire 59 a 62) : la fiche d'un eleve sur une feuille A4, faite
// pour le papier. Une page blanche (l'encre se garde pour le texte), le logo
// violet en tete, le prenom en grand, la situation dans la bande lavande des
// affiches, puis des tableaux simples (jour et heure, seance et presence) a
// une taille qui se lit sur papier ; en bas, le billet a encoches et son QR,
// qui relie la feuille a l'academie, et le pied de page a medaillon.
//
// La feuille est une image : 595 x 842 points (A4 a 72 points par pouce),
// exportee a [FeuilleFiche.echelleExport] (environ 250 points par pouce). Elle
// ne suit ni le theme, ni la taille de texte de l'appareil, ni l'interface
// guidee ; elle suit la langue de l'application (sens de lecture, polices des
// affiches en arabe).
library;

import 'package:flutter/material.dart';

import '../../core/fiche_partage/fiche_partage.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/lien_offre.dart' show lienLisible;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import 'decor_fiche.dart';
import 'textes_fiche.dart';

/// Les styles d'une fiche : ceux du theme standard, passes par
/// [AppTypography.communication] (Naskh en arabe).
class StylesFiche {
  /// Les styles pour une fiche en arabe ou non.
  StylesFiche({required this.arabe});

  /// Vrai pour une fiche en arabe.
  final bool arabe;

  TextStyle _s(TextStyle? base) =>
      AppTypography.communication(base ?? const TextStyle(), arabe: arabe);

  static final TextTheme _t = AppTypography.standard;

  /// Les comptes du pied de page : toujours en Plus Jakarta 600, meme sur une
  /// fiche arabe (ils s'ecrivent en lettres latines), comme sur les affiches.
  late final TextStyle reseaux = AppTypography.graisse(
    _t.labelLarge ?? const TextStyle(),
    FontWeight.w600,
  );

  /// Le prenom, sur la feuille.
  late final TextStyle prenomFeuille = _s(_t.headlineLarge);

  /// Le prenom, sur la story.
  late final TextStyle prenomStory = _s(_t.headlineMedium);

  /// Le mot de la situation.
  late final TextStyle situation = _s(_t.titleLarge);

  /// Le titre d'une section.
  late final TextStyle section = _s(_t.titleMedium);

  /// L'age, sous le prenom.
  late final TextStyle age = _s(_t.titleSmall);

  /// Le texte courant.
  late final TextStyle corps = _s(_t.bodyMedium);

  /// Le texte courant, plus grand (story).
  late final TextStyle corpsGrand = _s(_t.bodyLarge);

  /// Un intitule fort (en-tete de tableau, libelle).
  late final TextStyle libelle = _s(_t.labelLarge);

  /// Les petites mentions.
  late final TextStyle mention = _s(_t.bodySmall);

  /// Les chiffres d'un tableau (heures, dates).
  late final TextStyle chiffres = arabe
      ? _s(_t.bodyMedium)
      : AppTypography.tabulaire(_t.bodyMedium!);
}

/// La feuille A4 de la fiche.
class FeuilleFiche extends StatelessWidget {
  /// Cree la feuille.
  const FeuilleFiche({required this.fiche, required this.lien, super.key});

  /// La fiche.
  final FichePartage fiche;

  /// Le lien du QR : l'accueil du site public dans la langue de la fiche.
  final Uri lien;

  /// La largeur d'une feuille A4, en points.
  static const double largeur = 595;

  /// La hauteur d'une feuille A4, en points.
  static const double hauteur = 842;

  /// Le bas de la silhouette : le haut du pied de page (largeur x 192 / 1080).
  static const double hauteurSilhouetteBas =
      largeur *
      (PiedMedaillon.depassement + PiedMedaillon.bande) /
      PiedMedaillon.largeurAffiche;

  /// La hauteur de la silhouette lointaine.
  static const double hauteurSilhouette = 300;

  /// L'echelle de l'export : 595 x 3,5 = 2083 pixels de large, environ 250
  /// points par pouce une fois imprime.
  static const double echelleExport = 3.5;

  /// La marge de la feuille.
  static const double marge = AppSpacing.section;

  /// La cle du prenom.
  static const Key clePrenom = ValueKey<String>('fiche-prenom');

  /// La cle de l'age.
  static const Key cleAge = ValueKey<String>('fiche-age');

  /// La cle du tableau des horaires.
  static const Key cleHoraire = ValueKey<String>('fiche-horaire');

  /// La cle du tableau des presences.
  static const Key clePresence = ValueKey<String>('fiche-presence');

  /// La cle de la ligne du paiement.
  static const Key clePaiement = ValueKey<String>('fiche-paiement');

  /// La cle du mot de l'enseignant.
  static const Key cleMot = ValueKey<String>('fiche-mot');

  @override
  Widget build(BuildContext context) {
    final bool arabe = Directionality.of(context) == TextDirection.rtl;
    final StylesFiche s = StylesFiche(arabe: arabe);
    final k = t.fichePartage.feuille;
    const AppColorPair papier = AppPaletteFiche.papier;
    final TextStyle encre = papier.applyTo(s.corps);
    final TextStyle profond = AppPaletteFiche.encreProfonde.applyTo(s.section);
    final String? precision = precisionSituation(fiche.situation);
    final int? age = fiche.age;

    final Widget entete = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const BrandLogo(
          variante: VarianteLogo.horizontal,
          hauteur: BrandLogo.minimumHorizontal,
        ),
        const Spacer(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              k.entete,
              style: AppPaletteFiche.encreProfonde.applyTo(s.libelle),
            ),
            Text(
              k.situationAu(date: dateLongue(fiche.emiseLe)),
              style: papier.applyTo(s.mention),
            ),
          ],
        ),
      ],
    );

    final Widget identite = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TitreAjuste(
          fiche.prenom,
          key: clePrenom,
          styles: <TextStyle>[
            papier.applyTo(s.prenomFeuille),
            papier.applyTo(s.prenomStory),
            papier.applyTo(s.situation),
          ],
        ),
        if (age != null)
          Text(
            LibellesGroupe.valeurSeule(k.age(n: age.toString())),
            key: cleAge,
            style: AppPaletteFiche.encreProfonde.applyTo(s.age),
          ),
        Ecart.vLg,
        BandeSituation(
          texte: libelleSituation(fiche.situation),
          style: s.situation,
        ),
        if (precision != null) ...<Widget>[
          Ecart.vMd,
          Text(precision, style: encre),
        ],
      ],
    );

    final Widget horaire = _Bloc(
      titre: k.horaire.titre,
      style: profond,
      child: fiche.horaires.isEmpty
          ? Text(k.horaire.aucun, style: encre)
          : TableauFiche(
              key: cleHoraire,
              styles: s,
              entetes: <String>[k.horaire.jour, k.horaire.heure],
              lignes: <List<String>>[
                for (final HoraireFiche h in fiche.horaires)
                  <String>[partiesHoraire(h).jour, partiesHoraire(h).heure],
              ],
              pied: noteFuseau(fiche.horaires.first.fuseau),
            ),
    );

    final Widget reperes = TableauFiche(
      styles: s,
      lignes: <List<String>>[
        if (fiche.classe case final String c) <String>[k.classe, c],
        <String>[k.niveau, fiche.niveau ?? k.niveauInconnu],
        if (fiche.paiement case final PaiementFichePartage p)
          <String>[k.paiement.titre, libellePaiement(p)],
      ],
      cleLigne: (int i, List<String> l) =>
          l.first == k.paiement.titre ? clePaiement : null,
    );

    final Widget presence = _Bloc(
      titre: k.presence.titre,
      style: profond,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(resumePresence(fiche), style: encre),
          if (fiche.dernieresSeances.isNotEmpty) ...<Widget>[
            Ecart.vSm,
            TableauFiche(
              key: clePresence,
              styles: s,
              entetes: <String>[k.presence.seance, k.presence.etat],
              lignes: <List<String>>[
                for (final SeanceFichePartage seance in fiche.dernieresSeances)
                  <String>[
                    dateSeance(seance.debut),
                    libellePresence(seance.presence, feminin: fiche.feminin),
                  ],
              ],
            ),
          ],
        ],
      ),
    );

    final String? mot = fiche.motEnseignant;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: DefaultTextStyle(
        style: encre,
        child: SizedBox(
          width: largeur,
          height: hauteur,
          child: DecoratedBox(
            decoration: papier.decoration(),
            child: Stack(
              children: <Widget>[
                // La silhouette lointaine, sous le texte, au-dessus du pied.
                const PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: hauteurSilhouetteBas,
                  height: hauteurSilhouette,
                  child: SilhouetteMosquee(
                    teinte: AppPaletteFiche.silhouettePapier,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          marge,
                          marge,
                          marge,
                          AppSpacing.xxl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            entete,
                            Ecart.vXxxl,
                            identite,
                            Ecart.vXxxl,
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.topStart,
                                child: SizedBox(
                                  width: largeur - 2 * marge,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: <Widget>[horaire],
                                            ),
                                          ),
                                          Ecart.hXxl,
                                          Expanded(child: presence),
                                        ],
                                      ),
                                      // Classe, niveau et paiement sur toute la largeur : un nom de
                                      // classe ou de niveau tres long passe a la ligne entre ses
                                      // mots, jamais au milieu d'un mot.
                                      Ecart.vXxl,
                                      reperes,
                                      if (mot != null) ...<Widget>[
                                        Ecart.vXxl,
                                        _Bloc(
                                          titre: k.mot,
                                          style: profond,
                                          child: DecoratedBox(
                                            key: cleMot,
                                            decoration: AppPaletteFiche.lavande
                                                .decoration(
                                                  borderRadius:
                                                      AppRadius.arrondiSm,
                                                ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(
                                                AppSpacing.lg,
                                              ),
                                              child: Text(
                                                mot,
                                                style: AppPaletteFiche.lavande
                                                    .applyTo(s.corps),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Ecart.vLg,
                            BilletQr(
                              lien: lien,
                              coteQr: 64,
                              child: TexteBillet(styles: s, lien: lien),
                            ),
                          ],
                        ),
                      ),
                    ),
                    PiedMedaillon(
                      fond: papier,
                      mention: k.mention,
                      styleReseaux: s.reseaux,
                      styleMention: s.mention,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Le texte du billet : le nom de l'academie, la phrase et le lien lisible.
class TexteBillet extends StatelessWidget {
  /// Cree le texte.
  const TexteBillet({required this.styles, required this.lien, super.key});

  /// Les styles.
  final StylesFiche styles;

  /// Le lien.
  final Uri lien;

  @override
  Widget build(BuildContext context) {
    final k = t.fichePartage.feuille.billet;
    const AppColorPair lavande = AppPaletteFiche.lavande;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(k.titre, style: lavande.applyTo(styles.section)),
        Text(k.phrase, style: lavande.applyTo(styles.corps)),
        Ecart.vXs,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              lienLisible(lien),
              maxLines: 1,
              style: AppPaletteFiche.encreProfonde.applyTo(
                AppTypography.graisse(
                  AppTypography.standard.bodyMedium!,
                  FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Un bloc : son titre, puis son contenu.
class _Bloc extends StatelessWidget {
  const _Bloc({required this.titre, required this.style, required this.child});

  final String titre;
  final TextStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(titre, style: style),
      Ecart.vSm,
      child,
    ],
  );
}

/// Un tableau simple, lisible sur papier : une ligne d'en-tete sur fond
/// lavande entier (jamais un filet d'un seul cote), puis des lignes aerees
/// sans trait. Sans [entetes], la premiere colonne porte l'intitule.
class TableauFiche extends StatelessWidget {
  /// Cree le tableau.
  const TableauFiche({
    required this.styles,
    required this.lignes,
    this.entetes,
    this.cleLigne,
    this.pied,
    super.key,
  });

  /// Une phrase sous le tableau (le fuseau des heures), ou `null`.
  final String? pied;

  /// Les styles.
  final StylesFiche styles;

  /// Les intitules des colonnes, ou `null`.
  final List<String>? entetes;

  /// Les lignes, autant de cellules que de colonnes.
  final List<List<String>> lignes;

  /// La cle d'une ligne, pour les tests.
  final Key? Function(int index, List<String> ligne)? cleLigne;

  @override
  Widget build(BuildContext context) {
    final List<String>? tete = entetes;
    const AppColorPair papier = AppPaletteFiche.papier;
    final int colonnes = tete?.length ?? lignes.first.length;
    Widget cellule(String texte, TextStyle style, {Key? cle}) => Padding(
      key: cle,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Text(texte, style: style),
    );
    final Widget tableau = Table(
      columnWidths: <int, TableColumnWidth>{
        // Avec intitules (seances, horaire) : les colonnes courtes (etat,
        // heure) prennent la largeur de leur plus long mot, la premiere le
        // reste. Sans intitules (classe, niveau) : l'intitule prend la largeur
        // de son plus long mot, la valeur le reste. Aucun mot n'est coupe.
        for (int j = 0; j < colonnes; j++)
          j: (tete != null) == (j == 0)
              ? const FlexColumnWidth()
              : const IntrinsicColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      children: <TableRow>[
        if (tete != null)
          TableRow(
            decoration: AppPaletteFiche.lavande.decoration(
              borderRadius: AppRadius.arrondiXs,
            ),
            children: <Widget>[
              for (final String e in tete)
                cellule(e, AppPaletteFiche.lavande.applyTo(styles.libelle)),
            ],
          ),
        for (int i = 0; i < lignes.length; i++)
          TableRow(
            children: <Widget>[
              for (int j = 0; j < lignes[i].length; j++)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: AppSpacing.xs,
                    end: AppSpacing.sm,
                  ),
                  child: cellule(
                    lignes[i][j],
                    cle: j == 0 ? cleLigne?.call(i, lignes[i]) : null,
                    j == 0 && tete == null
                        ? AppPaletteFiche.encreProfonde.applyTo(styles.corps)
                        : papier.applyTo(
                            j == 0 ? styles.corps : styles.chiffres,
                          ),
                  ),
                ),
            ],
          ),
      ],
    );
    final String? note = pied;
    if (note == null) return tableau;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        tableau,
        Ecart.vSm,
        Text(
          note,
          style: AppPaletteFiche.encreProfonde.applyTo(styles.mention),
        ),
      ],
    );
  }
}
