import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/empty_state.dart';
import 'page_livre_classe.dart';

/// Le livre arrive : une feuille, a sa place.
class AttenteLivreClasse extends StatelessWidget {
  /// Cree l'attente.
  const AttenteLivreClasse({super.key});

  /// Largeur sur hauteur d'une page, la meme pour tous les livres.
  static const double rapport = 1000 / 1700;

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: rapport,
      child: DecoratedBox(
        key: PageLivreClasse.chargementKey,
        decoration: AppPalette.of(context).surfaceRaised
            .decoration(borderRadius: AppRadius.arrondiXs),
        child: Center(
          child: Semantics(
            label: t.eleve.coran.chargement,
            child: const SizedBox.square(
              dimension: AppSpacing.xxxl,
              child: CircularProgressIndicator(),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pas ouvert, ou pas joignable : la phrase, et quoi faire.
class EtatLivreClasse extends StatelessWidget {
  /// Cree l'etat.
  const EtatLivreClasse({
    required this.message,
    required this.invitation,
    super.key,
    this.libelleAction,
    this.onAction,
  });

  /// Ce qui se passe.
  final String message;

  /// Quoi faire.
  final String invitation;

  /// Le bouton ; `null` : rien a faire ici.
  final String? libelleAction;

  /// Son geste.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: EdgeInsets.all(AppGabarit.de(context).gouttiere),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurEtatVide),
        child: EmptyState(
          message: message,
          invitation: invitation,
          icone: onAction == null ? AppIcons.verrou : AppIcons.attente,
          libelleAction: libelleAction,
          onAction: onAction,
          registre: onAction == null
              ? RegistreVide.subi
              : RegistreVide.actionnable,
        ),
      ),
    ),
  );
}
