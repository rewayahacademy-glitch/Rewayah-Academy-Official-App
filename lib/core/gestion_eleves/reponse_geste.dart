// SOCLE TEMPORAIRE (V1-E-ELEVES-FAMILLES-B, 29/11/2026) : la branche
// `...-dart-socle` n'existait pas. Ce fichier suit CONTRAT-V1 §4.2 ; a la
// fusion du socle, garder SA version (les signatures sont celles du contrat).

import 'package:supabase_flutter/supabase_flutter.dart';

import '../i18n/strings.g.dart';

/// La reponse uniforme d'un geste (§1.2).
class ReponseGeste {
  /// Cree une reponse.
  const ReponseGeste({
    required this.ok,
    required this.code,
    this.params = const <String, Object?>{},
    this.donnees = const <String, Object?>{},
    this.rejoue = false,
  });

  /// L'etat voulu est atteint.
  final bool ok;

  /// Le mot stable.
  final String code;

  /// Les valeurs de la phrase.
  final Map<String, Object?> params;

  /// Ce que l'ecran doit rafraichir.
  final Map<String, Object?> donnees;

  /// Vrai si la reponse vient de la cle d'idempotence.
  final bool rejoue;
}

/// Un geste refuse par une regle metier (`ok: false`).
class GesteRefuse implements Exception {
  /// Cree un refus.
  const GesteRefuse(this.code, [this.params = const <String, Object?>{}]);

  /// Le code de refus.
  final String code;

  /// Les valeurs de la phrase.
  final Map<String, Object?> params;
}

/// L'absence de capacite (403, `42501`).
class CapaciteManquante implements Exception {
  /// Cree l'exception.
  const CapaciteManquante();
}

Map<String, Object?> _map(Object? v) =>
    v is Map ? v.cast<String, Object?>() : const <String, Object?>{};

/// Lit la reponse JSON d'un geste.
ReponseGeste lireReponse(Object? json) {
  final Map<String, Object?> m = _map(json);
  return ReponseGeste(
    ok: m['ok'] == true,
    code: m['code'] is String ? m['code']! as String : 'autre',
    params: _map(m['params']),
    donnees: _map(m['donnees']),
    rejoue: m['rejoue'] == true,
  );
}

/// Appelle un geste : traduit `42501` en [CapaciteManquante], leve
/// [GesteRefuse] quand `ok` est faux.
Future<ReponseGeste> appelerGeste(
  SupabaseClient client,
  String nom,
  Map<String, Object?> params,
) async {
  final Object? brut;
  try {
    brut = await client.rpc<Object?>(nom, params: params);
  } on PostgrestException catch (e) {
    if (e.code == '42501') throw const CapaciteManquante();
    rethrow;
  }
  final ReponseGeste r = lireReponse(brut);
  if (!r.ok) throw GesteRefuse(r.code, r.params);
  return r;
}

/// La phrase d'un code de reponse (`ge.codes.<code>`, repli `autre`).
String phraseDuCode(
  Traductions tr,
  String code, [
  Map<String, Object?> params = const <String, Object?>{},
]) {
  final c = tr.ge.codes;
  return switch (code) {
    'fait' => c.fait,
    'deja_fait' => c.dejaFait,
    'deja_decide' => c.dejaDecide(par: '${params['par'] ?? ''}'),
    'motif_requis' => c.motifRequis,
    'cle_deja_utilisee' => c.cleDejaUtilisee,
    'introuvable' => c.introuvable,
    'etat_incompatible' => c.etatIncompatible,
    'parametre_invalide' => c.parametreInvalide,
    'pas_eleve' => c.pasEleve,
    'pas_adulte' => c.pasAdulte,
    'autre_titulaire' => c.autreTitulaire,
    'classe_incompatible' => c.classeIncompatible,
    'rien_a_changer' => c.rienAChanger,
    'foyer_sans_titulaire' => c.foyerSansTitulaire,
    'age_hors_bornes' => c.ageHorsBornes,
    'prenom_du_titulaire' => c.prenomDuTitulaire,
    'dette_famille' => c.detteFamille,
    'doublon_probable' => c.doublonProbable,
    'pas_enfant' => c.pasEnfant,
    'meme_foyer' => c.memeFoyer,
    'fratrie_meme_classe' => c.fratrieMemeClasse,
    'tuteur_requis' => c.tuteurRequis,
    'est_titulaire' => c.estTitulaire,
    'eleve_non_officiel' => c.eleveNonOfficiel,
    'classe_fermee' => c.classeFermee,
    'classe_pleine' => c.classePleine,
    'deja_en_classe' => c.dejaEnClasse,
    'type_incompatible' => c.typeIncompatible,
    'genre_incompatible' => c.genreIncompatible,
    'photo_manquante' => c.photoManquante,
    'horaire_impossible' => c.horaireImpossible,
    'pas_dans_cette_classe' => c.pasDansCetteClasse,
    _ => c.autre,
  };
}
