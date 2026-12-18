// ELV-2-BIS (pilote, 18/12/2026) : l'adaptateur Supabase de l'etat d'attente
// de la salle, sur `public.salle_etat_attente(p_session)` (migration
// `20261220400000_elv2_salle_attente.sql`). Lecture seule ; le serveur dit qui
// lit (l'eleve de la seance, le tuteur d'un eleve de la seance) et refuse tout
// autre par la meme erreur (42501). Toute erreur remonte telle quelle : la
// salle garde alors sa phrase d'avant.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_salle_attente.dart';

/// L'etat d'attente de la salle, lu au serveur.
class SalleAttenteSupabase implements PortSalleAttente {
  /// Cree l'adaptateur.
  const SalleAttenteSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<EtatAttenteSalle> lire(String seanceId) async {
    final Object? brut = await _client.rpc<Object?>(
      'salle_etat_attente',
      params: <String, dynamic>{'p_session': seanceId},
    );
    if (brut is! Map) {
      throw const FormatException('Reponse de salle_etat_attente invalide.');
    }
    return EtatAttenteSalle.depuisJson(Map<String, dynamic>.from(brut));
  }
}
