// V1-E-ELEVES-FAMILLES : modeles immuables des listes Eleves et Familles, de
// l'arbre d'une famille et du journal (CONTRAT-V1 §3.2). Format exact : les
// exemples JSON du contrat. Aucune valeur n'est devinee : un champ absent
// reste nul.

import '../identite/lien_titulaire.dart';
import 'modeles_personnes.dart';

String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;
int _i(Object? v) => v is num ? v.toInt() : 0;
List<Map<String, dynamic>> _liste(Object? v) => v is List
    ? v
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.cast<String, dynamic>())
          .toList()
    : const <Map<String, dynamic>>[];

/// Le lien d'un enfant avec le titulaire, tel que la famille l'a donne a
/// l'inscription (`{"lien": "autre", "precision": "nièce", "nomConfirme": true}`).
/// Une demande ancienne n'a pas de lien : [LienEnfant.depuisJson] rend alors
/// nul, rien n'est suppose.
class LienEnfant {
  /// Cree un lien.
  const LienEnfant({required this.lien, this.precision});

  /// Lit le lien d'une reponse (`lien` de `dossier_eleve`, `lire_famille`) ;
  /// nul sans lien lisible.
  static LienEnfant? depuisJson(Object? v) {
    if (v is! Map) return null;
    final LienTitulaire? l = LienTitulaire.depuisSql(v['lien']);
    if (l == null) return null;
    return LienEnfant(lien: l, precision: _s(v['precision']));
  }

  /// Le lien choisi.
  final LienTitulaire lien;

  /// Ce que la famille a ecrit quand le lien est `autre`.
  final String? precision;
}

/// La phase serveur (`en_classe`...) vers l'enum.
PhaseEleve phaseDepuisSql(String? v) => switch (v) {
  'en_classe' => PhaseEleve.enClasse,
  'en_pause' => PhaseEleve.enPause,
  'suspendu' => PhaseEleve.suspendu,
  'parti' => PhaseEleve.parti,
  _ => PhaseEleve.accepteSansClasse,
};

/// Un signal serveur vers l'enum (`inconnu` pour un mot reserve).
SignalEleve signalDepuisSql(String? v) => switch (v) {
  'paiement_retard' => SignalEleve.paiementRetard,
  'photo_manquante' => SignalEleve.photoManquante,
  'dossier_incomplet' => SignalEleve.dossierIncomplet,
  'signalement_ouvert' => SignalEleve.signalementOuvert,
  'demande_famille' => SignalEleve.demandeFamille,
  'depart_prevu' => SignalEleve.departPrevu,
  'acces_echu' => SignalEleve.accesEchu,
  _ => SignalEleve.inconnu,
};

/// L'etat d'une famille serveur vers l'enum.
EtatFamille etatFamilleDepuisSql(String? v) => switch (v) {
  'demande_envoyee' => EtatFamille.demandeEnvoyee,
  'a_completer' => EtatFamille.aCompleter,
  'active' => EtatFamille.active,
  'active_signal' => EtatFamille.activeSignal,
  'partie' => EtatFamille.partie,
  'refusee' => EtatFamille.refusee,
  _ => EtatFamille.inscriptionInterrompue,
};

List<SignalEleve> _signaux(Object? v) => v is List
    ? v.map((e) => signalDepuisSql(e as String?)).toList()
    : const <SignalEleve>[];

ClasseCourte? _classe(Object? v) {
  if (v is! Map) return null;
  final Map<String, dynamic> m = v.cast<String, dynamic>();
  return ClasseCourte(
    id: _s(m['id']) ?? '',
    libelle: _s(m['libelle']) ?? '',
    numero: (m['numero'] as num?)?.toInt(),
    enseignant: _s(m['enseignant']),
  );
}

/// La situation d'un eleve : une liste de la page Eleves chacune (LOT 3).
enum SituationEleve {
  /// Accepte, sans classe, aucune demande d'horaire vivante.
  aPlacer,

  /// Accepte, sans classe, une demande d'horaire vivante.
  demandes,

  /// Acces coupe pour un retard de paiement, place gardee.
  bloques,

  /// En classe.
  enClasse,

  /// En pause.
  enPause,

  /// Parti.
  partis,

  /// Valeur que l'ecran ne connait pas.
  inconnue,
}

/// La situation serveur vers l'enum.
SituationEleve situationDepuisSql(String? v) => switch (v) {
  'a_placer' => SituationEleve.aPlacer,
  'demandes' => SituationEleve.demandes,
  'bloques' => SituationEleve.bloques,
  'en_classe' => SituationEleve.enClasse,
  'en_pause' => SituationEleve.enPause,
  'partis' => SituationEleve.partis,
  _ => SituationEleve.inconnue,
};

/// L'etat d'un eleve tel que le serveur l'ecrit (`private.ge_etat_eleve`) :
/// la phase et ce qui fait la phrase (depuis quand, jusqu'a quand, la classe,
/// le depart prevu). Une seule lecture pour la liste, le volet, le dossier et
/// la famille.
class EtatEleve {
  /// Cree.
  const EtatEleve({
    required this.phase,
    this.depuis,
    this.jusqua,
    this.classe,
    this.departPrevu,
  });

  /// Lit `etat`, nul si absent.
  static EtatEleve? depuisJson(Object? v) {
    if (v is! Map) return null;
    return EtatEleve(
      phase: phaseDepuisSql(_s(v['phase'])),
      depuis: DateTime.tryParse(_s(v['depuis']) ?? ''),
      jusqua: DateTime.tryParse(_s(v['jusqua']) ?? ''),
      classe: _s(v['classe'] is Map ? (v['classe'] as Map)['libelle'] : null),
      departPrevu: DateTime.tryParse(_s(v['departPrevu']) ?? ''),
    );
  }

  /// La phase.
  final PhaseEleve phase;

  /// Depuis quand.
  final DateTime? depuis;

  /// Jusqu'a quand (une pause).
  final DateTime? jusqua;

  /// Le libelle de la classe.
  final String? classe;

  /// Le depart prevu.
  final DateTime? departPrevu;
}

/// Un depart date, ou prevu.
class DepartEleve {
  /// Cree un depart.
  const DepartEleve({required this.le, required this.nature});

  /// Lit `{"le": "2026-12-01", "nature": "depart_famille"}`.
  static DepartEleve? depuisJson(Object? v) {
    if (v is! Map) return null;
    return DepartEleve(
      le: _s(v['le']) ?? '',
      nature: _s(v['nature']) ?? 'autre',
    );
  }

  /// La date d'effet (AAAA-MM-JJ).
  final String le;

  /// La nature serveur.
  final String nature;
}

/// Une ligne de la liste Eleves.
class LigneEleve {
  /// Cree une ligne.
  const LigneEleve({
    required this.id,
    required this.matricule,
    required this.prenom,
    required this.nom,
    required this.genre,
    required this.mineur,
    required this.photo,
    required this.phase,
    required this.signaux,
    this.anneeNaissance,
    this.classe,
    this.famille,
    this.entreLe,
    this.depart,
    this.etat,
    this.situation = SituationEleve.inconnue,
    this.demandeLe,
    this.langue,
    this.fuseau,
    this.fuseauAConfirmer = false,
    this.responsable,
    this.responsableId,
    this.relanceLe,
  });

  /// Lit une ligne du serveur.
  factory LigneEleve.depuisJson(Map<String, dynamic> j) {
    final Object? f = j['famille'];
    final Object? r = j['responsable'];
    return LigneEleve(
      id: _s(j['id']) ?? '',
      matricule: _s(j['matricule']) ?? '',
      prenom: _s(j['prenom']) ?? '',
      nom: _s(j['nom']) ?? '',
      genre: _s(j['genre']),
      mineur: j['type'] == 'minor',
      anneeNaissance: (j['anneeNaissance'] as num?)?.toInt(),
      photo: j['photo'] == true,
      phase: phaseDepuisSql(_s(j['phase'])),
      signaux: _signaux(j['signaux']),
      classe: _classe(j['classe']),
      famille: f is Map
          ? MarqueFamille(
              id: _s(f['id']) ?? '',
              nom: _s(f['nom']) ?? '',
              membres: _i(f['membres']),
              couleur: _i(f['couleur']),
            )
          : null,
      entreLe: DateTime.tryParse(_s(j['entreLe']) ?? ''),
      depart: DepartEleve.depuisJson(j['depart']),
      etat: EtatEleve.depuisJson(j['etat']),
      situation: situationDepuisSql(_s(j['situation'])),
      demandeLe: DateTime.tryParse(_s(j['demandeLe']) ?? ''),
      langue: _s(j['langue']),
      fuseau: _s(j['fuseau']),
      fuseauAConfirmer: j['fuseauAConfirmer'] == true,
      responsable: r is Map ? _s(r['nom']) : null,
      responsableId: r is Map ? _s(r['id']) : null,
      relanceLe: DateTime.tryParse(_s(j['relanceLe']) ?? ''),
    );
  }

  /// L'identifiant de la personne qui s'occupe de la famille (filtre « Qui
  /// s'en occupe », LOT 3B ligne 86).
  final String? responsableId;

  /// La derniere relance « Envoyer les horaires » reussie (LOT 3B, lignes
  /// 65/72) : la verite du geste ecrite sur la ligne.
  final DateTime? relanceLe;

  /// L'etat serveur (`private.ge_etat_eleve`) : la phrase d'etat (ligne 16).
  final EtatEleve? etat;

  /// La situation : la liste ou l'eleve se trouve (LOT 3, ligne 20).
  final SituationEleve situation;

  /// La plus ancienne demande d'horaire vivante (situation `demandes`).
  final DateTime? demandeLe;

  /// Le code de la langue de cours (jamais affiche tel quel, ligne 11).
  final String? langue;

  /// Le fuseau IANA du foyer.
  final String? fuseau;

  /// Vrai si le fuseau du foyer est la valeur par defaut que rien ne
  /// confirme (ligne 73).
  final bool fuseauAConfirmer;

  /// Le nom de la personne de l'equipe qui s'occupe de la famille.
  final String? responsable;

  /// L'identifiant du profil d'eleve.
  final String id;

  /// Le matricule `RA-26-0000`.
  final String matricule;

  /// Le prenom.
  final String prenom;

  /// Le nom.
  final String nom;

  /// `female`, `male` ou nul.
  final String? genre;

  /// Vrai pour un enfant (type `minor`).
  final bool mineur;

  /// L'annee de naissance, souvent nulle.
  final int? anneeNaissance;

  /// Vrai si une photo existe.
  final bool photo;

  /// La phase.
  final PhaseEleve phase;

  /// Les signaux, plusieurs a la fois.
  final List<SignalEleve> signaux;

  /// La classe active.
  final ClasseCourte? classe;

  /// La marque de famille.
  final MarqueFamille? famille;

  /// Date d'entree dans l'effectif.
  final DateTime? entreLe;

  /// Depart date ou prevu.
  final DepartEleve? depart;
}

/// Une ligne du journal des gestes.
class LigneJournal {
  /// Cree une ligne.
  const LigneJournal({
    required this.le,
    required this.geste,
    required this.par,
    required this.parAgent,
    required this.code,
    this.issue = 'fait',
    this.cible,
  });

  /// Lit une ligne du serveur.
  factory LigneJournal.depuisJson(Map<String, dynamic> j) => LigneJournal(
    le: DateTime.tryParse(_s(j['le']) ?? ''),
    geste: _s(j['geste']) ?? '',
    par: _s(j['par']) ?? '',
    parAgent: j['parAgent'] == true,
    cible: _s(j['cible']),
    code: _s(j['code']) ?? '',
    issue: _s(j['issue']) ?? 'fait',
  );

  /// Quand.
  final DateTime? le;

  /// Le nom du geste.
  final String geste;

  /// Par qui.
  final String par;

  /// Vrai si l'agent IA a agi.
  final bool parAgent;

  /// Sur quoi.
  final String? cible;

  /// Le code de l'issue (le motif du refus quand [issue] vaut `refuse`, le
  /// detail du geste sinon : `demande_envoyee`, `pause_acceptee`...).
  final String code;

  /// L'issue du geste, `fait` ou `refuse` (ge_journal.issue). Seule l'issue
  /// dit qu'un geste a ete refuse ; le code n'est qu'un detail.
  final String issue;

  /// Vrai si le geste a ete refuse.
  bool get refuse => issue == 'refuse';
}

/// Une ligne de la liste Familles.
class LigneFamille {
  /// Cree une ligne.
  const LigneFamille({
    required this.id,
    required this.nom,
    required this.etat,
    required this.titulairePrenom,
    required this.titulaireNom,
    required this.secondAdulte,
    required this.eleves,
    required this.elevesActifs,
    required this.signaux,
    this.elevesEnClasse,
    required this.dette,
    required this.couleur,
    this.langue,
    this.fuseau,
    this.responsable,
    this.titulaireId,
  });

  /// Lit une ligne du serveur.
  factory LigneFamille.depuisJson(Map<String, dynamic> j) {
    final Map<String, dynamic> t =
        ((j['titulaire'] as Map?) ?? const <String, dynamic>{})
            .cast<String, dynamic>();
    final Object? r = j['responsable'];
    return LigneFamille(
      id: _s(j['id']) ?? '',
      nom: _s(j['nom']) ?? '',
      etat: etatFamilleDepuisSql(_s(j['etat'])),
      titulaireId: _s(t['id']),
      titulairePrenom: _s(t['prenom']) ?? '',
      titulaireNom: _s(t['nom']) ?? '',
      secondAdulte: j['secondAdulte'] == true,
      eleves: _i(j['eleves']),
      elevesActifs: _i(j['elevesActifs']),
      elevesEnClasse: j['elevesEnClasse'] is num
          ? (j['elevesEnClasse'] as num).toInt()
          : null,
      signaux: _signaux(j['signaux']),
      dette: j['dette'] == true,
      couleur: _i(j['couleur']),
      langue: _s(j['langue']),
      fuseau: _s(j['fuseau']),
      responsable: r is Map ? _s(r['nom']) : null,
    );
  }

  /// L'identifiant du foyer.
  final String id;

  /// Le nom de famille.
  final String nom;

  /// L'etat calcule.
  final EtatFamille etat;

  /// Prenom du titulaire.
  final String titulairePrenom;

  /// Nom du titulaire.
  final String titulaireNom;

  /// Un second adulte existe.
  final bool secondAdulte;

  /// Nombre d'eleves.
  final int eleves;

  /// Nombre d'eleves actifs.
  final int elevesActifs;

  /// Nombre d'eleves officiels, non partis, inscrits dans une classe ouverte
  /// (lu tel quel du serveur, lister_familles.elevesEnClasse).
  /// Absent (serveur pas encore a jour) : null, et l'ecran se tait plutot
  /// que d'afficher « aucun en classe ».
  final int? elevesEnClasse;

  /// Signaux presents dans la famille.
  final List<SignalEleve> signaux;

  /// Une dette non reglee.
  final bool dette;

  /// Couleur stable 0 a 11.
  final int couleur;

  /// Langue.
  final String? langue;

  /// Fuseau.
  final String? fuseau;

  /// Nom du collaborateur responsable du dossier.
  final String? responsable;

  /// L'identifiant du profil du titulaire (la suppression groupee).
  final String? titulaireId;
}

/// Un adulte de l'arbre (titulaire, second adulte, autre adulte).
class NoeudAdulte {
  /// Cree un noeud.
  const NoeudAdulte({
    required this.id,
    required this.prenom,
    required this.nom,
    this.matricule,
    this.genre,
    this.courriel,
    this.whatsapp,
    this.compte,
    this.apprend = false,
    this.eleve,
    this.invitationStatut,
    this.role,
    this.profilRetire = false,
  });

  /// Lit un adulte.
  factory NoeudAdulte.depuisJson(Map<String, dynamic> j) {
    final Object? e = j['eleve'];
    final Object? inv = j['invitation'];
    return NoeudAdulte(
      id: _s(j['id']) ?? '',
      matricule: _s(j['matricule']),
      prenom: _s(j['prenom']) ?? '',
      nom: _s(j['nom']) ?? '',
      genre: _s(j['genre']),
      courriel: _s(j['courriel']),
      whatsapp: _s(j['whatsapp']),
      compte: _s(j['compte']),
      apprend: j['apprend'] == true || e is Map,
      eleve: e is Map
          ? NoeudEnfant.depuisJson(e.cast<String, dynamic>())
          : null,
      invitationStatut: inv is Map ? _s(inv['statut']) : null,
      role: _s(j['role']),
      profilRetire: j['profilRetire'] == true,
    );
  }

  /// Le profil.
  final String id;

  /// Le matricule.
  final String? matricule;

  /// Le prenom.
  final String prenom;

  /// Le nom.
  final String nom;

  /// Le genre.
  final String? genre;

  /// Courriel (nul sans la capacite de voir les contacts).
  final String? courriel;

  /// WhatsApp (idem).
  final String? whatsapp;

  /// Etat du compte.
  final String? compte;

  /// L'adulte apprend lui-meme : sa fiche d'eleve est dans ce noeud.
  final bool apprend;

  /// Sa fiche d'eleve, s'il apprend.
  final NoeudEnfant? eleve;

  /// Statut d'une invitation en cours (second adulte).
  final String? invitationStatut;

  /// Le role du compte (`guardian`, `student`), tel que le serveur le rend
  /// (`lire_famille`, V1-FAMILLE-GESTES) ; nul s'il ne le rend pas.
  final String? role;

  /// Un profil d'eleve adulte retire existe : il se retablit, il ne se recree
  /// pas (`lire_famille`, V1-FAMILLE-GESTES).
  final bool profilRetire;

  /// Vrai pour un compte de tuteur.
  bool get tuteur => role == 'guardian';
}

/// Un profil retire comme profil en double (`lire_famille.doublesRetires`,
/// V1-FAMILLE-GESTES) : qui, quand, et le profil garde de la meme personne.
class DoubleRetire {
  /// Cree.
  const DoubleRetire({
    required this.id,
    required this.prenom,
    required this.nom,
    this.retireLe,
    this.gardeId,
    this.gardePrenom = '',
    this.gardeNom = '',
  });

  /// Lit une ligne.
  factory DoubleRetire.depuisJson(Map<String, dynamic> j) => DoubleRetire(
    id: _s(j['id']) ?? '',
    prenom: _s(j['prenom']) ?? '',
    nom: _s(j['nom']) ?? '',
    retireLe: DateTime.tryParse(_s(j['retireLe']) ?? ''),
    gardeId: _s(j['garde']),
    gardePrenom: _s(j['gardePrenom']) ?? '',
    gardeNom: _s(j['gardeNom']) ?? '',
  );

  /// Le profil retire.
  final String id;

  /// Son prenom.
  final String prenom;

  /// Son nom.
  final String nom;

  /// Quand il a ete retire.
  final DateTime? retireLe;

  /// Le profil garde.
  final String? gardeId;

  /// Le prenom du profil garde.
  final String gardePrenom;

  /// Le nom du profil garde.
  final String gardeNom;
}

/// Un enfant (ou la fiche d'eleve d'un adulte) dans l'arbre.
class NoeudEnfant {
  /// Cree un noeud.
  const NoeudEnfant({
    required this.id,
    required this.phase,
    required this.signaux,
    this.matricule,
    this.prenom = '',
    this.nom = '',
    this.genre,
    this.anneeNaissance,
    this.photo = false,
    this.classe,
    this.depart,
    this.lien,
    this.etat,
    this.situation = SituationEleve.inconnue,
  });

  /// Lit un noeud.
  factory NoeudEnfant.depuisJson(Map<String, dynamic> j) => NoeudEnfant(
    lien: LienEnfant.depuisJson(j['lien']),
    id: _s(j['id']) ?? '',
    matricule: _s(j['matricule']),
    prenom: _s(j['prenom']) ?? '',
    nom: _s(j['nom']) ?? '',
    genre: _s(j['genre']),
    anneeNaissance: (j['anneeNaissance'] as num?)?.toInt(),
    photo: j['photo'] == true,
    phase: phaseDepuisSql(_s(j['phase'])),
    signaux: _signaux(j['signaux']),
    classe: _classe(j['classe']),
    depart: DepartEleve.depuisJson(j['depart']),
    etat: EtatEleve.depuisJson(j['etat']),
    situation: situationDepuisSql(_s(j['situation'])),
  );

  /// La phrase d'etat du serveur, la meme que la liste, le volet et le
  /// dossier (ligne 16).
  final EtatEleve? etat;

  /// La situation, le meme mot que la liste (LOT 3B).
  final SituationEleve situation;

  /// Le profil d'eleve.
  final String id;

  /// Le matricule.
  final String? matricule;

  /// Le prenom.
  final String prenom;

  /// Le nom.
  final String nom;

  /// Le genre.
  final String? genre;

  /// L'annee de naissance.
  final int? anneeNaissance;

  /// Une photo existe.
  final bool photo;

  /// La phase.
  final PhaseEleve phase;

  /// Les signaux.
  final List<SignalEleve> signaux;

  /// La classe active.
  final ClasseCourte? classe;

  /// Depart.
  final DepartEleve? depart;

  /// Le lien avec le titulaire, quand la famille l'a donne.
  final LienEnfant? lien;
}

/// Ce que les enseignants ont echange : nombre et date, jamais le texte (C1).
class EchangesEnseignant {
  /// Cree.
  const EchangesEnseignant({required this.nombre, this.dernierLe});

  /// Nombre de messages.
  final int nombre;

  /// Dernier message.
  final DateTime? dernierLe;
}

/// La page Famille : l'arbre (F5).
class Famille {
  /// Cree.
  const Famille({
    required this.id,
    required this.nom,
    required this.etat,
    required this.couleur,
    required this.titulaire,
    required this.enfants,
    required this.autresAdultes,
    required this.journal,
    required this.echanges,
    this.langue,
    this.fuseau,
    this.responsable,
    this.secondAdulte,
    this.demandeReference,
    this.doublesRetires = const <DoubleRetire>[],
  });

  /// Lit la reponse de `lire_famille` ; nul si le foyer n'existe pas.
  static Famille? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Map<String, dynamic> j = json.cast<String, dynamic>();
    final Object? r = j['responsable'];
    final Object? sa = j['secondAdulte'];
    final Object? d = j['demande'];
    final Object? ec = j['echangesEnseignant'];
    return Famille(
      id: _s(j['id']) ?? '',
      nom: _s(j['nom']) ?? '',
      etat: etatFamilleDepuisSql(_s(j['etat'])),
      langue: _s(j['langue']),
      fuseau: _s(j['fuseau']),
      couleur: _i(j['couleur']),
      responsable: r is Map ? _s(r['nom']) : null,
      titulaire: NoeudAdulte.depuisJson(
        ((j['titulaire'] as Map?) ?? const <String, dynamic>{})
            .cast<String, dynamic>(),
      ),
      secondAdulte: sa is Map
          ? NoeudAdulte.depuisJson(sa.cast<String, dynamic>())
          : null,
      enfants: _liste(j['enfants']).map(NoeudEnfant.depuisJson).toList(),
      autresAdultes: _liste(j['autresAdultes'])
          .map(NoeudAdulte.depuisJson)
          .toList(),
      demandeReference: d is Map ? _s(d['reference']) : null,
      echanges: EchangesEnseignant(
        nombre: ec is Map ? _i(ec['nombre']) : 0,
        dernierLe: ec is Map
            ? DateTime.tryParse(_s(ec['dernierLe']) ?? '')
            : null,
      ),
      journal: _liste(j['journal']).map(LigneJournal.depuisJson).toList(),
      doublesRetires: _liste(j['doublesRetires'])
          .map(DoubleRetire.depuisJson)
          .toList(),
    );
  }

  /// Le foyer.
  final String id;

  /// Le nom de famille.
  final String nom;

  /// L'etat.
  final EtatFamille etat;

  /// Langue.
  final String? langue;

  /// Fuseau.
  final String? fuseau;

  /// Couleur 0 a 11.
  final int couleur;

  /// Collaborateur responsable.
  final String? responsable;

  /// Le titulaire.
  final NoeudAdulte titulaire;

  /// Le second adulte.
  final NoeudAdulte? secondAdulte;

  /// Les enfants.
  final List<NoeudEnfant> enfants;

  /// Les autres adultes : ceux qui apprennent sans etre titulaire ni second
  /// adulte, et ceux dont le profil d'eleve adulte a ete retire.
  final List<NoeudAdulte> autresAdultes;

  /// Reference `CAND-...` de la demande.
  final String? demandeReference;

  /// Echanges enseignant-famille (compte et date seulement).
  final EchangesEnseignant echanges;

  /// Les 20 dernieres lignes du journal.
  final List<LigneJournal> journal;

  /// Les profils retires comme doubles (V1-FAMILLE-GESTES).
  final List<DoubleRetire> doublesRetires;
}

/// Le dossier d'un eleve : l'enveloppe `dossier_eleve` ajoute a la fiche.
class DossierEleve {
  /// Cree.
  const DossierEleve({
    required this.phase,
    required this.signaux,
    required this.journal,
    this.anneeNaissance,
    this.famille,
    this.depart,
    this.lien,
    this.etat,
    this.fuseau,
    this.fuseauAConfirmer = false,
    this.relanceLe,
    this.situation = SituationEleve.inconnue,
    this.langue,
  });

  /// Lit les champs ajoutes par `dossier_eleve` (la fiche existante est lue
  /// a part par `FicheEleveDirection.depuisJson`).
  factory DossierEleve.depuisJson(Map<String, dynamic> j) {
    final Object? f = j['famille'];
    return DossierEleve(
      lien: LienEnfant.depuisJson(j['lien']),
      phase: phaseDepuisSql(_s(j['phase'])),
      signaux: _signaux(j['signaux']),
      anneeNaissance: (j['anneeNaissance'] as num?)?.toInt(),
      famille: f is Map
          ? MarqueFamille(
              id: _s(f['id']) ?? '',
              nom: _s(f['nom']) ?? '',
              membres: _i(f['membres']),
              couleur: _i(f['couleur']),
            )
          : null,
      depart: DepartEleve.depuisJson(j['depart']),
      journal: _liste(j['journal']).map(LigneJournal.depuisJson).toList(),
      etat: EtatEleve.depuisJson(j['etat']),
      fuseau: _s(j['fuseau']),
      fuseauAConfirmer: j['fuseauAConfirmer'] == true,
      situation: situationDepuisSql(_s(j['situation'])),
      langue: _s(j['langue']),
      relanceLe: DateTime.tryParse(_s(j['relanceLe']) ?? ''),
    );
  }

  /// Le fuseau IANA du foyer (LOT 3B, ligne 12).
  final String? fuseau;

  /// La situation, le meme mot que la liste (LOT 3B, `private.ge_situation`).
  final SituationEleve situation;

  /// La langue de cours (code), pour la ligne d'identite du dossier (ligne 9).
  final String? langue;

  /// Vrai si ce fuseau est la valeur par defaut que rien ne confirme : le
  /// drapeau ne s'affiche pas (ligne 12).
  final bool fuseauAConfirmer;

  /// La derniere relance « Envoyer les horaires » reussie (lignes 65/72).
  final DateTime? relanceLe;

  /// L'etat serveur (`private.ge_etat_eleve`) : la phrase d'etat (ligne 16).
  final EtatEleve? etat;

  /// La phase.
  final PhaseEleve phase;

  /// Les signaux.
  final List<SignalEleve> signaux;

  /// Annee de naissance.
  final int? anneeNaissance;

  /// Marque de la famille.
  final MarqueFamille? famille;

  /// Depart.
  final DepartEleve? depart;

  /// Journal.
  final List<LigneJournal> journal;

  /// Le lien avec le titulaire, quand la famille l'a donne.
  final LienEnfant? lien;
}
