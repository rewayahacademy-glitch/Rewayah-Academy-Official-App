import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_garantie_demande.dart';

/// VT-PAIEMENT : les garanties du foyer, lues par le RPC borne au foyer de la
/// session (`garanties_demande_foyer`, migration `20261211270000`).
class GarantieDemandeSupabase implements PortGarantieDemande {
  /// Cree l'adaptateur.
  GarantieDemandeSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<List<GarantieDemande>> lire() async {
    final Object? brut = await _client.rpc<Object?>('garanties_demande_foyer');
    if (brut is! List) return const <GarantieDemande>[];
    return <GarantieDemande>[
      for (final Object? ligne in brut)
        if (GarantieDemande.depuisJson(ligne) case final GarantieDemande g) g,
    ];
  }
}
