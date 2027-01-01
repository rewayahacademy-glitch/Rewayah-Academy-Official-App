import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'status_pill.dart';

/// Un bandeau qui demande l'attention : « Accès à régulariser / Il manque 8 USD
/// pour financer janvier. », « Paiement en cours de confirmation / Ne payez pas
/// une seconde fois. ».
///
/// Trois signaux, jamais la couleur seule : une icone, un titre, la consequence
/// en une phrase (K-58). La paire douce vient du ton ([PaireDeTonEtat]), jamais
/// d'une couleur choisie par l'ecran. Une seule action au plus, un lien
/// ([action]) : le bandeau n'est jamais l'action principale de l'ecran.
///
/// A un enfant, l'ecran ne passe jamais une cause financiere, ce composant ne
/// redige rien lui-meme.
class BandeauAttention extends StatelessWidget {
  /// Cree le bandeau.
  const BandeauAttention({
    required this.titre,
    required this.message,
    super.key,
    this.ton = TonEtat.avertissement,
    this.action,
    this.compact = false,
    this.boutonEnPied,
  });

  /// Un bouton sous le texte, sur toute la largeur du bandeau : le seul cas où
  /// le bandeau porte l'action de l'écran (« Payer 55 \$ »).
  final Widget? boutonEnPied;

  /// Vrai : une seule ligne serree, le titre seul (le [message] n'est pas
  /// dit), le lien ([action]) au bout de la ligne. FERMETURE-15, revue
  /// finale du 04/12 (point 5) : au telephone, la fin de la seance ne cache
  /// pas la video de l'enseignant.
  final bool compact;

  /// Ce qui se passe, en quelques mots.
  final String titre;

  /// La consequence ou la cause utile, en une phrase ; vide quand le titre
  /// et le lien ([action]) disent tout.
  final String message;

  /// La famille de l'attention : avertissement par defaut, alerte pour un
  /// echec, accent pour une attente sans faute.
  final TonEtat ton;

  /// Un lien vers ce qui regle la situation (`LienFleche`), au plus un.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair paire = palette.paireDe(ton);
    final AppIcon icone = switch (ton) {
      TonEtat.alerte || TonEtat.avertissement => AppIcons.avertissement,
      // Une reussite se lit par sa coche, pas par la couleur seule.
      TonEtat.succes => AppIcons.succes,
      _ => AppIcons.info,
    };
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: paire.decoration(borderRadius: AppRadius.arrondiMd),
        child: Padding(
          // Compact avec un lien : la cible de 48 du lien fait la hauteur de
          // la ligne, sans marge verticale de plus.
          padding: compact
              ? EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: action == null ? AppSpacing.sm : 0,
                )
              : const EdgeInsets.all(AppSpacing.lg),
          child: _avecPied(
            Row(
              crossAxisAlignment: compact
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: <Widget>[
                ExcludeSemantics(
                  child: IconTheme(
                    data: IconThemeData(
                      color: paire.onBackground,
                      size: compact ? AppSpacing.lg : AppSpacing.xl,
                    ),
                    child: Icon(icone.repos),
                  ),
                ),
                Ecart.hMd,
                if (compact) ...<Widget>[
                  Expanded(
                    child: Semantics(
                      container: true,
                      header: true,
                      child: TexteSansCoupure(
                        titre,
                        maxLignes: 1,
                        style: paire.applyTo(
                          textes.titleSmall ?? const TextStyle(),
                        ),
                      ),
                    ),
                  ),
                  if (action case final Widget a) ...<Widget>[
                    Ecart.hSm,
                    // Au plus la moitie de la ligne, a sa largeur de texte.
                    Flexible(
                      child: IntrinsicWidth(
                        child: Semantics(container: true, child: a),
                      ),
                    ),
                  ],
                ] else
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Semantics(
                          // Nœud propre : sans `container`, le drapeau d'en-tete
                          // remonte au noeud du bandeau, qui devient un titre
                          // entier, et le lien ([action]) n'est plus un bouton
                          // atteignable sur le web.
                          container: true,
                          header: true,
                          // Entre les mots, jamais dans un mot (« temporaire /
                          // ment »).
                          child: TexteSansCoupure(
                            titre,
                            style: paire.applyTo(
                              textes.titleSmall ?? const TextStyle(),
                            ),
                          ),
                        ),
                        // Un titre qui dit tout et un lien qui regle la situation
                        // se passent d'une phrase vide.
                        if (message.isNotEmpty) ...<Widget>[
                          Ecart.vXs,
                          TexteSansCoupure(
                            message,
                            style: paire.applyTo(
                              textes.bodyMedium ?? const TextStyle(),
                            ),
                          ),
                        ],
                        if (action case final Widget a) ...<Widget>[
                          Ecart.vSm,
                          // Nœud propre : le lien est un bouton à part, nomme
                          // par son seul libelle, jamais fondu dans le bandeau.
                          Semantics(container: true, child: a),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _avecPied(Widget texte) => switch (boutonEnPied) {
    null => texte,
    final Widget bouton => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        texte,
        Ecart.vMd,
        // Au téléphone, toute la largeur ; plus large, celle d'une boîte de
        // dialogue au plus.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppPage.largeurDialogue,
            ),
            // Nœud propre : un bouton à part, jamais fondu dans le bandeau.
            child: Semantics(container: true, child: bouton),
          ),
        ),
      ],
    ),
  };
}
