import 'package:supabase_flutter/supabase_flutter.dart';

import 'capacites_direction.dart';

/// L'adaptateur des capacites : `mes_capacites()` (CONTRAT-V1 §1.10).
class CapacitesDirectionSupabase implements PortCapacitesDirection {
  /// Cree l'adaptateur.
  const CapacitesDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<CapacitesDirection> lire() async {
    final Object? brut = await _client.rpc<Object?>('mes_capacites');
    // Une reponse illisible n'est pas « aucune capacite » : c'est un echec,
    // que l'ecran dit (jamais un droit retire ou donne par erreur).
    if (brut is! Map) {
      throw StateError('mes_capacites : reponse illisible');
    }
    return CapacitesDirection.depuisJson(brut);
  }
}
