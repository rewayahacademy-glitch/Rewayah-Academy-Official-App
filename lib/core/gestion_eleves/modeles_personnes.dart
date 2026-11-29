// SOCLE TEMPORAIRE (V1-E-ELEVES-FAMILLES-B, 29/11/2026) : suit CONTRAT-V1
// §4.2 ; a la fusion du socle, garder SA version.

/// La phase d'un eleve (une seule valeur).
enum PhaseEleve {
  /// Accepte, sans classe.
  accepteSansClasse,

  /// En classe.
  enClasse,

  /// En pause.
  enPause,

  /// Acces coupe pour paiement.
  suspendu,

  /// Parti.
  parti,
}

/// Les signaux d'un eleve (plusieurs a la fois).
enum SignalEleve {
  /// Paiement en retard.
  paiementRetard,

  /// Photo d'enfant manquante.
  photoManquante,

  /// Dossier incomplet.
  dossierIncomplet,

  /// Signalement ouvert.
  signalementOuvert,

  /// Demande de la famille.
  demandeFamille,

  /// Depart prevu.
  departPrevu,

  /// Reserve (vague 2).
  absencesRepetees,

  /// Reserve (vague 2).
  evaluationAFaire,

  /// Reserve (vague 2).
  etapeAConfirmer,

  /// Reserve (vague 2).
  seanceARattraper,

  /// Reserve (vague 2).
  transfertConseille,

  /// Un mot que l'application ne connait pas.
  inconnu,
}

/// L'etat d'une famille.
enum EtatFamille {
  /// Demande envoyee.
  demandeEnvoyee,

  /// A completer.
  aCompleter,

  /// Active.
  active,

  /// Active avec un signal.
  activeSignal,

  /// Partie.
  partie,

  /// Refusee.
  refusee,

  /// Inscription interrompue.
  inscriptionInterrompue,
}

/// La marque d'une famille sur une ligne d'eleve.
class MarqueFamille {
  /// Cree une marque.
  const MarqueFamille({
    required this.id,
    required this.nom,
    required this.membres,
    required this.couleur,
  });

  /// Le foyer.
  final String id;

  /// Le nom du titulaire.
  final String nom;

  /// Le nombre de membres.
  final int membres;

  /// Couleur stable de 0 a 11.
  final int couleur;
}

/// Une classe, en court.
class ClasseCourte {
  /// Cree une classe courte.
  const ClasseCourte({
    required this.id,
    required this.libelle,
    this.numero,
    this.enseignant,
  });

  /// La classe.
  final String id;

  /// Son nom.
  final String libelle;

  /// Son numero.
  final int? numero;

  /// Son enseignant.
  final String? enseignant;
}
