/// SNT (03/11/2026) : la section « Séances reportées » du planning de la
/// direction, en tete de page (un geste attendu va en tete, avant le reste).
///
/// Une ligne par seance reportee sans nouvelle date : la classe, la seance
/// non tenue, l'enseignant, et (H18) ce que l'application fera : la date
/// qu'elle fixera a l'echeance, ou la relance de la direction quand elle n'a
/// trouve aucun moment libre. Toucher la ligne ouvre « Fixer la nouvelle
/// date », la date proposee deja choisie.
/// Rien n'est montre sans port, pendant la premiere lecture, ni quand aucune
/// seance n'est reportee : la section n'apparait que s'il y a un geste a
/// faire. Une lecture en echec le dit, avec « Reessayer » (K-59).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import 'feuille_nouvelle_date.dart';
import 'planning_libelles.dart';

/// H18 (18/12/2026) : ce que l'application fera de la seance, en une phrase :
/// la date qu'elle fixera a l'echeance si personne ne le fait avant, la date
/// proposee (report d'avant H18, sans echeance), ou, quand elle n'a trouve
/// aucun moment libre, qu'il revient a la direction de la fixer. Nulle quand
/// le serveur ne dit rien.
String? phraseProposition(SeanceReportee s) {
  final h = t.h18.planning;
  if (s.relanceLe != null) return h.relance;
  final DateTime? proposee = s.proposee;
  if (proposee == null) return null;
  final DateTime? echeance = s.echeance;
  return echeance == null
      ? h.proposeeSansEcheance(quand: quandSeanceReportee(proposee))
      : h.proposee(
          quand: quandSeanceReportee(proposee),
          echeance: quandSeanceReportee(echeance),
        );
}

/// La section, ou rien.
class SectionSeancesReportees extends ConsumerWidget {
  /// Cree la section.
  const SectionSeancesReportees({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = t.snt.planning;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<SeanceReportee>?> lecture = ref.watch(
      seancesReporteesProvider,
    );
    if (lecture.hasError && !lecture.hasValue) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        child: EtatSysteme(
          key: const ValueKey<String>('seances-reportees-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: p.erreurLecture,
          onAction: () => ref.invalidate(seancesReporteesProvider),
        ),
      );
    }
    final List<SeanceReportee> seances =
        lecture.value ?? const <SeanceReportee>[];
    if (seances.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        key: const ValueKey<String>('seances-reportees'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: p.section, compteur: seances.length),
          Ecart.vXs,
          TexteSansCoupure(p.intro, style: textes.bodyMedium),
          Ecart.vMd,
          CarteLignes(
            lignes: <Widget>[
              for (final SeanceReportee s in seances)
                SettingRow(
                  key: ValueKey<String>('seance-reportee-${s.id}'),
                  title: p.ligne(classe: s.classe),
                  description: <String>[
                    p.ligneQuand(quand: quandSeanceReportee(s.debut)),
                    libelleEnseignantPlanning(s.enseignant),
                    ?phraseProposition(s),
                    p.fixer,
                  ].join('\n'),
                  lien: true,
                  onPress: () => ouvrirNouvelleDate(context, s),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
