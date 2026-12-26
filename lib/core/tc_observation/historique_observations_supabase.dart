import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_historique_observations.dart';

/// L'historique des observations du tuteur, lu dans `guardian_session_visit`
/// (contrat K4, lot E du chantier Tuteur V1).
///
/// **Une seule source, aucune ecriture.** Le serveur ne rend a l'observateur
/// que ses propres lignes : la liste par `mes_observations_page`, vingt seances
/// a la fois ; le detail d'une seance sous la RLS de la table. Le groupement
/// par (seance, enfant) est celui de [grouperObservations], partage avec la
/// consultation admin.
///
/// **Ce que la table ne dit pas, l'ecran ne le dit pas** : le motif de fin
/// ecrit par le serveur est toujours « sortie volontaire » (DB-OBS-04), il
/// n'est donc jamais affiche ; une visite sans sortie reste « sortie non
/// enregistree » (aucune fermeture serveur, DB-OBS-03).
///
/// Branchement : le provider de production vit dans le fichier du port
/// (coordinateur, demande E-7) ; tant qu'il n'y est pas, l'ecran dit
/// « indisponible ».
class HistoriqueObservationsSupabase implements PortHistoriqueObservations {
  /// Cree l'adaptateur. Le client est lu a la demande : un ecran monte sans
  /// Supabase initialise n'echoue pas a la construction.
  const HistoriqueObservationsSupabase(this._client);

  final SupabaseClient Function() _client;

  static const String _colonnes =
      'id, session_id, groupe_id, observateur_profile_id, role, '
      'enfant_profile_id, entered_at, left_at, duration_seconds, '
      'visit_number, policy_version, fin_de_visite';

  @override
  Future<PageObservations> page(
    DemandeObservations demande, {
    String? curseur,
  }) async => PageObservations.depuisJson(
    await _client().rpc<Object?>(
      'mes_observations_page',
      params: <String, Object?>{
        'p_enfant_id': demande.enfantId,
        'p_groupe_id': demande.groupeId,
        'p_depuis': demande.depuis?.toUtc().toIso8601String(),
        'p_ouvertes': demande.ouvertes,
        'p_curseur': curseur,
      },
    ),
  );

  @override
  Future<ObservationsSeance?> detail({
    required String seanceId,
    String? enfantId,
  }) async {
    PostgrestFilterBuilder<List<Map<String, dynamic>>> requete = _client()
        .from('guardian_session_visit')
        .select(_colonnes)
        .eq('role', 'guardian_observer')
        .eq('session_id', seanceId);
    if (enfantId != null) {
      requete = requete.eq('enfant_profile_id', enfantId);
    }
    // Par rang croissant : « Visite 1 » puis « Visite 2 ».
    final List<Map<String, dynamic>> lignes = await requete.order(
      'visit_number',
      ascending: true,
    );
    final List<ObservationsSeance> groupes = grouperObservations(lignes);
    return groupes.isEmpty ? null : groupes.first;
  }
}
