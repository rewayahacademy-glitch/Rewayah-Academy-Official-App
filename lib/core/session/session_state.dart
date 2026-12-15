import 'package:flutter/foundation.dart';

import '../domain/enums.dart';

/// Ce que le routeur a le droit de laisser atteindre.
///
/// Cette porte est une **commodite d'experience**, pas une barriere de
/// securite : la protection reelle reste la RLS de l'etape 1. Un compte qui
/// contournerait cette redirection ne lirait rien de plus en base
/// (`docs/archive/2026-09-pre-remise-a-plat/architecture/etape-2-core-flutter.md` section 3).
enum PorteAcces {
  /// La session n'est pas encore resolue. Aucune redirection tant qu'on ne
  /// sait pas : rediriger sur un etat inconnu ferait clignoter l'ecran.
  chargement,

  /// Aucune session. Seules les routes publiques sont atteignables.
  deconnecte,

  /// Session valide, aucun profil. L'inscription reste a terminer.
  ///
  /// Sans cette porte, un compte tout juste cree n'avait ni role ni foyer dans
  /// son jeton, tombait en [deconnecte] et repartait sur l'ecran de connexion :
  /// le produit n'avait aucune porte d'entree
  /// (`docs/archive/2026-09-pre-remise-a-plat/architecture/etape-3-auth-kyc.md` section 2.1).
  inscription,

  /// Dossier non valide. Portail d'attente uniquement, quelle que soit l'URL
  /// tapee directement dans un navigateur.
  attente,

  /// Compte suspendu. Portail d'attente, avec un motif different.
  suspendu,

  /// La session existe, mais le serveur n'a pas repondu a la lecture du
  /// profil (reseau coupe, delai depasse) : **rien n'est ouvert**, et
  /// l'ecran dit « hors ligne » au lieu d'afficher le portail d'un dossier
  /// qui n'est pas en attente (mandat Tuteur V1 section 8, contradiction X21).
  horsLigne,

  /// Acces complet aux routes du role.
  actif,
}

/// Ce que la lecture du profil a appris.
///
/// **Une absence n'est pas un echec.** Les deux se ressemblent depuis le client
/// et ne veulent pas dire la meme chose : l'absence ouvre l'inscription,
/// l'echec ferme sur le portail d'attente. Les confondre enverrait un compte
/// suspendu recreer un profil.
enum LectureProfil {
  /// Pas encore lue.
  enAttente,

  /// Lue, aucune ligne : le compte existe, le profil reste a creer.
  absente,

  /// Lue, une ligne.
  presente,

  /// Le serveur a repondu par un refus ou une erreur. On ne devine pas.
  echouee,

  /// Le serveur n'a pas repondu : reseau coupe ou delai depasse. Ni une
  /// absence, ni un refus : on ferme, et on le dit.
  injoignable,
}

/// Vrai quand une session humaine de ce [role] doit encore passer la seconde
/// etape (TOTP) avant toute navigation : le controleur (L1-10, 17/10/2026) et
/// la direction (MFA-ADMIN, directeur, 15/12/2026 : « je veux activer le 2FA
/// pour l'admin pour toute connexion […] seulement pour les admins »), tant
/// que le jeton n'est pas en `aal2`. Jamais un autre role. Le serveur tient la
/// meme regle (`app_role()` et `agent_pre_request()`, migration
/// `20261215200000`) : cette porte n'est que l'ecran qui va avec.
///
/// Une session d'observation d'agent ne passe pas par ici
/// (`SourceSessionAgent`) : elle n'a pas de seconde etape.
bool secondeEtapeExigee({
  required AppRole? role,
  required String? niveauAssurance,
}) =>
    (role == AppRole.controller || role == AppRole.admin) &&
    niveauAssurance != 'aal2';

/// L'etat de session dont depend toute la navigation.
///
/// Le role vient du JWT, jamais du client. Le statut de compte vient d'une
/// lecture de `profiles` : le hook de jeton n'injecte que le role et le foyer,
/// pas le statut.
@immutable
class SessionState {
  /// Cree un etat de session.
  const SessionState({
    required this.resolue,
    this.role,
    this.householdId,
    this.profileId,
    this.accountStatus,
    this.interfaceMode = InterfaceMode.standard,
    this.lectureProfil = LectureProfil.enAttente,
    this.observation,
    this.eleveAutonome = false,
    this.capaciteEleveEnLecture = false,
    this.mfaRequise = false,
    this.doubleVerificationFaite = false,
  });

  /// L'etat initial, avant toute resolution.
  const SessionState.chargement() : this(resolue: false);

  /// L'etat d'un visiteur sans session.
  const SessionState.deconnecte() : this(resolue: true);

  /// La session a fini d'etre resolue. Tant que c'est faux, le routeur ne
  /// redirige pas.
  final bool resolue;

  /// Role lu dans `app_metadata.role` du jeton d'acces.
  final AppRole? role;

  /// Foyer lu dans `app_metadata.household_id` du jeton d'acces.
  final String? householdId;

  /// Identifiant du profil connecte.
  final String? profileId;

  /// Statut de compte lu dans `profiles`.
  final AccountStatus? accountStatus;

  /// Mode d'interface, porte par le profil eleve. Change ce qu'un ecran
  /// affiche, jamais l'arborescence de navigation (ADR-009).
  final InterfaceMode interfaceMode;

  /// Ce que la lecture du profil a appris.
  final LectureProfil lectureProfil;

  /// Presente quand cette session est une **observation** par un agent IA
  /// (ADR-025), absente pour toute session humaine.
  ///
  /// Elle ne borne rien : la lecture seule est imposee par les privileges du
  /// role Postgres `agent_ro`, et l'agent recevrait le meme refus en rejouant
  /// la requete a la main. Ce champ ne sert qu'a **le dire** a l'ecran -- un
  /// bouton qui echouera est une promesse non tenue, pas une securite.
  final Observation? observation;

  /// Capacite « eleve autonome » servie par le serveur (contrat C-24,
  /// `port_capacite_eleve.dart`) : le compte suit lui-meme des cours. Faux
  /// par defaut et tant que le serveur n'a pas repondu. Un widget lit cette
  /// capacite, jamais `AppRole.student`.
  final bool eleveAutonome;

  /// Vrai tant que la capacite [eleveAutonome] de ce profil n'a pas encore ete
  /// lue sur le serveur : [eleveAutonome] vaut alors faux sans que ce soit une
  /// reponse. Le routeur ne refuse rien sur cette base (FN-112, prod du
  /// 01/11/2026 : l'eleve adulte qui rechargeait `/eleve/adulte` tombait sur
  /// « acces refuse », la capacite lue juste apres ne l'en sortait plus).
  final bool capaciteEleveEnLecture;

  /// Capacite « seconde etape requise » : le compte doit encore enroler ou
  /// verifier un facteur TOTP avant de naviguer (jeton `aal1` pour un compte
  /// que le serveur exige en `aal2` : le controleur, L1-10, et la direction,
  /// MFA-ADMIN). Calculee a la lecture du jeton par [secondeEtapeExigee],
  /// faux par defaut. Un widget lit cette capacite, jamais le role.
  final bool mfaRequise;

  /// Le jeton de cette session est en `aal2` : la double verification a ete
  /// faite pendant cette connexion (MFA-DIRECTION, 03/11/2026). Lu dans le
  /// jeton, jamais devine ; le serveur re-verifie (`app_aal()`).
  final bool doubleVerificationFaite;

  /// Capacite « double verification de la direction » (MFA-DIRECTION, puis
  /// MFA-ADMIN du 15/12/2026) : Compte > Securite, et les mots de la direction
  /// sur la seconde etape de connexion. Comme le controleur, la direction la
  /// fait a l'entree ([mfaRequise]) ; les autres comptes n'en ont pas l'usage.
  /// Un widget lit cette capacite, jamais le role.
  bool get peutActiverDoubleVerification =>
      role == AppRole.admin && observation == null;

  /// Vrai quand une session existe.
  bool get connecte => profileId != null;

  /// La capacite d'ecrire. **Un widget lit une capacite, jamais un role.**
  bool get peutEcrire => observation == null;

  /// La capacite de tenir un foyer (profils eleves, appareils, recharge).
  /// Un widget lit cette capacite, jamais le role.
  bool get aUnFoyer => role == AppRole.guardian;

  /// La capacite d'ouvrir la Bibliotheque (`/tc/bibliotheque`) : les comptes a
  /// qui le routeur l'ouvre (CAP29-F, `_teachingCoreAutorise`), l'eleve, le
  /// tuteur (l'adulte eleve autonome est un compte tuteur) et l'enseignant
  /// (PROFILS P3, 11/11/2026 : la capacite suit enfin le routeur). Un widget
  /// lit cette capacite, jamais le role.
  bool get peutOuvrirBibliotheque =>
      role == AppRole.student ||
      role == AppRole.guardian ||
      role == AppRole.teacher;

  /// La Bibliotheque s'ouvre depuis la page de ses Classes (garde-cap,
  /// 11/11/2026) : l'eleve la trouve en tete de « Ma classe », l'enseignant en
  /// tete de « Mes classes » (PROFILS P3), en un toucher depuis la barre ; elle
  /// sort alors du Compte. Le tuteur, sans page de classe, la garde dans le
  /// Compte.
  bool get bibliothequeDansMaClasse =>
      peutOuvrirBibliotheque &&
      (role == AppRole.student || role == AppRole.teacher);

  /// L'eleve a sa page « Aide et contact » (`/eleve/aide`), ouverte depuis son
  /// Compte (garde-cap, 11/11/2026).
  bool get aUneAideEleve => role == AppRole.student;

  /// La barre de l'eleve adulte (lot B2 : Aujourd'hui, Apprendre, Suivi,
  /// Profil). Une page de la barre s'intitule comme son onglet en la lisant.
  bool get barreEleveAdulte =>
      barreEleveAdultePour(role, eleveAutonome: eleveAutonome);

  /// BARRE-UNE-SOURCE (dette du 11/11/2026, reprise par PE-E3) : la seule
  /// regle qui choisit la barre de l'eleve adulte, lue par la coquille du
  /// routeur (pour son role) et par [barreEleveAdulte] (pour la session).
  /// Plus aucune copie de la condition.
  static bool barreEleveAdultePour(
    AppRole? role, {
    required bool eleveAutonome,
  }) => role == AppRole.student && eleveAutonome;

  /// La capacite de lire le Coran dans le lecteur dedie : l'eleve, l'adulte
  /// eleve autonome servi par le serveur (C-24) et, depuis FINITIONS-COQUILLE
  /// FIN-04 (12/12/2026), l'enseignant hors de la salle.
  bool get peutLireLeCoran =>
      role == AppRole.student || role == AppRole.teacher || eleveAutonome;

  /// Peut demander la presentation standard a son tuteur (MA-8, S7 = b) : un
  /// compte eleve qui ne suit pas ses cours en autonomie, donc un mineur du
  /// foyer. Le serveur reste seul juge (`demander_presentation_standard`,
  /// 42501 sinon).
  bool get peutDemanderPresentationStandard =>
      role == AppRole.student && !eleveAutonome;

  /// La capacite de gerer des appareils : tous les comptes, sauf le controle
  /// qualite, qui n'en enregistre pas.
  bool get peutGererAppareils => role != AppRole.controller;

  /// La capacite d'observer une seance comme tuteur (visite budgetee).
  bool get observeEnFamille => role == AppRole.guardian;

  /// La capacite d'observer une seance comme direction (discret ou visible).
  bool get observeEnDirection => role == AppRole.admin;

  /// La capacite d'observer une seance comme controle qualite.
  bool get observeEnControle => role == AppRole.controller;

  /// La capacite de voir le domaine Direction du panneau admin, meme regle
  /// que [peutEcrire] : un widget lit une capacite, jamais un role.
  ///
  /// **Fixee a `false`** : ni `AppRole` (plat -- `admin`, `accountant`,
  /// `controller`, `teacher`, `guardian`, `student`), ni le jeton (`role`,
  /// `householdId`, `sujet`) ne portent de permission infra-role
  /// (`docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_IA_AUDIT.md`). Direction reste dans la sidebar comme
  /// domaine reserve tant qu'aucune decision de modele de permission n'a ete
  /// prise ; le jour ou elle le sera, cette seule ligne changera.
  bool get peutVoirDirection => false;

  /// La porte a appliquer dans le routeur.
  PorteAcces get porte {
    if (!resolue) {
      return PorteAcces.chargement;
    }
    if (!connecte) {
      return PorteAcces.deconnecte;
    }

    switch (lectureProfil) {
      // On ne sait pas encore : on ne redirige pas.
      case LectureProfil.enAttente:
        return PorteAcces.chargement;

      // Le compte existe, le profil reste a creer. C'est la seule porte qui
      // ouvre l'inscription, et elle ne s'ouvre que sur une lecture reussie.
      case LectureProfil.absente:
        return PorteAcces.inscription;

      // Refus : on ferme. Ouvrir l'inscription ici laisserait un compte
      // suspendu s'en refabriquer un.
      case LectureProfil.echouee:
        return PorteAcces.attente;

      // Aucune reponse : on ferme aussi, mais sur l'etat hors ligne, pas sur
      // le portail d'un dossier qui n'attend rien.
      case LectureProfil.injoignable:
        return PorteAcces.horsLigne;

      case LectureProfil.presente:
        // Le profil existe mais le jeton ne porte pas encore son role : c'est
        // la fenetre entre la creation du profil et le rafraichissement du
        // jeton. On ferme le temps qu'elle se referme.
        if (role == null) {
          return PorteAcces.attente;
        }
        return switch (accountStatus) {
          AccountStatus.active ||
          AccountStatus.provisionalActive => PorteAcces.actif,
          AccountStatus.disabled => PorteAcces.suspendu,
          // Un statut absent ou illisible se traite comme une attente : on ne
          // laisse jamais passer par defaut ce qu'on n'a pas su lire.
          AccountStatus.pendingKyc || null => PorteAcces.attente,
        };
    }
  }

  /// Copie avec remplacement.
  SessionState copyWith({
    bool? resolue,
    AppRole? role,
    String? householdId,
    String? profileId,
    AccountStatus? accountStatus,
    InterfaceMode? interfaceMode,
    LectureProfil? lectureProfil,
    Observation? observation,
    bool? eleveAutonome,
    bool? capaciteEleveEnLecture,
    bool? mfaRequise,
    bool? doubleVerificationFaite,
  }) {
    return SessionState(
      resolue: resolue ?? this.resolue,
      role: role ?? this.role,
      householdId: householdId ?? this.householdId,
      profileId: profileId ?? this.profileId,
      accountStatus: accountStatus ?? this.accountStatus,
      interfaceMode: interfaceMode ?? this.interfaceMode,
      lectureProfil: lectureProfil ?? this.lectureProfil,
      observation: observation ?? this.observation,
      eleveAutonome: eleveAutonome ?? this.eleveAutonome,
      capaciteEleveEnLecture:
          capaciteEleveEnLecture ?? this.capaciteEleveEnLecture,
      mfaRequise: mfaRequise ?? this.mfaRequise,
      doubleVerificationFaite:
          doubleVerificationFaite ?? this.doubleVerificationFaite,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SessionState &&
      other.resolue == resolue &&
      other.role == role &&
      other.householdId == householdId &&
      other.profileId == profileId &&
      other.accountStatus == accountStatus &&
      other.interfaceMode == interfaceMode &&
      other.lectureProfil == lectureProfil &&
      other.observation == observation &&
      other.eleveAutonome == eleveAutonome &&
      other.capaciteEleveEnLecture == capaciteEleveEnLecture &&
      other.mfaRequise == mfaRequise &&
      other.doubleVerificationFaite == doubleVerificationFaite;

  @override
  int get hashCode => Object.hash(
    resolue,
    role,
    householdId,
    profileId,
    accountStatus,
    interfaceMode,
    lectureProfil,
    observation,
    eleveAutonome,
    capaciteEleveEnLecture,
    mfaRequise,
    doubleVerificationFaite,
  );
}

/// Ce qu'une session d'observation porte, et que l'ecran doit dire.
///
/// Volontairement minuscule : une observation n'a pas d'etat propre, elle a un
/// **contexte a annoncer**. Tout ce qui borne reellement l'agent vit en base
/// (ADR-025, migration `0014`).
@immutable
class Observation {
  /// Cree un contexte d'observation.
  const Observation({required this.identiteMasquee, this.jetonExpireLe});

  /// Vrai quand les prenoms sont remplaces par l'identifiant immuable. La
  /// substitution est faite **par les vues**, pas par l'affichage : ce booleen
  /// ne la produit pas, il l'explique.
  final bool identiteMasquee;

  /// Quand le jeton d'observation expire, pour que le bandeau le dise plutot
  /// que de laisser l'agent decouvrir un ecran vide.
  final DateTime? jetonExpireLe;

  @override
  bool operator ==(Object other) =>
      other is Observation &&
      other.identiteMasquee == identiteMasquee &&
      other.jetonExpireLe == jetonExpireLe;

  @override
  int get hashCode => Object.hash(identiteMasquee, jetonExpireLe);
}
