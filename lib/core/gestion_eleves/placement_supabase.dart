import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_placement.dart';
import 'reponse_geste.dart';

/// L'adaptateur du placement (CONTRAT-V1 §3.3).
class PlacementSupabase implements PortPlacement {
  /// Cree l'adaptateur.
  const PlacementSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ReponseGeste> placer(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'placer_eleve', <String, Object?>{
    'p_eleve': eleve,
    'p_classe': classe,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ResultatPlacements> accepterEtPlacer(
    String demande,
    int version,
    List<PlacementApprenant> placements, {
    required String motif,
    required String cle,
  }) async => ResultatPlacements.depuisReponse(
    await appelerGeste(_client, 'accepter_et_placer', <String, Object?>{
      'p_demande': demande,
      'p_version_attendue': version,
      'p_placements': <Map<String, Object?>>[
        for (final PlacementApprenant p in placements) p.versJson(),
      ],
      'p_motif': motif,
      'p_cle': cle,
    }),
  );

  @override
  Future<ResultatPlacements> placerPlusieurs(
    List<PlacementEleve> placements, {
    required String motif,
    required String cle,
  }) async {
    // `aucun_place` rend ok: false : le refus porte quand meme les lignes.
    final Object? brut = await _client.rpc<Object?>(
      'placer_plusieurs',
      params: <String, Object?>{
        'p_placements': <Map<String, Object?>>[
          for (final PlacementEleve p in placements) p.versJson(),
        ],
        'p_motif': motif,
        'p_cle': cle,
      },
    );
    return ResultatPlacements.depuisReponse(lireReponse(brut));
  }

  @override
  Future<ReponseGeste> retirerDeClasse(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'retirer_de_classe', <String, Object?>{
    'p_eleve': eleve,
    'p_classe': classe,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> enregistrerDepart(
    String eleve,
    DateTime dateEffet,
    NatureDepart nature, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'enregistrer_depart', <String, Object?>{
    'p_eleve': eleve,
    'p_date_effet': dateEffet.toIso8601String().substring(0, 10),
    'p_nature': nature.code,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> annulerDepart(
    String eleve, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'annuler_depart', <String, Object?>{
    'p_eleve': eleve,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<bool> mixiteEnfants() async {
    final Object? r = await _client.rpc<Object?>('lire_reglages_placement');
    return r is Map && r['mixiteEnfants'] == true;
  }

  @override
  Future<ReponseGeste> reglerMixiteEnfants(
    bool active, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'regler_mixite_enfants', <String, Object?>{
    'p_active': active,
    'p_motif': motif,
    'p_cle': cle,
  });

  /// Une reponse illisible est un echec de lecture, jamais un reglage
  /// devine. Sans valeur enregistree, le serveur rend ses defauts.
  @override
  Future<ReglagesPlacement> reglagesPlacement() async {
    final Object? r = await _client.rpc<Object?>('lire_reglages_placement');
    if (r is! Map) {
      throw const FormatException('lire_reglages_placement illisible');
    }
    return (
      mixiteEnfants: r['mixiteEnfants'] == true,
      photoEnfantObligatoire: r['photoEnfantObligatoire'] != false,
    );
  }

  @override
  Future<ReponseGeste> reglerPhotoEnfantObligatoire(
    bool valeur, {
    required String motif,
    required String cle,
  }) => appelerGeste(
    _client,
    'regler_photo_enfant_obligatoire',
    <String, Object?>{'p_valeur': valeur, 'p_motif': motif, 'p_cle': cle},
  );

  @override
  Future<ReponseGeste> changerEnseignantClasse(
    String classe,
    String enseignant, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'changer_enseignant_classe', <String, Object?>{
    'p_classe': classe,
    'p_enseignant': enseignant,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> relancerAPlacer(
    List<String> eleves, {
    required String cle,
    String? motif,
  }) => appelerGeste(_client, 'relancer_eleves_a_placer', <String, Object?>{
    'p_eleves': eleves,
    'p_motif': motif,
    'p_cle': cle,
  });
}
