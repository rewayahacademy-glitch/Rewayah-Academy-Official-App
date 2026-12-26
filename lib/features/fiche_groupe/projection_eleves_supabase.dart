// L'adaptateur Supabase des lignes pedagogiques des eleves d'une Classe, pour
// leur enseignant : `groupe_roster_enseignant` (0033) rend la page de chacun,
// `coran_lu_avec_un_parent` (20261226400000) dit laquelle a ete lue avec un
// parent. Le serveur porte la garde ; il ne rend rien a un autre compte.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../salle/reprise_support_supabase.dart' show fonctionAbsente;
import 'preparation_seance.dart';

/// Les lignes des eleves lues sur Supabase.
class ProjectionsElevesSupabase implements PortProjectionsEleves {
  /// Cree l'adaptateur.
  const ProjectionsElevesSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, LigneProjectionEleve>> projectionsDeLaClasse(
    String groupeId,
  ) async {
    final Map<String, Object?> params = <String, Object?>{
      'p_groupe_id': groupeId,
    };
    // Les deux ensemble : une page dont on ne sait pas dire qui l'a lue ne
    // s'affiche pas comme une lecture de l'eleve seul.
    final List<Object?> rendus = await Future.wait<Object?>(<Future<Object?>>[
      _client.rpc<Object?>('groupe_roster_enseignant', params: params),
      _avecUnParent(params),
    ]);
    return projectionsDepuisReponse(rendus.first, avecUnParent: rendus.last);
  }

  /// `null` tant que la base n'a pas la fonction : aucun parent n'a encore pu
  /// avancer la place de son enfant.
  Future<Object?> _avecUnParent(Map<String, Object?> params) async {
    try {
      return await _client.rpc<Object?>(
        'coran_lu_avec_un_parent',
        params: params,
      );
    } on PostgrestException catch (e) {
      if (fonctionAbsente(e.code)) return null;
      rethrow;
    }
  }
}

/// Les lignes lues dans la reponse, par `studentId` ; les lignes illisibles
/// sont ecartees. [avecUnParent] : les eleves dont la page a ete lue avec un
/// parent.
Map<String, LigneProjectionEleve> projectionsDepuisReponse(
  Object? brut, {
  Object? avecUnParent,
}) {
  if (brut is! List) return const <String, LigneProjectionEleve>{};
  final Set<String> parents = <String>{
    if (avecUnParent is List) ...avecUnParent.whereType<String>(),
  };
  return <String, LigneProjectionEleve>{
    for (final Object? ligne in brut)
      if (LigneProjectionEleve.depuisJson(ligne, avecUnParent: parents)
          case final LigneProjectionEleve l)
        l.studentId: l,
  };
}
