// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS (CONTRAT-V1 §3.3) : placer un eleve
// dans une classe, par une ou par plusieurs lignes, accepter et placer en un
// seul geste, enregistrer un depart, regler la mixite. Le serveur decide de
// tout ; l'ecran montre les codes (`ge.codes.*`, `ge.placement.*`).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'placement_supabase.dart';
import 'reponse_geste.dart';

/// Un placement d'un apprenant d'une demande (accepter et placer).
class PlacementApprenant {
  /// Cree le placement.
  const PlacementApprenant({required this.apprenant, required this.classe});

  /// L'identifiant de `candidature_apprenants`.
  final String apprenant;

  /// La classe voulue.
  final String classe;

  /// Le JSON du serveur.
  Map<String, Object?> versJson() => <String, Object?>{
    'apprenant': apprenant,
    'classe': classe,
  };
}

/// Un placement d'un eleve deja accepte (placer plusieurs).
class PlacementEleve {
  /// Cree le placement.
  const PlacementEleve({required this.eleve, required this.classe});

  /// L'identifiant du profil d'eleve.
  final String eleve;

  /// La classe voulue.
  final String classe;

  /// Le JSON du serveur.
  Map<String, Object?> versJson() => <String, Object?>{
    'eleve': eleve,
    'classe': classe,
  };
}

/// Le sort d'une ligne d'un placement groupe.
class LignePlacement {
  /// Cree la ligne.
  const LignePlacement({
    required this.ok,
    required this.code,
    this.apprenant,
    this.eleve,
    this.classe,
    this.raisons = const <String>[],
  });

  /// Lit une ligne.
  factory LignePlacement.depuisJson(Map<String, Object?> j) => LignePlacement(
    ok: j['ok'] == true,
    code: j['code'] as String? ?? 'autre',
    apprenant: j['apprenant'] as String?,
    eleve: j['eleve'] as String?,
    classe: j['classe'] as String?,
    raisons: <String>[
      if (j['raisons'] is List)
        for (final Object? r in j['raisons'] as List<dynamic>)
          if (r is String) r,
    ],
  );

  /// Vrai si cette ligne est placee.
  final bool ok;

  /// `fait` ou le premier motif de refus.
  final String code;

  /// L'apprenant (accepter et placer).
  final String? apprenant;

  /// L'eleve.
  final String? eleve;

  /// La classe.
  final String? classe;

  /// Toutes les raisons du refus.
  final List<String> raisons;
}

/// Le resultat d'un placement groupe, ligne par ligne.
class ResultatPlacements {
  /// Cree le resultat.
  const ResultatPlacements({
    required this.ok,
    required this.code,
    required this.lignes,
    this.places = 0,
    this.refuses = 0,
    this.demandeVersion,
  });

  /// Lit la reponse d'un geste groupe.
  factory ResultatPlacements.depuisReponse(ReponseGeste r) =>
      ResultatPlacements(
        ok: r.ok,
        code: r.code,
        places: (r.params['places'] as num?)?.toInt() ?? 0,
        refuses: (r.params['refuses'] as num?)?.toInt() ?? 0,
        demandeVersion: r.donnees['demande'] is Map
            ? ((r.donnees['demande'] as Map<dynamic, dynamic>)['version']
                      as num?)
                  ?.toInt()
            : null,
        lignes: <LignePlacement>[
          if (r.donnees['lignes'] is List)
            for (final Object? l in r.donnees['lignes'] as List<dynamic>)
              if (l is Map)
                LignePlacement.depuisJson(<String, Object?>{
                  for (final MapEntry<dynamic, dynamic> e in l.entries)
                    e.key.toString(): e.value,
                }),
        ],
      );

  /// Vrai si le geste est abouti (au moins l'acceptation, ou un placement).
  final bool ok;

  /// `fait`, `fait_partiel` ou `aucun_place`.
  final String code;

  /// Les lignes.
  final List<LignePlacement> lignes;

  /// Le nombre de lignes placees.
  final int places;

  /// Le nombre de lignes refusees.
  final int refuses;

  /// La version de la demande apres l'acceptation.
  final int? demandeVersion;
}

/// La nature d'un depart.
enum NatureDepart {
  /// La famille s'en va.
  departFamille('depart_famille'),

  /// Fin du parcours.
  finParcours('fin_parcours'),

  /// Autre.
  autre('autre');

  const NatureDepart(this.code);

  /// La valeur serveur.
  final String code;
}

/// Les gestes de placement.
abstract interface class PortPlacement {
  /// Place un eleve dans une classe.
  Future<ReponseGeste> placer(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  });

  /// Accepte la demande puis place chaque apprenant, ligne par ligne.
  Future<ResultatPlacements> accepterEtPlacer(
    String demande,
    int version,
    List<PlacementApprenant> placements, {
    required String motif,
    required String cle,
  });

  /// Place plusieurs eleves (1 a 50 lignes), chacun dans son bloc.
  Future<ResultatPlacements> placerPlusieurs(
    List<PlacementEleve> placements, {
    required String motif,
    required String cle,
  });

  /// Retire un eleve d'une classe, sans depart.
  Future<ReponseGeste> retirerDeClasse(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  });

  /// Enregistre un depart date.
  Future<ReponseGeste> enregistrerDepart(
    String eleve,
    DateTime dateEffet,
    NatureDepart nature, {
    required String motif,
    required String cle,
  });

  /// Annule un depart.
  Future<ReponseGeste> annulerDepart(
    String eleve, {
    required String motif,
    required String cle,
  });

  /// Lit le reglage « classes mixtes pour les enfants ».
  Future<bool> mixiteEnfants();

  /// Regle la mixite des enfants.
  Future<ReponseGeste> reglerMixiteEnfants(
    bool active, {
    required String motif,
    required String cle,
  });

  /// Les deux reglages des classes, lus en une fois
  /// (`lire_reglages_placement`, CL-SANS-PROF : « Reglages des classes »).
  Future<ReglagesPlacement> reglagesPlacement();

  /// Exige, ou non, la photo de l'enfant pour le placer
  /// (`regler_photo_enfant_obligatoire`).
  Future<ReponseGeste> reglerPhotoEnfantObligatoire(
    bool valeur, {
    required String motif,
    required String cle,
  });

  /// Affecte l'enseignant d'une classe qui attend le sien
  /// (`changer_enseignant_classe`, CL-SANS-PROF) : ses seances sont posees
  /// et les familles prevenues par le serveur.
  Future<ReponseGeste> changerEnseignantClasse(
    String classe,
    String enseignant, {
    required String motif,
    required String cle,
  });

  /// Envoie aux familles d'eleves « A placer » les horaires ouverts
  /// (`relancer_eleves_a_placer`, LOT 3B lignes 65/72) : une notification
  /// « places disponibles » par eleve relance, seulement si sa page « Choisir
  /// un creneau » a un creneau pour lui ; une ligne de journal par eleve.
  /// `donnees.relances` compte les eleves relances, `donnees.familles` les
  /// familles prevenues, `donnees.refus` liste `{eleve, code}` pour les autres.
  Future<ReponseGeste> relancerAPlacer(
    List<String> eleves, {
    required String cle,
    String? motif,
  });
}

/// Les reglages des classes : classes mixtes pour les enfants de 6 a 13 ans,
/// photo de l'enfant obligatoire pour le placer.
typedef ReglagesPlacement = ({bool mixiteEnfants, bool photoEnfantObligatoire});

/// Le port employe par l'application.
final Provider<PortPlacement> portPlacementProvider = Provider<PortPlacement>(
  (Ref ref) => PlacementSupabase(Supabase.instance.client),
);
