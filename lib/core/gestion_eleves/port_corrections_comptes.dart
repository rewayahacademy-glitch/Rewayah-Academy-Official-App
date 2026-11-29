// V1-E-ELEVES-FAMILLES : corrections de comptes K1 a K5 (CONTRAT-V1 §3.1).
// Apercu d'abord (rien n'est ecrit), puis confirmation avec motif et cle
// d'idempotence creee a l'ouverture de la feuille de confirmation.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'corrections_comptes_supabase.dart';
import 'reponse_geste.dart';

/// Les gestes de correction.
enum GesteCorrection {
  /// K1.
  changerEleveEnTuteur('changer_eleve_en_tuteur'),

  /// K2.
  retirerProfilEleve('retirer_profil_eleve'),

  /// K2 inverse.
  retablirProfilEleve('retablir_profil_eleve'),

  /// K3.
  corrigerIdentite('corriger_identite'),

  /// K4 a.
  ajouterEnfant('ajouter_enfant_famille'),

  /// K4 b.
  rattacherEnfant('rattacher_enfant_famille'),

  /// K5.
  changerType('changer_type_eleve');

  const GesteCorrection(this.nomSql);

  /// Le nom de la fonction serveur.
  final String nomSql;
}

/// Le type d'un eleve (K5).
enum TypeEleve {
  /// Enfant.
  mineur('minor'),

  /// Adulte autonome.
  autonome('autonomous');

  const TypeEleve(this.valeurSql);

  /// La valeur serveur.
  final String valeurSql;
}

/// Ce qu'un geste ferait, sans rien ecrire (`apercu_correction`).
class ApercuCorrection {
  /// Cree.
  const ApercuCorrection({
    required this.effets,
    required this.blocages,
  });

  /// Lit la reponse serveur : `{effets: {...}, blocages: [codes]}`. Le
  /// contrat ne fixe pas la forme exacte : tout ce qui n'est pas un code de
  /// blocage est garde tel quel dans `effets`.
  factory ApercuCorrection.depuisJson(Object? json) {
    final Map<String, dynamic> m = ((json as Map?) ?? const <String, dynamic>{})
        .cast<String, dynamic>();
    final Object? b = m['blocages'];
    final Map<String, Object?> effets = Map<String, Object?>.of(m)
      ..remove('blocages');
    return ApercuCorrection(
      effets: effets,
      blocages: b is List ? b.whereType<String>().toList() : const <String>[],
    );
  }

  /// Compteurs et faits que le geste changerait (classes quittees...).
  final Map<String, Object?> effets;

  /// Codes qui empechent le geste.
  final List<String> blocages;

  /// Le geste est permis.
  bool get permis => blocages.isEmpty;
}

/// Les corrections de comptes.
abstract interface class PortCorrectionsComptes {
  /// Ce que le geste ferait.
  Future<ApercuCorrection> apercu(
    GesteCorrection geste,
    String profil,
    Map<String, Object?> parametres,
  );

  /// K1.
  Future<ReponseGeste> changerEleveEnTuteur(
    String profil, {
    required String motif,
    required String cle,
  });

  /// K2.
  Future<ReponseGeste> retirerProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  });

  /// K2 inverse.
  Future<ReponseGeste> retablirProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  });

  /// K3 : un parametre nul est inchange.
  Future<ReponseGeste> corrigerIdentite(
    String profil, {
    String? prenom,
    String? nom,
    String? genre,
    int? anneeNaissance,
    required String motif,
    required String cle,
  });

  /// K4 a.
  Future<ReponseGeste> ajouterEnfant(
    String foyer, {
    required String prenom,
    required String nom,
    required String genre,
    required int anneeNaissance,
    String? niveau,
    required String motif,
    required String cle,
  });

  /// K4 b.
  Future<ReponseGeste> rattacherEnfant(
    String eleve,
    String foyer, {
    required String motif,
    required String cle,
  });

  /// K5.
  Future<ReponseGeste> changerType(
    String eleve,
    TypeEleve type, {
    int? anneeNaissance,
    required String preuve,
    required String motif,
    required String cle,
  });
}

/// Le port des corrections de comptes.
final Provider<PortCorrectionsComptes> portCorrectionsComptesProvider =
    Provider<PortCorrectionsComptes>(
      (Ref ref) => CorrectionsComptesSupabase(Supabase.instance.client),
    );
