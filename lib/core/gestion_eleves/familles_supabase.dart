// V1-E-ELEVES-FAMILLES : adaptateur Supabase des familles (CONTRAT-V1 §3.2).

import 'package:supabase_flutter/supabase_flutter.dart';

import 'eleves_supabase.dart' show lirePage;
import 'modeles_eleves_familles.dart';
import 'modeles_personnes.dart';
import 'page_curseur.dart';
import 'port_eleves.dart';

/// Les familles servies par Supabase.
class FamillesSupabase implements PortFamilles {
  /// Cree l'adaptateur.
  const FamillesSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<LigneFamille>> lister(
    VueFamilles vue, {
    String? recherche,
    bool mesDossiers = false,
    SignalEleve? signal,
    String? curseur,
    int taille = 50,
  }) async => lirePage<LigneFamille>(
    await _client.rpc<Object?>(
      'lister_familles',
      params: <String, dynamic>{
        'p_vue': vue.valeurSql,
        'p_recherche': recherche,
        'p_filtre': <String, Object?>{
          if (mesDossiers) 'mesDossiers': true,
          if (signal != null) 'signal': signal.code,
        },
        'p_curseur': curseur,
        'p_taille': taille,
      },
    ),
    LigneFamille.depuisJson,
  );

  @override
  Future<Famille?> lire(String foyerId) async => Famille.depuisJson(
    await _client.rpc<Object?>(
      'lire_famille',
      params: <String, dynamic>{'p_foyer': foyerId},
    ),
  );
}
