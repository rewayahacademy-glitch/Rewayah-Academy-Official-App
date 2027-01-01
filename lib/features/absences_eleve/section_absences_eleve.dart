/// « Absences annoncees », dans le dossier de l'eleve : ses absences, la plus
/// recente d'abord, et « Noter une absence » (directeur, 01/01/2027). Lecture
/// avec `eleves.voir`, gestes avec `seances.gerer`.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/absences_eleve.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import 'feuille_absence_eleve.dart';

/// La section du dossier.
class SectionAbsencesEleve extends ConsumerWidget {
  /// Cree la section.
  const SectionAbsencesEleve({required this.eleveId, super.key});

  /// L'eleve.
  final String eleveId;

  /// La cle de la section.
  static const Key cle = ValueKey<String>('dossier-absences');

  /// Le bouton « Noter une absence ».
  static const Key cleNoter = ValueKey<String>('dossier-absence-noter');

  /// Le lien « Modifier » d'une absence.
  static Key cleModifier(String id) =>
      ValueKey<String>('dossier-absence-modifier-$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = t.absenceEleve.section;
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    if (!caps.a(CapaciteDirection.elevesVoir)) return const SizedBox.shrink();
    final bool gere = caps.a(CapaciteDirection.seancesGerer);
    final CibleAbsences cible = (eleveId: eleveId, seanceId: null);
    final AsyncValue<AbsencesLues> lecture = ref.watch(
      absencesEleveProvider(cible),
    );
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    final List<AbsenceEleve>? absences =
        lecture.value?.eleves.firstOrNull?.absences;
    return Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Ecart.vXxl,
        SectionHeader(titre: t.absenceEleve.titre),
        Ecart.vMd,
        if (absences == null && lecture.hasError)
          Wrap(
            spacing: AppSpacing.lg,
            children: <Widget>[
              Text(t.absenceEleve.feuille.lecture, style: muet),
              LienFleche(
                libelle: t.commun.reessayer,
                fleche: false,
                onPress: () => ref.invalidate(absencesEleveProvider(cible)),
              ),
            ],
          )
        else if (absences == null && lecture.isLoading)
          const Skeleton.texte(lignes: 2)
        else if (absences == null || absences.isEmpty)
          Text(s.aucune, style: muet)
        else
          CarteLignes(
            lignes: <Widget>[
              for (final AbsenceEleve a in absences)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(periodeAbsenceEleve(a), style: textes.labelLarge),
                      Ecart.vXs,
                      Text(
                        <String>[
                          switch (a.etat) {
                            EtatAbsenceEleve.aVenir =>
                              t.absenceEleve.etats.aVenir,
                            EtatAbsenceEleve.enCours =>
                              t.absenceEleve.etats.enCours,
                            EtatAbsenceEleve.passee =>
                              t.absenceEleve.etats.passee,
                          },
                          if (a.seances > 0) s.seances(seances: a.seances),
                          if (a.noteePar case final String nom
                              when nom.isNotEmpty)
                            s.par(nom: isolerSens(nom)),
                        ].join(' · '),
                        style: muet,
                      ),
                      if (a.motif case final String motif) ...<Widget>[
                        Ecart.vXs,
                        Text(isolerSens(motif), style: textes.bodyMedium),
                      ],
                      if (gere) ...<Widget>[
                        Ecart.vSm,
                        LienFleche(
                          key: cleModifier(a.id),
                          libelle: s.modifier,
                          fleche: false,
                          alignerEnDebut: true,
                          onPress: () => unawaited(
                            ouvrirFeuilleAbsenceEleve(
                              context,
                              cible: cible,
                              absence: a,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        if (gere) ...<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: cleNoter,
              libelle: s.noter,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () =>
                  unawaited(ouvrirFeuilleAbsenceEleve(context, cible: cible)),
            ),
          ),
        ],
      ],
    );
  }
}
