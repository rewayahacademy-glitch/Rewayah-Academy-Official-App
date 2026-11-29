import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_compteurs.dart';

/// L'adaptateur des compteurs : `compteurs_gestion_eleves()`.
class CompteursSupabase implements PortCompteurs {
  /// Cree l'adaptateur.
  const CompteursSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<CompteursGestion> lire() async => CompteursGestion.depuisJson(
    await _client.rpc<Object?>('compteurs_gestion_eleves'),
  );
}
