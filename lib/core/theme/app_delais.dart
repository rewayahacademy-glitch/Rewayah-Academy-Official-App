/// Les seuils de temps de l'interface, poses une seule fois.
///
/// **Aucune politique reseau n'existe**, ni cote serveur ni dans `lib/core` :
/// sans ces deux valeurs, chaque ecran inventerait la sienne, et un meme
/// chargement serait « prolonge » ici et « normal » ailleurs. Elles vivent dans
/// le theme parce qu'elles decident de ce que l'interface **dit**, pas de ce
/// que le reseau fait.
///
/// Ce ne sont pas des durees de mouvement (celles-la vivent dans
/// `app_mouvement.dart`) : elles ne rythment aucune animation.
///
/// **Valeurs proposees par le contrat K5, non mesurees.** Elles se confirment
/// en recette, sur un reseau reel et lent, et se changent ici seulement.
abstract final class AppDelais {
  /// Au-dela, un chargement encore en cours devient un « chargement
  /// prolonge » : l'ecran garde son squelette et ajoute une phrase qui le dit.
  ///
  /// Sous dix secondes, le seuil au-dela duquel une attente sans explication
  /// perd l'attention ; assez long pour qu'un reseau mobile ordinaire ne
  /// declenche jamais le message.
  static const Duration chargementProlonge = Duration(seconds: 8);

  /// Apres un tour de page au doigt dans la salle, le temps laisse a la page
  /// suivante pour arriver (partage de la page, puis sa lecture) ; au-dela, la
  /// page partie revient a sa place.
  static const Duration pageGlisseeSansReponse = Duration(seconds: 2);

  /// Un livre s'ouvre a la place que le compte garde : il attend sa reponse ce
  /// temps au plus, puis s'ouvre au debut.
  static const Duration placeDuCompte = Duration(seconds: 2);

  /// Quand l'appareil sait deja ou l'on en est, il ne l'attend que le temps que
  /// l'ecran arrive : une page lue ailleurs se montre alors du premier coup.
  /// (Duree de reseau, pas une animation : ecrite en microsecondes, la garde des
  /// jetons reserve `milliseconds` au mouvement.)
  static const Duration placeDejaSue = Duration(
    microseconds: 300 * Duration.microsecondsPerMillisecond,
  );

  /// Une page restee ce temps sous les yeux est lue : sa place se garde. Une
  /// page qu'on ne fait que passer, non.
  static const Duration pageLue = Duration(seconds: 1);

  /// La place lue part au compte apres ce temps sans autre page tournee.
  static const Duration envoiDeLaPlace = Duration(seconds: 5);

  /// Au-dela, une requete sans reponse est tenue pour perdue : l'ecran passe a
  /// l'etat d'echec et propose de reessayer, une fois, jamais en boucle.
  ///
  /// Toujours plus long que [chargementProlonge] : on dit d'abord que c'est
  /// long, et seulement ensuite que c'est perdu.
  static const Duration requeteMax = Duration(seconds: 20);

  /// Le delai d'un appel au serveur, envois compris. Plus long que [requeteMax]
  /// : le serveur borne lui-meme ses calculs, seul un reseau perdu va
  /// jusque-la.
  static const Duration envoiMax = Duration(seconds: 30);

  /// L'attente entre deux essais d'un cahier de fin de seance garde sur
  /// l'appareil : le retour du reseau et le reveil de l'application le font
  /// partir tout de suite ; ceci couvre un serveur qui ne repondait pas.
  static const Duration nouvelEssaiCahier = Duration(minutes: 1);

  /// Le temps laisse au coffre de l'appareil pour lire ou ecrire. Au-dela,
  /// l'ecran et l'envoi continuent sans lui.
  static const Duration coffreAppareil = Duration(seconds: 2);

  /// Au-dela, un cahier garde sur l'appareil ne part plus tout seul :
  /// l'enseignant le relit et l'envoie. Il a pu etre fait ailleurs, ou change de
  /// sens.
  static const Duration departSeulMax = Duration(days: 3);

  /// Dans un navigateur, ce que personne n'a repris au bout de ce temps
  /// s'efface : une session expiree jamais rouverte ne laisse rien derriere elle.
  static const Duration gardeNavigateurMax = Duration(days: 30);

  /// Le temps laisse a la page pour partir (`pagehide`) apres un rechargement
  /// demande ; au-dela, l'ecran de mise a jour reste et dit « Le chargement est
  /// lent… » avec « Recharger » (il ne se retire jamais de lui-meme : le
  /// navigateur ne signale pas une navigation refusee).
  ///
  /// Plus long que le pire cas du service worker (`web/push_worker.js`,
  /// `surNavigation` : deux attentes de `DELAI_RESEAU`, 3 s, soit 6 s) : sur un
  /// reseau lent, un rechargement encore en vol ne rend jamais la main a
  /// l'application (il couperait une classe rejointe entre-temps).
  static const Duration departPage = Duration(seconds: 12);

  /// Au-dela, la preparation d'une police des livres (lecture du fichier de 466
  /// Ko, qui ne donne aucun signal d'avancement, puis enregistrement) est tenue
  /// pour perdue. Bien plus long que [requeteMax] : sur un reseau lent, une
  /// police qui arrive encore n'est pas un echec.
  static const Duration preparationPoliceMax = Duration(seconds: 90);

  /// Revue finale (04/12) : les attentes avant chacun des essais automatiques
  /// de lecture d'une page du Coran (corpus, mise en page, disponibilite de la
  /// composition). Trois reprises, a delais croissants : une coupure de
  /// quelques secondes se repare sans appui, et l'echec n'est dit qu'apres
  /// douze secondes d'attente au plus, sous les [requeteMax] de la page.
  static const List<Duration> reprisePage = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 8),
  ];

  /// Les attentes avant chacune des relances automatiques d'une lecture en
  /// echec passager (reseau coupe, serveur occupe), pour tout provider de
  /// l'application (`relanceBornee`). Trois au plus, a delais croissants, sous
  /// les [requeteMax] du bloc qui l'affiche ; ensuite l'ecran dit l'echec et
  /// propose « Reessayer ». Riverpod en faisait dix par defaut, refus du
  /// serveur compris.
  static const List<Duration> relancesAutomatiques = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 8),
  ];

  /// Apres un paiement envoye par le formulaire, les attentes avant chacune des
  /// relectures automatiques de la commande, jusqu'a sa confirmation : vingt
  /// secondes d'attente en tout, de moins en moins souvent, plus la duree des
  /// lectures ; [guetConfirmationMax] borne l'ensemble. Ensuite la page propose
  /// « Actualiser ». Valeurs proposees, non mesurees.
  static const List<Duration> confirmationPaiement = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 2),
    Duration(seconds: 3),
    Duration(seconds: 5),
    Duration(seconds: 8),
  ];

  /// La duree d'une de ces lectures, au plus : sans reponse, elle compte comme
  /// manquee et la suivante part. Valeur proposee, non mesuree.
  static const Duration lectureConfirmationMax = Duration(seconds: 8);

  /// La duree du guet entier, attentes et lectures comprises : passe ce delai,
  /// la page n'attend plus rien et rend la main. Valeur proposee, non mesuree.
  static const Duration guetConfirmationMax = Duration(seconds: 30);

  /// Revue finale (04/12, point F) : apres « Reessayer », l'echec reste
  /// affiche tant que l'attente n'a pas depasse ce seuil. Un refus rendu tout
  /// de suite ne fait pas clignoter l'ecran (echec, vide, echec). (Duree
  /// metier, pas une animation : ecrite en microsecondes, la garde des jetons
  /// reserve `milliseconds` au mouvement.)
  static const Duration seuilAttenteApresEchec = Duration(
    microseconds: 400 * Duration.microsecondsPerMillisecond,
  );

  /// Le second d'un double appui : un bouton qui vient d'apparaitre sous le doigt
  /// l'ignore. (Duree metier, pas une animation : voir
  /// [seuilAttenteApresEchec].)
  static const Duration secondAppui = Duration(
    microseconds: 400 * Duration.microsecondsPerMillisecond,
  );

  /// Au-dela, un lien qui part encore fait dire a Praxis que le reseau est lent
  /// (la situation « Reseau lent » de la maquette). Le meme seuil que
  /// [chargementProlonge].
  static const Duration praxisReseauLent = chargementProlonge;

  /// Au-dela, un lien parti et pas encore suivi fait proposer a Praxis de le
  /// renvoyer (la situation « Attente longue » de la maquette). Valeur
  /// proposee, non mesuree.
  static const Duration praxisAttenteLongue = Duration(seconds: 45);

  /// La relecture programmee d'un accueil d'eleve qui precede sa seance
  /// connue (la seconde tombe a l'heure de debut). Decision du directeur du
  /// 29/10/2026 : aucune minuterie fixe.
  static const Duration avantSeanceRelecture = Duration(minutes: 5);

  /// L'alea maximal ajoute a chaque relecture programmee, contre les rafales.
  static const Duration aleaRelecture = Duration(seconds: 30);

  static const Duration relectureAncreMin = Duration(seconds: 5);

  /// Au-dela, l'heure du serveur est tenue pour absente (elle se relit apres
  /// [relectureAncreMin]), et une salle dont l'heure de fermeture est passee
  /// n'attend plus la confirmation du serveur. Valeur proposee, non mesuree.
  static const Duration heureServeurMax = Duration(seconds: 5);

  /// Le temps pendant lequel l'horloge d'une seance dont ni le debut ni la fin
  /// n'ont change n'est pas redemandee : un signal du serveur fait relire toutes
  /// les familles d'une Classe a la fois. Valeur proposee, non mesuree.
  static const Duration horlogeSeanceGardee = Duration(minutes: 10);

  /// L'attente maximale entre deux relectures de l'heure du serveur.
  static const Duration relectureAncreMax = Duration(minutes: 2);

  /// Passe ce delai sans que le canal temps reel de la veille soit rejoint, un
  /// avertissement part vers la supervision.
  static const Duration veilleNonRejointe = Duration(seconds: 15);

  /// Quand le canal temps reel des messages est tombe, et seulement alors, les
  /// messages se relisent a ce rythme jusqu'a son retour.
  static const Duration repliMessages = Duration(seconds: 30);

  /// Quand le canal temps reel de la veille est absent, et seulement alors, les
  /// seances, les classes et la cloche se relisent a ce rythme, ecran ouvert.
  /// Deux fois plus lent que les messages, pour ne pas charger le serveur, plus
  /// [aleaRelecture] : des appareils coupes ensemble ne relisent pas ensemble.
  static const Duration repliFraicheur = Duration(seconds: 60);

  /// Sans canal, des retours repetes a l'ecran relisent au plus une fois par ce
  /// delai ; le dernier retour n'est jamais perdu.
  static const Duration retourFraicheurMin = Duration(seconds: 10);

  /// C3 PHOTOS DU CHAT : une photo affichee qui n'a peint aucune image apres ce
  /// delai (lecture pendante, sans erreur) compte comme en echec, et la bulle
  /// passe a la source suivante.
  static const Duration imageSansCadre = Duration(seconds: 6);

  /// Une lecture d'octets que le serveur a rendue VIDE n'est pas redemandee
  /// avant ce delai (le defilement remonte les memes bulles). Un echec
  /// passager, lui, n'est jamais retenu.
  static const Duration secoursVideGarde = Duration(minutes: 2);

  /// Un lot de miniatures en echec passager est reessaye une seule fois,
  /// groupe, apres ce delai ; ensuite chaque bulle montre « Reessayer ».
  static const Duration reessaiSecoursImages = Duration(seconds: 2);

  /// Bornes des etapes d'un envoi de photo. Une etape figee au-dela est
  /// arretee, tracee avec son nom, et la bulle propose « Reessayer ». La
  /// preparation reduit la photo sur l'appareil ; le depot envoie au plus 2 Mo
  /// vers le stockage (un reseau mobile lent y passe).
  static const Duration preparationImageMax = Duration(seconds: 45);
  static const Duration depotImageMax = Duration(seconds: 90);

  /// C3 PHOTOS DU CHAT : une image restee « en attente » plus longtemps que
  /// ceci depuis sa creation cote serveur est un depot abandonne. La borne
  /// totale d'un envoi (preparation 45 s, demande, depot 90 s, miniature,
  /// confirmation) reste sous 4 min ; la marge est large.
  static const Duration depotImageAbandonne = Duration(minutes: 10);

  /// C3 PHOTOS DU CHAT : l'age d'un depot rendu par la base est relu juste
  /// apres le moment ou il devrait passer [depotImageAbandonne], avec cette
  /// marge (la decision reste a l'age relu, jamais a la minuterie).
  static const Duration margeAgeDepot = Duration(seconds: 5);

  /// C3 PHOTOS DU CHAT : un age de depot illisible (reseau, base) est relu
  /// apres ce delai.
  static const Duration relectureAgeDepot = Duration(minutes: 1);

  /// Au-dela, une page qui ne se relit plus dit l'heure de sa derniere lecture
  /// (pilote, 25/12/2026).
  static const Duration lectureAncienne = Duration(minutes: 3);

  /// C3 PHOTOS DU CHAT : apres la borne d'une image complete ([depotImageMax]),
  /// sa place dans la file est rendue au plus tard apres ce delai, meme si
  /// l'appel ne finit jamais.
  static const Duration finTardiveMax = Duration(seconds: 30);

  /// La lecture d'essai de l'adresse par le navigateur, avant le premier
  /// secours de la session, s'abandonne apres ce delai.
  static const Duration sondeImageNavigateur = Duration(seconds: 4);

  /// Les signaux des messages qui arrivent a moins de ce delai d'un premier
  /// signal ne montent le rang (donc ne font relire la liste) qu'une fois, a la
  /// fin de la fenetre.
  static const Duration regroupementMessages = Duration(seconds: 2);

  /// La liste des conversations se montre apres la conversation ouverte, relue
  /// en meme temps : un message vu n'y passe pas pour non lu. Si la conversation
  /// tarde, la liste ne l'attend pas plus longtemps.
  static const Duration attenteFilOuvert = Duration(seconds: 2);

  /// Courte a dessein : une lecture partie avant un changement du serveur ne
  /// doit pas servir un appel arrive apres lui. (Duree metier, pas une
  /// animation : ecrite en microsecondes, la garde des jetons reserve
  /// `milliseconds` au mouvement.)
  static const Duration jonctionListeFils = Duration(
    microseconds: 100 * Duration.microsecondsPerMillisecond,
  );

  /// Le plus long qu'un appel du demarrage (session, profil) peut retenir
  /// l'ouverture. Passe ce delai, l'ecran dit ce qui manque et propose «
  /// Reessayer », au lieu de rester bloque.
  static const Duration demarrageMax = Duration(seconds: 10);

  /// Avant de se deconnecter, les cahiers de transmission encore en file ont
  /// cette duree pour partir ; au-dela, la personne choisit de les perdre ou
  /// d'annuler.
  static const Duration envoiAvantDeconnexion = Duration(seconds: 3);

  /// Apres la fin de la fenetre de priorite dite par le serveur, le temps
  /// laisse au choix avant de rappeler.
  static const Duration remplacementMargeFenetre = Duration(seconds: 1);

  /// L'attente la plus courte entre deux appels pendant la fenetre.
  static const Duration remplacementAttenteMin = Duration(seconds: 1);

  /// L'attente la plus longue (la fenetre dure au plus 10 s) : l'horloge de
  /// l'appareil peut differer de celle du serveur.
  static const Duration remplacementAttenteMax = Duration(seconds: 11);

  /// L'attente quand le serveur ne dit pas la fin de la fenetre.
  static const Duration remplacementAttenteSansFin = Duration(seconds: 2);

  /// L'eleve qui sort de l'application pendant la seance (autre application,
  /// autre onglet, ecran verrouille) garde sa place ce temps-la, puis il sort
  /// de la salle. « Pas trop, sinon les enfants vont aller ailleurs et jouer. »
  /// Lu a travers `delaiHorsApplicationProvider`, jamais ici directement : un
  /// lot serveur le rendra reglable par la direction sans toucher a la logique.
  static const Duration horsApplicationEleve = Duration(seconds: 30);

  /// L'attente avant de reessayer une commande que la salle envoie seule (la
  /// fin de la pause a l'heure de reprise, le depart de la pause de priere)
  /// apres un premier echec ; elle double a chaque echec suivant (2, 4, 8,
  /// 16 s), puis la salle rend la main a la personne (revue du 13/11/2026 :
  /// jamais un appel par seconde sans fin).
  static const Duration essaiSeulAttente = Duration(seconds: 2);

  /// Le canal des messages qui se rejoint en boucle ne fait relire qu'une fois
  /// par cette fenetre : les retours suivants, dans la fenetre, sont reunis en
  /// une seule relecture a sa fin (rien n'est perdu, tout est relu une fois).
  static const Duration rejointeMessagesMin = Duration(minutes: 1);

  /// Apres [echecsCanalAvantPause] echecs du canal des messages sans retour
  /// en direct, la veille ferme le canal et le rouvre apres cette attente,
  /// doublee a chaque nouvel echec jusqu'a [reouvertureCanalMax].
  static const Duration reouvertureCanalMin = Duration(seconds: 30);

  /// L'attente la plus longue avant de rouvrir le canal des messages.
  static const Duration reouvertureCanalMax = Duration(minutes: 10);

  /// Le nombre d'echecs du canal des messages laisses au client temps reel
  /// (qui retente seul) avant que la veille espace elle-meme les tentatives.
  static const int echecsCanalAvantPause = 3;

  /// Relecture adverse du 21/11 (B1) : une lecture de la liste des fils ou
  /// des non-lus qui ne revient pas dans ce delai est abandonnee ; la demande
  /// suivante relance (sinon la pastille et la liste restaient figees).
  static const Duration lectureMessagesMax = Duration(seconds: 15);

  static const Duration reessaiNonLus = Duration(minutes: 10);

  /// Le signal des entretiens est diffuse a TOUS les appareils ouverts sur un
  /// entretien ou des creneaux (canal public `entretiens`), et un geste de la
  /// direction (ouvrir vingt creneaux) en envoie un par instruction. Chaque
  /// appareil attend un instant tire au hasard sous ce delai, puis relit une
  /// seule fois pour tous les signaux recus entre-temps : les relectures se
  /// repartissent au lieu de tomber ensemble sur la base, et une rafale coute
  /// une relecture, pas vingt.
  static const Duration regroupementEntretiens = Duration(seconds: 2);

  /// La liste des fils gardee en memoire sert telle quelle a une nouvelle page
  /// des Messages (ouvrir un fil) tant qu'aucun signal des messages n'est
  /// arrive depuis sa lecture, et au plus ce temps.
  static const Duration memoireListeMessages = Duration(seconds: 60);

  /// Les demandes de photos (sources et URL signees) faites pendant ce temps,
  /// une image ou deux, partent ensemble. (Duree metier, pas une animation :
  /// ecrite en microsecondes, la garde des jetons reserve `milliseconds` au
  /// mouvement.)
  static const Duration regroupementPhotos = Duration(
    microseconds: 32 * Duration.microsecondsPerMillisecond,
  );

  /// Un fil n'est « nouveau » que cree il y a moins de ce temps. La liste lue
  /// par pages s'arrete de lire pour le filtre « Nouveaux » quand l'activite
  /// atteinte est plus ancienne.
  static const Duration ageFilNouveau = Duration(days: 7);

  /// Une coupure plus courte que ceci ne se dit pas : le message paraitrait
  /// et disparaitrait aussitot.
  static const Duration repriseAvantAnnonce = Duration(seconds: 2);

  /// Le serveur retire la piste avant de dire le droit retire (pause,
  /// recitation) : on lui laisse ce temps avant de croire le micro perdu.
  static const Duration microPerduAvantReprise = Duration(seconds: 1);

  /// Une nouvelle entree attend l'annonce de la sortie d'avant, au plus ce
  /// temps : sur un reseau qui se reveille, elle peut ne jamais repondre.
  static const Duration annonceSortieMax = Duration(seconds: 3);

  /// L'entree attend que l'essai rende la camera et le micro, au plus ce
  /// temps : un navigateur qui ne repond pas ne bloque pas « Rejoindre ».
  static const Duration essaiRenduMax = Duration(seconds: 2);

  /// La relance du son recu retient la reprise du micro au plus ce temps : la
  /// lecture d'un flux encore vide peut ne jamais repondre.
  static const Duration relanceSonMax = Duration(seconds: 3);

  /// VIDEO-SOBRE (arbitrage du pilote du 04/12/2026 : « il s'agit d'enfants
  /// et de parents, le voyant doit dire la verite ») : une coupure
  /// automatique de la camera (partage, onglet cache, page quittee) garde la
  /// capture, pour que la reprise ne redemande pas la camera, au plus ce
  /// temps. Au-dela, la capture s'arrete et le voyant s'eteint ; la reprise
  /// suivante rouvre la camera.
  static const Duration coupureSansArretMax = Duration(minutes: 2);
}
