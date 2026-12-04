import 'package:flutter/material.dart';

import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'group_summary_vm.dart';
import 'palette_groupe.dart';

/// Le repere de couleur d'une classe : une pastille ronde de 8, posee juste
/// avant son nom (jamais une barre ni une bordure sur un cote,
/// DECISION-ANTI-GENERIQUE du 03/12/2026).
///
/// **Jamais le seul identifiant** : le nom de la classe est a cote. Elle n'est
/// pas exposee aux technologies d'assistance (invariant `J7` : une couleur ne
/// se lit pas a voix haute).
class PastilleGroupe extends StatelessWidget {
  /// Cree un repere de couleur.
  const PastilleGroupe({required this.jeton, super.key});

  /// Le jeton de la palette administree.
  final JetonCouleurGroupe jeton;

  /// Le diametre de la pastille.
  static const double diametre = AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PaletteGroupe.paire(context, jeton).background,
          borderRadius: AppRadius.arrondiFull,
        ),
        child: const SizedBox(width: diametre, height: diametre),
      ),
    );
  }
}
