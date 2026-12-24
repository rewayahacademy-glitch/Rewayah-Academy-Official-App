// « Sayyid Salim remplace l'enseignant pour cette séance. », dans la zone de la
// seance, chez le parent (24/12/2026) : la carte nomme au-dessus l'enseignant de
// la classe, qui ne change pas ; la verite du jour s'ecrit sur la seance.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/strings.g.dart';
import '../planning/service_planning.dart';
import '../tc_groupe/group_summary_vm.dart' show EnseignantVM;
import '../tc_groupe/libelles_tc_groupe.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';

/// La ligne du remplacant d'une seance ; aucune place prise sans remplacant.
class LigneRemplacantSeance extends ConsumerWidget {
  /// Cree la ligne.
  const LigneRemplacantSeance({required this.seanceId, super.key});

  /// La seance ; `null` ou vide (pas encore creee) : rien.
  final String? seanceId;

  /// La cle de la phrase (tests).
  static const Key phraseKey = ValueKey<String>('remplacant-de-la-seance');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EnseignantVM? remplacant = ref.watch(
      remplacantDeSeanceProvider(seanceId),
    );
    if (remplacant == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Text(
        t.classe.enseignantEnClasse.seanceRemplacee(
          nomme: LibellesGroupe.enseignantNomme(remplacant),
        ),
        key: phraseKey,
        style: AppPalette.of(context).inkStrong.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
    );
  }
}
