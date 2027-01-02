// Les deux lectures propres a « La semaine » ; tout le reste vient des
// fournisseurs deja partages (seances de l'enseignant, interlocuteurs, eleves a
// savoir, disponibilites). Les deux sont relues par la veille de fraicheur.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/planning/service_planning.dart';
import '../../core/tc_horloge/mon_horloge.dart' show monHorlogeProvider;

/// Une absence annoncee : la seance et l'eleve.
typedef AbsenceDuCours = ({String seance, String eleve});

/// Les cours de la personne connectee, une ligne par eleve : tout le foyer pour
/// un parent, tous ses eleves pour un enseignant. `mes_seances_v` borne au
/// serveur ce que chacun lit ; `seancesProvider`, lui, ne lit qu'un eleve.
final FutureProvider<List<Seance>> coursParEleveProvider =
    FutureProvider<List<Seance>>((Ref ref) {
      // Une lecture par compte : relue quand la personne connectee change.
      ref.watch(profilCourantProvider);
      return ref.watch(servicePlanningProvider).seances();
    }, retry: (int _, Object _) => null);

/// La lecture des absences annoncees ; absente hors production.
final Provider<Future<Set<AbsenceDuCours>> Function()?>
lectureAbsencesDeMesCoursProvider =
    Provider<Future<Set<AbsenceDuCours>> Function()?>((Ref _) => null);

/// Les cours de la semaine en cours et de la suivante ou un eleve a prevenu ;
/// aucun sans port.
final FutureProvider<Set<AbsenceDuCours>> absencesDeMesCoursProvider =
    FutureProvider<Set<AbsenceDuCours>>((Ref ref) async {
      ref.watch(monHorlogeProvider);
      return await ref.watch(lectureAbsencesDeMesCoursProvider)?.call() ??
          const <AbsenceDuCours>{};
    }, retry: (int _, Object _) => null);

/// `absences_annoncees_de_mes_cours()` (20261226402500). Tant que la fonction
/// n'est pas installee, aucune absence : la page se lit comme avant.
Future<Set<AbsenceDuCours>> absencesDeMesCoursSupabase(
  SupabaseClient client,
) async {
  try {
    return <AbsenceDuCours>{
      for (final Object? l in await client.rpc<List<dynamic>>(
        'absences_annoncees_de_mes_cours',
      ))
        if (l case {'seance': final String s, 'eleve': final String e})
          (seance: s, eleve: e),
    };
  } on PostgrestException catch (e) {
    if (e.code == 'PGRST202' || e.code == '42883') {
      return const <AbsenceDuCours>{};
    }
    rethrow;
  }
}
