import 'package:supabase_flutter/supabase_flutter.dart';

import 'capacites_direction.dart';

/// L'adaptateur des capacites : `mes_capacites()` (CONTRAT-V1 §1.10).
class CapacitesDirectionSupabase implements PortCapacitesDirection {
  /// Cree l'adaptateur.
  const CapacitesDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<CapacitesDirection> lire() async => CapacitesDirection.depuisJson(
    await _client.rpc<Object?>('mes_capacites'),
  );
}
