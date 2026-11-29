// V1-E-ELEVES-FAMILLES : adaptateur Supabase des eleves. Le serveur decide de
// tout ; l'adaptateur lit, il ne calcule rien (CONTRAT-V1 §3.2).

import 'package:supabase_flutter/supabase_flutter.dart';

import 'modeles_eleves_familles.dart';
import 'page_curseur.dart';
import 'port_eleves.dart';

PageCurseur<T> lirePage<T>(
  Object? json,
  T Function(Map<String, dynamic>) ligne,
) {
  final Map<String, dynamic> m = ((json as Map?) ?? const <String, dynamic>{})
      .cast<String, dynamic>();
  final List<dynamic> l = (m['lignes'] as List?) ?? const <dynamic>[];
  return PageCurseur<T>(
    lignes: l
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => ligne(e.cast<String, dynamic>()))
        .toList(),
    total: (m['total'] as num?)?.toInt() ?? l.length,
    suivant: m['suivant'] as String?,
    taille: (m['taille'] as num?)?.toInt() ?? 50,
  );
}

/// Les eleves servis par Supabase.
class ElevesSupabase implements PortEleves {
  /// Cree l'adaptateur.
  const ElevesSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<LigneEleve>> lister(
    VueEleves vue, {
    String? recherche,
    FiltreEleves filtre = const FiltreEleves(),
    TriEleves tri = TriEleves.nom,
    String? curseur,
    int taille = 50,
  }) async => lirePage<LigneEleve>(
    await _client.rpc<Object?>(
      'lister_eleves',
      params: <String, dynamic>{
        'p_vue': vue.valeurSql,
        'p_recherche': recherche,
        'p_filtre': filtre.versJson(),
        'p_tri': tri.valeurSql,
        'p_curseur': curseur,
        'p_taille': taille,
      },
    ),
    LigneEleve.depuisJson,
  );

  @override
  Future<DossierEleve?> dossier(String eleveId) async {
    final Object? r = await _client.rpc<Object?>(
      'dossier_eleve',
      params: <String, dynamic>{'p_eleve': eleveId},
    );
    return r is Map ? DossierEleve.depuisJson(r.cast<String, dynamic>()) : null;
  }

  @override
  Future<PageCurseur<LigneJournal>> journal(
    String type,
    String id, {
    String? curseur,
  }) async => lirePage<LigneJournal>(
    await _client.rpc<Object?>(
      'journal_gestes',
      params: <String, dynamic>{
        'p_cible_type': type,
        'p_cible_id': id,
        'p_curseur': curseur,
      },
    ),
    LigneJournal.depuisJson,
  );
}
