// L'adaptateur Supabase des observations du cahier. Une RPC de la migration
// 20261110610000 : `observations_classe(p_groupe_id uuid)`. Le serveur porte la
// garde (memes lecteurs que la position de reprise : direction, titulaire,
// remplacant ; 42501 sinon).

import 'package:supabase_flutter/supabase_flutter.dart';

import 'observations_eleve.dart';
import 'sourates_classe.dart' show ValidationSourateRefusee;

/// Les observations lues sur Supabase.
class ObservationsClasseSupabase implements PortObservationsClasse {
  /// Cree l'adaptateur.
  const ObservationsClasseSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, ObservationsEleve>> observationsDeLaClasse(
    String groupeId,
  ) async {
    final Object? brut = await _client.rpc<Object?>(
      'observations_classe',
      params: <String, Object?>{'p_groupe_id': groupeId},
    );
    return observationsDepuisReponse(brut);
  }

  @override
  Future<void> direPretBilan({
    required String groupeId,
    required String eleveId,
    required bool pret,
  }) async {
    try {
      await _client.rpc<void>(
        'dire_pret_bilan',
        params: <String, Object?>{
          'p_groupe': groupeId,
          'p_eleve': eleveId,
          'p_pret': pret,
        },
      );
    } on PostgrestException catch (e) {
      // Un refus ne passera pas mieux dans un instant.
      if (e.code == '42501') throw const ValidationSourateRefusee();
      rethrow;
    }
  }
}
