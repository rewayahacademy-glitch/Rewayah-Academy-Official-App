// L'adaptateur Supabase des capacites de la direction : `public.mes_capacites()`
// (migration 20261210115000). La fonction ne leve jamais : un compte hors de
// l'equipe recoit `capacites: []`.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'capacites_direction.dart';

/// Les capacites servies par Supabase.
class CapacitesDirectionSupabase implements PortCapacitesDirection {
  /// Cree l'adaptateur sur le client de l'application.
  const CapacitesDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<CapacitesDirection> lire() async => CapacitesDirection.depuisJson(
    await _client.rpc<Object?>('mes_capacites'),
  );
}
