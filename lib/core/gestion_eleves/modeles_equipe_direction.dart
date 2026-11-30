// GESTION-ELEVES, V1-E-EQUIPE : les modeles de la page « Equipe de la
// direction » (contrat §3.5). Immuables, sans generation de code ; chaque
// fabrique `depuisJson` rend `null` pour une ligne illisible (jamais une valeur
// devinee). Les libelles ne viennent jamais du serveur : un code est une cle de
// traduction cote ecran.
library;

/// Une capacite du catalogue, telle que le serveur la decrit.
class CapaciteCatalogue {
  /// Cree la capacite.
  const CapaciteCatalogue({
    required this.code,
    required this.defaut,
    required this.delegable,
    required this.copieSuperAdmin,
    required this.disponible,
    this.gestes = const <String>[],
  });

  /// `inscriptions.voir`, `argent.encaisser`...
  final String code;

  /// Valeur pour un collaborateur sans decision particuliere.
  final bool defaut;

  /// Faux : seul le super administrateur la porte, elle ne se donne pas.
  final bool delegable;

  /// Le super administrateur est en copie des alertes de cette capacite.
  final bool copieSuperAdmin;

  /// Faux : prevue au catalogue, pas encore branchee (« bientot »).
  final bool disponible;

  /// Les fonctions serveur que cette capacite ouvre (jamais montrees).
  final List<String> gestes;

  /// Le verbe : `voir` pour `inscriptions.voir`.
  String get verbe => code.contains('.') ? code.split('.').last : code;

  /// Lit une capacite, ou `null`.
  static CapaciteCatalogue? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? code = json['code'];
    if (code is! String || code.isEmpty) return null;
    return CapaciteCatalogue(
      code: code,
      defaut: json['defaut'] == true,
      delegable: json['delegable'] != false,
      copieSuperAdmin: json['copieSuperAdmin'] == true,
      disponible: json['disponible'] != false,
      gestes: <String>[
        if (json['gestes'] is List)
          for (final Object? g in json['gestes'] as List)
            if (g is String) g,
      ],
    );
  }
}

/// Une rubrique du catalogue : un titre et ses capacites.
class RubriqueCapacites {
  /// Cree la rubrique.
  const RubriqueCapacites({
    required this.rubrique,
    required this.ordre,
    required this.capacites,
  });

  /// `inscriptions`, `eleves`, `classes`, `argent`...
  final String rubrique;

  /// Rang d'affichage.
  final int ordre;

  /// Les capacites de la rubrique.
  final List<CapaciteCatalogue> capacites;

  /// Lit une rubrique, ou `null`.
  static RubriqueCapacites? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? r = json['rubrique'];
    if (r is! String || r.isEmpty) return null;
    return RubriqueCapacites(
      rubrique: r,
      ordre: (json['ordre'] as num?)?.toInt() ?? 0,
      capacites: <CapaciteCatalogue>[
        if (json['capacites'] is List)
          for (final Object? c in json['capacites'] as List)
            if (CapaciteCatalogue.depuisJson(c) case final CapaciteCatalogue v)
              v,
      ],
    );
  }
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Une ligne de la liste des collaborateurs.
class LigneCollaborateur {
  /// Cree la ligne.
  const LigneCollaborateur({
    required this.id,
    required this.prenom,
    required this.nom,
    required this.role,
    required this.genre,
    required this.compte,
    required this.capacites,
    required this.dossiers,
    required this.missions,
    this.missionsNoms = const <String>[],
    this.missionNonDonnee,
    this.depuisLe,
  });

  /// L'identifiant du profil.
  final String id;

  /// Prenom.
  final String prenom;

  /// Nom.
  final String nom;

  /// `associe`, `teacher` ou `accountant`.
  final String role;

  /// `male`, `female` ou vide.
  final String genre;

  /// `active` ou un autre etat de compte.
  final String compte;

  /// Nombre de capacites effectives.
  final int capacites;

  /// Nombre de dossiers de famille attribues.
  final int dossiers;

  /// Nombre de missions de recrutement portees.
  final int missions;

  /// Le nom des missions actives (EQUIPE-UNE-ENTREE), dans l'ordre de leur
  /// accord ; vide pour un serveur qui ne les rend pas encore.
  final List<String> missionsNoms;

  /// La mission proposee a la personne et non donnee a son acceptation, et
  /// pourquoi (relecture du 30/11, R4), ou `null`.
  final MissionNonDonnee? missionNonDonnee;

  /// Depuis quand la personne est dans l'equipe.
  final DateTime? depuisLe;

  /// Le nom complet, ou vide.
  String get nomComplet => '$prenom $nom'.trim();

  /// Lit une ligne, ou `null`.
  static LigneCollaborateur? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return LigneCollaborateur(
      id: id,
      prenom: (json['prenom'] as String?) ?? '',
      nom: (json['nom'] as String?) ?? '',
      role: (json['role'] as String?) ?? '',
      genre: (json['genre'] as String?) ?? '',
      compte: (json['compte'] as String?) ?? '',
      capacites: (json['capacites'] as num?)?.toInt() ?? 0,
      dossiers: (json['dossiers'] as num?)?.toInt() ?? 0,
      missions: (json['missions'] as num?)?.toInt() ?? 0,
      missionsNoms: _textes(json['missionsNoms']),
      missionNonDonnee: MissionNonDonnee.depuisJson(json['missionNonDonnee']),
      depuisLe: _date(json['depuisLe']),
    );
  }
}

/// EQUIPE-UNE-ENTREE, relecture du 30/11 (R4) : une mission proposee avec une
/// invitation et non donnee quand la personne a accepte (compte pas encore
/// ouvert, mission archivee entre-temps, genre non renseigne, personne qui a
/// invite sans droit de direction). Le serveur dit pourquoi par un code stable.
class MissionNonDonnee {
  /// Cree la mission non donnee.
  const MissionNonDonnee({required this.nom, required this.raison, this.le});

  /// Le nom de la mission.
  final String nom;

  /// Le code de la raison (`compte_pas_actif`, `genre_inconnu`,
  /// `mission_indisponible`, `invitant_indisponible`...), jamais montre tel
  /// quel.
  final String raison;

  /// Quand la personne a accepte, ou `null`.
  final DateTime? le;

  /// Lit la mission non donnee, ou `null`.
  static MissionNonDonnee? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? nom = json['nom'];
    if (nom is! String || nom.isEmpty) return null;
    return MissionNonDonnee(
      nom: nom,
      raison: (json['raison'] as String?) ?? '',
      le: _date(json['le']),
    );
  }
}

/// EQUIPE-UNE-ENTREE : la mission proposee avec une invitation (le seul droit
/// sur les candidatures des enseignants). Le cote n'y est jamais : le serveur
/// l'ecrit a l'acceptation, celui de la personne.
class MissionProposee {
  /// Cree la mission proposee.
  const MissionProposee({
    required this.mission,
    required this.nom,
    this.gestes = const <String>[],
    this.langues = const <String>[],
    this.etapes = const <String>[],
    this.archivee = false,
  });

  /// L'identifiant de la mission.
  final String mission;

  /// Le nom de la mission.
  final String nom;

  /// Les codes des gestes qu'elle permet (montres en mots, jamais en code).
  final List<String> gestes;

  /// Les langues des candidatures (vide : toutes).
  final List<String> langues;

  /// Les etapes des candidatures (vide : toutes).
  final List<String> etapes;

  /// Vrai si la mission a ete archivee depuis l'invitation.
  final bool archivee;

  /// Lit la mission proposee, ou `null` (aucune, ou illisible).
  static MissionProposee? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['mission'];
    final Object? nom = json['nom'];
    if (id is! String || id.isEmpty || nom is! String) return null;
    return MissionProposee(
      mission: id,
      nom: nom,
      gestes: _textes(json['gestes']),
      langues: _textes(json['langues']),
      etapes: _textes(json['etapes']),
      archivee: json['archivee'] == true,
    );
  }
}

/// EQUIPE-UNE-ENTREE : la mission demandee par l'ecran avec une invitation.
/// Des listes vides valent « sans limite » ; le cote n'est jamais envoye.
class MissionDemandee {
  /// Cree la demande.
  const MissionDemandee({
    required this.mission,
    this.langues = const <String>[],
    this.etapes = const <String>[],
  });

  /// L'identifiant de la mission (non archivee).
  final String mission;

  /// Les langues retenues.
  final List<String> langues;

  /// Les etapes retenues.
  final List<String> etapes;

  /// Ce que le serveur recoit (`p_mission`).
  Map<String, Object?> versJson() => <String, Object?>{
    'mission': mission,
    if (langues.isNotEmpty) 'langues': langues,
    if (etapes.isNotEmpty) 'etapes': etapes,
  };
}

/// Une invitation de collaborateur en cours : par adresse (une personne sans
/// compte) ou rattachee au profil d'une personne deja inscrite ([profil]).
class InvitationCollaborateur {
  /// Cree l'invitation.
  const InvitationCollaborateur({
    required this.id,
    required this.nom,
    required this.courriel,
    required this.expireLe,
    this.capacitesPrevues = const <String>[],
    this.profil,
    this.role = '',
    this.etat = 'en_attente',
    this.resolueLe,
    this.mission,
  });

  /// L'identifiant de l'invitation.
  final String id;

  /// Le nom donne a l'invitation, ou vide.
  final String nom;

  /// L'adresse invitee ; vide pour une personne deja inscrite (jamais rendue).
  final String courriel;

  /// Fin de validite.
  final DateTime? expireLe;

  /// Les capacites prevues a l'inscription ou a l'acceptation.
  final List<String> capacitesPrevues;

  /// Le profil de la personne deja inscrite, ou `null` (invitation par adresse).
  final String? profil;

  /// Le role de la personne deja inscrite (`teacher`, `accountant`), ou vide.
  final String role;

  /// `en_attente`, ou `refusee` (lue pendant 14 jours).
  final String etat;

  /// Quand la personne a repondu, ou `null`.
  final DateTime? resolueLe;

  /// La mission proposee avec l'invitation, ou `null`.
  final MissionProposee? mission;

  /// Vrai si l'invitation est rattachee a une personne deja inscrite.
  bool get compteExistant => profil != null;

  /// Vrai si la personne a refuse.
  bool get refusee => etat == 'refusee';

  /// Lit une invitation par adresse, ou `null`.
  static InvitationCollaborateur? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return InvitationCollaborateur(
      id: id,
      nom: (json['nom'] as String?) ?? '',
      courriel: (json['courriel'] as String?) ?? '',
      expireLe: _date(json['expireLe']),
      capacitesPrevues: _textes(json['capacitesPrevues']),
      mission: MissionProposee.depuisJson(json['mission']),
    );
  }

  /// Lit une invitation d'une personne deja inscrite
  /// (`lister_invitations_comptes_existants`), ou `null`.
  static InvitationCollaborateur? depuisJsonCompte(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    final Object? profil = json['profil'];
    if (id is! String || id.isEmpty || profil is! String || profil.isEmpty) {
      return null;
    }
    final String prenom = (json['prenom'] as String?) ?? '';
    final String nom = (json['nom'] as String?) ?? '';
    return InvitationCollaborateur(
      id: id,
      nom: '$prenom $nom'.trim(),
      courriel: '',
      expireLe: _date(json['expireLe']),
      capacitesPrevues: _textes(json['capacitesPrevues']),
      profil: profil,
      role: (json['role'] as String?) ?? '',
      etat: (json['etat'] as String?) ?? 'en_attente',
      resolueLe: _date(json['resolueLe']),
      mission: MissionProposee.depuisJson(json['mission']),
    );
  }
}

List<String> _textes(Object? v) => <String>[
  if (v is List)
    for (final Object? c in v)
      if (c is String) c,
];

/// Une personne deja inscrite, trouvee par la recherche de l'invitation
/// (`chercher_invitables_equipe`). Jamais d'adresse.
class PersonneInvitable {
  /// Cree la personne.
  const PersonneInvitable({
    required this.id,
    required this.prenom,
    required this.nom,
    required this.role,
    required this.matricule,
    required this.invitable,
    this.raison,
  });

  /// Le profil.
  final String id;

  /// Le prenom.
  final String prenom;

  /// Le nom.
  final String nom;

  /// `teacher` ou `accountant`.
  final String role;

  /// Le matricule.
  final String matricule;

  /// Vrai si on peut l'inviter maintenant.
  final bool invitable;

  /// Pourquoi pas (`candidat_pas_admis`, `compte_pas_actif`, `deja_invite`,
  /// `deja_equipe`, `soi_meme`), ou `null`.
  final String? raison;

  /// Le nom complet.
  String get nomComplet => '$prenom $nom'.trim();

  /// Lit une ligne, ou `null`.
  static PersonneInvitable? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return PersonneInvitable(
      id: id,
      prenom: (json['prenom'] as String?) ?? '',
      nom: (json['nom'] as String?) ?? '',
      role: (json['role'] as String?) ?? '',
      matricule: (json['matricule'] as String?) ?? '',
      invitable: json['invitable'] == true,
      raison: json['raison'] as String?,
    );
  }
}

/// L'invitation en attente de la personne connectee (`mon_invitation_equipe`).
class MonInvitationEquipe {
  /// Cree l'invitation.
  const MonInvitationEquipe({
    required this.id,
    required this.expireLe,
    required this.capacites,
    required this.invitePar,
    this.mission,
  });

  /// L'identifiant.
  final String id;

  /// Fin de validite.
  final DateTime? expireLe;

  /// Les capacites que l'acceptation donnerait.
  final List<String> capacites;

  /// « Prenom N. » de la personne qui invite, ou vide.
  final String invitePar;

  /// La mission sur les candidatures que l'acceptation donnerait, ou `null`.
  final MissionProposee? mission;

  /// Lit l'invitation, ou `null` (aucune en attente, ou illisible).
  static MonInvitationEquipe? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return MonInvitationEquipe(
      id: id,
      expireLe: _date(json['expireLe']),
      capacites: _textes(json['capacites']),
      invitePar: (json['invitePar'] as String?) ?? '',
      mission: MissionProposee.depuisJson(json['mission']),
    );
  }
}

/// Ce que rend `lister_collaborateurs`.
class EquipeDirection {
  /// Cree la lecture.
  const EquipeDirection({
    this.collaborateurs = const <LigneCollaborateur>[],
    this.invitations = const <InvitationCollaborateur>[],
  });

  /// Les collaborateurs.
  final List<LigneCollaborateur> collaborateurs;

  /// Les invitations en cours.
  final List<InvitationCollaborateur> invitations;

  /// Lit la reponse du serveur.
  static EquipeDirection depuisJson(Object? json) {
    if (json is! Map) return const EquipeDirection();
    return EquipeDirection(
      collaborateurs: <LigneCollaborateur>[
        if (json['collaborateurs'] is List)
          for (final Object? l in json['collaborateurs'] as List)
            if (LigneCollaborateur.depuisJson(l)
                case final LigneCollaborateur v)
              v,
      ],
      invitations: <InvitationCollaborateur>[
        if (json['invitations'] is List)
          for (final Object? l in json['invitations'] as List)
            if (InvitationCollaborateur.depuisJson(l)
                case final InvitationCollaborateur v)
              v,
      ],
    );
  }
}

/// D'ou vient la valeur d'une capacite pour un collaborateur.
enum SourceCapacite {
  /// Valeur par defaut du catalogue : personne n'a decide.
  defaut,

  /// Le super administrateur l'a donnee.
  accordee,

  /// Le super administrateur l'a retiree.
  retiree;

  /// Lit la source ; une valeur inconnue vaut `defaut`.
  static SourceCapacite depuisCode(Object? v) => switch (v) {
    'accordee' => SourceCapacite.accordee,
    'retiree' => SourceCapacite.retiree,
    _ => SourceCapacite.defaut,
  };
}

/// La valeur d'une capacite pour un collaborateur.
class CapaciteEffective {
  /// Cree la valeur.
  const CapaciteEffective({
    required this.code,
    required this.effective,
    required this.source,
    this.decidePar = '',
    this.le,
    this.motif = '',
  });

  /// Le code de la capacite.
  final String code;

  /// Vrai : la personne peut.
  final bool effective;

  /// D'ou vient la valeur.
  final SourceCapacite source;

  /// Qui a decide (vide pour une valeur par defaut).
  final String decidePar;

  /// Quand.
  final DateTime? le;

  /// Pourquoi.
  final String motif;

  /// Lit une valeur, ou `null`.
  static CapaciteEffective? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? code = json['code'];
    if (code is! String || code.isEmpty) return null;
    return CapaciteEffective(
      code: code,
      effective: json['effective'] == true,
      source: SourceCapacite.depuisCode(json['source']),
      decidePar: (json['decidePar'] as String?) ?? '',
      le: _date(json['le']),
      motif: (json['motif'] as String?) ?? '',
    );
  }
}

/// Un dossier de famille attribue a un collaborateur.
class DossierAttribue {
  /// Cree le dossier.
  const DossierAttribue({required this.id, this.nom = '', this.attribueLe});

  /// L'identifiant du foyer.
  final String id;

  /// Le nom de la famille : `lire_collaborateur` ne le rend pas (vide).
  final String nom;

  /// Depuis quand.
  final DateTime? attribueLe;

  /// Lit un dossier, ou `null`.
  static DossierAttribue? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['foyer'];
    if (id is! String || id.isEmpty) return null;
    return DossierAttribue(id: id, attribueLe: _date(json['attribueLe']));
  }
}

/// Une decision passee sur les capacites d'un collaborateur.
class DecisionCapacite {
  /// Cree la decision.
  const DecisionCapacite({
    required this.capacite,
    required this.donnee,
    this.par = '',
    this.le,
    this.motif = '',
  });

  /// Le code de la capacite.
  final String capacite;

  /// Vrai : donnee ; faux : retiree.
  final bool donnee;

  /// Qui a decide.
  final String par;

  /// Quand.
  final DateTime? le;

  /// Pourquoi.
  final String motif;

  /// Lit une decision, ou `null`.
  static DecisionCapacite? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? code = json['code'];
    if (code is! String || code.isEmpty) return null;
    return DecisionCapacite(
      capacite: code,
      donnee: json['effet'] == 'accordee',
      par: (json['decidePar'] as String?) ?? '',
      le: _date(json['le']),
      motif: (json['motif'] as String?) ?? '',
    );
  }
}

/// Un collaborateur en detail (`lire_collaborateur`).
class Collaborateur {
  /// Cree le detail.
  const Collaborateur({
    required this.ligne,
    this.capacites = const <CapaciteEffective>[],
    this.dossiers = const <DossierAttribue>[],
    this.historique = const <DecisionCapacite>[],
  });

  /// L'en-tete (meme forme que la liste).
  final LigneCollaborateur ligne;

  /// Une valeur pour **toutes** les capacites du catalogue.
  final List<CapaciteEffective> capacites;

  /// Les 20 premiers dossiers.
  final List<DossierAttribue> dossiers;

  /// Les 20 dernieres decisions de capacite.
  final List<DecisionCapacite> historique;

  /// La valeur d'une capacite, ou `null`.
  CapaciteEffective? valeur(String code) {
    for (final CapaciteEffective c in capacites) {
      if (c.code == code) return c;
    }
    return null;
  }

  /// Lit le detail, ou `null`.
  static Collaborateur? depuisJson(Object? json) {
    if (json is! Map) return null;
    // L'en-tete peut etre a plat ou dans `collaborateur`.
    final Object? tete = json['collaborateur'] ?? json;
    final LigneCollaborateur? ligne = LigneCollaborateur.depuisJson(tete);
    if (ligne == null) return null;
    return Collaborateur(
      ligne: ligne,
      capacites: <CapaciteEffective>[
        if (json['capacites'] is List)
          for (final Object? c in json['capacites'] as List)
            if (CapaciteEffective.depuisJson(c) case final CapaciteEffective v)
              v,
      ],
      dossiers: <DossierAttribue>[
        if (json['dossiers'] is List)
          for (final Object? c in json['dossiers'] as List)
            if (DossierAttribue.depuisJson(c) case final DossierAttribue v) v,
      ],
      historique: <DecisionCapacite>[
        if (json['historique'] is List)
          for (final Object? c in json['historique'] as List)
            if (DecisionCapacite.depuisJson(c) case final DecisionCapacite v) v,
      ],
    );
  }
}

/// A qui va l'alerte d'un evenement (C8).
enum ModeRoutage {
  /// Le responsable du dossier, sinon toutes les personnes qui ont la capacite.
  responsablePuisCapacite('responsable_puis_capacite'),

  /// Toutes les personnes qui ont la capacite.
  tousCapacite('tous_capacite'),

  /// Le super administrateur seul.
  superAdminSeul('super_admin_seul');

  const ModeRoutage(this.code);

  /// La valeur serveur.
  final String code;

  /// Lit le mode ; une valeur inconnue vaut le mode par defaut.
  static ModeRoutage depuisCode(Object? v) {
    for (final ModeRoutage m in ModeRoutage.values) {
      if (m.code == v) return m;
    }
    return ModeRoutage.responsablePuisCapacite;
  }
}

/// Le reglage d'un evenement de notification.
class RoutageNotification {
  /// Cree le reglage.
  const RoutageNotification({
    required this.evenement,
    required this.capacite,
    required this.mode,
    required this.copieSuperAdmin,
    this.actif = true,
  });

  /// `admission_recue`, `fuite_signalee`...
  final String evenement;

  /// La capacite qui ouvre l'alerte.
  final String capacite;

  /// A qui elle va.
  final ModeRoutage mode;

  /// Le super administrateur en copie.
  final bool copieSuperAdmin;

  /// Faux : l'emetteur de cet evenement ne suit pas encore le reglage (il le
  /// suivra en vague 2) ; l'ecran le dit.
  final bool actif;

  /// Lit un reglage, ou `null`.
  static RoutageNotification? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? e = json['evenement'];
    if (e is! String || e.isEmpty) return null;
    return RoutageNotification(
      evenement: e,
      capacite: (json['capacite'] as String?) ?? '',
      mode: ModeRoutage.depuisCode(json['mode']),
      copieSuperAdmin: json['copieSuperAdmin'] == true,
      actif: json['actif'] != false,
    );
  }
}
