import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_vitrine_direction.dart';
import 'reponse_geste.dart';

/// L'adaptateur de la vitrine cote direction (VT-D). Aucun calcul ici : le
/// serveur classe, filtre et decide ; l'adaptateur lit et ecrit.
class VitrineDirectionSupabase implements PortVitrineDirection {
  /// Cree l'adaptateur.
  const VitrineDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<FileChoixClasse> file({int decalage = 0, int taille = 50}) async =>
      FileChoixClasse.depuisJson(
        await _client.rpc<Object?>(
          'choix_classe_vitrine',
          params: <String, Object?>{'p_decalage': decalage, 'p_taille': taille},
        ),
      );

  @override
  Future<ReponseGeste> placer(
    String demande, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'placer_choix_classe', <String, Object?>{
    'p_demande': demande,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ApercuVitrine> apercu(String eleve, {String? curseur}) async =>
      ApercuVitrine.depuisJson(
        await _client.rpc<Object?>(
          'apercu_vitrine_eleve',
          params: <String, Object?>{
            'p_eleve_id': eleve,
            'p_curseur': curseur,
            'p_taille': 12,
          },
        ),
      );

  @override
  Future<PageVitrineDirection> vitrineProfil(
    ProfilVitrine profil, {
    String? curseur,
  }) async => PageVitrineDirection.depuisJson(
    await _client.rpc<Object?>(
      'vitrine_profil_direction',
      params: <String, Object?>{
        'p_cohorte': profil.cohorte,
        'p_genre': profil.genre,
        'p_langue': profil.langue,
        'p_fuseau': profil.fuseau,
        'p_voeu': null,
        'p_curseur': curseur,
        'p_taille': 24,
      },
    ),
  );

  @override
  Future<ReglagesVitrine> reglages() async => ReglagesVitrine.depuisJson(
    await _client.rpc<Object?>('lire_reglages_vitrine'),
  );

  @override
  Future<ReponseGeste> reglerPlacementDirect(
    bool actif, {
    required String motif,
    required String cle,
  }) async {
    // `non_branche` est un refus du serveur (ok faux) : on le laisse devenir
    // un GesteRefuse, que l'ecran dit en une phrase.
    return appelerGeste(
      _client,
      'regler_placement_direct_famille',
      <String, Object?>{'p_active': actif, 'p_motif': motif, 'p_cle': cle},
    );
  }
}
