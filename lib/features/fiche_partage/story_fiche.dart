// LOT 7 (inventaire 59 et 62, « story refaite ») : la fiche au format story
// (9:16, 1080 x 1920 a l'export), dans la grammaire des affiches : fond violet
// en aplat, logo blanc, prenom en grand, bande lavande de la situation, puis
// quelques lignes (horaire, classe, niveau, presence) ; en bas, le billet a
// encoches et son QR, et le pied de page a medaillon.
//
// **Pas de paiement sur la story** : elle est faite pour circuler (statut,
// groupe de famille) ; le paiement n'est que sur la feuille A4. Pas de mot de
// l'enseignant non plus : la story ne dit que l'essentiel.
library;

import 'package:flutter/material.dart';

import '../../core/fiche_partage/fiche_partage.dart';
import '../../core/i18n/isolation_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import 'decor_fiche.dart';
import 'feuille_fiche.dart'
    show FeuilleFiche, PremierQuiTient, StylesFiche, TexteBillet;
import 'textes_fiche.dart';

/// La story de la fiche.
class StoryFiche extends StatelessWidget {
  /// Cree la story.
  const StoryFiche({
    required this.fiche,
    required this.lien,
    this.photo,
    super.key,
  });

  /// La fiche.
  final FichePartage fiche;

  /// La photo de l'eleve, ou `null` : ses initiales dans l'arc.
  final ImageProvider? photo;

  /// Le lien du QR.
  final Uri lien;

  /// La hauteur du portrait en arc, a cote du prenom.
  static const double hauteurAvatar = 88;

  /// La largeur de la story, en points logiques.
  static const double largeur = 360;

  /// La hauteur de la story : 9:16.
  static const double hauteur = 640;

  /// L'echelle de l'export : 1080 x 1920 pixels.
  static const double echelleExport = 3;

  /// La largeur d'une colonne de l'horaire, quand il en a deux.
  static const double largeurColonne =
      (largeur - 2 * AppSpacing.xxl - AppSpacing.lg) / 2;

  /// La cle des lignes de la story.
  static const Key cleLignes = ValueKey<String>('story-lignes');

  @override
  Widget build(BuildContext context) {
    final bool arabe = Directionality.of(context) == TextDirection.rtl;
    final StylesFiche s = StylesFiche(arabe: arabe);
    final k = t.fichePartage.feuille;
    const AppColorPair violet = AppPaletteFiche.violet;
    final String? precision = precisionSituation(fiche.situation);
    final int? age = fiche.age;
    final TextStyle blanc = violet.applyTo(s.corpsGrand);
    final TextStyle intitule = violet.applyTo(
      arabe
          ? s.corpsGrand
          : AppTypography.graisse(s.corpsGrand, FontWeight.w700),
    );

    String libre(String valeur) =>
        donneeDansLeSens(context, insecableAuTrait(valeur));

    Widget ligne(String cle, String valeur, {int? lignes}) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '$cle  ', style: intitule),
            TextSpan(text: valeur, style: blanc),
          ],
        ),
        maxLines: lignes,
        overflow: lignes == null ? null : TextOverflow.ellipsis,
      ),
    );

    // Les lignes de la story, a taille fixe : quand elles ne tiennent pas,
    // un nom long se replie (points de suspension), puis la presence, le
    // niveau et la classe s'effacent, dans cet ordre ; l'horaire reste.
    Widget lignes({
      int? replie,
      bool presence = true,
      bool niveau = true,
      bool classe = true,
      bool colonnes = false,
    }) => Column(
      key: cleLignes,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (colonnes)
          Wrap(
            spacing: AppSpacing.lg,
            children: <Widget>[
              for (final HoraireFiche h in fiche.horaires)
                SizedBox(
                  width: largeurColonne,
                  child: ligne(partiesHoraire(h).jour, partiesHoraire(h).heure),
                ),
            ],
          )
        else
          for (final HoraireFiche h in fiche.horaires)
            ligne(partiesHoraire(h).jour, partiesHoraire(h).heure),
        if (fiche.horaires.isNotEmpty) ...<Widget>[
          Text(
            noteFuseau(fiche.horaires.first.fuseau),
            style: violet.applyTo(s.corps),
          ),
          if (classe || niveau || presence) Ecart.vMd,
        ],
        if (classe)
          if (fiche.classe case final String c)
            ligne(k.classe, libre(c), lignes: replie),
        if (niveau)
          ligne(
            k.niveau,
            fiche.niveau == null ? k.niveauInconnu : libre(fiche.niveau!),
            lignes: replie,
          ),
        if (presence) ligne(k.presence.titre, resumePresence(fiche)),
      ],
    );
    // A partir de trois creneaux, l'horaire passe sur deux colonnes avant
    // qu'une ligne ne s'efface.
    final List<bool> colonnes = <bool>[
      false,
      if (fiche.horaires.length >= 3) true,
    ];
    final List<Widget> mises = <Widget>[
      for (final bool c in colonnes) lignes(colonnes: c),
      for (final bool c in colonnes) lignes(replie: 2, colonnes: c),
      for (final bool c in colonnes) lignes(replie: 1, colonnes: c),
      for (final bool c in colonnes)
        lignes(replie: 1, presence: false, colonnes: c),
      for (final bool c in colonnes)
        lignes(replie: 1, presence: false, niveau: false, colonnes: c),
      for (final bool c in colonnes)
        lignes(presence: false, niveau: false, classe: false, colonnes: c),
    ];

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: DefaultTextStyle(
        style: blanc,
        child: SizedBox(
          width: largeur,
          height: hauteur,
          child: DecoratedBox(
            decoration: violet.decoration(),
            child: Stack(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.xxl,
                          AppSpacing.xxl,
                          AppSpacing.xxl,
                          AppSpacing.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: BrandLogo(
                                variante: VarianteLogo.horizontal,
                                hauteur: BrandLogo.minimumHorizontal,
                                fond: FondLogo.violet,
                              ),
                            ),
                            Ecart.vXl,
                            // Le portrait dans l'arc du logo, a la fin de la
                            // ligne du prenom (a gauche en arabe).
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      TitreAjuste(
                                        fiche.prenom,
                                        key: FeuilleFiche.clePrenom,
                                        styles: <TextStyle>[
                                          violet.applyTo(s.prenomStory),
                                          violet.applyTo(s.situation),
                                          violet.applyTo(s.section),
                                          violet.applyTo(s.age),
                                        ],
                                      ),
                                      if (age != null)
                                        Text(
                                          LibellesGroupe.valeurSeule(
                                            k.age(n: age.toString()),
                                          ),
                                          key: FeuilleFiche.cleAge,
                                          style: blanc,
                                        ),
                                    ],
                                  ),
                                ),
                                Ecart.hLg,
                                AvatarArc(
                                  prenom: fiche.prenom,
                                  personneId: fiche.personneId,
                                  photo: photo,
                                  hauteur: hauteurAvatar,
                                  lisere: AppPaletteFiche.trait
                                      .asBorderSide()
                                      .color,
                                ),
                              ],
                            ),
                            Ecart.vLg,
                            // La precision a cote de la bande, sur la meme
                            // ligne (dessous si elle n'y tient pas).
                            Wrap(
                              spacing: AppSpacing.lg,
                              runSpacing: AppSpacing.md,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                BandeSituation(
                                  texte: libelleSituation(fiche.situation),
                                  style: s.situation,
                                ),
                                if (precision != null)
                                  Text(
                                    precision,
                                    style: violet.applyTo(s.corps),
                                  ),
                              ],
                            ),
                            Ecart.vLg,
                            // Aucune reduction : la premiere mise en page qui
                            // tient, de la plus complete a la plus courte.
                            Expanded(
                              child: PremierQuiTient(
                                children: <Widget>[
                                  for (int i = 0; i < mises.length; i++)
                                    KeyedSubtree(
                                      key: ValueKey<int>(i),
                                      child: mises[i],
                                    ),
                                ],
                              ),
                            ),
                            BilletQr(
                              lien: lien,
                              coteQr: 56,
                              child: TexteBillet(styles: s, lien: lien),
                            ),
                          ],
                        ),
                      ),
                    ),
                    PiedMedaillon(
                      fond: violet,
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
