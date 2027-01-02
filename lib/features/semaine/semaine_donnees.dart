// La lecture propre a « La semaine » ; tout le reste vient des fournisseurs
// deja partages (seances de l'enseignant, interlocuteurs, eleves a savoir,
// disponibilites). Relue par la veille de fraicheur.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/planning/service_planning.dart';

/// Les cours de la personne connectee, une ligne par eleve, avec son absence
/// annoncee : tout le foyer pour un parent, tous ses eleves pour un enseignant.
/// `mes_seances_v` borne au serveur ce que chacun lit ; `seancesProvider`, lui,
/// ne lit qu'un eleve.
final FutureProvider<List<Seance>> coursParEleveProvider =
    FutureProvider<List<Seance>>((Ref ref) {
      // Une lecture par compte : relue quand la personne connectee change.
      ref.watch(profilCourantProvider);
      return ref.watch(servicePlanningProvider).seances();
    }, retry: (int _, Object _) => null);
