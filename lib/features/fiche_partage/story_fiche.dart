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
import 'feuille_fiche.dart' show FeuilleFiche, StylesFiche, TexteBillet;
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

    Widget ligne(String cle, String valeur) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.sm),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '$cle  ', style: intitule),
            TextSpan(text: valeur, style: blanc),
          ],
        ),
      ),
    );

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
                // La silhouette lointaine, sous le texte, au-dessus du pied.
                const PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom:
                      largeur *
                      (PiedMedaillon.depassement + PiedMedaillon.bande) /
                      PiedMedaillon.largeurAffiche,
                  height: 220,
                  child: SilhouetteMosquee(
                    teinte: AppPaletteFiche.silhouetteViolet,
                  ),
                ),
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
                            Ecart.vXxxl,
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
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: BandeSituation(
                                texte: libelleSituation(fiche.situation),
                                style: s.situation,
                              ),
                            ),
                            if (precision != null) ...<Widget>[
                              Ecart.vMd,
                              Text(precision, style: violet.applyTo(s.corps)),
                            ],
                            Ecart.vXxl,
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.topStart,
                                child: SizedBox(
                                  width: largeur - 2 * AppSpacing.xxl,
                                  child: Column(
                                    key: cleLignes,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      for (final HoraireFiche h
                                          in fiche.horaires)
                                        ligne(
                                          partiesHoraire(h).jour,
                                          partiesHoraire(h).heure,
                                        ),
                                      if (fiche
                                          .horaires
                                          .isNotEmpty) ...<Widget>[
                                        Text(
                                          noteFuseau(
                                            fiche.horaires.first.fuseau,
                                          ),
                                          style: violet.applyTo(s.corps),
                                        ),
                                        Ecart.vMd,
                                      ],
                                      if (fiche.classe case final String c)
                                        ligne(k.classe, libre(c)),
                                      ligne(
                                        k.niveau,
                                        fiche.niveau == null
                                            ? k.niveauInconnu
                                            : libre(fiche.niveau!),
                                      ),
                                      ligne(
                                        k.presence.titre,
                                        resumePresence(fiche),
                                      ),
                                    ],
                                  ),
                                ),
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
