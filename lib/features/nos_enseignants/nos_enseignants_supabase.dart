// NOS-ENSEIGNANTS : l'adaptateur Supabase de la page. Il lit, il ne calcule
// rien ; le curseur du serveur (un objet) voyage en texte opaque.

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/gestion_eleves/page_curseur.dart';
import 'port_nos_enseignants.dart';

/// La page servie par Supabase.
class NosEnseignantsSupabase implements PortNosEnseignants {
  /// Cree l'adaptateur.
  const NosEnseignantsSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille = taillePageVitrine,
  }) async {
    final Object? r = await _client.rpc<Object?>(
      'nos_enseignants',
      params: <String, dynamic>{
        'p_genre': genre,
        'p_langue': langue,
        'p_fuseaux': fuseaux,
        'p_recherche': recherche,
        'p_apres': curseur == null ? null : jsonDecode(curseur),
        'p_limite': taille,
      },
    );
    return pageVitrineDepuisJson(r);
  }

  @override
  Future<ValeursFiltresVitrine> filtres() async =>
      ValeursFiltresVitrine.depuisJson(
        await _client.rpc<Object?>('nos_enseignants_filtres'),
      );

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async {
    final Object? r = await _client.rpc<Object?>(
      'nos_enseignants_fiche',
      params: <String, dynamic>{'p_id': id},
    );
    return r is Map
        ? FicheEnseignantVitrine.depuisJson(<String, Object?>{
            for (final MapEntry<Object?, Object?> e in r.entries)
              if (e.key is String) e.key! as String: e.value,
          })
        : null;
  }
}

/// Lit une page de `nos_enseignants` : le curseur (un objet) devient un texte
/// opaque, que l'adaptateur rend tel quel au serveur.
PageCurseur<EnseignantVitrine> pageVitrineDepuisJson(Object? r) {
  if (r is! Map) throw const FormatException('Page illisible');
  final Object? suivant = r['suivant'];
  return PageCurseur<EnseignantVitrine>.depuisJson(<String, Object?>{
    for (final MapEntry<Object?, Object?> e in r.entries)
      if (e.key is String) e.key! as String: e.value,
    'suivant': suivant is Map ? jsonEncode(suivant) : null,
  }, EnseignantVitrine.depuisJson);
}
