// « Absence annoncée », dans la zone de la seance, chez la famille et l'eleve
// (01/01/2027) : la verite de l'absence s'ecrit sur le cours qu'elle touche,
// comme celle d'un remplacant (`LigneRemplacantSeance`).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/strings.g.dart';
import '../planning/service_planning.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';

/// La ligne de l'absence ; aucune place prise sans absence.
class LigneAbsenceAnnoncee extends StatelessWidget {
  /// Cree la ligne ; [notee] : l'absence, telle que la seance la porte.
  const LigneAbsenceAnnoncee({required this.notee, super.key});

  /// Vrai quand l'eleve a une absence annoncee ce jour-la.
  final bool notee;

  /// La cle de la phrase (tests).
  static const Key phraseKey = ValueKey<String>('absence-annoncee');

  @override
  Widget build(BuildContext context) => notee
      ? Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(
            t.absenceEleve.carte,
            key: phraseKey,
            style: AppPalette.of(context).inkStrong.applyTo(
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
          ),
        )
      : const SizedBox.shrink();
}

/// La meme ligne pour l'eleve connecte, lue sur ses propres seances.
class LigneMonAbsenceAnnoncee extends ConsumerWidget {
  /// Cree la ligne.
  const LigneMonAbsenceAnnoncee({required this.seanceId, super.key});

  /// La seance ; `null` (pas encore creee) : rien.
  final String? seanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LigneAbsenceAnnoncee(
    // Une ligne par eleve : dite seulement si tous ceux que ce compte suit
    // dans cette seance sont absents.
    notee: switch ((ref.watch(seancesProvider).value ?? const <Seance>[]).where(
      (Seance s) => seanceId != null && s.id == seanceId,
    )) {
      final Iterable<Seance> siennes =>
        siennes.isNotEmpty && siennes.every((Seance s) => s.absenceAnnoncee),
    },
  );
}
