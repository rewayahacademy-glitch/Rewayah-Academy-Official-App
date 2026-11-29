import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_vitrine.dart';
import 'vitrine.dart';

/// L'adaptateur serveur de la vitrine : `public.vitrine_pour_eleve` (lecture)
/// et `public.choisir_carte_vitrine` (ecriture), VT-S1.
class VitrineSupabase implements PortVitrine {
  /// Cree l'adaptateur.
  const VitrineSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    final Object? reponse = await _client.rpc<Object?>(
      'vitrine_pour_eleve',
      params: <String, dynamic>{
        'p_eleve_id': eleveId,
        'p_fuseau': fuseau,
        'p_voeu': voeu?.versJson(),
        'p_curseur': curseur,
      },
    );
    if (reponse is! Map) {
      throw const FormatException('vitrine : reponse invalide');
    }
    return PageVitrine.depuisJson(Map<String, dynamic>.from(reponse));
  }

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
    VoeuVitrine? voeu,
  }) async {
    final Object? reponse = await _client.rpc<Object?>(
      'choisir_carte_vitrine',
      params: <String, dynamic>{
        'p_eleve_id': eleveId,
        'p_carte': carte,
        'p_fuseau': fuseau,
        'p_cle': cle,
        'p_voeu': voeu?.versJson(),
      },
    );
    if (reponse is! Map) {
      throw const FormatException('vitrine : reponse invalide');
    }
    return ChoixVitrine.depuisJson(Map<String, dynamic>.from(reponse));
  }
}
