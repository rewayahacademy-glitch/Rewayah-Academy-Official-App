// L'adaptateur Supabase de la fiche, sur la RPC `fiche_eleve_direction`
// (migration 20261201010000). Le serveur decide de tout ; l'adaptateur lit, il
// ne calcule rien.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'fiche_eleve_direction.dart';

/// Le refus de clore que dit [e], ou `null` : une autre erreur, dont l'issue
/// reste inconnue. Pure, pour les tests.
RefusCloture? refusClotureDe(PostgrestException e) => switch (e.code) {
  '42501' => const RefusCloture(MotifRefusCloture.droits),
  '22023' => const RefusCloture(MotifRefusCloture.motif),
  'P0002' => const RefusCloture(MotifRefusCloture.introuvable),
  'PV001' => const RefusCloture(MotifRefusCloture.contestation),
  _ => null,
};

/// La fiche d'un eleve servie par Supabase.
class FicheEleveDirectionSupabase implements PortFicheEleveDirection {
  /// Cree l'adaptateur.
  const FicheEleveDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async =>
      FicheEleveDirection.depuisJson(
        await _client.rpc<Object?>(
          'fiche_eleve_direction',
          params: <String, dynamic>{'p_eleve_id': eleveId},
        ),
      );

  @override
  Future<ResultatDemandePaiement> demanderPaiement(String eleveId) async {
    final Object? r = await _client.rpc<Object?>(
      'demander_paiement_maintenant',
      params: <String, dynamic>{'p_profil': eleveId},
    );
    final int avertis = r is Map && r['avertis'] is num
        ? (r['avertis'] as num).toInt()
        : 0;
    return avertis > 0
        ? ResultatDemandePaiement.demandee
        : ResultatDemandePaiement.rienAPayer;
  }

  @override
  Future<bool> clorePaiementAVerifier({
    required String commandeId,
    required String motif,
  }) async {
    final Object? r;
    try {
      r = await _client.rpc<Object?>(
        'paiement_a_verifier_clore',
        params: <String, dynamic>{'p_commande': commandeId, 'p_motif': motif},
      );
    } on PostgrestException catch (e) {
      throw refusClotureDe(e) ?? e;
    }
    return r is Map && r['nouveau'] == true;
  }
}
