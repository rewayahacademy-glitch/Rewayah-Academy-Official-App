import '../domain/enums.dart';
import '../finance/montant.dart';
import 'routes_gestion_eleves.dart';

/// Les chemins de l'application.
///
/// **Une seule arborescence, pour toutes les plateformes et pour les deux modes
/// d'interface.** Le mode enfant ne cree pas de routes distinctes : il change ce
/// qu'un meme ecran affiche. Deux arborescences dupliquees finissent toujours
/// par diverger silencieusement
/// (`docs/archive/2026-09-pre-remise-a-plat/architecture/etape-2-core-flutter.md` section 3).
abstract final class Routes {
  /// Racine. Redirige selon le role.
  static const String racine = '/';

  /// Connexion. Google ou courriel.
  static const String connexion = '/connexion';

  /// Connexion de l'eleve : un code d'appairage, puis le choix de profil.
  ///
  /// Sous-arbre de la connexion, donc public : l'appareil d'un enfant qui
  /// arrive avec un code n'a par construction aucune session.
  static const String connexionEleve = '/connexion/eleve';

  /// Le scanner du QR d'appairage, sur l'appareil de l'eleve. Public comme
  /// tout le sous-arbre de la connexion (contrainte R3) ; le code lu ne passe
  /// jamais par l'URL (R7).
  static const String connexionEleveScanner = '/connexion/eleve/scanner';

  /// La saisie du code d'appairage, retour du scanner compris.
  static const String connexionEleveCode = '/connexion/eleve/code';

  /// La recuperation d'acces : un nouveau lien, jamais un mot de passe.
  static const String connexionRecuperation = '/connexion/recuperation';

  /// L'ancienne presentation avant connexion, supprimee le 17/10 : l'adresse
  /// reste publique et mene a la connexion (signets, PWA installees).
  static const String bienvenue = '/bienvenue';

  /// Admission, lot B (29/10/2026) : le questionnaire d'inscription, une
  /// question par ecran, **avant** le compte (fiche onboarding du 29/10).
  /// Public, et ouvert aussi a la porte `inscription` (« Ajouter un autre
  /// profil eleve » depuis le recapitulatif). L'ecran courant est le
  /// parametre `etape`.
  static const String commencer = '/commencer';

  /// Inscription : le compte existe, le profil reste a creer.
  ///
  /// Atteignable uniquement depuis [PorteAcces.inscription], donc avec une
  /// session valide et aucune ligne `profiles`. Un compte deja profile ne peut
  /// pas y revenir.
  static const String inscription = '/inscription';

  /// Les quatre etapes de l'inscription, sous le sous-arbre de la porte
  /// `inscription` (contrainte R4 : aucun prefixe `/onboarding`).
  static const String inscriptionUsage = '/inscription/usage';

  /// Identite.
  static const String inscriptionIdentite = '/inscription/identite';

  /// Genre.
  static const String inscriptionGenre = '/inscription/genre';

  /// CAND-04 : le telephone du candidat enseignant (indicatif choisi dans la
  /// liste des pays, numero saisi), entre le genre et le recapitulatif. Cette
  /// etape n'existe que pour l'usage enseignant, avec ou sans code ; elle est
  /// sous la porte `inscription` comme les autres.
  static const String inscriptionTelephone = '/inscription/telephone';

  /// RECRUT-ECRANS : le code d'invitation du candidat enseignant, sous la
  /// porte `inscription`. Le parametre `code` d'un lien d'invitation est
  /// verifie des l'ouverture.
  static const String inscriptionInvitation = '/inscription/invitation';

  /// Lot F2 : le code d'invitation du candidat comptable (BF1-03), sous la
  /// meme porte. Le parametre `code` d'un lien est verifie des l'ouverture.
  static const String inscriptionInvitationComptable =
      '/inscription/invitation-comptable';

  /// L'inscription d'un associe invite : le code recu de la direction, puis le
  /// prenom, le nom et le genre. Sous la meme porte `inscription` ; le
  /// parametre `code` d'un lien est verifie des l'ouverture.
  static const String inscriptionAssocie = '/inscription/associe';

  /// Recapitulatif, avant la creation du profil.
  static const String inscriptionRecapitulatif = '/inscription/recapitulatif';

  /// Portail d'attente : dossier en verification, refuse, ou compte suspendu.
  static const String attente = '/attente';

  /// Lot E6 (decision du directeur du 17/10/2026) : la page unique des
  /// accords. Tous les textes que le role doit accepter, l'un sous l'autre,
  /// chacun avec sa case, et un seul bouton « Suivant », inactif tant qu'une
  /// case manque.
  static const String attenteAccords = '/attente/accords';

  /// Les messages du candidat avec la direction (MESSAGES-CANDIDAT, CAND-Q06),
  /// sous `/attente` : ouvert au compte en attente. `/attente/messages/:filId`
  /// ouvre un fil.
  static const String attenteMessages = '/attente/messages';

  /// Ancienne adresse de la carte a accuser une fois : elle mene desormais a
  /// [attenteAccords], qui porte ce texte avec sa case.
  static const String attenteAccuse = '/attente/accuse';

  /// Ancienne adresse du contrat propre au role : elle mene desormais a
  /// [attenteAccords] (parametre `pour` conserve).
  static const String attenteContrat = '/attente/contrat';

  /// Depot de la piece d'identite.
  static const String attentePiece = '/attente/piece';

  /// CAND-01 : le questionnaire de la Salle d'examen, en parcours d'accueil
  /// (presentation, une question par ecran, recapitulatif, envoi). Sous
  /// `/attente`, ouvert au compte en attente ; sans candidature pour le
  /// compte, la page revient au portail.
  static const String attenteCandidature = '/attente/candidature';

  /// CADRE-ECRAN (07/11/2026) : le cadre religieux et pedagogique du candidat
  /// enseignant, lu sur le serveur et accepte ici. Sous `/attente`, ouvert au
  /// compte en attente ; il remplace le renvoi vers [attenteAccords], qui ne
  /// presente pas le cadre (on y tournait en rond).
  static const String attenteCadre = '/attente/cadre';

  /// CAND-06 : la carte a partager, « Aidez une personne a apprendre la parole d'Allah. »
  /// (envoyer l'offre a un proche, facultatif et sans effet sur la
  /// candidature). Sous `/attente`,
  /// ouvert au compte en attente ; sans candidature en cours pour le compte, la
  /// page revient au portail.
  static const String attentePartage = '/attente/partage';

  /// CAND-07 : « Vos autres talents », le parcours facultatif de la salle
  /// d'attente, apres l'envoi de la candidature (competences precises, niveau,
  /// disponibilite, accord d'etre contacte pour une mission). Sous `/attente`,
  /// ouvert au compte en attente ; sans candidature pour le compte, la page
  /// revient au portail.
  static const String attenteTalents = '/attente/talents';

  /// SALLE-2-ENTRETIEN (07/11/2026) : « Faisons connaissance », l'entretien
  /// du candidat (moments ouverts, reservation, date, « Rejoindre
  /// l'entretien »). Sous `/attente`, ouvert au compte en attente.
  static const String attenteEntretien = '/attente/entretien';

  // --- Eleve, meme arborescence en mode enfant et en mode standard --------

  /// Accueil eleve.
  static const String eleve = '/eleve';

  /// ESPACE-APPRENDRE (lot 5, 12/11/2026) : « Apprendre », l'espace de tout
  /// l'apprentissage, a trois onglets (Bibliotheque, Programme, Mon livret).
  /// Premiere route de la branche Apprendre : la destination de la barre pour
  /// l'eleve adulte et pour le mineur. L'onglet ouvert se choisit par
  /// `?onglet=bibliotheque|programme|livret` (Bibliotheque par defaut).
  static const String eleveApprendre = '/eleve/apprendre';

  /// Le Coran : le lecteur existant, qui s'ouvre depuis la carte « Coran » de
  /// la Bibliotheque (`eleveApprendre`). L'adresse continue de fonctionner.
  static const String eleveCoran = '/eleve/coran';

  /// Suivi et historique de l'eleve.
  static const String eleveSuivi = '/eleve/suivi';

  /// CALENDRIER-ET-PAUSES (12/11/2026) : l'eleve adulte demande une pause d'un
  /// mois, pour lui-meme. Jamais l'enfant.
  static const String elevePause = '/eleve/suivi/pause';

  /// Les notifications de l'eleve adulte (lot B2, 29/10/2026), la meme page
  /// que les autres roles. L'eleve mineur n'en a pas (reponse Q5 du
  /// directeur du 04/10, maintenue le 29/10) : son adresse le ramene a
  /// l'accueil.
  static const String eleveNotifications = '/eleve/notifications';

  // --- DASH-MA-PROD : l'aide de l'eleve -------------------------------------
  //
  // Bloc separe : une autre etape ajoute aussi une route dans ce fichier.

  /// L'aide de l'eleve (« Besoin d'aide ? », dernier bloc de chaque ecran
  /// du Mode Accessibilite, MA14). Sous le prefixe de l'eleve : la garde de
  /// role s'y applique sans rien ajouter.
  static const String eleveAide = '/eleve/aide';

  // --- DASH-EA-PROD : Accueil de l'eleve adulte (bloc propre a l'etape) ----
  //
  // Sous le prefixe `/eleve` : l'eleve adulte est un compte tuteur
  // (`AppRole.guardian`) dont le serveur sert la capacite « eleve autonome »
  // (`SessionState.eleveAutonome`, C-24) ; la redirection le laisse entrer
  // sur ce seul sous-arbre (EA-ROLE-1). Atteint par `/eleve` quand la
  // capacite « accueil adulte » est servie
  // (`capaciteAccueilAdulteProvider`), jamais d'apres le role. Sans source
  // serveur avant BR-1 (EA-BR-04) : la page dit « indisponible ».

  /// L'Accueil de l'eleve adulte (EA-2, DASH_STRATEGIE.md §3.7).
  static const String eleveAdulte = '/eleve/adulte';

  /// ADULTE-FICHE (14/12/2026) : son propre parcours (« Personnaliser le
  /// parcours », puis « Choisir un creneau »), dans l'arbre `/eleve` ouvert aux
  /// deux comptes de l'eleve adulte (role `student`, et titulaire `guardian`
  /// eleve autonome). La MEME page que [parcoursPour] : jamais une copie.
  static const String eleveAdulteParcours = '/eleve/adulte/parcours';

  /// NAV-FAMILLE-ENSEIGNANT (11/12/2026) : l'espace de l'eleve ouvert depuis
  /// l'Accueil famille, qui porte son origine (`retour`, lu par
  /// `cheminRetourValide`) : son retour y ramene.
  static const String espaceEleveDepuisFamille =
      '$eleveAdulte?retour=%2Ftuteur';

  /// Le retour volontaire de l'espace de l'eleve vers l'Accueil famille : le
  /// parametre `retour` dit a la redirection que ce n'est pas un
  /// atterrissage (sinon elle renverrait a l'espace de l'eleve).
  static const String familleDepuisEspaceEleve =
      '$tuteurAccueil?retour=%2Feleve%2Fadulte';

  /// Ma classe de l'eleve adulte (E1, branche Apprendre) : la Classe ou le
  /// ramene « Retour a la Classe » de la salle quand il y est entre depuis son
  /// espace (H19-F, S1-04). Meme adresse que `RoutesN2.eleveAdulteClasse`.
  static const String eleveAdulteClasse = '$eleveAdulte/classe';

  /// L'historique de ses seances passees, « Voir tout » des dernieres
  /// seances de l'Accueil adulte (D6).
  static const String eleveAdulteSeances = '/eleve/adulte/seances';

  /// Le suivi de ses demandes de creneau (BACK-FRONT-SUIVI-1) : l'eleve
  /// adulte autonome voit lui-meme sa frise.
  static const String eleveAdulteDemandes = '/eleve/adulte/demandes';

  /// La frise d'une de ses demandes.
  static String eleveAdulteDemande(String demandeId) =>
      '$eleveAdulteDemandes/$demandeId';

  /// Ses finances (FI-9b, guide Finance V4 section 4 « Eleve adulte » ; lot F1) :
  /// le solde, la periode financee et la mensualite de son seul profil.
  /// Ouverte au seul compte « eleve autonome » (C-24), jamais d'apres le role.
  static const String eleveFinances = '/eleve/finances';

  /// L'historique des mouvements de son seul profil.
  static const String eleveFinancesMouvements = '$eleveFinances/mouvements';

  /// « Nos prix, en toute transparence » (TRANSPARENCE, 30/10/2026), depuis
  /// ses finances.
  static const String eleveFinancesPrix = '$eleveFinances/prix';

  /// H19-F (S1-02) : la recharge de l'eleve adulte, dans SON espace. La meme
  /// page que [tuteurFoyerRecharge] (`RechargeFoyerPage`), jamais une copie :
  /// seule l'adresse, et donc la barre, le retour et la fin, restent ceux de
  /// l'eleve : l'abandon et la fin le ramenent a ses finances.
  static const String eleveFinancesRecharge = '$eleveFinances/recharge';

  /// Le resultat d'une recharge payee depuis l'espace de l'eleve adulte.
  static const String eleveFinancesRechargeResultat =
      '$eleveFinancesRecharge/result';

  // --- fin du bloc DASH-EA-PROD ---------------------------------------------

  // --- Tuteur -------------------------------------------------------------

  /// Accueil famille : l'etat en direct de chaque enfant.
  ///
  /// **Seule route ajoutee a l'etape 4 hors de `ADM-06`**, et elle repare un
  /// manque de l'etape 2 : `TUT-01` etait le tableau de bord du tuteur dans
  /// toutes les specs, et aucun chemin ne menait a lui. La racine du role
  /// tombait donc sur `TUT-02`, l'ecran de gestion des appareils, c'est-a-dire
  /// sur un ecran d'administration du foyer plutot que sur son suivi.
  static const String tuteurAccueil = '/tuteur';

  /// Alias de l'Accueil (arbre du mandat) : redirige vers [tuteurAccueil].
  ///
  /// **La racine reste `/tuteur`** : `prefixePour(guardian)` en depend, et
  /// changer sa valeur reduirait le prefixe de garde de tout `/tuteur/*`
  /// (contrainte R2).
  static const String tuteurAccueilAlias = '/tuteur/accueil';

  /// IMM-ACCUEIL-FRONT : l'accueil d'une famille deja inscrite, montre une
  /// fois apres la reprise de sa pre-inscription (mot personnel de la
  /// direction, profils eleves importes a ajouter). Page de l'Accueil.
  static const String tuteurInscriptionReprise = '/tuteur/inscription-reprise';

  /// Le Foyer du tuteur : branche cachee de la barre, rangee dans Compte
  /// (ONGLETS-FAMILLE).
  static const String tuteurFoyer = '/tuteur/foyer';

  /// L'ajout d'un profil eleve, depuis l'Accueil, le Foyer ou le Compte.
  ///
  /// Le chemin est `/tuteur/foyer/ajouter` depuis le 24/09/2026 : l'ancien
  /// `ajouter-enfant` portait une regle devenue fausse (un profil eleve peut
  /// etre celui d'un adulte), et redirige ici. Le nom de la constante est
  /// garde pour ses appelants.
  static const String tuteurAjouterEnfant = '/tuteur/foyer/ajouter';

  /// L'ancien chemin d'ajout, garde en redirection vers [tuteurAjouterEnfant].
  static const String tuteurAjouterEnfantAncien =
      '/tuteur/foyer/ajouter-enfant';

  /// L'ajout du profil eleve du titulaire lui-meme (`?pour=moi`, parametre
  /// non sensible) : ecran d'indisponibilite du lot B tant que DB-FOY-01
  /// manque.
  static const String tuteurAjouterPourMoi = '$tuteurAjouterEnfant?pour=moi';

  /// Les appareils du foyer (ecran `AppareilsPage`), sur un chemin statique
  /// declare avant `:eleveId` (contrainte R5).
  static const String tuteurFoyerAppareils = '/tuteur/foyer/appareils';

  /// La recharge d'un ou plusieurs profils (guide Finance V4 §4, FI-4), sur
  /// un chemin statique declare avant `:eleveId` (contrainte R5). Un seul
  /// moteur de recharge (`RechargeFoyerPage`).
  static const String tuteurFoyerRecharge = '/tuteur/foyer/recharge';

  /// « Nos prix, en toute transparence » (TRANSPARENCE, 30/10/2026) : la
  /// repartition de chaque paiement en pourcentages, depuis le Foyer.
  static const String tuteurFoyerPrix = '/tuteur/foyer/prix';

  /// La recharge avec [profils] deja coches (`?profils=a,b`). [eleve] : la
  /// recharge de l'espace de l'eleve adulte ([eleveFinancesRecharge],
  /// H19-F, S1-02).
  static String rechargePour(Iterable<String> profils, {bool eleve = false}) =>
      Uri(
        path: eleve ? eleveFinancesRecharge : tuteurFoyerRecharge,
        queryParameters: <String, String>{'profils': profils.join(',')},
      ).toString();

  /// La recharge ouverte depuis Compte > Paiements (`?depuis=compte`) :
  /// l'abandon y ramene, jamais au Foyer (revue FI-7).
  static final String rechargeDepuisCompte = Uri(
    path: tuteurFoyerRecharge,
    queryParameters: <String, String>{'depuis': origineCompte},
  ).toString();

  /// La valeur de `?depuis=` d'une recharge ouverte depuis le Compte.
  static const String origineCompte = 'compte';

  /// H19-G (famille S2-08) : [adresse] avec la page d'ou l'on part
  /// (`retour=`), quand elle est connue. La recharge et son resultat y
  /// ramenent, meme apres le passage chez le prestataire de paiement.
  static String avecRetour(String adresse, String? retour) {
    if (retour == null || retour.isEmpty) return adresse;
    final Uri u = Uri.parse(adresse);
    return u
        .replace(
          queryParameters: <String, String>{
            ...u.queryParameters,
            'retour': retour,
          },
        )
        .toString();
  }

  /// La recharge reprise apres un echec (FI-8, guide §5.4 : « ne pas perdre
  /// la selection ») : les profils coches et le montant de chacun
  /// (`?profils=a,b&montants=a:1000:USD,b:4000:USD`). Le montant n'est
  /// qu'un rappel : l'ecran ne le retient que s'il fait partie des montants
  /// que la source propose. [commande] : la commande d'ou l'on reprend
  /// (`&reprise=`), pour qu'une reprise ouvre toujours une recharge neuve.
  /// La recharge est une seule page (R3-01) : le recapitulatif et le moyen
  /// de paiement s'y lisent des que la selection rappelee est complete.
  /// [eleve] : comme [rechargePour] (H19-F, S1-02).
  static String rechargeReprise(
    Map<String, Montant> montants, {
    String? commande,
    bool eleve = false,
  }) => Uri(
    path: eleve ? eleveFinancesRecharge : tuteurFoyerRecharge,
    queryParameters: <String, String>{
      'profils': montants.keys.join(','),
      'montants': <String>[
        for (final MapEntry<String, Montant> e in montants.entries)
          '${e.key}:${e.value.mineur}:${e.value.devise}',
      ].join(','),
      if (commande != null && commande.isNotEmpty) 'reprise': commande,
    },
  ).toString();

  /// Relit `?montants=` ([rechargeReprise]) ; une entree illisible est
  /// ignoree, jamais devinee.
  static Map<String, Montant> montantsDe(String? brut) => <String, Montant>{
    for (final String entree in (brut ?? '').split(','))
      if (entree.split(':')
          case [final String id, final String mineur, final String devise]
          when id.isNotEmpty && devise.isNotEmpty)
        if (int.tryParse(mineur) case final int m) id: Montant(m, devise),
  };

  /// Le resultat d'une recharge (FI-8, guide §1.6 et §5.4) : l'etat de la
  /// commande tel que la source le rend, sur un chemin statique declare sous
  /// la recharge, avant `:eleveId` (contrainte R5).
  static const String tuteurFoyerRechargeResultat =
      '$tuteurFoyerRecharge/result';

  /// Le resultat de la commande [commandeId] (`?commande=`) : une adresse
  /// rouverte relit l'etat, elle ne rejoue jamais le paiement. [recharge] :
  /// les parametres de la recharge qui a paye, gardes dans l'adresse pour
  /// que la recharge sous le resultat reste la meme page (sa commande, son
  /// « Suivre le paiement »), y compris au retour du navigateur.
  /// [eleve] : le resultat dans l'espace de l'eleve adulte (H19-F, S1-02).
  static String resultatRechargePour(
    String commandeId, {
    Map<String, String> recharge = const <String, String>{},
    bool eleve = false,
  }) => Uri(
    path: eleve ? eleveFinancesRechargeResultat : tuteurFoyerRechargeResultat,
    queryParameters: <String, String>{
      for (final MapEntry<String, String> e in recharge.entries)
        if (!_horsIdentite.contains(e.key)) e.key: e.value,
      'commande': commandeId,
    },
  ).toString();

  /// L'identite d'une recharge, lue de son adresse ou de celle de son
  /// resultat : tous les parametres sauf `commande` et `etape`, tries. La
  /// meme identite garde la meme page (et sa commande) ; une autre en ouvre
  /// une neuve.
  static String identiteRecharge(Map<String, String> parametres) => (<String>[
    for (final MapEntry<String, String> e in parametres.entries)
      if (!_horsIdentite.contains(e.key)) '${e.key}=${e.value}',
  ]..sort()).join('&');

  /// Les parametres qui ne font pas l'identite d'une recharge.
  static const Set<String> _horsIdentite = <String>{'commande', 'etape'};

  /// La fiche d'un profil eleve du foyer.
  static String ficheElevePour(String eleveId) => '$tuteurFoyer/$eleveId';

  /// Une sous-page de la fiche : `informations`, `inscription`, `interface`,
  /// `camera`, `acces`, `finances`, `mouvements`, `appareils` ou `carte`.
  static String ficheEleveSousPage(String eleveId, String segment) =>
      '${ficheElevePour(eleveId)}/$segment';

  /// Les segments des sous-pages de la fiche, dans l'ordre de la fiche.
  static const List<String> segmentsFicheEleve = <String>[
    'informations',
    'inscription',
    'interface',
    'couleur',
    'camera',
    'acces',
    'finances',
    'mouvements',
    'appareils',
    'carte',
  ];

  /// Appairage d'un appareil pour un eleve donne.
  ///
  /// L'identifiant est dans le chemin et non dans `extra` : contrairement a la
  /// salle, cet ecran n'a rien d'ephemere et doit survivre a un rechargement.
  static const String tuteurAppairer = '/tuteur/foyer/appairer';

  /// Le chemin d'appairage d'un eleve.
  static String appairerPour(String eleveId) => '$tuteurAppairer/$eleveId';

  /// Racine du parcours de personnalisation et de choix d'horaire.
  ///
  /// Sous le prefixe `/tuteur` et non sous `/attente` : le parcours se traverse
  /// avec un dossier valide, et il se reprend -- une famille revient changer
  /// d'horaire longtemps apres son inscription. `deciderRedirection` renvoie
  /// chez lui tout chemin hors prefixe de role ; une page posee a `/parcours`
  /// aurait ete refusee au tuteur par sa propre garde.
  static const String tuteurParcours = '/tuteur/parcours';

  /// Le parcours d'un apprenant donne.
  ///
  /// L'identifiant est dans le chemin et non dans `extra` : cet ecran n'a rien
  /// d'ephemere et doit survivre a un rechargement, comme l'appairage.
  static String parcoursPour(String eleveId) => '$tuteurParcours/$eleveId';

  /// Reglages par enfant.
  static const String tuteurReglages = '/tuteur/reglages';

  /// L'Historique du tuteur (destination « Historique ») : l'identifiant
  /// `suivi` est garde, avec ses tests et son ecran (mapping des routes,
  /// section 2).
  static const String tuteurSuivi = '/tuteur/suivi';

  /// Le segment Observations de l'Historique.
  static const String tuteurSuiviObservations = '/tuteur/suivi/observations';

  /// CALENDRIER-ET-PAUSES (12/11/2026) : le tuteur demande une pause d'un mois
  /// pour l'enfant [eleveId].
  static String tuteurPause(String eleveId) => Uri(
    path: '$tuteurSuivi/pause',
    queryParameters: <String, String>{'eleve': eleveId},
  ).toString();

  /// Alias de l'Historique (arbre du mandat) : redirige vers [tuteurSuivi].
  static const String tuteurHistoriqueAlias = '/tuteur/historique';

  /// Racine du detail des seances, deuxieme racine de la branche Historique.
  static const String tuteurSeances = '/tuteur/seances';

  /// Le detail d'une seance passee.
  static String seancePour(String seanceId) => '$tuteurSeances/$seanceId';

  /// Le detail des visites d'observation d'une seance, pour un eleve donne.
  static String observationsSeancePour(String seanceId, {String? eleveId}) =>
      Uri(
        path: '${seancePour(seanceId)}/observations',
        queryParameters: eleveId == null
            ? null
            : <String, String>{'eleve': eleveId},
      ).toString();

  /// Racine des classes du tuteur, dans la branche Accueil. Pas de page a
  /// cette adresse : une classe se choisit depuis l'Accueil.
  static const String tuteurClasses = '/tuteur/classes';

  /// La classe d'un eleve du foyer.
  static String classePour(String classeId, {String? eleveId}) => Uri(
    path: '$tuteurClasses/$classeId',
    queryParameters: eleveId == null
        ? null
        : <String, String>{'eleve': eleveId},
  ).toString();

  /// Une sous-page de la classe : `planning`, `travail`, `ressources`,
  /// `progression` ou `observer`.
  static String classeSousPage(String classeId, String segment) =>
      '$tuteurClasses/$classeId/$segment';

  /// Les segments des sous-pages de la classe.
  static const List<String> segmentsClasse = <String>[
    'planning',
    'travail',
    'ressources',
    'progression',
  ];

  /// Le compte du tuteur, quatrieme destination de sa coquille.
  static const String tuteurCompte = '/tuteur/compte';

  /// Une sous-page du compte : `informations`, `securite`, `acces`,
  /// `paiements`, `preferences`, `aide`, `informations-legales`,
  /// `consentements`, `mes-donnees`, `sorties` (HORS-SALLE-2 : l'accord du
  /// journal des sorties de l'application, par enfant).
  static String compteTuteurSousPage(String segment) =>
      '$tuteurCompte/$segment';

  /// Les segments des sous-pages du compte du tuteur.
  static const List<String> segmentsCompteTuteur = <String>[
    'informations',
    'securite',
    'acces',
    'paiements',
    'preferences',
    'aide',
    'informations-legales',
    'consentements',
    'mes-donnees',
    'sorties',
    'carte',
  ];

  /// Ancienne page des preferences du titulaire (PROFILS P2) : les
  /// preferences sont dans le Compte, l'adresse y revient.
  static const String tuteurComptePreferences = '/tuteur/compte/preferences';

  /// Ancienne sous-page Apparence (PROFILS P2) : l'adresse revient au Compte.
  static const String tuteurCompteApparence =
      '/tuteur/compte/preferences/apparence';

  /// Le consentement aux visites d'observation des comptes existants.
  static const String tuteurCompteConsentements =
      '/tuteur/compte/consentements';

  /// Les notifications du tuteur, ouvertes par la cloche de l'en-tete.
  static const String tuteurNotifications = '/tuteur/notifications';

  // --- Communications V1 (COM-F) -------------------------------------------
  //
  // Les routes des Communications sont posees une fois par le socle (COM-F,
  // `UX_REVIEW_COMMUNICATIONS_L0` section 3) ; chaque voie remplace ensuite
  // l'ecran provisoire dans son propre dossier. Toutes vivent sous le
  // prefixe du role (`prefixePour`) : aucune garde nouvelle, aucune
  // destination ajoutee aux barres (4 sur 4, `nav_shell.dart`).

  /// Les Messages metier du tuteur (COM-M01, COM-W01) : deuxieme destination
  /// de la barre (ONGLETS-FAMILLE), branche de plein droit ; l'entree vient
  /// aussi de l'Espace Classe et des notifications.
  static const String tuteurMessages = '/tuteur/messages';

  /// Un fil des Messages du tuteur.
  static String tuteurFilPour(String filId) => '$tuteurMessages/$filId';

  /// Le suivi des demandes de creneau du foyer (OFFRES-FAM-1).
  static const String tuteurDemandes = '/tuteur/demandes';

  /// Les demandes de presentation standard de ses enfants (MA-9).
  static const String tuteurPresentation = '/tuteur/presentation';

  /// La frise d'une demande (SUIVI-FAMILLE, R20).
  static String tuteurDemande(String demandeId) => '$tuteurDemandes/$demandeId';

  /// SUIVI-ATTENTE (12/11/2026) : le suivi de l'attente de la classe d'un
  /// enfant (cinq etapes), sous le tuteur.
  static const String tuteurAttente = '/tuteur/attente';

  /// Le suivi de l'attente d'une demande, pour le tuteur.
  static String tuteurAttenteDemande(String demandeId) =>
      '$tuteurAttente/$demandeId';

  /// SUIVI-ATTENTE : le suivi de l'attente, pour l'eleve adulte autonome.
  static const String eleveAdulteAttente = '/eleve/adulte/attente';

  /// Le suivi de l'attente d'une demande, pour l'eleve adulte.
  static String eleveAdulteAttenteDemande(String demandeId) =>
      '$eleveAdulteAttente/$demandeId';

  /// SUIVI-ATTENTE : le suivi de l'attente, version simple, pour l'eleve de
  /// moins de 10 ans dans son espace.
  static const String eleveAttente = '/eleve/attente';

  /// Le suivi de l'attente d'une demande, pour l'eleve (version simple).
  static String eleveAttenteDemande(String demandeId) =>
      '$eleveAttente/$demandeId';

  /// SUIVI-ATTENTE : « Me presenter aux familles », pour l'enseignant, sur
  /// une de ses classes.
  static String enseignantPresentationClasse(String groupeId) =>
      '/enseignant/classes/$groupeId/presentation';

  /// SUIVI-ATTENTE : ce que les familles voient de l'enseignant (son profil).
  static const String enseignantPresentationFamilles =
      '/enseignant/profil/presentation';

  /// ECHELLE-FAM-ETATS-1 : le resultat d'une fusion ou d'un transfert pour une
  /// demande : la nouvelle classe, le titre de l'enseignant, l'horaire.
  static String tuteurChangementPour(String demandeId) =>
      '$tuteurDemandes/$demandeId/changement';

  /// Vrai quand [chemin] est une **tache focalisee** : sur telephone, la
  /// barre basse s'efface et l'ecran porte son disque retour (manifeste
  /// visuel Tuteur V1 section 4.2 point 5 ; mapping des routes, section 5).
  ///
  /// Une tache focalisee se termine ou s'abandonne : ajout de profil,
  /// emetteur QR d'appairage, questionnaire du parcours, consentement.
  /// MESSAGERIE-PLEIN-ECRAN (15/11/2026) : une conversation ouverte
  /// (`.../messages/:filId`, tout role) est une page a elle ; au telephone,
  /// la coquille n'ajoute aucune barre au-dessus.
  static bool estConversationOuverte(String chemin) {
    final List<String> segments = Uri.parse(chemin).pathSegments;
    return segments.length >= 2 && segments[segments.length - 2] == 'messages';
  }

  static bool estTacheFocalisee(String chemin) =>
      chemin == tuteurAjouterEnfant ||
      chemin.startsWith('$tuteurAppairer/') ||
      chemin.startsWith('$tuteurParcours/') ||
      chemin == tuteurCompteConsentements;

  // --- Enseignant ---------------------------------------------------------

  /// La journee de cours.
  static const String enseignantJournee = '/enseignant/journee';

  /// La liste complete « A terminer » de la Journee (DASH-ENS-ROUTE) : une
  /// adresse, que le rechargement Web garde.
  static const String enseignantATerminer = '$enseignantJournee/a-terminer';

  /// L'ecran commun des remplacements (REMPL-1) : offres urgentes, vos
  /// remplacements confirmes (la Journee en montre trois), offres prises.
  static const String enseignantRemplacements =
      '$enseignantJournee/remplacements';

  /// Toutes les « Alertes utiles » de la Journee (DASH-ENS-LISTES, ligne
  /// DASH-ENS-ALERTES) : la Journee montre deux alertes de presence.
  static const String enseignantAlertes = '$enseignantJournee/alertes';

  /// Mes Classes (ENS-09), deuxieme destination de la barre enseignant (E10,
  /// decision du directeur du 26/09/2026). Page provisoire jusqu'a EN-3.
  static const String enseignantClasses = '/enseignant/classes';

  /// Disponibilites et feed de matching.
  static const String enseignantCreneaux = '/enseignant/creneaux';

  /// Profil de l'enseignant.
  static const String enseignantProfil = '/enseignant/profil';

  /// PRIERE-1 : « Mes heures de priere », les cinq heures du jour de
  /// l'enseignant et leur ajustement. Ouverte depuis le Compte.
  static const String enseignantProfilPriere = '/enseignant/profil/priere';

  /// ABSENCE-PERIODE (11/12/2026) : « Mes absences », l'absence annoncee avec
  /// une date de depart et une date de retour. Ouverte depuis le Compte.
  static const String enseignantProfilAbsences = '/enseignant/profil/absences';

  /// Les informations personnelles du titulaire du compte, ouvertes depuis
  /// le Compte de l'enseignant (COMPTE-ENSEIGNANT-IDENTITE, 12/11/2026) : la
  /// page commune au tuteur, dans la branche Profil.
  static const String enseignantProfilInformations =
      '$enseignantProfil/informations';

  /// FIN-02 : « Identite professionnelle », « Contrat » et « Publication » du
  /// Compte de l'enseignant, des pages de route de sa branche Profil.
  static const String enseignantProfilIdentite = '$enseignantProfil/identite';

  /// Le contrat et les accuses, en lecture seule.
  static const String enseignantProfilContrats = '$enseignantProfil/contrats';

  /// L'accord de publication du profil.
  static const String enseignantProfilPublication =
      '$enseignantProfil/publication';

  /// Connexion et securite du titulaire, depuis le Compte de l'enseignant
  /// (meme lot) : la page commune au tuteur. La double verification reste a
  /// [compteSecurite].
  static const String enseignantProfilSecurite = '$enseignantProfil/securite';

  /// Mes revenus (FI-10, guide Finance V4 §4 et §5.5) : l'estimation du mois,
  /// atteinte depuis le Profil (le Compte de l'enseignant), dans sa branche.
  static const String enseignantRevenus = '/enseignant/revenus';

  /// La valeur de `?depuis=` des revenus ouverts depuis Aujourd'hui (lot F1).
  static const String origineJournee = 'journee';

  /// Les revenus ouverts depuis Aujourd'hui : le retour y ramene, pas au
  /// Profil (lot F1).
  static final String enseignantRevenusDepuisJournee = Uri(
    path: enseignantRevenus,
    queryParameters: <String, String>{'depuis': origineJournee},
  ).toString();

  // Les quatre routes suivantes ne sont **pas** des destinations de premier
  // niveau : la barre de l'enseignant en tient quatre, Aujourd'hui, Classes,
  // Disponibilites et Profil (E10, decision du directeur du 26/09/2026, qui
  // remplace ADR-027 et ses trois destinations).
  // Ce sont des poses, atteintes depuis un ecran puis quittees
  // (`03-architecture-information.md` section 5).
  //
  // Toutes vivent sous le prefixe `/enseignant`, et ce n'est pas un detail :
  // `prefixePour(AppRole.teacher)` vaut `'/enseignant'`, et `deciderRedirection`
  // renvoie chez lui tout chemin hors prefixe. Un cahier pose a `/cahier`
  // serait refuse a l'enseignant par sa propre garde.

  /// Bienvenue (`ENS-01`) : le premier pas, une fois le dossier valide.
  ///
  /// Se traverse une seule fois et mene a la premiere declaration de
  /// disponibilites, qui vit dans `ENS-06` et non ici : deux grilles de semaine
  /// finiraient par diverger.
  static const String enseignantBienvenue = '/enseignant/bienvenue';

  /// Le contrat a signer de nouveau (Q-2 = a, 05/10/2026) : un enseignant
  /// actif qui a signe la version 2026-09 y est mene quand la politique de
  /// controle est publiee (`resignatureContratEnseignantProvider`). Fermee
  /// le reste du temps (`deciderRedirection`).
  static const String enseignantContrat = '/enseignant/contrat';

  /// La ville de la personne (HORLOGE-ET-LIEU, partie B, H5) : le tuteur et
  /// l'enseignant y sont menes tant qu'ils n'ont pas choisi leur ville, avec
  /// « Plus tard » tant qu'il reste un report. Hors de ce cas, elle reste ouverte
  /// au tuteur et a l'enseignant qui veulent changer de ville.
  static const String ville = '/ville';

  /// Racine des ecrans contextuels d'une seance.
  static const String enseignantSeance = '/enseignant/seance';

  /// Le cahier de transmission (`ENS-04`) d'une seance.
  ///
  /// **Ecran de sortie obligatoire de seance**, pas un onglet : on y arrive en
  /// quittant la salle, et la Journee le rappelle tant qu'il manque.
  static String cahierPour(String seanceId) =>
      '$enseignantSeance/$seanceId/cahier';

  /// Le point de fin de seance (POINT-DE-SEANCE, 13/11/2026, repris le
  /// 11/12/2026) : la page courte de l'enseignant apres la seance. On y arrive
  /// en quittant la salle, et la liste « A terminer » la rappelle tant qu'il
  /// manque (guide de l'enseignant, partie 5 : la paie du mois l'attend).
  static String pointSeancePour(String seanceId) =>
      '$enseignantSeance/$seanceId/point';

  /// Racine des ecrans contextuels d'un groupe.
  static const String enseignantGroupe = '/enseignant/groupe';

  /// La fiche d'un groupe (`ENS-07`), ouverte depuis la Journee.
  static String groupePour(String groupeId) => '$enseignantGroupe/$groupeId';

  /// La revue courte d'un groupe (`ENS-08`), ouverte depuis sa fiche ou depuis
  /// une anomalie de la Journee.
  static String revuePour(String groupeId) =>
      '$enseignantGroupe/$groupeId/revue';

  /// La publication d'une annonce pour la Classe [groupeId] (COM-ANN,
  /// spec section 14) : une tache focalisee ouverte depuis l'Espace Classe
  /// enseignant (`FicheGroupePage`).
  static String publierAnnoncePour(String groupeId) =>
      '$enseignantGroupe/$groupeId/annonce';

  /// Les Messages metier de l'enseignant (COM-M01, COM-W01) : une pose,
  /// Classes reste la destination active.
  static const String enseignantMessages = '/enseignant/messages';

  /// Un fil des Messages de l'enseignant.
  static String enseignantFilPour(String filId) => '$enseignantMessages/$filId';

  /// La Communaute enseignants (COM-M02, COM-W02) : un raccourci depuis
  /// Aujourd'hui (QUESTIONS Q2), jamais une destination.
  static const String enseignantCommunaute = '/enseignant/communaute';

  /// Une publication de la Communaute.
  static String enseignantPublicationPour(String publicationId) =>
      '$enseignantCommunaute/$publicationId';

  /// Les notifications de l'enseignant, ouvertes par la cloche de sa
  /// coquille : la `NotificationsPage` existante, jamais un second centre.
  static const String enseignantNotifications = '/enseignant/notifications';

  // --- Controleur ---------------------------------------------------------

  /// Controle (CTR-01), premiere des quatre destinations du controleur (C13,
  /// document 08 du 27/09/2026, qui remplace « une seule destination, sans
  /// barre »). Une seule carte de mission, jamais de planning (CT-2, C3).
  static const String controleur = '/controleur';

  /// La seconde etape de connexion du controleur (L1-10) : enrolement d'un
  /// facteur TOTP, ou verification a chaque connexion. Hors coquille, sans
  /// barre : tant que la capacite `mfaRequise` est vraie, c'est la seule page
  /// atteignable.
  static const String mfaControleur = '/controleur/mfa';

  /// Historique (CTR-05), deuxieme destination. Page provisoire jusqu'a CT-7.
  static const String controleurHistorique = '/controleur/historique';

  /// Echanges (CTR-04), troisieme destination : fils par mission (CT-6).
  /// La quatrieme, Compte, est `/compte`, partage par tous les roles.
  static const String controleurEchanges = '/controleur/echanges';

  /// Le fil de la mission [missionId] dans les Echanges (« Ecrire a
  /// l'administration », P-CTR-06) : le meme ecran, ouvert sur ce fil.
  static String controleurEchangesMission(String missionId) => Uri(
    path: controleurEchanges,
    queryParameters: <String, String>{'mission': missionId},
  ).toString();

  /// Ou mene « Ecrire a l'administration » : le fil de la mission quand son
  /// identifiant est connu, la liste des Echanges sinon.
  static String controleurEcrireAdmin(String? missionId) => missionId == null
      ? controleurEchanges
      : controleurEchangesMission(missionId);

  /// Les notifications du controleur, ouvertes par la cloche de sa coquille.
  /// Les Echanges restent son seul fil (C13) : aucune route Messages ici.
  static const String controleurNotifications = '/controleur/notifications';

  /// Compte rendu (CTR-03), la sortie de la salle d'observation (P-CTR-03
  /// point 12). Tache focalisee, hors coquille (CT-4).
  static const String controleurCompteRendu = '/controleur/compte-rendu';

  /// Observation (CTR-03A), depuis « Ajouter une observation » ou « Signaler
  /// un point important » du compte rendu. Page provisoire jusqu'a CT-5.
  static const String controleurObservation =
      '/controleur/compte-rendu/observation';

  // --- Admin, huit domaines (gel d'architecture,
  // docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_IA_AUDIT.md) ------------------------------------
  //
  // Racine imposee par domaine, jamais par ecran : les routes ci-dessous sont
  // NESTED sous leur domaine, et les anciennes routes plates deviennent des
  // redirections dans `app_router.dart`, jamais une seconde page. Un domaine
  // sans fonction livree (Finance, Configuration, Direction) ne recoit ni
  // route ni page : `AdminDomaine.chemin` y est nul, et la sidebar le montre
  // inerte, jamais avec un ecran vide construit pour l'occasion. Pedagogie
  // a recu ses cinq fonctions (Diagnostics, Progression, Evaluations,
  // Programmes, Qualite) par la mission du 19 septembre 2026 qui a peuple ce
  // domaine reserve.

  /// Domaine Accueil : le centre de commande (`ADM-01`).
  static const String admin = '/admin';

  /// Toutes les alertes ouvertes (`ADM-ALERTES`, ALERTE-1), sous l'Accueil :
  /// ouverte par la cloche, le bandeau d'alerte urgente et « Voir toutes les
  /// alertes » du Centre de commande.
  static const String adminAlertes = '/admin/alertes';

  /// Domaine Operations.
  static const String adminOperations = '/admin/operations';

  /// GESTION-CLASSES, CL-E1 (30/11/2026) : la page Classes, premiere entree
  /// du domaine Classes. Le nom garde sa forme d'avant le chantier ; l'adresse
  /// est `/admin/classes`. L'ancienne adresse
  /// ([adminOperationsGroupesAncienne]) redirige pour toujours : des
  /// notifications deja ecrites en base la portent.
  static const String adminOperationsGroupes = RoutesGestionEleves.classes;

  /// La projection des classes sur grand ecran (CL-E2), sans coquille.
  static const String adminClassesProjection = RoutesGestionEleves.projection;

  /// L'ancienne adresse de la liste des classes (redirigee pour toujours).
  static const String adminOperationsGroupesAncienne =
      '/admin/operations/groupes';

  /// La fiche d'une classe (L1 des listes, directeur, 01/11/2026) : une page
  /// de la coquille, empilee au-dessus de la liste des classes.
  static String adminOperationsGroupePour(String groupeId) =>
      '$adminOperationsGroupes/$groupeId';

  /// Le motif de la route de la fiche d'une classe.
  static const String adminOperationsGroupePourMotif =
      '$adminOperationsGroupes/:groupeId';

  /// `ADM-18` : l'Espace de traitement (AD-X, image ADMIN-SHELL-02), file
  /// reunie des dossiers et des demandes en attente. Racine du domaine
  /// Operations.
  static const String adminOperationsTraitement =
      '/admin/operations/traitement';

  /// L'ancienne adresse de « Demandes et regles » (`ADM-06`), redirigee vers
  /// [adminOperationsDemandesCreneaux] (CY-E1, une page par chose).
  static const String adminOperationsDemandes = '/admin/operations/demandes';

  /// CY-E1 (01/12/2026) : « Demandes de creneaux », toutes les demandes des
  /// familles, par creneau et une par une (domaine Classes). Elle remplace
  /// « Demandes et regles » et « A ouvrir ».
  static const String adminOperationsDemandesCreneaux =
      '/admin/operations/demandes-creneaux';

  /// L'Administration des communications (COM-W04), sous Operations
  /// (QUESTIONS Q4) : jamais un neuvieme domaine. La racine renvoie a son
  /// premier onglet, Annonces.
  static const String adminOperationsCommunications =
      '/admin/operations/communications';

  /// Onglet Annonces de l'Administration des communications.
  static const String adminCommunicationsAnnonces =
      '$adminOperationsCommunications/annonces';

  /// Onglet Moderation de l'Administration des communications.
  static const String adminCommunicationsModeration =
      '$adminOperationsCommunications/moderation';

  /// Onglet Messages de l'Administration des communications.
  static const String adminCommunicationsMessages =
      '$adminOperationsCommunications/messages';

  /// Un fil des Messages, cote administration.
  static String adminFilPour(String filId) =>
      '$adminCommunicationsMessages/$filId';

  /// Le Studio (COM-W00, COM-M04) : l'espace de travail interne, reserve a
  /// l'admin en V1 (QUESTIONS Q1). Ouvert par l'action « Le Studio » de
  /// l'en-tete de l'`AdminShell`, hors de la coquille admin (sa propre
  /// navigation, sortie vers [admin]).
  static const String adminStudio = '/admin/studio';

  /// Racine des canaux du Studio : pas de page a cette adresse.
  static const String adminStudioCanaux = '$adminStudio/canaux';

  /// Un canal du Studio (COM-W03, COM-M03).
  static String canalStudioPour(String canalId) =>
      '$adminStudioCanaux/$canalId';

  /// Les notifications de l'admin, ouvertes par la cloche de l'en-tete de
  /// l'`AdminShell`.
  static const String adminNotifications = '/admin/notifications';

  /// OFFRES-ADM-1 : « Classes a ouvrir », les demandes semblables reunies et
  /// la creation de leur classe, sous Classes (CL-E1, `/admin/classes/a-ouvrir`).
  static const String adminOperationsRegroupements =
      RoutesGestionEleves.aOuvrir;

  /// L'ancienne adresse de « Classes a ouvrir » (redirigee pour toujours).
  static const String adminOperationsRegroupementsAncienne =
      '/admin/operations/regroupements';

  /// L2-05 : l'administration des offres vitrine (creer, publier, retirer),
  /// « Creneaux vitrine » sous Classes (CL-E1, `/admin/classes/creneaux`).
  static const String adminOperationsOffres = RoutesGestionEleves.creneaux;

  /// L'ancienne adresse des offres (redirigee pour toujours).
  static const String adminOperationsOffresAncienne =
      '/admin/operations/offres';

  /// « Nouvelle offre » : une page du routeur (TRANSITIONS, 11/11/2026), plus
  /// une page poussee a la main.
  static const String adminOperationsOffresNouvelle =
      '/admin/classes/creneaux/nouvelle';

  /// L'ancienne adresse de « Nouvelle offre » (redirigee pour toujours).
  static const String adminOperationsOffresNouvelleAncienne =
      '/admin/operations/offres/nouvelle';

  /// AVIS-PUBLICS : les liens de collecte des avis et leur moderation (publier,
  /// refuser, retirer), sous Operations. Atteint depuis l'Accueil.
  static const String adminOperationsAvis = '/admin/operations/avis';

  /// LIENS-PROMOTION (22/12/2026) : creer un lien par endroit ou l'on partage
  /// et lire ce que chacun apporte.
  static const String adminOperationsLiens = '/admin/operations/liens';

  /// COURRIELS-1 : les e-mails sortants (ecrire a la main, suivre la file
  /// d'envoi, voir les adresses d'envoi), sous Operations. Atteint depuis
  /// l'Accueil.
  static const String adminOperationsCourriels = '/admin/operations/courriels';

  /// L'ancienne adresse du pilotage par horaire : redirigee pour toujours vers
  /// la vue « Par horaire » de la page Classes (CL-E2). Aucune page ne vit ici.
  static const String adminOperationsPilotage = '/admin/operations/pilotage';

  /// CHIFFRES-ACADEMIE (directeur, 20/11/2026) : « Les chiffres de
  /// l'academie », la vitrine en chiffres, sous Operations.
  static const String adminOperationsChiffres = '/admin/operations/chiffres';

  /// GUIDE-COMMENTAIRES (21/11/2026) : les commentaires du guide de
  /// l'enseignant, lus et repondus par la direction, sous Operations.
  static const String adminOperationsGuide = '/admin/operations/guide';

  /// DASH-ADM-PLANNING : le planning de la direction, les seances de la
  /// semaine toutes classes confondues. « Seances » sous Classes (CL-E1,
  /// `/admin/classes/seances`).
  static const String adminOperationsPlanning = RoutesGestionEleves.seances;

  /// L'ancienne adresse du planning (redirigee pour toujours).
  static const String adminOperationsPlanningAncienne =
      '/admin/operations/planning';

  /// RECRUT-ECRANS : inviter un enseignant (code a usage unique), sous
  /// Personnes.
  static const String adminPersonnesInvitations =
      '/admin/personnes/invitations';

  /// ADM-20 : la file des candidatures d'enseignement, sous Personnes. Elle
  /// prend le rang de l'onglet Invitations (pas de septieme onglet) ; la page
  /// des invitations ([adminPersonnesInvitations]) reste atteignable par un
  /// lien de cette file (CAND-F01).
  static const String adminPersonnesCandidatures =
      '/admin/personnes/candidatures';

  /// ADM-21 : une candidature ouverte par la direction, par sa reference
  /// `CAND-…` (jamais l'identifiant du profil ni un nom : elle ne nomme
  /// personne et survit au rechargement, `CAND-F02`). Les chemins statiques
  /// qui viendront sous [adminPersonnesCandidatures] (`action-groupee`,
  /// `import`, ADM-22 et ADM-23) se declarent AVANT ce chemin dans le routeur
  /// (contrainte R5).
  static const String adminPersonnesCandidature =
      '/admin/personnes/candidatures/:reference';

  /// SALLE-2-ENTRETIEN (07/11/2026) : les creneaux d'entretien de la
  /// direction. Chemin statique sous [adminPersonnesCandidatures], declare
  /// AVANT [adminPersonnesCandidature] dans le routeur (R5).
  static const String adminPersonnesCreneauxEntretien =
      '/admin/personnes/candidatures/creneaux';

  /// PRAXIS-VISIBLE (20/11/2026) : le travail de Praxis sur les dossiers
  /// (piles, avis, objectifs). Chemin statique sous
  /// [adminPersonnesCandidatures], declare AVANT [adminPersonnesCandidature]
  /// dans le routeur (R5). Filtres dans l'adresse : `pile`, `etiquette`.
  static const String adminPersonnesTravailPraxis =
      '/admin/personnes/candidatures/praxis';

  /// Le chemin de la page du travail de Praxis, filtres [requete] compris.
  static String adminPersonnesTravailPraxisPour(Map<String, String> requete) =>
      requete.isEmpty
      ? adminPersonnesTravailPraxis
      : Uri(
          path: adminPersonnesTravailPraxis,
          queryParameters: requete,
        ).toString();

  /// FICHE-ELEVE-DIRECTION (22/11/2026) : la fiche complete d'un eleve, lue
  /// par la direction, ouverte depuis « Personnes ». L'identifiant est celui
  /// du profil de l'eleve.
  static const String adminPersonnesEleve = '/admin/personnes/eleves/:eleveId';

  /// Le chemin de la fiche de l'eleve [eleveId].
  static String adminPersonnesElevePour(String eleveId) =>
      '/admin/personnes/eleves/${Uri.encodeComponent(eleveId)}';

  /// Le chemin de la candidature de reference [reference].
  ///
  /// BE-SUIVANT : [fileDeLaListe] est l'adresse de la liste d'ou l'on ouvre le
  /// dossier (son filtre et son tri) : le dossier sait alors dans quelle file
  /// il se trouve et peut passer au suivant. Sans elle (un dossier ouvert
  /// depuis un message), l'adresse reste celle d'avant.
  ///
  /// H19-G (S3-1, contrat de navigation §6) : [depuisEnseignants], le dossier
  /// est ouvert depuis la liste des enseignants (`depuis=enseignants`) : apres
  /// un rechargement, son parent est cette liste, pas Candidatures. Sans file
  /// de candidatures : le dossier ne propose ni precedent ni suivant.
  static String adminPersonnesCandidaturePour(
    String reference, {
    Map<String, String>? fileDeLaListe,
    bool depuisEnseignants = false,
  }) {
    final String chemin =
        '$adminPersonnesCandidatures/${Uri.encodeComponent(reference)}';
    if (fileDeLaListe == null) {
      return depuisEnseignants
          ? Uri(
              path: chemin,
              queryParameters: <String, String>{'depuis': origineEnseignants},
            ).toString()
          : chemin;
    }
    return Uri(
      path: chemin,
      queryParameters: <String, String>{...fileDeLaListe, 'depuis': 'liste'},
    ).toString();
  }

  /// BACK-FRONT-REPRISE-1 : la file des reprises de foyer, sous Personnes.
  static const String adminPersonnesReprises = '/admin/personnes/reprises';

  /// IMM-ACCUEIL-FRONT : l'import des inscriptions actuelles (CSV des
  /// formulaires), sous Personnes.
  static const String adminPersonnesImport = '/admin/personnes/import';

  /// CPT-SUPPR-EXPORT : les demandes de suppression de compte, que la
  /// direction traite apres le delai de reflexion, sous Personnes.
  static const String adminPersonnesSuppressions =
      '/admin/personnes/suppressions';

  /// Admission, lot C : les demandes des familles et des eleves adultes, que
  /// la direction accepte, refuse ou complete, sous Personnes.
  static const String adminPersonnesAdmissions = '/admin/personnes/demandes';

  /// Domaine Personnes.
  static const String adminPersonnes = '/admin/personnes';

  /// Validation des dossiers d'identite (`ADM-02`), sous Personnes.
  /// LP-2 : la liste des enseignants, pour toute leur vie (phase, classes,
  /// gestes), sous Personnes.
  static const String adminPersonnesEnseignants =
      '/admin/personnes/enseignants';

  /// H19-G (S3-1) : la valeur de `depuis` d'un dossier ouvert depuis la liste
  /// des enseignants.
  static const String origineEnseignants = 'enseignants';

  static const String adminPersonnesDossiers = '/admin/personnes/dossiers';

  /// Les comptes du produit (`ADM-08`), sous Personnes.
  static const String adminPersonnesComptes = '/admin/personnes/comptes';

  /// BE-2b : l'equipe, les missions confiees et les invitations d'associes.
  static const String adminPersonnesEquipe = '/admin/personnes/equipe';

  /// Les comptes dont l'acces provisoire est echu (DASH-ADM-ECHUS) : la meme
  /// page, ouverte filtree, cible de « Acces echus » du Centre de commande.
  static const String adminPersonnesComptesEchus =
      '/admin/familles?signal=acces_echu';

  /// Domaine Pedagogie.
  static const String adminPedagogie = '/admin/pedagogie';

  /// Diagnostics de placement (`ADM-10`), fonction primaire de Pedagogie.
  static const String adminPedagogieDiagnostics =
      '/admin/pedagogie/diagnostics';

  /// Suivi de progression (`ADM-11`), sous Pedagogie.
  static const String adminPedagogieProgression =
      '/admin/pedagogie/progression';

  /// Evaluations (`ADM-12`), sous Pedagogie.
  static const String adminPedagogieEvaluations =
      '/admin/pedagogie/evaluations';

  /// Le programme pedagogique versionne (`ADM-13`), sous Pedagogie.
  static const String adminPedagogieProgrammes = '/admin/pedagogie/programmes';

  /// Controle qualite pedagogique (`ADM-14`), sous Pedagogie.
  static const String adminPedagogieQualite = '/admin/pedagogie/qualite';

  /// CALENDRIER-ET-PAUSES (12/11/2026) : le calendrier de l'ecole et les
  /// pauses, sous Pedagogie (septieme et derniere fonction du domaine).
  static const String adminPedagogieCalendrier = '/admin/pedagogie/calendrier';

  /// CAP29-0 : le catalogue de la bibliotheque, sous Pedagogie.
  static const String adminPedagogieBibliotheque =
      '/admin/pedagogie/bibliotheque';

  /// CAP29-C : ajouter un support (import), avant `:supportId` dans le routeur.
  static const String adminPedagogieBibliothequeNouveau =
      '/admin/pedagogie/bibliotheque/nouveau';

  /// CAP29-D : verifier et publier la derniere version d'un support.
  static String adminPedagogieSupportPublication(String supportId) =>
      '$adminPedagogieBibliotheque/$supportId/publication';

  /// CAP29-E : attribuer un support aux classes, ou le retirer.
  static String adminPedagogieSupportAttribution(String supportId) =>
      '$adminPedagogieBibliotheque/$supportId/attribution';

  /// CAP29-C : deposer un fichier pour le brouillon d'un support existant.
  static String adminPedagogieSupportFichier(String supportId) =>
      '$adminPedagogieBibliothequeNouveau?support=$supportId';

  /// CAP29-0 : la fiche d'un support de la bibliotheque.
  static String adminPedagogieSupport(String supportId) =>
      '$adminPedagogieBibliotheque/$supportId';

  /// Domaine Finance (FI-1b) : racine et onglet « Vue globale » (route
  /// canonique « Vue d'ensemble » du contrat metier,
  /// `docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_FINANCE_CONFIGURATION.md:68`).
  static const String adminFinance = '/admin/finance';

  /// Politiques commerciales, onglet de Finance (FI-1b ; revue FI-1a,
  /// `17_finance/UX_REVIEW_08_FINANCE.md:91`).
  static const String adminFinancePolitiques = '/admin/finance/politiques';

  /// Domaine Configuration -- regles globales du systeme, contrat metier du
  /// 19 septembre 2026 (`docs/archive/2026-09-pre-remise-a-plat/architecture/ADMIN_FINANCE_CONFIGURATION.md`).
  static const String adminConfiguration = '/admin/configuration';

  /// PRIERE-1 : « Lieux de priere » de la direction, un onglet de la
  /// Configuration.
  static const String adminConfigurationPriere = '/admin/configuration/priere';

  /// Regles (`ADM-15`), fonction primaire de Configuration : les defauts de
  /// plateforme, jamais les surcharges par profil (`ADM-06`).
  static const String adminConfigurationRegles = '/admin/configuration/regles';

  /// Fonctionnalites (`ADM-16`), sous Configuration.
  static const String adminConfigurationFonctionnalites =
      '/admin/configuration/fonctionnalites';

  /// Conservation des donnees (`ADM-17`), sous Configuration.
  static const String adminConfigurationConservationDonnees =
      '/admin/configuration/conservation-donnees';

  /// Politique de genre pour la revue KYC (AD-9), sous Configuration.
  /// Onglet et contenu reserves a la capacite Super Admin lue par le port.
  static const String adminConfigurationPolitiqueRevueKyc =
      '/admin/configuration/politique-revue-kyc';

  /// Protection des enfants (PE, 18/10/2026), sous Configuration : le
  /// responsable que l'administration nomme.
  static const String adminConfigurationProtectionEnfants =
      '/admin/configuration/protection-enfants';

  /// Domaine Securite et audit.
  static const String adminSecuriteAudit = '/admin/securite-audit';

  /// DASH-ADM-INC : les incidents des 24 dernieres heures, ce que compte la
  /// tuile « Incidents (24 h) » de l'Accueil (D9).
  static const String adminSecuriteAuditIncidents =
      '/admin/securite-audit/incidents';

  /// Journal d'audit (`ADM-04`), sous Securite et audit.
  static const String adminSecuriteAuditJournal =
      '/admin/securite-audit/journal';

  /// Acces des agents IA (`ADM-07`, ADR-025), sous Securite et audit.
  static const String adminSecuriteAuditAccesAgents =
      '/admin/securite-audit/acces-agents';

  /// L'historique des visites d'observation, onglet pair du Journal
  /// (complement observation du mandat Tuteur V1, section 8).
  static const String adminSecuriteAuditObservations =
      '/admin/securite-audit/observations';

  /// ECHELLE-CTRL-DIRECT-1 : les regles du tirage des missions de controle et
  /// l'historique audite des tirages, lisibles par la direction seule, sous
  /// Securite et audit.
  static const String adminSecuriteAuditTirages =
      '/admin/securite-audit/tirages';

  // --- Observation par un agent IA -----------------------------------------

  /// Entree d'un agent IA (`AGT-00`, ADR-025).
  ///
  /// **Publique par construction** : un agent qui arrive avec un jeton n'a, par
  /// definition, aucune session. Le jeton voyage en parametre d'URL et n'est
  /// jamais range : fermer l'onglet met fin a l'observation.
  ///
  /// Ce n'est pas une porte derobee. Sans jeton vivant, cette route ne rend
  /// qu'un formulaire ; avec un jeton, elle n'ouvre que ce que la base accorde
  /// deja au role `agent_ro`, c'est-a-dire de la lecture, et seulement celle de
  /// la personne observee.
  static const String agentEntree = '/agent';

  /// Le lien a remettre a un agent pour ce jeton.
  static String entreePour(String jeton) => '$agentEntree?jeton=$jeton';

  // --- Comptable ----------------------------------------------------------
  //
  // Comptable V1 (CPT-F, spec `REWAYAH_FINANCE_OPERATIONNELLE_COMPTABLE_V1`,
  // `20_comptable/UX_REVIEW_FINANCE_COMPTABLE_L0.md` §3) : quatre
  // destinations, Aujourd'hui, Paiements, Tresorerie, Compte (`/compte`,
  // partage), et des onglets DANS la page pour le second niveau. Toutes les
  // routes du role vivent sous `/comptable` (`prefixePour`) ; « Recevoir mes
  // paiements » vit sous `/compte`, ouvert a tout beneficiaire avec compte ;
  // le delta Direction vit sous `/admin/finance`. Ces constantes sont posees
  // UNE FOIS par CPT-F et gelees : une voie qui en veut une autre ecrit une
  // ligne pour CPT-FUS (`20_comptable/02_DECOUPAGE.md`, regle de propriete).

  /// La racine du role : Aujourd'hui (FIN-CPT-W01, M01 ecran 1).
  static const String comptable = '/comptable';

  /// Destination Paiements, onglet « A effectuer » (W02, M01 ecran 2).
  static const String comptablePaiements = '/comptable/paiements';

  /// Le segment fixe du detail d'une obligation payable (W03) : `obligation`
  /// pour ne jamais entrer en collision avec `contractuels` et
  /// `beneficiaires`, qui vivent sous le meme prefixe.
  static const String comptablePaiementsObligation =
      '/comptable/paiements/obligation';

  /// Le detail d'une obligation payable (W03, M01 ecran 3).
  static String comptablePaiementObligationPour(String obligationId) =>
      '$comptablePaiementsObligation/$obligationId';

  /// Onglet « Contractuels » de Paiements (W06).
  static const String comptableContractuels =
      '/comptable/paiements/contractuels';

  /// « Nouvelle obligation » (W06), seulement si la capacite
  /// `creerObligation` est rendue par la source. Une tache focalisee.
  static const String comptableContractuelsNouvelle =
      '/comptable/paiements/contractuels/nouvelle';

  /// Le segment fixe du detail d'une obligation de contractuel.
  static const String comptableContractuelsObligation =
      '/comptable/paiements/contractuels/obligation';

  /// Le detail d'une obligation de contractuel (W06). « Payer » y ouvre le
  /// W03 de l'obligation payable, jamais un second tunnel (DR-12).
  static String comptableContractuelObligationPour(String obligationId) =>
      '$comptableContractuelsObligation/$obligationId';

  /// Onglet « Beneficiaires » de Paiements (W07, liste).
  static const String comptableBeneficiaires =
      '/comptable/paiements/beneficiaires';

  /// Le profil de paiement d'un beneficiaire, vu par le Comptable (W07).
  static String comptableBeneficiairePour(String beneficiaireId) =>
      '$comptableBeneficiaires/$beneficiaireId';

  /// Le fil metier « Profil de paiement » d'un beneficiaire, ouvert par
  /// « Relancer » (CPT-COM, CPT-BR-11) : un fil contextuel des Messages
  /// metier, jamais une messagerie Finance (R-FIN-21).
  static String comptableFilProfilPaiementPour(String beneficiaireId) =>
      '${comptableBeneficiairePour(beneficiaireId)}/fil';

  /// Destination Tresorerie, onglet « Coffres » (W04, M02 ecran 1).
  static const String comptableTresorerie = '/comptable/tresorerie';

  /// Onglet « Encaissements » de Tresorerie (W05, M02 ecran 2).
  static const String comptableEncaissements =
      '/comptable/tresorerie/encaissements';

  /// « Paiements des familles » (passation du 17/10/2026, point 3) : la
  /// saisie d'un paiement recu hors de l'application, ouverte depuis
  /// Encaissements. Meme corps que l'onglet Paiements de la direction.
  static const String comptablePaiementsFamilles =
      '/comptable/tresorerie/paiements-familles';

  /// Le detail d'un encaissement (panneau a 1440, page sous 1200).
  static String comptableEncaissementPour(String encaissementId) =>
      '$comptableEncaissements/$encaissementId';

  /// Onglet « Rapprochement » de Tresorerie (`ReconciliationWorkspace`).
  static const String comptableRapprochement =
      '/comptable/tresorerie/rapprochement';

  /// Onglet « Rapports » de Tresorerie (COMPTA-GRAPH-1) : entrees et sorties
  /// sur 6 mois, flux sur 30 jours, export du rapport.
  static const String comptableRapports = '/comptable/tresorerie/rapports';

  /// « Recevoir mes paiements » (spec §17, §38) : la surface personnelle de
  /// tout beneficiaire avec compte (enseignant, Comptable), sous `/compte`
  /// comme `/compte/profil`, dans la coquille du role connecte.
  static const String comptePaiementsRecus = '/compte/paiements-recus';

  /// Le troisieme onglet du domaine Finance de la direction : « Reserve et
  /// delegation » (spec §37, delta Direction).
  static const String adminFinanceReserveDelegation =
      '/admin/finance/reserve-delegation';

  /// Le quatrieme onglet du domaine Finance de la direction : « A valider »
  /// (decision Q-8 = (a) du 05/10, CPT-VAL-1) : les demandes du Comptable
  /// qu'une autre personne habilitee valide ou refuse.
  static const String adminFinanceAValider = '/admin/finance/a-valider';

  /// Le cinquieme onglet du domaine Finance de la direction : « Paiements »
  /// (passation du 17/10/2026 point 3, FAC-C-01) : un paiement recu hors de
  /// l'application, attribue a un eleve.
  static const String adminFinancePaiements = '/admin/finance/paiements';

  /// Le sixieme onglet du domaine Finance de la direction : « Paie des
  /// enseignants » (directeur, 31/10/2026 : la direction voit la paie avec
  /// son compte). Meme ecran et meme source que les paiements a effectuer du
  /// Comptable, dans l'espace de la direction.
  static const String adminFinancePaie = '/admin/finance/paie';

  /// Le detail d'une ligne de la paie des enseignants, dans l'espace de la
  /// direction (jamais sous `/comptable`).
  static const String adminFinancePaieObligation =
      '/admin/finance/paie/obligation';

  /// Le detail de l'obligation [obligationId] dans la Finance de la direction.
  static String adminFinancePaieObligationPour(String obligationId) =>
      '$adminFinancePaieObligation/$obligationId';

  /// La coquille du Comptable en demonstration : `?ecran=...&montants=...`.
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoComptable = '/demo/comptable';

  /// Parametre de requete : le filtre d'une liste du Comptable (`?filtre=`),
  /// valeurs de [filtresPaiementsComptable] pour les paiements.
  static const String parametreFiltreComptable = 'filtre';

  /// Parametre de requete : le type de beneficiaire (`?type=enseignant` ou
  /// `?type=contractuel`, [typesBeneficiaireComptable]).
  static const String parametreTypeComptable = 'type';

  /// Parametre de requete : la Classe, qui reste un filtre et un detail
  /// analytique, jamais un payout separe (`?classe=`, spec §14.5).
  static const String parametreClasseComptable = 'classe';

  /// Parametre de requete : l'action ouverte a l'arrivee (`?action=`).
  static const String parametreActionComptable = 'action';

  /// Parametre de requete : la vue d'Aujourd'hui (`?vue=`).
  static const String parametreVueComptable = 'vue';

  /// Valeur de `?action=` : ouvrir « Alimenter la Reserve strategique » sur
  /// la Tresorerie (W04), depuis les Acces rapides d'Aujourd'hui.
  static const String actionAlimenterReserve = 'alimenter';

  /// Valeur de `?vue=` : la file complete « A traiter » et « Alertes »
  /// d'Aujourd'hui (le « Voir tout » de M01, DR-10), meme route.
  static const String vueAttentionComptable = 'attention';

  /// Les filtres de la liste « Paiements a effectuer » (`?filtre=`) : les
  /// liens d'Aujourd'hui ouvrent la liste deja filtree (spec §5.1, « un
  /// raccourci ouvre toujours l'ecran canonique »).
  static const List<String> filtresPaiementsComptable = <String>[
    'prets',
    'infos',
    'verification',
    'validation',
    'retard',
  ];

  /// Les valeurs de `?type=` de la liste des paiements.
  static const List<String> typesBeneficiaireComptable = <String>[
    'enseignant',
    'contractuel',
  ];

  /// L'adresse de la liste des paiements, filtree : aucun parametre vide.
  static String comptablePaiementsFiltres({
    String? filtre,
    String? type,
    String? classe,
  }) => _avecRequete(comptablePaiements, <String, String?>{
    parametreFiltreComptable: filtre,
    parametreTypeComptable: type,
    parametreClasseComptable: classe,
  });

  /// L'adresse de la liste des encaissements, filtree.
  static String comptableEncaissementsFiltres({String? filtre}) => _avecRequete(
    comptableEncaissements,
    <String, String?>{parametreFiltreComptable: filtre},
  );

  /// L'adresse des beneficiaires, filtree (`?filtre=infos`, par exemple).
  static String comptableBeneficiairesFiltres({String? filtre}) => _avecRequete(
    comptableBeneficiaires,
    <String, String?>{parametreFiltreComptable: filtre},
  );

  /// La Tresorerie ouverte sur « Alimenter la Reserve strategique ».
  static String get comptableTresorerieAlimenter => _avecRequete(
    comptableTresorerie,
    <String, String?>{parametreActionComptable: actionAlimenterReserve},
  );

  /// Aujourd'hui ouvert sur la file complete.
  static String get comptableAttention => _avecRequete(
    comptable,
    <String, String?>{parametreVueComptable: vueAttentionComptable},
  );

  /// Vrai quand [chemin] est une page de la destination Paiements du
  /// Comptable (onglet actif, retour des pages de detail).
  static bool estPaiementsComptable(String chemin) =>
      chemin == comptablePaiements || chemin.startsWith('$comptablePaiements/');

  /// Vrai quand [chemin] est une page de la destination Tresorerie.
  static bool estTresorerieComptable(String chemin) =>
      chemin == comptableTresorerie ||
      chemin.startsWith('$comptableTresorerie/');

  /// Vrai quand [chemin] est une tache focalisee du Comptable : sur
  /// telephone, la barre basse s'efface et l'ecran porte son disque retour.
  /// Seul le formulaire « Nouvelle obligation » en est une : les pages de
  /// detail (obligation, encaissement, profil de paiement) gardent la barre,
  /// comme les fiches du tuteur.
  static bool estTacheFocaliseeComptable(String chemin) =>
      chemin == comptableContractuelsNouvelle;

  /// [chemin] avec les parametres de [requete] qui ont une valeur non vide ;
  /// sans aucun, le chemin nu (jamais un `?` orphelin).
  static String _avecRequete(String chemin, Map<String, String?> requete) {
    final Map<String, String> pleins = <String, String>{
      for (final MapEntry<String, String?> e in requete.entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
    };
    if (pleins.isEmpty) return chemin;
    return Uri(path: chemin, queryParameters: pleins).toString();
  }

  // --- Salle ---------------------------------------------------------------

  /// Salle de cours.
  ///
  /// Jamais partageable, jamais memorisable en favori (ADR-005). Le billet
  /// d'entree transite par `extra`, qui n'apparait pas dans l'URL et disparait
  /// au rechargement : une adresse copiee ne rouvre donc rien.
  static const String salle = '/salle';

  /// La salle de seance en demonstration (roles x etats, donnees fictives).
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoSalle = '/demo/salle';

  /// L'entree en classe en demonstration (roles x etats, CL-4.2).
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoClasse = '/demo/classe';

  /// La coquille enseignant en demonstration (EN-1b) : `?ecran=...&etat=...`.
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoEnseignant = '/demo/enseignant';

  /// La coquille controleur en demonstration (CT-1b) : `?ecran=...&etat=...`.
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoControleur = '/demo/controleur';

  /// Le Mode Accessibilite en demonstration (MA-1b) : `?eleve=...&moment=...`.
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoAccessibilite = '/demo/accessibilite';

  /// La coquille de l'eleve adulte en demonstration (EA-1b) :
  /// `?ecran=...&etat=...&titulaire=femme&vue=conjoint`.
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoAdulte = '/demo/adulte';

  /// Le domaine Finance en demonstration (FI-1b) : `?ecran=...`.
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoFinance = '/demo/finance';

  /// Les Communications en demonstration (COM-F) : `?voie=...&role=...`.
  /// Enregistree seulement hors production (`environnementAutoriseDemo`).
  static const String demoCommunications = '/demo/communications';

  // --- Developpement --------------------------------------------------------

  /// Galerie des composants. Compilee seulement avec `--dart-define=GALERIE=true`.
  static const String galerie = '/_galerie';

  /// Galerie des surfaces Compte, compilee seulement en developpement.
  static const String galerieCompte = '/_galerie/compte';

  // --- RECH-1 : la recherche transversale (spec RECH-03 §1, §4.1) ---------
  //
  // Bloc propre a l'etape. **Une seule route pour tous les espaces** : la
  // surface de recherche est transverse, ni un tableau de bord ni un
  // cinquieme onglet. L'espace actif et le domaine d'ouverture sont des
  // choix d'interface en parametres, sans aucun texte cherche dans l'adresse :
  // la requete ne passe jamais par l'URL (SEC-R20).

  /// La recherche commune, hors des arbres de role (comme `/compte`).
  static const String recherche = '/recherche';

  /// INVITATION-SECOND-ADULTE (07/11/2026) : le lien d'une invitation de
  /// foyer ouvert alors qu'un compte est deja connecte. Ouverte a tout compte
  /// actif ; elle dit si l'invitation est pour cette adresse, sans rien
  /// consommer.
  static const String invitationFoyer = '/invitation-foyer';

  /// L'adresse de la recherche avec son contexte : [espace] est le nom d'un
  /// `EspaceRecherche`, [domaine] celui d'un `DomaineRecherche` (recherche
  /// contextuelle d'un module). Jamais le texte cherche.
  static String rechercheAvec({String? espace, String? domaine}) => Uri(
    path: recherche,
    queryParameters: <String, String>{'espace': ?espace, 'domaine': ?domaine},
  ).toString();

  // --- Compte -------------------------------------------------------------

  /// Portail commun aux comptes actifs, hors des arbres metier.
  static const String compte = '/compte';

  /// Profil de la personne connectee.
  static const String compteProfil = '/compte/profil';

  /// Ancienne page des preferences locales (H12, 18/12/2026) : aucune ligne
  /// ne l'ouvrait, et le Compte porte deja ces preferences ; l'adresse
  /// revient au Compte.
  static const String compteReglages = '/compte/reglages';

  /// H12 (18/12/2026) : les informations personnelles du titulaire, depuis le
  /// Compte commun (direction, comptable, controleur, associe, eleve adulte) :
  /// la page commune au tuteur et a l'enseignant. Le tuteur la rejoint sous
  /// `/tuteur/compte/informations`.
  static const String compteInformations = '/compte/informations';

  /// H12 : la connexion et la securite du titulaire, depuis le Compte commun
  /// (la page commune). Le tuteur la rejoint sous `/tuteur/compte/securite` ;
  /// [compteSecurite] reste la double verification de la direction.
  static const String compteConnexion = '/compte/connexion';

  /// Securite de la direction : la double verification (MFA-DIRECTION,
  /// 03/11/2026).
  static const String compteSecurite = '/compte/securite';

  /// La carte de membre de la personne connectee. Le tuteur la rejoint sous
  /// `/tuteur/compte`.
  static const String compteCarte = '/compte/carte';

  /// Mes donnees : la copie de ses donnees et la demande de suppression du
  /// compte (CPT-SUPPR-EXPORT). Le tuteur la rejoint sous `/tuteur/compte`.
  static const String compteMesDonnees = '/compte/mes-donnees';

  /// HORS-SALLE-2 : l'accord de l'eleve adulte autonome au journal des
  /// sorties de l'application, pour lui-meme. Le tuteur la rejoint sous
  /// `/tuteur/compte/sorties`.
  static const String compteSorties = '/compte/sorties';

  /// Profils d'enfants du foyer.
  static const String compteProfils = '/compte/profils';

  /// Chemin du detail d'un profil enfant, sous [compteProfils] (une seule
  /// constante pour ce chemin, NETTOYAGE-1).
  static String compteProfilEnfantPour(String profilId) =>
      '$compteProfils/$profilId';

  // --- Teaching Core, sous le prefixe reserve `/tc/` -----------------------
  //
  // Promues depuis les cinq fichiers de chemins des lots A, B, C, E, G
  // (plan d'integration Teaching Core, etape 7). Les constantes d'origine
  // (`CheminsTcA`, `RoutesTcB`, `RoutesTcE`, `RoutesTcG` ; celle du Coran est retiree, NETTOYAGE-1)
  // restent la source geometrique (segments, parametres) ; celles-ci ne
  // duplquent que les chemins qu'un ecran hors Teaching Core a besoin de
  // nommer (navigation, redirection).

  /// Mes groupes (A). Roles autorises : eleve, tuteur.
  static const String tcGroupes = '/tc/groupes';

  /// L'Espace Groupe d'un groupe donne (A).
  static String tcEspaceGroupe(String groupeId) => '$tcGroupes/$groupeId';

  /// La Bibliotheque (B). Roles autorises : eleve, tuteur.
  static const String tcBibliotheque = '/tc/bibliotheque';

  /// Le moteur Coran hors classe (C). Route interne : la destination
  /// `/eleve/coran` pointe directement sur ce moteur, voir `app_router.dart`.
  static const String tcMushaf = '/tc/mushaf';

  /// La porte d'observation d'une seance (G). Roles autorises : tuteur,
  /// admin, controleur.
  static String tcObservation(String seanceId) => '/tc/observation/$seanceId';

  /// La page « acces refuse » : une route connue d'un autre role, demandee
  /// par URL. Ouverte a tout compte actif ; elle ramene a la racine du role.
  static const String accesRefuse = '/acces-refuse';

  /// La page « hors ligne » du demarrage : la session existe, mais le serveur
  /// n'a pas repondu a la lecture du profil. Elle n'ouvre rien.
  static const String horsLigne = '/hors-ligne';

  /// Les sous-arbres atteignables sans session : **la liste unique que lit la
  /// garde** d'un visiteur deconnecte (`deciderRedirection`, G-PUB). La
  /// galerie de developpement a sa propre porte, compilee seulement sous
  /// `GALERIE`.
  static const Set<String> publiques = <String>{
    connexion,
    bienvenue,
    commencer,
    agentEntree,
    juridique,
  };

  /// Les textes juridiques (mentions legales, conditions, annulation et
  /// remboursement, confidentialite, cookies, protection des enfants) :
  /// lisibles sans connexion **et** a tout moment pour un compte connecte,
  /// en attente ou suspendu (`/juridique/<texte>`, voir
  /// `lib/features/juridique`). Le texte est compile dans l'application :
  /// aucune donnee, aucune lecture.
  static const String juridique = '/juridique';

  /// AVIS-PUBLICS (directeur, 19/10/2026) : le formulaire d'avis des familles
  /// et des eleves, `/avis/<jeton>`. **Ouvert sans connexion et a tout moment**
  /// (comme `/juridique`, `deciderRedirection`) : la personne arrive avec le
  /// lien que la direction lui a remis, jamais avec un compte. Le jeton voyage
  /// dans l'adresse et n'est jamais range ; ce que la page ouvre, c'est un
  /// formulaire (le serveur dit seulement si le lien est ouvert).
  static const String avis = '/avis';

  /// H14-B (directeur, 18/12/2026 : « ajouter un lien de téléchargement de
  /// l'app là où c'est visible ») : la page qui installe l'application sur
  /// l'ecran d'accueil (il n'y a pas d'application de magasin, decision du
  /// 30/10). **Ouverte sans connexion et a tout moment** (comme `/juridique`
  /// et `/avis`, `deciderRedirection`) : les courriels portent son lien
  /// (`https://app.rewayahacademy.com/#/installer`), a des personnes connectees
  /// ou non, en attente comme actives. Elle ne lit aucune donnee sans session.
  static const String installer = '/installer';

  /// LETTRE-CANDIDATS (directeur, 20/11/2026) : les pages a lire qui se
  /// partagent par un lien, **ouvertes a toute personne connectee**, en
  /// attente comme active, jamais sans connexion (`deciderRedirection` : un
  /// visiteur sans session passe par la connexion, qui le ramene ici).
  static const String lecture = '/lire';

  /// La lettre aux candidats enseignants (paie, heures, attente, regles).
  static const String lettreEnseignants = '$lecture/guide-enseignant';

  /// L'adresse du formulaire d'avis pour [jeton].
  static String avisPour(String jeton) => '$avis/${Uri.encodeComponent(jeton)}';

  /// Ou mene la cloche des notifications de la coquille d'un role : la
  /// `NotificationsPage` existante, sous le prefixe du role. Nul pour un
  /// role sans cloche (l'eleve, le comptable). L'eleve mineur n'a pas de
  /// cloche (reponse Q5 du directeur du 04/10, maintenue le 27/10 : le foyer
  /// est prevenu).
  static String? notificationsPour(AppRole role) => switch (role) {
    AppRole.guardian => tuteurNotifications,
    AppRole.teacher => enseignantNotifications,
    AppRole.controller => controleurNotifications,
    AppRole.admin => adminNotifications,
    AppRole.student || AppRole.accountant || AppRole.associe => null,
  };

  /// La racine de chaque role, ou une redirection renvoie toujours.
  static String racinePour(AppRole role) => switch (role) {
    AppRole.student => eleve,
    AppRole.guardian => tuteurAccueil,
    AppRole.teacher => enseignantJournee,
    AppRole.controller => controleur,
    AppRole.admin => admin,
    AppRole.accountant => comptable,
    // BE-2b : l'accueil de l'associe est la liste des candidatures, que le
    // serveur filtre sur ses missions ; rien d'autre ne lui est montre.
    AppRole.associe => adminPersonnesCandidatures,
  };

  /// Le prefixe de chemin reserve a un role. Sert a refuser une route d'un
  /// autre role demandee directement par URL, y compris sur le Web.
  static String prefixePour(AppRole role) => switch (role) {
    AppRole.student => eleve,
    AppRole.guardian => tuteurAccueil,
    AppRole.teacher => '/enseignant',
    AppRole.controller => controleur,
    AppRole.admin => '/admin',
    AppRole.accountant => comptable,
    // L'associe n'ouvre que les candidatures (liste et dossier) : le prefixe
    // est celui de cette page, pas celui de l'administration.
    AppRole.associe => adminPersonnesCandidatures,
  };
}
