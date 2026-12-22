import 'package:supabase_flutter/supabase_flutter.dart';

import 'liste_imprimee.dart';

/// Les listes imprimees, au serveur (`preparer_liste`).
class ListeImprimeeSupabase implements PortListeImprimee {
  /// Cree l'adaptateur.
  const ListeImprimeeSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, Map<String, String>>> preparer({
    required TypeListe type,
    required List<String> ids,
    required List<String> donnees,
    required FormeListe forme,
  }) async {
    final Object? r = await _client.rpc<Object?>(
      'preparer_liste',
      params: <String, dynamic>{
        'p_quoi': type.name,
        'p_ids': ids,
        'p_donnees': donnees,
        'p_forme': forme.name,
      },
    );
    return <String, Map<String, String>>{
      if (r is Map)
        for (final MapEntry<Object?, Object?> e in r.entries)
          if (e.value case final Map<Object?, Object?> v)
            '${e.key}': <String, String>{
              for (final MapEntry<Object?, Object?> c in v.entries)
                if (c.value case final String s when s.isNotEmpty)
                  '${c.key}': s,
            },
    };
  }
}
