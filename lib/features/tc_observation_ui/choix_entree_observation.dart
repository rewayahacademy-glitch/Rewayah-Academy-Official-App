import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/tc_observation/guardian_session_visit.dart';
import '../../core/tc_observation/mode_entree_admin.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import 'options_entree_observation.dart';

/// Ce qui se passe avant d'entrer dans une seance pour la regarder.
///
/// **Presentation seule, aucun provider.**
class ChoixEntreeObservation extends StatelessWidget {
  /// Cree l'ecran de choix.
  const ChoixEntreeObservation({
    required this.options,
    required this.onEntrer,
    super.key,
    this.enCours = false,
  });

  /// Ce que ce compte peut faire devant cette porte.
  final OptionsEntreeObservation options;

  /// Appele a la demande d'entree. `null` desactive l'action.
  final VoidCallback? onEntrer;

  /// Vrai pendant que le serveur repond.
  final bool enCours;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final RoleObservateur? role = options.role;
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(options.intro, style: textes.bodyMedium),
        if (role != null && ProfilObservateur.pour(role).incognito) ...<Widget>[
          Ecart.vLg,
          // L'incognito est invisible aux participants, jamais invisible a
          // l'audit : le rappel est permanent, y compris pour celui qui
          // l'accepte chaque jour.
          Text(t.tc.observation.entree.visiteJournalisee, style: discret),
        ],
        // Un compte qui n'observe pas n'a pas d'entree : le bouton n'est pas
        // rendu (jamais grise, BOUTONS-GRISES-1) ; l'intro le dit.
        if (options.observationPossible) ...<Widget>[
          Ecart.vXl,
          ActionPrincipale(
            libelle: t.tc.observation.entree.entrer,
            onPress: onEntrer,
            enCours: enCours,
          ),
        ],
      ],
    );
  }
}
