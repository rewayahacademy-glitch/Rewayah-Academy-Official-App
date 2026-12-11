/// ABSENCE-PERIODE (11/12/2026) : la section « Absences annoncées » du
/// planning de la direction (guide de l'enseignant, partie 6, ligne A3).
///
/// Une ligne par absence annoncee par un enseignant : en cours, a venir, et
/// celles ou l'enseignant n'est pas revenu a la date (la Classe est a confier :
/// ces lignes viennent en tete, un geste attendu va en tete). Lecture seule :
/// le transfert d'une Classe reste le geste existant de la direction. Rien
/// n'est montre sans port, pendant la premiere lecture, ni quand aucune absence
/// n'est annoncee. Une lecture en echec le dit, avec « Reessayer » (K-59).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/enseignant/port_absences_periode.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../absences_periode/libelles_absence_periode.dart';

/// Les lignes d'une absence vue par la direction : la periode, les seances,
/// puis chaque Classe non reprise.
String descriptionAbsenceDirection(AbsencePeriode p) {
  final d = t.absencePeriode.direction;
  return <String>[
    periodeAbsenceEnMots(p),
    descriptionAbsencePeriode(p),
    for (final ClasseNonReprise c in p.nonRepris)
      c.classe.isEmpty ? d.aConfier : d.aConfierNom(classe: c.classe),
  ].join('\n');
}

/// L'etat d'une absence vue par la direction : « Pas revenu à la date » quand
/// une Classe n'a pas ete reprise.
String etatAbsenceDirection(AbsencePeriode p) => p.nonRepris.isNotEmpty
    ? t.absencePeriode.direction.nonRevenu
    : libelleEtatAbsencePeriode(p.etat);

/// La section, ou rien.
class SectionAbsencesAnnoncees extends ConsumerWidget {
  /// Cree la section.
  const SectionAbsencesAnnoncees({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = t.absencePeriode.direction;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<AbsencePeriode>?> lecture = ref.watch(
      absencesDirectionProvider,
    );
    if (lecture.hasError && !lecture.hasValue) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        child: EtatSysteme(
          key: const ValueKey<String>('absences-annoncees-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: d.erreurLecture,
          onAction: () => ref.invalidate(absencesDirectionProvider),
        ),
      );
    }
    final List<AbsencePeriode> absences =
        lecture.value ?? const <AbsencePeriode>[];
    if (absences.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        key: const ValueKey<String>('absences-annoncees'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: d.section, compteur: absences.length),
          Ecart.vXs,
          TexteSansCoupure(d.intro, style: textes.bodyMedium),
          Ecart.vMd,
          CarteLignes(
            lignes: <Widget>[
              for (final AbsencePeriode p in absences)
                SettingRow(
                  key: ValueKey<String>('absence-annoncee-${p.id}'),
                  title: p.enseignant.isEmpty ? d.sansNom : p.enseignant,
                  value: etatAbsenceDirection(p),
                  description: descriptionAbsenceDirection(p),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
