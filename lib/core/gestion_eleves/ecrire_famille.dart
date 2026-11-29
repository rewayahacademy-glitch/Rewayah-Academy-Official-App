// V1-E-ELEVES-FAMILLES-B : ecrire un e-mail a la famille depuis le dossier de
// l'eleve (DECISIONS C9 : le formulaire dit « e-mail »).
//
// Rien de nouveau cote serveur : le geste existant `contacter_admission`
// (migration 20261030140000) envoie un message libre a l'adresse de la
// demande, sans changer la demande. Il s'appelle par l'identifiant de la
// demande d'admission de la famille, que `lire_famille` rend.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reponse_geste.dart' show GesteRefuse;

/// Ecrire a une famille.
abstract interface class PortEcrireFamille {
  /// Envoie un e-mail libre ; leve [GesteRefuse] si le serveur refuse.
  Future<void> envoyer(
    String demandeId, {
    required String sujet,
    required String message,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class EcrireFamilleSupabase implements PortEcrireFamille {
  /// Cree l'adaptateur.
  const EcrireFamilleSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<void> envoyer(
    String demandeId, {
    required String sujet,
    required String message,
    required String cle,
  }) async {
    final Object? r = await _client.rpc<Object?>(
      'contacter_admission',
      params: <String, dynamic>{
        'p_id': demandeId,
        'p_sujet': sujet,
        'p_message': message,
        'p_cle_idempotence': cle,
      },
    );
    if (r is Map && r['erreur'] is String) {
      throw GesteRefuse(switch (r['erreur'] as String) {
        'conflit_candidature' => 'deja_decide',
        'transition_interdite' => 'etat_incompatible',
        'motif_requis' => 'motif_requis',
        'adresse_inconnue' => 'adresse_inconnue',
        _ => 'autre',
      });
    }
  }
}

/// Le port.
final Provider<PortEcrireFamille> portEcrireFamilleProvider =
    Provider<PortEcrireFamille>(
      (Ref ref) => EcrireFamilleSupabase(Supabase.instance.client),
    );
