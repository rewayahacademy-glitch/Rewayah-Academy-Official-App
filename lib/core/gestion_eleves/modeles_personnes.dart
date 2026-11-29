/// Les modeles communs des listes et dossiers de la gestion des eleves
/// (CONTRAT-V1 sections 3.2 et 4.2) : phase, signaux, etat d'une famille,
/// marque de famille, classe courte, decideur.
///
/// Modeles immuables, sans generation de code. Une valeur que cette version de
/// l'application ne connait pas devient `inconnu` : l'ecran ne la devine pas.
library;

import 'package:flutter/foundation.dart';

/// La phase d'un eleve (une seule a la fois).
enum PhaseEleve {
  /// Accepte, pas encore dans une classe.
  accepteSansClasse('accepte_sans_classe'),

  /// Dans une classe active.
  enClasse('en_classe'),

  /// Une pause acceptee couvre aujourd'hui.
  enPause('en_pause'),

  /// Acces coupe pour paiement, place gardee.
  suspendu('suspendu'),

  /// Un depart est en vigueur.
  parti('parti'),

  /// Une phase que cette version ne connait pas.
  inconnue('');

  const PhaseEleve(this.code);

  /// Le code du serveur.
  final String code;

  /// Lit un code du serveur ; `null` ou inconnu vaut [inconnue].
  static PhaseEleve depuisCode(Object? code) {
    for (final PhaseEleve p in PhaseEleve.values) {
      if (p.code.isNotEmpty && p.code == code) {
        return p;
      }
    }
    return PhaseEleve.inconnue;
  }
}

/// Un signal porte par un eleve (plusieurs a la fois).
enum SignalEleve {
  /// Paiement en retard.
  paiementRetard('paiement_retard'),

  /// Photo manquante (bloque le placement d'un enfant).
  photoManquante('photo_manquante'),

  /// Dossier incomplet.
  dossierIncomplet('dossier_incomplet'),

  /// Un signalement ouvert.
  signalementOuvert('signalement_ouvert'),

  /// Une demande de la famille (pause, horaire).
  demandeFamille('demande_famille'),

  /// Un depart prevu a une date future.
  departPrevu('depart_prevu'),

  /// Le compte provisoire du titulaire a un acces echu (migration
  /// `20261210133000`).
  accesEchu('acces_echu'),

  /// Reserve a la vague 2.
  absencesRepetees('absences_repetees'),

  /// Reserve a la vague 2.
  evaluationAFaire('evaluation_a_faire'),

  /// Reserve a la vague 2.
  etapeAConfirmer('etape_a_confirmer'),

  /// Reserve a la vague 2.
  seanceARattraper('seance_a_rattraper'),

  /// Reserve a la vague 2.
  transfertConseille('transfert_conseille'),

  /// Un signal que cette version ne connait pas.
  inconnu('');

  const SignalEleve(this.code);

  /// Le code du serveur.
  final String code;

  /// Lit un code du serveur ; inconnu vaut [inconnu].
  static SignalEleve depuisCode(Object? code) {
    for (final SignalEleve s in SignalEleve.values) {
      if (s.code.isNotEmpty && s.code == code) {
        return s;
      }
    }
    return SignalEleve.inconnu;
  }

  /// Lit une liste de codes.
  static List<SignalEleve> liste(Object? codes) =>
      List<SignalEleve>.unmodifiable(<SignalEleve>[
        if (codes is List)
          for (final Object? c in codes) SignalEleve.depuisCode(c),
      ]);
}

/// L'etat calcule d'une famille.
enum EtatFamille {
  /// Demande refusee, aucun eleve officiel.
  refusee('refusee'),

  /// La direction a demande des precisions.
  aCompleter('a_completer'),

  /// Demande envoyee, pas encore acceptee.
  demandeEnvoyee('demande_envoyee'),

  /// Inscription commencee puis interrompue.
  inscriptionInterrompue('inscription_interrompue'),

  /// Tous les eleves officiels sont partis.
  partie('partie'),

  /// Active, avec un signal ou une dette.
  activeSignal('active_signal'),

  /// Active.
  active('active'),

  /// Un etat que cette version ne connait pas.
  inconnu('');

  const EtatFamille(this.code);

  /// Le code du serveur.
  final String code;

  /// Lit un code du serveur ; inconnu vaut [inconnu].
  static EtatFamille depuisCode(Object? code) {
    for (final EtatFamille e in EtatFamille.values) {
      if (e.code.isNotEmpty && e.code == code) {
        return e;
      }
    }
    return EtatFamille.inconnu;
  }
}

String _texte(Object? v) => v is String ? v : '';

/// La marque d'une famille : nom du titulaire, nombre de membres, couleur
/// stable (0 a 11).
@immutable
class MarqueFamille {
  /// Cree la marque.
  const MarqueFamille({
    required this.id,
    required this.nom,
    required this.membres,
    required this.couleur,
  });

  /// Lit `{"id", "nom", "membres", "couleur"}`.
  factory MarqueFamille.depuisJson(Map<String, Object?> json) => MarqueFamille(
    id: _texte(json['id']),
    nom: _texte(json['nom']),
    membres: json['membres'] is num ? (json['membres']! as num).toInt() : 0,
    couleur: json['couleur'] is num ? (json['couleur']! as num).toInt() : 0,
  );

  /// L'identifiant du foyer.
  final String id;

  /// Le nom du titulaire.
  final String nom;

  /// Le nombre de membres du foyer.
  final int membres;

  /// L'indice de couleur, de 0 a 11.
  final int couleur;
}

/// Une classe, en court : de quoi l'afficher et la nommer sans ambiguite.
@immutable
class ClasseCourte {
  /// Cree la classe courte.
  const ClasseCourte({
    required this.id,
    required this.libelle,
    this.numero,
    this.enseignant,
  });

  /// Lit `{"id", "libelle", "numero", "enseignant"}`.
  factory ClasseCourte.depuisJson(Map<String, Object?> json) => ClasseCourte(
    id: _texte(json['id']),
    libelle: _texte(json['libelle']),
    numero: json['numero'] is num ? (json['numero']! as num).toInt() : null,
    enseignant: json['enseignant'] is String
        ? json['enseignant']! as String
        : null,
  );

  /// L'identifiant de la classe.
  final String id;

  /// Son nom.
  final String libelle;

  /// Son numero parmi ses classes simultanees, s'il y en a plusieurs.
  final int? numero;

  /// Le nom de l'enseignant.
  final String? enseignant;
}

/// Qui a decide, et quand (`deja_decide`).
@immutable
class Decideur {
  /// Cree le decideur.
  const Decideur({required this.par, required this.le});

  /// Lit `{"par": "Prenom N.", "le": "<ISO 8601 UTC>"}` ; `null` si le
  /// serveur ne le dit pas.
  static Decideur? depuisJson(Object? json) {
    if (json is! Map || json['par'] is! String) {
      return null;
    }
    final DateTime? le = DateTime.tryParse(_texte(json['le']));
    return Decideur(par: json['par']! as String, le: le?.toUtc());
  }

  /// Prenom et initiale du nom.
  final String par;

  /// L'instant de la decision, en UTC ; `null` s'il est illisible.
  final DateTime? le;
}
