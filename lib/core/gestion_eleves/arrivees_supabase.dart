import 'package:supabase_flutter/supabase_flutter.dart';

import 'page_curseur.dart';
import 'port_arrivees.dart';

/// L'adaptateur des arrivees : `lister_arrivees` (CONTRAT-V1 §3.2).
class ArriveesSupabase implements PortArrivees {
  /// Cree l'adaptateur.
  const ArriveesSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<LigneArrivee>> lister(
    VueArrivees vue, {
    String? recherche,
    FiltreArrivees filtre = const FiltreArrivees(),
    String? curseur,
    int taille = 50,
  }) async {
    final Object? r = await _client.rpc<Object?>(
      'lister_arrivees',
      params: <String, dynamic>{
        'p_vue': vue.code,
        'p_recherche': recherche,
        'p_filtre': filtre.versJson(),
        'p_curseur': curseur,
        'p_taille': taille,
      },
    );
    return PageCurseur<LigneArrivee>.depuisJson(r, LigneArrivee.depuisJson);
  }
}
