import 'package:flutter/foundation.dart';

import '../../core/video/service_video.dart';
import '../../core/video/video_session_provider.dart';

/// Le role tenu dans la seance, tel que le jeton le nomme.
///
/// **Il ne vient pas de la session, il vient du jeton.** `sessionProvider` porte
/// le role du compte, que le client a lu lui-meme ; celui-ci est signe par le
/// backend et c'est lui que le serveur LiveKit fera respecter. Choisir la vue
/// d'apres le compte donnerait un ecran qui promet des commandes que le jeton
/// refuse.
///
/// Quatre valeurs, et non trois : le catalogue nomme `ELV-03`, `ENS-03` et
/// `CTR-02`, mais `participant_role` connait aussi `guardian_observer`, le
/// tuteur qui presse « Assister » depuis `TUT-01`. Il entre muet et **visible**,
/// la ou le controleur entre invisible.
enum RoleSalle {
  /// L'enseignant. Seul a publier une image sans condition.
  enseignant,

  /// L'eleve. Sa camera depend de la politique de son profil (ADR-009).
  eleve,

  /// Le tuteur qui assiste. Il voit, il entend, il ne publie rien, et
  /// l'enseignant le voit arriver.
  tuteurObservateur,

  /// Le controleur qualite. Invisible, muet, et inscrit au journal (ADR-011).
  controleur,

  /// L'administration en observation incognito (`admin_masked`, D-15).
  ///
  /// Invisible aux participants, jamais invisible a l'audit : la visite est
  /// journalisee comme toutes les autres.
  administrateurIncognito,

  /// L'administration qui rejoint visiblement (`admin_visible`, D-15).
  ///
  /// Micro et camera permis, annonce faite sous un nom institutionnel clair
  /// ("Administration Rewayah").
  administrateurVisible,

  /// SALLE-2-ENTRETIEN (07/11/2026) : le candidat enseignant, dans SA seance
  /// d'entretien (`candidat`, V1). Voix et image, sans canal de donnees ;
  /// le serveur ne l'admet que dans sa seance.
  candidat,

  /// SALLE-2-ENTRETIEN : une personne qui mene l'entretien (`intervieweur`,
  /// V1-a). Voix et image, sans canal de donnees.
  intervieweur,

  /// Un role que cette version de l'application ne connait pas.
  ///
  /// **Le repli est le plus ferme, pas le plus ouvert** : le jour ou la base
  /// gagnera un role de plus, une application non mise a jour donnera une
  /// salle en lecture seule plutot qu'un jeu de commandes devine.
  inconnu;

  /// Lit la valeur de `participant_role` rendue par le backend.
  ///
  /// `admin_masked` et `admin_visible` sont ajoutees par la migration `0031`
  /// (Teaching Core, palier 3) : deux valeurs d'enum de plus que les quatre
  /// d'origine, demandees par Agent G (`TC_CONTRACT_REQUEST_G.md` §1.4 point 6).
  static RoleSalle depuis(String? valeur) => switch (valeur) {
    'teacher' => RoleSalle.enseignant,
    'student' => RoleSalle.eleve,
    'guardian_observer' => RoleSalle.tuteurObservateur,
    'masked_controller' => RoleSalle.controleur,
    'admin_masked' => RoleSalle.administrateurIncognito,
    'admin_visible' => RoleSalle.administrateurVisible,
    'candidat' => RoleSalle.candidat,
    'intervieweur' => RoleSalle.intervieweur,
    _ => RoleSalle.inconnu,
  };
}

/// RA-STAFF (directeur, 14/11/2026) : « toutes les interactions avec l'admin
/// doivent afficher l'icone de l'academie et la designation #Ra_staff dans
/// les vignettes, et partout ou on voit l'admin a travers la salle ».
///
/// Vrai pour le role du jeton d'une personne de la direction qui se montre :
/// l'administration visible (`admin_visible`) et qui mene un entretien
/// (`intervieweur`). L'administration incognito et le controleur ne sont
/// jamais vus des participants : ils ne portent rien. Une seule regle pour
/// toute la salle : les vignettes, la grille, le ruban, les arrivees et la
/// liste des participants passent par [AnnuaireSeance.nommer].
bool estStaff(String? role) => switch (RoleSalle.depuis(role)) {
  RoleSalle.administrateurVisible || RoleSalle.intervieweur => true,
  _ => false,
};

/// Pourquoi la salle n'ouvre pas.
///
/// **Quatre causes, et pas les motifs du backend tels quels.** `MotifRefusSalle`
/// decrit ce que le backend a repondu ; celle-ci decrit ce que l'usager doit
/// faire, ce qui n'est pas la meme liste : un micro absent est une impasse que
/// le backend ne connait pas, et il se repare sur l'appareil.
///
/// Le backend, lui, ne dit jamais pourquoi il refuse l'acces -- ni « seance
/// inconnue », ni « vous n'y etes pas inscrit », ni « trop tot » : un
/// participant qui tente une salle qui n'est pas la sienne n'a pas a l'apprendre.
/// [acces] couvre donc les trois cas d'un seul message, et c'est voulu.
enum CauseImpasse {
  /// Aucun micro utilisable, ou permission refusee. Se repare ici.
  materiel,

  /// La salle n'est pas ouverte a cette personne, a cet instant.
  acces,

  /// La video n'est pas branchee sur ce deploiement. Rien a faire pour
  /// l'usager, et le dire evite qu'il cherche la faute sur son appareil.
  configuration,

  /// Le reseau ou le backend n'a pas repondu. Se reessaye.
  reseau,

  /// SALLE-UX-1216 (16/12/2026, eleve sur iPhone) : Rewayah a rendu l'acces
  /// (le jeton), mais la liaison audio et video de cet appareil n'a pas
  /// abouti. Ce n'est pas une demande perdue : le dire ainsi faisait chercher
  /// la faute au mauvais endroit. Se reessaye.
  lienMedia,

  /// La salle etait ouverte, puis la connexion est perdue pour de bon
  /// (deconnexion definitive, lot salle 3, audit reseau du 25/10/2026). Se
  /// reessaie avec un nouveau jeton, comme « Retourner dans la salle ».
  connexionPerdue,

  /// L'enseignant a fait sortir cet eleve de la salle (30/10/2026). Se
  /// reessaie : le serveur rend un jeton des que l'enseignant l'a readmis.
  retire,

  /// UX-038 : le meme compte a ouvert la salle sur un autre onglet ou
  /// appareil, et le serveur a ferme celle-ci. Se reessaie : « Reessayer »
  /// reprend la salle ici (et la ferme la-bas).
  ouverteAilleurs,

  /// FERMETURE-SALLE (11/11/2026, D-018) : la seance est finie et le serveur
  /// a ferme la salle pour tous. Ne se reessaie pas : la base refuse tout
  /// jeton. Distinct de [retire] (l'enseignant a fait sortir quelqu'un).
  seanceTerminee,

  /// SALLE-SECOND-APPAREIL (23/11/2026) : cet appareil a accepte de ceder la
  /// place a un autre appareil du meme compte. Sortie propre, dite ; « Reessayer »
  /// redemande la permission de l'autre appareil.
  cedeAutreAppareil,

  /// SALLE-SECOND-APPAREIL : l'autre appareil, deja dans la classe, a refuse
  /// l'entree depuis celui-ci.
  passageRefuse,

  /// SALLE-SECOND-APPAREIL : l'autre appareil n'a pas repondu a temps.
  passageSansReponse,

  /// SALLE-SECOND-APPAREIL : la personne a renonce a entrer depuis cet appareil.
  passageAnnule;

  /// Traduit le refus du backend en ce que l'usager peut comprendre.
  static CauseImpasse depuis(MotifRefusSalle motif) => switch (motif) {
    MotifRefusSalle.videoNonConfiguree ||
    MotifRefusSalle.fournisseurIndisponible => CauseImpasse.configuration,
    MotifRefusSalle.acces => CauseImpasse.acces,
    MotifRefusSalle.reseau => CauseImpasse.reseau,
    MotifRefusSalle.passageRefuse => CauseImpasse.passageRefuse,
    MotifRefusSalle.passageSansReponse => CauseImpasse.passageSansReponse,
    MotifRefusSalle.passageAnnule => CauseImpasse.passageAnnule,
  };

  /// Vrai quand reessayer a un sens. Un refus d'acces n'en a pas : l'heure
  /// n'aura pas change, et un bouton qui echoue deux fois use la confiance.
  bool get seReessaye =>
      this == materiel ||
      this == reseau ||
      this == lienMedia ||
      this == connexionPerdue ||
      this == retire ||
      this == ouverteAilleurs ||
      this == cedeAutreAppareil ||
      this == passageRefuse ||
      this == passageSansReponse ||
      this == passageAnnule;
}

/// Ou en est l'entree en salle.
///
/// Les trois premieres phases sont des attentes, et elles se disent chacune par
/// **un mot different** : « Verification de votre micro » et « Connexion au
/// cours » n'echouent pas pour les memes raisons, donc ne se corrigent pas de la
/// meme facon. Un unique « Chargement... » obligerait a deviner.
enum PhaseSalle {
  /// Le materiel est en cours d'inspection (pre-vol).
  materiel,

  /// Le jeton d'entree est demande au backend.
  ouverture,

  /// La connexion au serveur temps reel est en cours.
  connexion,

  /// En salle, lien sain.
  enSalle,

  /// En salle, lien degrade. **La seance continue** : c'est un avertissement,
  /// pas une coupure, et il se dit par un mot -- jamais par la seule couleur
  /// d'une pastille (invariant J7).
  instable,

  /// Le lien est perdu, le SDK retablit la connexion. **Ce n'est pas une
  /// absence** : la seance continue, l'ecran ne se demonte pas.
  reconnexion,

  /// En salle, apres une coupure qui vient d'etre refermee.
  ///
  /// Une phase a elle seule, et non un retour silencieux a [enSalle] : quelqu'un
  /// qui a vu l'ecran annoncer une reconnexion a besoin de lire qu'elle a
  /// abouti. Sans mot de fin, il reste a se demander si le cours l'entend.
  retabli,

  /// Une impasse, avec sa cause. C'est le seul etat qui offre une sortie.
  refus,
}

/// Ce que la salle montre, a un instant donne.
///
/// **Fonction pure, comme `deciderRedirection` et `etatAccueilEleve`** : les
/// quatre roles, les six phases et les quatre refus se verifient sans monter
/// d'ecran, sans reseau et sans SDK. C'est la seule maniere de tester une salle
/// dont la connexion reelle n'est pas encore prouvable.
@immutable
class VueSalle {
  const VueSalle._({
    required this.phase,
    required this.cause,
    required this.role,
    required this.peutParler,
    required this.peutMontrer,
    required this.peutPresenter,
    required this.invisible,
    required this.moi,
    required this.dominant,
    required this.autres,
    required this.qualite,
    this.peutModerer = false,
    this.microEnAttente = false,
  });

  /// Calcule la vue a partir de tout ce que l'ecran observe.
  factory VueSalle.depuis({
    required bool materielPret,
    required AccesSalle? acces,
    required EtatSalle etatMoteur,
    required List<ParticipantSalle> participants,
    required QualiteLien qualite,
    CauseImpasse? impasse,
  }) {
    final RoleSalle role = RoleSalle.depuis(acces?.role);
    final CapacitesSalle? capacites = acces?.capacites;
    final bool invisible = capacites?.invisible ?? false;

    // L'ordre des tests est l'ordre de la verite : une impasse connue passe
    // devant tout le reste, y compris devant un moteur qui se croirait
    // connecte.
    final PhaseSalle phase;
    if (impasse != null) {
      phase = PhaseSalle.refus;
    } else if (!materielPret) {
      phase = PhaseSalle.materiel;
    } else if (acces == null) {
      phase = PhaseSalle.ouverture;
    } else {
      phase = switch (etatMoteur) {
        EtatSalle.connecte => PhaseSalle.enSalle,
        EtatSalle.instable => PhaseSalle.instable,
        EtatSalle.reconnexion => PhaseSalle.reconnexion,
        EtatSalle.retabli => PhaseSalle.retabli,
        EtatSalle.echec || EtatSalle.retire => PhaseSalle.refus,
        EtatSalle.absent || EtatSalle.connexion => PhaseSalle.connexion,
      };
    }

    // **Le controleur ne figure pas dans sa propre liste.** LiveKit le cache
    // des autres ; il ne se cache pas de lui-meme. Sans ce retrait, son ecran
    // afficherait trois personnes la ou l'enseignant en voit deux, et la
    // verification visuelle de l'invisibilite -- « il voit exactement ce que
    // voit l'enseignant » -- ne voudrait plus rien dire.
    final ParticipantSalle? moi = invisible ? null : _local(participants);
    final List<ParticipantSalle> distants = participants
        .where((ParticipantSalle p) => !p.estLocal)
        .toList();

    final ParticipantSalle? dominant = _dominant(distants, role);

    return VueSalle._(
      phase: phase,
      // Un moteur qui echoue sans cause nommee est un echec de lien : c'est la
      // seule cause qui explique un silence, et la seule qui se reessaye.
      cause: impasse ?? CauseImpasse.reseau,
      role: role,
      peutParler: capacites?.peutPublier ?? false,
      peutMontrer: capacites?.peutPublierVideo ?? false,
      peutPresenter: capacites?.peutPublierDonnees ?? false,
      peutModerer: capacites?.peutModerer ?? false,
      microEnAttente: acces?.publicationDifferee ?? false,
      invisible: invisible,
      moi: moi,
      dominant: dominant,
      autres: distants
          .where((ParticipantSalle p) => p.identite != dominant?.identite)
          .toList(),
      qualite: qualite,
    );
  }

  /// Soi-meme dans la liste publiee par le moteur.
  static ParticipantSalle? _local(List<ParticipantSalle> participants) {
    for (final ParticipantSalle candidat in participants) {
      if (candidat.estLocal) {
        return candidat;
      }
    }
    return null;
  }

  /// Qui vient en premier.
  ///
  /// Pour l'eleve, c'est l'enseignant : la fiche produit l'ecrit, et l'ADR-001
  /// en donne la raison pedagogique -- les makharij se lisent sur une bouche.
  /// Pour l'enseignant, c'est l'eleve, pour la meme raison, en sens inverse.
  /// Pour qui observe, l'enseignant d'abord, faute de quoi le premier venu.
  ///
  /// Depuis le pivot groupes, « en premier » ne veut plus dire « en grand » :
  /// avec cinq eleves, la scene est une galerie et personne n'occupe seul le
  /// cadre. Ce que ce choix decide est donc l'**ordre de lecture**, ce qui
  /// revient au meme a deux et reste juste a six.
  static ParticipantSalle? _dominant(
    List<ParticipantSalle> distants,
    RoleSalle moi,
  ) {
    if (distants.isEmpty) {
      return null;
    }
    final String recherche = moi == RoleSalle.enseignant
        ? 'student'
        : 'teacher';
    for (final ParticipantSalle candidat in distants) {
      if (candidat.role == recherche) {
        return candidat;
      }
    }
    return distants.first;
  }

  /// Ou en est l'entree.
  final PhaseSalle phase;

  /// La cause de l'impasse. Ne vaut que quand [phase] est [PhaseSalle.refus] ;
  /// le defaut est le reseau, la cause la plus probable d'un echec muet.
  final CauseImpasse cause;

  /// Le role tenu, tel que le jeton le nomme.
  final RoleSalle role;

  /// Le jeton autorise la voix. Faux pour un observateur et un controleur.
  final bool peutParler;

  /// Le jeton autorise l'image. Faux pour un eleve dont la politique camera
  /// l'interdit, ce qui est le defaut d'un mineur.
  final bool peutMontrer;

  /// MICRO-AVANT-ENSEIGNANT (directeur, 11/11/2026) : le serveur garde ferme
  /// le droit de publier de cet eleve tant que son enseignant n'est pas dans
  /// la salle (`AccesSalle.publicationDifferee`). Le bouton du micro n'est
  /// pas rendu ([peutParler] est faux) ; une phrase dit pourquoi.
  final bool microEnAttente;

  /// Le jeton autorise la diffusion du contenu presente (`can_publish_data`).
  ///
  /// Reserve a l'enseignant : c'est lui qui presente le Coran. Un enseignant
  /// sans ce droit ne doit voir AUCUNE commande de presentation, plutot qu'un
  /// bouton que le moteur refuserait en silence -- l'invariant J7 vaut ici comme
  /// ailleurs : un etat ne se dit jamais par l'absence de reaction.
  ///
  /// C'est la premiere consommation de `CapacitesSalle.peutPublierDonnees` du
  /// depot : la capacite existait cote jeton depuis le lot N2, sans lecteur.
  /// Elle est derivee en booleen plutot que d'ouvrir l'`AccesSalle` -- donc le
  /// jeton signe -- a toutes les features (`CONTRACT_REQUEST_B` §1).
  final bool peutPresenter;

  /// Salle en groupe (30/10/2026) : couper le micro ou la camera d'un eleve,
  /// le faire sortir, le readmettre (`can_moderate` du jeton).
  final bool peutModerer;

  /// Personne ne voit ce participant, et il ne se voit pas lui-meme.
  final bool invisible;

  /// Sa propre vignette. Nulle quand on est invisible.
  final ParticipantSalle? moi;

  /// Qui occupe le grand cadre.
  final ParticipantSalle? dominant;

  /// Les autres participants distants, hors le dominant.
  final List<ParticipantSalle> autres;

  /// La qualite du lien local, telle que le SDK la rapporte.
  final QualiteLien qualite;

  /// Vrai quand on est le seul dans la salle.
  bool get seulEnSalle => dominant == null && autres.isEmpty;

  /// Vrai des que l'entree a abouti, quel que soit l'etat du lien.
  ///
  /// Les quatre phases qui suivent l'entree -- en salle, instable, reconnexion,
  /// retabli -- ont une chose en commun : **la seance continue.** Les commandes
  /// restent actives, l'ecran ne se demonte pas, le bandeau reste la. Reunir ce
  /// fait ici plutot que dans chaque widget evite qu'une cinquieme phase n'en
  /// oublie une au passage.
  bool get dansLaSalle =>
      phase == PhaseSalle.enSalle ||
      phase == PhaseSalle.instable ||
      phase == PhaseSalle.reconnexion ||
      phase == PhaseSalle.retabli;

  /// La liste des participants est-elle montree a ce role ?
  ///
  /// L'enseignant en a besoin pour savoir qui est la -- et depuis le pivot du
  /// 19 septembre 2026, ce sont cinq ou six enfants, pas un seul. Le controleur
  /// l'a comme **test de sa propre invisibilite** : il doit y lire exactement ce
  /// que l'enseignant y lit.
  ///
  /// L'eleve ne la voit pas. **L'ancien motif -- « une seance est plafonnee a
  /// deux participants (ADR-004) » -- est invalide depuis le pivot groupes.**
  /// La decision de l'operateur est prise (directeur, 12/11/2026, CAMARADES,
  /// journal D-040) : chaque eleve voit ses camarades dans la grille, par
  /// leur photo et leur prenom (la video seulement de celui qui recite,
  /// `videoMontree`) ; il n'a pas pour autant de liste ni de panneau des
  /// eleves (Q2 du 26/10, non) : un enfant en Interface guidee n'a droit
  /// qu'a deux commandes, et la liste reste l'outil de qui conduit.
  bool get voitLesParticipants =>
      role == RoleSalle.enseignant ||
      role == RoleSalle.controleur ||
      // SALLE-2-ENTRETIEN : qui mene l'entretien voit qui est la.
      role == RoleSalle.intervieweur;

  /// TB-11a (plan V2 §5, UX-21) : ce role suit la presentation de
  /// l'enseignant (support, page, affichage, notes) **en lecture seule**. Le
  /// tuteur observateur et le controleur la voient ; aucune commande
  /// d'ecriture, de page ou de rangement ne leur est rendue : leurs
  /// commandes et leurs notices restent celles de leur role.
  bool get suitLaPresentationEnLecture =>
      role == RoleSalle.tuteurObservateur || role == RoleSalle.controleur;

  /// La liste des participants, dans l'ordre ou elle se lit.
  ///
  /// **Soi-meme en premier quand on est visible, et absent sinon.** C'est ce qui
  /// fait tenir le test visuel de l'ADR-011 : l'enseignant y lit deux lignes,
  /// lui et son eleve ; le controleur y lit les deux memes personnes, sans
  /// s'y trouver. Les deux ecrans montrent donc exactement la meme salle.
  List<ParticipantSalle> get participantsListes => <ParticipantSalle>[
    if (moi case final ParticipantSalle local) local,
    if (dominant case final ParticipantSalle grand) grand,
    ...autres,
  ];

  /// Le lien merite-t-il d'etre dit en clair ?
  ///
  /// Seules les deux valeurs basses se disent. Annoncer « connexion
  /// excellente » pendant un cours n'apporte rien et occuperait la place que
  /// le Coran prendra.
  bool get lienADire =>
      qualite == QualiteLien.mediocre || qualite == QualiteLien.perdue;
}
