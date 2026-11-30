// GESTION-CLASSES, CL-E2 : l'adaptateur Supabase de la liste des classes. Le
// serveur decide de tout ; l'adaptateur lit, il ne calcule rien.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'modeles_classes.dart';
import 'port_classes.dart';

/// La liste des classes servie par Supabase.
class ClassesSupabase implements PortClasses {
  /// Cree l'adaptateur.
  const ClassesSupabase(this._client);

  final SupabaseClient _client;

  Future<Object?> _lire(
    VueClasses vue,
    String? recherche,
    FiltreListeClasses filtre,
    TriClasses tri,
    String? curseur,
    int taille,
  ) => _client.rpc<Object?>(
    'lister_classes',
    params: <String, dynamic>{
      'p_vue': vue.valeurSql,
      'p_recherche': recherche,
      'p_filtre': filtre.versJson(),
      'p_tri': tri.valeurSql,
      'p_curseur': curseur,
      'p_taille': taille,
    },
  );

  @override
  Future<PageListeClasses> lister(
    VueClasses vue, {
    String? recherche,
    FiltreListeClasses filtre = const FiltreListeClasses(),
    TriClasses tri = TriClasses.nom,
    String? curseur,
    int taille = 50,
  }) async => PageListeClasses.depuisJson(
    await _lire(vue, recherche, filtre, tri, curseur, taille),
  );

  @override
  Future<PageHoraires> listerParHoraire({
    FiltreListeClasses filtre = const FiltreListeClasses(),
    String? curseur,
    int taille = 50,
  }) async => PageHoraires.depuisJson(
    await _lire(
      VueClasses.parHoraire,
      null,
      filtre,
      TriClasses.nom,
      curseur,
      taille,
    ),
  );
}
