// GESTION-ELEVES, socle Dart (CONTRAT-V1 §3.2 et §4.2) : les mots communs aux
// pages Inscriptions, Eleves et Familles. Les valeurs viennent du serveur ;
// une valeur inconnue ne casse rien (`inconnu`).

/// La phase d'un eleve (une seule a la fois, etude §3.1).
enum PhaseEleve {
  /// Accepte, pas encore dans une classe.
  accepteSansClasse('accepte_sans_classe'),

  /// Dans une classe.
  enClasse('en_classe'),

  /// En pause.
  enPause('en_pause'),

  /// Acces coupe, place gardee.
  suspendu('suspendu'),

  /// Parti.
  parti('parti');

  const PhaseEleve(this.code);

  /// Le code du serveur.
  final String code;

  /// Lit un code ; `null` si absent.
  static PhaseEleve? depuis(String? code) {
    for (final PhaseEleve p in PhaseEleve.values) {
      if (p.code == code) return p;
    }
    return null;
  }
}

/// Un signal d'un eleve (plusieurs a la fois).
enum SignalEleve {
  /// Retard de paiement.
  paiementRetard('paiement_retard'),

  /// Photo manquante (bloque le placement d'un enfant).
  photoManquante('photo_manquante'),

  /// Dossier incomplet.
  dossierIncomplet('dossier_incomplet'),

  /// Signalement ouvert.
  signalementOuvert('signalement_ouvert'),

  /// Demande de la famille.
  demandeFamille('demande_famille'),

  /// Depart prevu.
  departPrevu('depart_prevu'),

  /// Reserve, vague 2.
  absencesRepetees('absences_repetees'),

  /// Reserve, vague 2.
  evaluationAFaire('evaluation_a_faire'),

  /// Reserve, vague 2.
  etapeAConfirmer('etape_a_confirmer'),

  /// Reserve, vague 2.
  seanceARattraper('seance_a_rattraper'),

  /// Reserve, vague 2.
  transfertConseille('transfert_conseille'),

  /// Un code que cette version ne connait pas.
  inconnu('inconnu');

  const SignalEleve(this.code);

  /// Le code du serveur.
  final String code;

  /// Lit un code ; `inconnu` s'il n'est pas dans la liste.
  static SignalEleve depuis(String? code) {
    for (final SignalEleve s in SignalEleve.values) {
      if (s.code == code) return s;
    }
    return SignalEleve.inconnu;
  }
}

/// L'etat calcule d'une famille.
enum EtatFamille {
  /// Demande envoyee.
  demandeEnvoyee('demande_envoyee'),

  /// Precisions demandees.
  aCompleter('a_completer'),

  /// Refusee.
  refusee('refusee'),

  /// Inscription interrompue.
  inscriptionInterrompue('inscription_interrompue'),

  /// Active.
  active('active'),

  /// Active, avec un signal.
  activeSignal('active_signal'),

  /// Partie.
  partie('partie'),

  /// Valeur inconnue.
  inconnu('inconnu');

  const EtatFamille(this.code);

  /// Le code du serveur.
  final String code;

  /// Lit un code.
  static EtatFamille depuis(String? code) {
    for (final EtatFamille e in EtatFamille.values) {
      if (e.code == code) return e;
    }
    return EtatFamille.inconnu;
  }
}

/// La marque d'une famille sur une ligne : nom, taille, couleur stable.
class MarqueFamille {
  /// Cree la marque.
  const MarqueFamille({
    required this.id,
    required this.nom,
    required this.membres,
    required this.couleur,
  });

  /// Lit la marque d'une ligne.
  factory MarqueFamille.depuisJson(Map<String, Object?> j) => MarqueFamille(
    id: j['id'] as String? ?? '',
    nom: j['nom'] as String? ?? '',
    membres: (j['membres'] as num?)?.toInt() ?? 0,
    couleur: (j['couleur'] as num?)?.toInt() ?? 0,
  );

  /// L'identifiant du foyer.
  final String id;

  /// Le nom du titulaire.
  final String nom;

  /// Le nombre de membres.
  final int membres;

  /// Un entier de 0 a 11, stable pour ce foyer.
  final int couleur;
}

/// Une classe, en court.
class ClasseCourte {
  /// Cree la classe.
  const ClasseCourte({
    required this.id,
    required this.libelle,
    this.numero,
    this.enseignant,
  });

  /// Lit une classe.
  factory ClasseCourte.depuisJson(Map<String, Object?> j) => ClasseCourte(
    id: j['id'] as String? ?? '',
    libelle: j['libelle'] as String? ?? '',
    numero: (j['numero'] as num?)?.toInt(),
    enseignant: j['enseignant'] as String?,
  );

  /// L'identifiant.
  final String id;

  /// Le libelle.
  final String libelle;

  /// Le numero de la classe parallele.
  final int? numero;

  /// Le nom de l'enseignant.
  final String? enseignant;
}

/// Qui a decide, et quand (DECISIONS C6).
class Decideur {
  /// Cree le decideur.
  const Decideur({required this.par, required this.le});

  /// Lit un decideur ; `null` si absent.
  static Decideur? depuisJson(Object? j) {
    if (j is! Map) return null;
    final DateTime? le = DateTime.tryParse(j['le'] as String? ?? '');
    final String? par = j['par'] as String?;
    if (par == null || le == null) return null;
    return Decideur(par: par, le: le.toLocal());
  }

  /// Prenom et initiale.
  final String par;

  /// Le moment.
  final DateTime le;
}
