// Une ligne de la liste des conversations : la photo de 48 (ou les initiales),
// le nom (en gras tant qu'il y a des non lus), l'apercu du dernier message sur
// une ligne (plus fonce tant que la conversation n'est pas lue), l'heure en
// haut cote fin et dessous la pastille violette du nombre de non lus. Sur une
// tablette et un ordinateur, le nom est entier, sur autant de lignes qu'il lui
// en faut ; sur un telephone debout, il s'arrete a une ligne, a deux au texte
// agrandi. L'heure passe sous lui au texte agrandi, et dans une liste resserree
// a cote de la conversation (tablette debout). Aucune fleche ; la conversation
// ouverte est teintee. Le composant ne lit aucun role ni aucun port : tout lui
// vient de l'ecran.

import 'package:flutter/material.dart';

import '../accessibilite/sens_du_contenu.dart';
import '../accessibilite/texte_agrandi.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_gabarit.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'badge_non_lu.dart';
import 'badge_nouveau.dart';
import 'carte_lignes.dart' show LigneDansCarte;
import 'espace_travail_adaptatif.dart';
import 'pressable.dart';

/// Une conversation dans une liste.
class LigneConversation extends StatelessWidget {
  /// Cree la ligne.
  const LigneConversation({
    required this.meneur,
    required this.titre,
    required this.apercu,
    required this.onPress,
    super.key,
    this.heure,
    this.nonLus = 0,
    this.libelleNonLus,
    this.marque,
    this.selectionnee,
    this.apercuPhoto = false,
    this.nouveau = false,
  });

  /// La photo ou les initiales, deja a leur taille (48).
  final Widget meneur;

  /// Le nom de la conversation.
  final String titre;

  /// Le debut du dernier message, coupe a une ligne.
  final String apercu;

  /// Le dernier message est une photo : [apercu] dit « Photo », precede d'une
  /// petite icone image.
  final bool apercuPhoto;

  /// L'heure du dernier message, ou `null`.
  final String? heure;

  /// Le nombre de messages non lus ; 0 : lue.
  final int nonLus;

  /// La phrase du nombre de non lus, dite au lecteur d'ecran.
  final String? libelleNonLus;

  /// Ce qui se pose sous l'heure quand aucun nombre n'est connu (une
  /// attention sans nombre), ou `null`.
  final Widget? marque;

  /// La conversation ouverte a cote de la liste, ou `null`.
  final bool? selectionnee;

  /// Le serveur dit que la conversation est nouvelle (moins de 7 jours, jamais
  /// lue par l'equipe) ; la ligne pose le badge « Nouveau » (`BadgeNouveau`)
  /// devant l'apercu. Le composant ne decide rien.
  final bool nouveau;

  /// L'ouverture de la conversation.
  final VoidCallback onPress;

  /// La cle de la pastille du nombre de non lus, pour les tests.
  static const Key cleNonLus = ValueKey<String>('ligne-conversation-non-lus');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool aLire = nonLus > 0;
    final bool choisie = selectionnee ?? false;
    final bool texteAgrandi = SeuilsTexteAgrandi.texteAgrandi(context);
    // Une famille est nommee avec ses enfants : un nom coupe en taisait. La ou la
    // place existe, il est entier.
    final int? lignesDuNom = AppGabarit.de(context) == Gabarit.mobile
        ? (texteAgrandi ? 2 : 1)
        : null;
    // Cote a cote avec l'heure, il y prendrait plus de lignes : elle passe
    // dessous.
    final bool heureDessous =
        texteAgrandi || EspaceTravailAdaptatif.listeResserree(context);
    // Plus fonce tant que la conversation n'est pas lue (encre forte), discret
    // une fois lue.
    final AppInkColor apercuEncre = aLire
        ? palette.inkStrong
        : palette.inkMuted;
    final Widget texteTitre = Text(
      titre,
      maxLines: lignesDuNom,
      overflow: lignesDuNom == null ? null : TextOverflow.ellipsis,
      // Le nom suit sa langue : un nom latin coupe a sa fin, jamais a son
      // debut, dans une interface arabe.
      textDirection: sensDuContenu(context, titre),
      // Gras (600) tant qu'il y a des non lus.
      style: palette.inkStrong.applyTo(
        choisie && !aLire
            ? AppTypography.graisse(
                textes.bodyLarge ?? const TextStyle(),
                FontWeight.w500,
              )
            : (aLire ? textes.labelLarge : textes.bodyLarge) ??
                  const TextStyle(),
      ),
    );
    final Widget? texteHeure = heure == null
        ? null
        : Text(
            heure!,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          );
    final Widget texteApercu = Text(
      apercu,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textDirection: sensDuContenu(context, apercu),
      style: apercuEncre.applyTo(textes.bodyMedium ?? const TextStyle()),
    );
    return Pressable.selon(
      onPress: onPress,
      selectionne: selectionnee,
      arrondiFocus: AppRadius.arrondiSm,
      libelleSemantique: <String>[
        titre,
        if (nouveau) t.commun.nouveau,
        apercu,
        ?libelleNonLus,
      ].join(', '),
      constructeur: (BuildContext context, EtatPression etat) => DecoratedBox(
        // La ligne est blanche (la carte qui la porte), sans teinte lavande. La
        // conversation ouverte se repere par son propre fond entier
        // (`surfaceMiseEnAvant`, distinct des etats d'interaction), un titre en
        // graisse moyenne et `selected` pour les technologies d'assistance,
        // jamais par une barre sur un seul cote ; au survol ou a l'appui, un
        // calque tres leger par-dessus.
        decoration: BoxDecoration(
          color: etat.survole || etat.presse
              ? Color.alphaBlend(
                  palette.calqueInteraction(presse: etat.presse),
                  choisie
                      ? palette.surfaceMiseEnAvant.background
                      : palette.surfaceRaised.background,
                )
              : choisie
              ? palette.surfaceMiseEnAvant.background
              : null,
          borderRadius: LigneDansCarte.de(context) ? null : AppRadius.arrondiSm,
        ),
        position: DecorationPosition.background,
        child: Stack(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  meneur,
                  Ecart.hMd,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (heureDessous) ...<Widget>[
                          texteTitre,
                          ?texteHeure,
                        ] else
                          Row(
                            // L'heure se lit avec la premiere ligne du nom.
                            crossAxisAlignment: lignesDuNom == null
                                ? CrossAxisAlignment.baseline
                                : CrossAxisAlignment.center,
                            textBaseline: TextBaseline.alphabetic,
                            children: <Widget>[
                              Expanded(child: texteTitre),
                              if (texteHeure != null) ...<Widget>[
                                Ecart.hSm,
                                texteHeure,
                              ],
                            ],
                          ),
                        Ecart.vXs,
                        Row(
                          children: <Widget>[
                            if (nouveau) ...<Widget>[
                              const BadgeNouveau(),
                              Ecart.hSm,
                            ],
                            Expanded(
                              child: apercuPhoto
                                  ? Row(
                                      children: <Widget>[
                                        Icon(
                                          AppIcons.image.repos,
                                          size: AppSpacing.lg,
                                          color: apercuEncre
                                              .asIconTheme(size: AppSpacing.lg)
                                              .color,
                                        ),
                                        Ecart.hXs,
                                        Expanded(child: texteApercu),
                                      ],
                                    )
                                  : texteApercu,
                            ),
                            if (aLire) ...<Widget>[
                              Ecart.hSm,
                              PastilleNombre(key: cleNonLus, nombre: nonLus),
                            ] else if (marque != null) ...<Widget>[
                              Ecart.hSm,
                              marque!,
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
