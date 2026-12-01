// GESTION-CLASSES, CL-E3 : les sept gestes de classe du socle (CL-S3) :
// `creer_classe`, `changer_enseignant_classe`, `regler_classe`,
// `modifier_creneaux_classe`, `fermer_classe`, `fixer_date_seance`,
// `designer_remplacant`. Chacun rend la reponse uniforme ; le serveur decide
// de tout, l'ecran dit le resultat avec `ge.codes.*`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reponse_geste.dart';

/// La nature d'une fermeture (`groupes.nature_fermeture`).
enum NatureFermeture {
  /// Fusionnee dans une autre classe.
  fusionnee('fusionnee'),

  /// Faute d'eleves.
  fauteEleves('faute_eleves'),

  /// Scindee.
  scindee('scindee'),

  /// Fin du parcours.
  fin('fin'),

  /// Creee par erreur.
  erreur('erreur');

  const NatureFermeture(this.code);

  /// La valeur serveur.
  final String code;
}

/// Les gestes de classe.
abstract interface class PortGestesClasse {
  /// Cree une classe. [origine] : `main`, `proposition`, `regroupement`,
  /// `offre` ; [donnees] : les cles de l'origine (contrat CL-S3 §1).
  Future<ReponseGeste> creer(
    String origine,
    Map<String, Object?> donnees, {
    required String motif,
    required String cle,
  });

  /// Change (ou donne) l'enseignant attitre.
  Future<ReponseGeste> changerEnseignant(
    String classe,
    String enseignant, {
    required String motif,
    required String cle,
  });

  /// Regle le nom, la capacite, la langue ou le genre.
  Future<ReponseGeste> regler(
    String classe,
    Map<String, Object?> changements, {
    required String motif,
    required String cle,
  });

  /// Ajoute, modifie ou retire des creneaux (toutes les operations, ou
  /// aucune).
  Future<ReponseGeste> modifierCreneaux(
    String classe,
    List<Map<String, Object?>> operations, {
    required String motif,
    required String cle,
  });

  /// Ferme la classe (elle ne se rouvre pas).
  Future<ReponseGeste> fermer(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  });

  /// Fixe la nouvelle date d'une seance a reprogrammer ([report] : la ligne
  /// `aReprogrammer`).
  Future<ReponseGeste> fixerDate(
    String report,
    DateTime debut, {
    String? motif,
    required String cle,
  });

  /// Designe le remplacant d'une seance.
  Future<ReponseGeste> designerRemplacant(
    String seance,
    String remplacant, {
    bool horsGenre = false,
    String? motif,
    required String cle,
  });
}

/// Les gestes servis par Supabase.
class GestesClasseSupabase implements PortGestesClasse {
  /// Cree l'adaptateur.
  const GestesClasseSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ReponseGeste> creer(
    String origine,
    Map<String, Object?> donnees, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'creer_classe', <String, Object?>{
    'p_origine': origine,
    'p_donnees': donnees,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> changerEnseignant(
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
  Future<ReponseGeste> regler(
    String classe,
    Map<String, Object?> changements, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'regler_classe', <String, Object?>{
    'p_classe': classe,
    'p_changements': changements,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> modifierCreneaux(
    String classe,
    List<Map<String, Object?>> operations, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'modifier_creneaux_classe', <String, Object?>{
    'p_classe': classe,
    'p_operations': operations,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> fermer(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'fermer_classe', <String, Object?>{
    'p_classe': classe,
    'p_nature': nature.code,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> fixerDate(
    String report,
    DateTime debut, {
    String? motif,
    required String cle,
  }) => appelerGeste(_client, 'fixer_date_seance', <String, Object?>{
    'p_report': report,
    'p_debut': debut.toUtc().toIso8601String(),
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> designerRemplacant(
    String seance,
    String remplacant, {
    bool horsGenre = false,
    String? motif,
    required String cle,
  }) => appelerGeste(_client, 'designer_remplacant', <String, Object?>{
    'p_seance': seance,
    'p_remplacant': remplacant,
    'p_hors_genre': horsGenre,
    'p_motif': motif,
    'p_cle': cle,
  });
}

/// Le port employe par l'application.
final Provider<PortGestesClasse> portGestesClasseProvider =
    Provider<PortGestesClasse>(
      (Ref ref) => GestesClasseSupabase(Supabase.instance.client),
    );
