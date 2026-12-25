import 'package:supabase_flutter/supabase_flutter.dart';

import 'format_cours.dart';
import 'vitrine.dart';

/// L'adaptateur serveur du choix « En classe » ou « Cours individuel ».
class FormatCoursSupabase implements PortFormatCours {
  /// Cree l'adaptateur.
  const FormatCoursSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, FormatEleve>> lire() async =>
      formatsDepuisJson(await _client.rpc<Object?>('formats_cours_foyer'));

  @override
  Future<void> choisir({
    required String eleveId,
    required FormatCours format,
  }) async {
    await _client.rpc<Object?>(
      'choisir_format_cours',
      params: <String, dynamic>{'p_eleve_id': eleveId, 'p_format': format.name},
    );
  }

  @override
  Future<ChoixVitrine> demander({
    required String eleveId,
    required String fuseau,
    required String cle,
    required VoeuVitrine voeu,
    required OffreLue lue,
  }) async {
    final Object? reponse = await _client.rpc<Object?>(
      'demander_cours_individuel',
      params: <String, dynamic>{
        'p_eleve_id': eleveId,
        'p_fuseau': fuseau,
        'p_cle': cle,
        'p_voeu': voeu.versJson(),
        'p_lu': <String, Object?>{
          'duree_minutes': lue.dureeMinutes,
          'seances_semaine': lue.seancesSemaine,
          'prix_mineur': lue.prixMineur,
          if (lue.accorde case final ({int? mineur, DateTime? fin}) a) ...{
            'prix_accorde_mineur': a.mineur,
            'prix_accorde_fin': a.fin?.toIso8601String().substring(0, 10),
          },
        },
      },
    );
    if (reponse is! Map) {
      throw const FormatException('cours individuel : reponse invalide');
    }
    return ChoixVitrine.depuisJson(Map<String, dynamic>.from(reponse));
  }
}
