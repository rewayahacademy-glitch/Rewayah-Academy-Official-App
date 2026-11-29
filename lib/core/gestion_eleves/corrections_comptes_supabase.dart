// V1-E-ELEVES-FAMILLES : adaptateur Supabase des corrections de comptes
// (CONTRAT-V1 §3.1). Les noms de parametres sont ceux du contrat, et ceux des
// migrations 20261210198000 et 20261210198100 (V1-FAMILLE-GESTES).

import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_corrections_comptes.dart';
import 'reponse_geste.dart';

/// Les corrections de comptes servies par Supabase.
class CorrectionsComptesSupabase implements PortCorrectionsComptes {
  /// Cree l'adaptateur.
  const CorrectionsComptesSupabase(this._client);

  final SupabaseClient _client;

  Future<ReponseGeste> _geste(GesteCorrection g, Map<String, Object?> params) =>
      appelerGeste(_client, g.nomSql, params);

  @override
  Future<ApercuCorrection> apercu(
    GesteCorrection geste,
    String profil,
    Map<String, Object?> parametres,
  ) async => ApercuCorrection.depuisJson(
    await _client.rpc<Object?>(
      'apercu_correction',
      params: <String, dynamic>{
        'p_geste': geste.nomSql,
        'p_profil': profil,
        'p_parametres': parametres,
      },
    ),
  );

  @override
  Future<ReponseGeste> changerEleveEnTuteur(
    String profil, {
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.changerEleveEnTuteur, <String, Object?>{
    'p_profil': profil,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retirerProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.retirerProfilEleve, <String, Object?>{
    'p_profil': profil,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retablirProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.retablirProfilEleve, <String, Object?>{
    'p_profil': profil,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> corrigerIdentite(
    String profil, {
    String? prenom,
    String? nom,
    String? genre,
    int? anneeNaissance,
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.corrigerIdentite, <String, Object?>{
    'p_profil': profil,
    'p_prenom': prenom,
    'p_nom': nom,
    'p_genre': genre,
    'p_annee_naissance': anneeNaissance,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> ajouterEnfant(
    String foyer, {
    required String prenom,
    String? nom,
    required String genre,
    required int anneeNaissance,
    String? niveau,
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.ajouterEnfant, <String, Object?>{
    'p_foyer': foyer,
    'p_prenom': prenom,
    'p_nom': nom,
    'p_genre': genre,
    'p_annee_naissance': anneeNaissance,
    'p_niveau': niveau,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> rattacherEnfant(
    String eleve,
    String foyer, {
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.rattacherEnfant, <String, Object?>{
    'p_eleve': eleve,
    'p_foyer': foyer,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> changerType(
    String eleve,
    TypeEleve type, {
    int? anneeNaissance,
    required String preuve,
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.changerType, <String, Object?>{
    'p_eleve': eleve,
    'p_type': type.valeurSql,
    'p_annee_naissance': anneeNaissance,
    'p_preuve': preuve,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> ajouterProfilEleveAdulte(
    String profil, {
    required String langueCours,
    String? niveau,
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.ajouterProfilEleveAdulte, <String, Object?>{
    'p_profil': profil,
    'p_langue_cours': langueCours,
    'p_niveau': niveau,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retirerProfilDouble(
    String double,
    String garde, {
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.retirerProfilDouble, <String, Object?>{
    'p_double': double,
    'p_garde': garde,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retablirProfilDouble(
    String double, {
    required String motif,
    required String cle,
  }) => _geste(GesteCorrection.retablirProfilDouble, <String, Object?>{
    'p_double': double,
    'p_motif': motif,
    'p_cle': cle,
  });
}
