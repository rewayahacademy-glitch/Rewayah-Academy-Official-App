// Les Messages metier : le port et ses modeles (COM-MSG-1 ; spec section 3,
// COM-BR-01 et COM-BR-02).
//
// Un fil metier est TOUJOURS lie a un objet identifiable (Classe, eleve,
// dossier, mission, remplacement ; spec section 3.1). Il n'existe ni bouton
// global « Nouveau message », ni annuaire, ni coordonnee : les modeles ne
// portent aucun numero, aucune adresse electronique (le `Participant` du socle
// n'en a pas), et le port ne sait pas « ecrire a quelqu'un », seulement
// ouvrir le fil d'un objet.
//
// Les paires autorisees (spec section 3.2) sont decidees par le SERVEUR : un
// fil qu'il refuse est un fil ABSENT (`fil` rend `null`), jamais un fil vide
// ni un fil rendu avec une alerte (R-COM-02). L'ecran garde en plus une
// defense de surface : il ne rend pas un resume dont l'objet n'est pas un
// objet de fil metier (une annonce, une publication ou un canal n'y ont pas
// leur place, spec section 13.3 et section 14).
//
// Tant qu'aucun contrat n'existe, le port de production rend
// `CapaciteIndisponible('COM-BR-01')` (lecture) et `('COM-BR-02')` (envoi) :
// l'ecran dit « pas encore disponible », sans « Reessayer » ni liste vide
// inventee. La demonstration le remplace sous `environnementAutoriseDemo`.
//
// Recherche (ThreadSearch, COM-BR-01, reserve COM-BR-A05) : en V1, un filtre
// local sur `fils()` (`recherche_fils.dart`) ; il ne peut donc jamais rendre
// plus que ce que la personne a le droit de lire. Aucune methode
// `rechercher` n'est ajoutee tant que BR-1 n'a pas confirme le besoin d'une
// recherche serveur.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/communications/modeles_communication.dart';
import '../../core/communications/port_pieces_jointes.dart';
import '../../core/theme/app_delais.dart';

export '../../core/communications/modeles_communication.dart';
export '../../core/communications/port_pieces_jointes.dart'
    show EtatPieceJointe, NaturePieceJointe, PieceJointe, ReferencePieceJointe;

/// Les natures d'objet qu'un fil metier peut porter (spec section 3.1).
///
/// Une publication, un canal, un message ou une annonce ne sont pas des
/// objets de fil metier : un resume qui en porterait un n'est pas rendu.
const Set<TypeObjetLie> typesObjetsFilMetier = <TypeObjetLie>{
  TypeObjetLie.classe,
  TypeObjetLie.eleve,
  TypeObjetLie.dossier,
  TypeObjetLie.mission,
  TypeObjetLie.remplacement,
  // CPT-BR-11 : le fil « Profil de paiement » ouvert par la relance du
  // Comptable ; le beneficiaire le lit dans ses Messages.
  TypeObjetLie.profilPaiement,
  // MESSAGES-CANDIDAT (CAND-Q06) : le fil de la candidature.
  TypeObjetLie.candidature,
  TypeObjetLie.autre,
};

/// Vrai si [resume] peut figurer dans la liste des Messages metier.
bool estFilMetier(ResumeFil resume) =>
    typesObjetsFilMetier.contains(resume.objet.type);

/// PERSONNES-PERF (20/11/2026) : les messages non lus d'un fil metier, sans
/// le reste du fil. Ce qu'il faut a l'icone des messages de la coquille et
/// aux pastilles des candidatures, au lieu de toute la messagerie.
@immutable
class NonLusFil {
  /// Cree la ligne.
  const NonLusFil({
    required this.filId,
    required this.type,
    required this.objetId,
    required this.nonLus,
  });

  /// Le fil.
  final String filId;

  /// La nature de l'objet du fil.
  final TypeObjetLie type;

  /// L'objet du fil (la candidature, la Classe...).
  final String objetId;

  /// Le nombre de messages non lus, toujours plus de zero.
  final int nonLus;
}

/// Un port des messages qui sait lire les non-lus seuls (le serveur rend
/// `com_non_lus_par_objet`). Un port qui ne le sait pas est lu par
/// [lireNonLus] a travers [PortMessagesMetier.fils].
abstract interface class LectureNonLus {
  /// Les fils metier de la personne qui ont des non-lus, aux memes droits que
  /// [PortMessagesMetier.fils].
  Future<List<NonLusFil>> nonLus();
}

/// Les non-lus tires de la liste complete des fils : meme resultat que
/// [LectureNonLus.nonLus], pour un port ou un serveur qui ne la rend pas.
List<NonLusFil> nonLusDepuisFils(List<ResumeFil> fils) => <NonLusFil>[
  for (final ResumeFil f in fils)
    if (estFilMetier(f) && f.attention.nonLus > 0)
      NonLusFil(
        filId: f.id,
        type: f.objet.type,
        objetId: f.objet.id,
        nonLus: f.attention.nonLus,
      ),
];

/// Les non-lus de la personne : la lecture legere si le port la connait,
/// sinon la liste complete des fils.
Future<List<NonLusFil>> lireNonLus(PortMessagesMetier port) async {
  if (port is LectureNonLus) return (port as LectureNonLus).nonLus();
  return nonLusDepuisFils(await port.fils());
}

/// Une capacite d'action sur un fil, portee par le fil rendu (COM-BR-16,
/// forme b : la capacite liee a un objet voyage avec l'objet). Fermee par
/// defaut ; le serveur refuse quand meme.
enum CapaciteFil {
  /// Ecrire et envoyer un message dans ce fil.
  ecrire,
}

/// Un objet du contexte d'un fil, et si la personne peut encore l'ouvrir.
///
/// Un objet devenu inaccessible (eleve retire de la Classe, dossier clos)
/// reste nomme pour que le fil se comprenne, mais n'ouvre plus rien (spec
/// section 25, « objet lie inaccessible »).
@immutable
class ElementContexteFil {
  /// Cree l'element.
  const ElementContexteFil({required this.objet, this.accessible = true});

  /// L'objet, deja nettoye par le port.
  final ObjetLie objet;

  /// Faux : l'objet n'est plus accessible a la personne qui lit.
  final bool accessible;

  /// Le chemin qui ouvre l'objet, seulement s'il est accessible et qu'il en
  /// a un.
  String? get destination => accessible ? objet.destination : null;
}

/// Un fil metier ouvert : son contexte, ses participants, ses messages.
@immutable
class FilMetier {
  /// Cree le fil. [contexte] ne peut pas etre vide : son premier element est
  /// l'objet principal du fil.
  FilMetier({
    required this.id,
    required List<ElementContexteFil> contexte,
    required List<Participant> participants,
    required List<MessageCommunication> messages,
    this.attention = IndicateurAttention.aucun,
    Set<CapaciteFil> capacites = const <CapaciteFil>{},
    this.luParAutresLe,
    this.plusAnciens = false,
  }) : assert(contexte.isNotEmpty, 'Un fil metier est lie a un objet.'),
       contexte = List<ElementContexteFil>.unmodifiable(contexte),
       participants = List<Participant>.unmodifiable(participants),
       messages = List<MessageCommunication>.unmodifiable(messages),
       capacites = Set<CapaciteFil>.unmodifiable(capacites);

  /// Identifiant du fil.
  final String id;

  /// Les objets du fil, le principal d'abord (Classe, puis eleve...).
  final List<ElementContexteFil> contexte;

  /// Les personnes du fil, la personne qui lit comprise ([Participant.estSoi]).
  final List<Participant> participants;

  /// Les messages, du plus ancien au plus recent.
  final List<MessageCommunication> messages;

  /// Ce que le badge doit dire de ce fil.
  final IndicateurAttention attention;

  /// Les actions ouvertes a la personne qui lit.
  final Set<CapaciteFil> capacites;

  /// MESSAGERIE-LU (migration 20261125860000) : la plus recente lecture du fil
  /// par l'AUTRE partie, ou `null` (jamais lu, ou serveur plus ancien).
  final DateTime? luParAutresLe;

  /// PE-D1 (chargement par pages) : [messages] n'est que la page la plus
  /// recente ; il en reste de plus anciens, a lire par [PortPagesFil].
  final bool plusAnciens;

  /// L'objet principal du fil.
  ObjetLie get objet => contexte.first.objet;

  /// Les autres personnes du fil.
  List<Participant> get interlocuteurs => <Participant>[
    for (final Participant p in participants)
      if (!p.estSoi) p,
  ];

  /// Vrai si la personne qui lit peut [capacite] dans ce fil.
  bool peut(CapaciteFil capacite) => capacites.contains(capacite);

  /// Les pieces jointes du fil (vocaux compris), de la plus recente a la
  /// plus ancienne.
  List<PieceJointe> get piecesJointes => <PieceJointe>[
    for (final MessageCommunication m in messages.reversed) ...m.piecesJointes,
  ];
}

/// Qui est l'interlocuteur, vu de l'objet de la page (COM-MSG-2) : un fait
/// rendu par le serveur sur la personne a qui l'on ecrit, jamais le role de
/// la personne qui lit. Il choisit seulement le libelle de l'entree.
enum NatureInterlocuteur {
  /// La famille d'un eleve (son tuteur).
  famille,

  /// L'Administration ou l'equipe autorisee.
  administration,

  /// Une autre personne (enseignant, eleve adulte, controleur) : l'entree
  /// la nomme.
  personne,
}

/// Une conversation qu'une page peut ouvrir sur son objet (COM-MSG-2 ; spec
/// section 3.2, section 21) : l'interlocuteur deja autorise, l'objet precis
/// du fil (la Classe, un eleve de la Classe, le dossier), et le fil s'il
/// existe deja.
///
/// La liste est decidee par le SERVEUR (paires autorisees, section 3.2) :
/// une famille d'un autre foyer n'y figure jamais (R-COM-02). Aucune
/// coordonnee : le [Participant] du socle n'en porte pas.
@immutable
class ConversationPossible {
  /// Cree la conversation possible.
  const ConversationPossible({
    required this.interlocuteur,
    required this.objet,
    this.nature = NatureInterlocuteur.personne,
    this.filId,
    this.attention = IndicateurAttention.aucun,
  });

  /// La personne a qui l'on ecrit, deja autorisee.
  final Participant interlocuteur;

  /// Ce que l'interlocuteur est vu de l'objet (libelle de l'entree).
  final NatureInterlocuteur nature;

  /// L'objet du fil (la Classe, un eleve, le dossier).
  final ObjetLie objet;

  /// Le fil existant, ou `null` s'il reste a ouvrir.
  final String? filId;

  /// Ce que le badge doit dire du fil existant.
  final IndicateurAttention attention;

  /// La cle de la conversation : la paire (objet, interlocuteur). Deux
  /// interlocuteurs sur le meme objet (l'enseignant et l'Administration sur
  /// une Classe, spec section 3.2) sont deux conversations distinctes ; un
  /// identifiant, jamais une autorisation (COM-BR-01).
  String get cle => '${objet.type.name}:${objet.id}:${interlocuteur.id}';
}

/// Les Messages metier (COM-BR-01, COM-BR-02).
abstract interface class PortMessagesMetier {
  /// Les fils que la personne a le droit de lire, le plus recent d'abord.
  /// Un fil refuse n'y figure pas.
  Future<List<ResumeFil>> fils();

  /// Le fil [filId], ou `null` s'il n'existe pas ou si le serveur le refuse
  /// a la personne qui lit (jamais un fil vide a sa place).
  Future<FilMetier?> fil(String filId);

  /// Le fil canonique de l'objet ([type], [objetId]), cree par le serveur
  /// s'il manque ; `null` si la paire n'est pas autorisee (spec section 3.2).
  Future<FilMetier?> filPourObjet(TypeObjetLie type, String objetId);

  /// Le fil de la conversation [conversation] : la paire (objet,
  /// interlocuteur), jamais l'objet seul (deux interlocuteurs peuvent partager
  /// un objet, spec section 3.2). Le serveur le cree s'il manque ; `null` si
  /// la paire n'est pas autorisee (COM-BR-01, COM-MSG-2).
  Future<FilMetier?> ouvrirConversation(ConversationPossible conversation);

  /// Les conversations que la page de l'objet ([type], [objetId]) peut
  /// ouvrir (une Classe, un dossier), dans l'ordre du serveur (COM-MSG-2).
  /// Vide : aucune paire autorisee sur cet objet.
  Future<List<ConversationPossible>> conversationsPourObjet(
    TypeObjetLie type,
    String objetId,
  );

  /// Marque le fil comme lu : ses non-lus baissent dans `fils()`.
  Future<void> marquerLu(String filId);

  /// Envoie [texte] dans le fil [filId]. Le futur se termine sur l'accuse du
  /// serveur et echoue sinon ; [cleIdempotence] est generee par l'ecran et
  /// rejouee telle quelle a chaque nouvel essai du meme message.
  Future<void> envoyer(String filId, String texte, String cleIdempotence);

  /// IMAGES-MESSAGERIE : envoie le message [texte] (non vide : le serveur
  /// n'en accepte pas sans) puis rattache [image] a ce message (demande,
  /// deux `PUT`, confirmation). [progression] va de 0 a 1. Le futur echoue
  /// par [EchecImage] (une phrase par cause) ; [cleIdempotence] est rejouee
  /// telle quelle a chaque nouvel essai.
  Future<void> envoyerImage(
    String filId,
    String texte,
    String cleIdempotence,
    ImagePrete image, {
    ProgressionImage? progression,
  });

  /// IMAGES-CORRECTIF : abandonne le depot [imageId] qui n'ira pas au bout
  /// (« Supprimer » sur une bulle en echec). Sans effet s'il est deja
  /// confirme ou abandonne.
  Future<void> annulerImage(String imageId);

  /// Les adresses des miniatures du fil, par identifiant d'image : UNE
  /// demande par fil ouvert, gardee en memoire jusqu'a son expiration (1 h).
  ///
  /// [frais] : relit le serveur sans tenir compte de la liste gardee (une image
  /// arrivee depuis la derniere lecture n'y figure pas).
  Future<Map<String, AdresseImage>> urlsMiniatures(
    String filId, {
    bool frais = false,
  });

  /// L'adresse de l'image complete, demandee a l'ouverture seulement ;
  /// `null` si l'image est retiree.
  Future<AdresseImage?> urlImage(String filId, String imageId);

  /// Pose mon coeur sur [messageId] (sans effet s'il y est deja).
  Future<EtatCoeur> aimer(String messageId);

  /// Retire mon coeur de [messageId] (sans effet s'il n'y est pas).
  Future<EtatCoeur> nePlusAimer(String messageId);
}

/// PE-D1 (chargement par pages) : une page de messages plus anciens.
@immutable
class PageMessagesFil {
  /// Cree la page.
  PageMessagesFil({
    required List<MessageCommunication> messages,
    required this.plusAnciens,
  }) : messages = List<MessageCommunication>.unmodifiable(messages);

  /// Les messages de la page, du plus ancien au plus recent.
  final List<MessageCommunication> messages;

  /// Il reste des messages plus anciens que cette page.
  final bool plusAnciens;
}

/// PE-D1 (chargement par pages) : la lecture d'un long fil en remontant. Un
/// port qui ne la porte pas (demonstration, faux) rend le fil entier par
/// `PortMessagesMetier.fil` ; l'ecran ne demande alors rien de plus.
abstract interface class PortPagesFil {
  /// Le nombre de messages d'une page.
  static const int taillePage = 50;

  /// Les messages du fil [filId] qui precedent le message [avantId] (le plus
  /// ancien deja montre), au plus [limite]. Echoue si le serveur ne repond
  /// pas ; un fil refuse rend une page vide.
  Future<PageMessagesFil> messagesAvant(
    String filId,
    String avantId, {
    int limite = taillePage,
  });
}

/// PERF-C (29/11/2026) : ou reprendre la liste des fils, tel que le serveur le
/// lit (`com_lister_fils_resume`, `p_avant_activite` et `p_avant_id`) :
/// l'activite (dernier message, sinon creation) et l'identifiant du dernier
/// fil recu. L'activite est gardee telle que le serveur l'a ecrite, a la
/// microseconde : jamais reconstruite par l'appareil.
@immutable
class CurseurFils {
  /// Cree le curseur.
  const CurseurFils({required this.activite, required this.id});

  /// L'activite du dernier fil recu, texte du serveur.
  final String activite;

  /// L'identifiant du dernier fil recu.
  final String id;

  @override
  bool operator ==(Object other) =>
      other is CurseurFils && other.activite == activite && other.id == id;

  @override
  int get hashCode => Object.hash(activite, id);
}

/// Une page de la liste des fils.
class PageFils {
  /// Cree la page.
  PageFils({required List<ResumeFil> fils, this.suivante})
    : fils = List<ResumeFil>.unmodifiable(fils);

  /// Les fils metier de la page, de l'activite la plus recente a la plus
  /// ancienne.
  final List<ResumeFil> fils;

  /// Ou lire la page suivante, ou `null` : c'est la derniere.
  final CurseurFils? suivante;
}

/// PERF-C (29/11/2026) : la liste des fils par pages de [taillePage], chaque
/// fil avec son seul dernier message (`com_lister_fils_resume`, PERF-S #767).
/// Avant, la liste lisait tous les messages de tous les fils (`com_lister_fils`,
/// 8,8 s et 18 Mo pour la direction au volume d'ouverture). Un port qui ne la
/// porte pas (demonstration, faux) rend toute la liste par
/// [PortMessagesMetier.fils] ; l'ecran ne demande alors rien de plus.
abstract interface class PortPagesFils {
  /// Le nombre de fils d'une page.
  static const int taillePage = 50;

  /// Une page de la liste : la premiere sans [apres] (la meme lecture que
  /// [PortMessagesMetier.fils]), sinon celle qui suit le curseur.
  Future<PageFils> pageFils({CurseurFils? apres});
}

/// PERF-C : lit les pages qui suivent [depuis], une a une, jusqu'a ce que
/// [assez] soit vrai ou que la liste soit finie ; [aChaquePage] recoit chaque
/// page lue. Rend le curseur ou reprendre (`null` : la liste est finie).
Future<CurseurFils?> lirePagesJusqua(
  PortPagesFils port, {
  required CurseurFils? depuis,
  required bool Function() assez,
  required void Function(PageFils page) aChaquePage,
}) async {
  CurseurFils? apres = depuis;
  while (apres != null && !assez()) {
    final PageFils page = await port.pageFils(apres: apres);
    aChaquePage(page);
    apres = page.fils.isEmpty ? null : page.suivante;
  }
  return apres;
}

/// PERF-C : toute la liste des fils, sans limite : toutes les pages d'un port
/// par pages, sinon [PortMessagesMetier.fils]. Pour une recherche : a des
/// milliers de fils, il faudra une recherche au serveur.
Future<List<ResumeFil>> lireTousLesFils(PortMessagesMetier port) async {
  if (port is! PortPagesFils) return port.fils();
  final PortPagesFils pages = port as PortPagesFils;
  final PageFils premiere = await pages.pageFils();
  final List<ResumeFil> tous = <ResumeFil>[...premiere.fils];
  await lirePagesJusqua(
    pages,
    depuis: premiere.suivante,
    assez: () => false,
    aChaquePage: (PageFils p) => tous.addAll(p.fils),
  );
  return tous;
}

/// PERF-C : vrai quand plus aucun fil a lire apres [curseur] ne peut etre
/// « nouveau » : un fil n'est nouveau que cree il y a moins de
/// [AppDelais.ageFilNouveau] (serveur, `com_fil_json`), et son activite
/// (dernier message, sinon creation) n'est jamais anterieure a sa creation.
/// La liste etant triee par activite decroissante, les fils suivants sont
/// plus anciens que le curseur. Un curseur illisible ne permet pas de
/// conclure : faux.
bool plusAucunNouveauApres(CurseurFils curseur, DateTime maintenant) {
  final DateTime? activite = DateTime.tryParse(curseur.activite);
  if (activite == null) return false;
  return activite.isBefore(maintenant.subtract(AppDelais.ageFilNouveau));
}

/// C3 PHOTOS DU CHAT (03/12/2026) : un port qui sait rendre les OCTETS des
/// images d'un fil, lus par le serveur, quand le navigateur ne lit pas
/// l'adresse signee. Facultatif (teste par `is`) : les autres ports gardent
/// le comportement d'avant. L'[AdresseImage] rendue porte ses `octets`.
abstract interface class OctetsImagesMessages {
  /// Les octets de la miniature [imageId] du fil [filId] ; les demandes d'un
  /// meme fil arrivees ensemble partent en UN appel. `null` : rien a rendre.
  Future<AdresseImage?> octetsMiniature(String filId, String imageId);

  /// Les octets de l'image complete [imageId] ; `null` : rien a rendre.
  Future<AdresseImage?> octetsImage(String filId, String imageId);

  /// Les octets de la miniature [imageId] deja lus et encore valables, sans
  /// attendre (l'apercu en grand les montre en attendant l'image complete).
  AdresseImage? octetsMiniatureGardes(String filId, String imageId);

  /// Les octets de l'image complete [imageId] deja lus et encore valables.
  AdresseImage? octetsImageGardes(String filId, String imageId);

  /// Notifie a chaque image gardee (revue du 04/12, point 2).
  Listenable get octetsArrives;

  /// Revue finale du 04/12, point 4 : abandonne la lecture de l'image
  /// complete [imageId] si elle attend encore son tour et que plus personne
  /// ne l'attend.
  void abandonnerOctetsImage(String filId, String imageId);

  /// Revue adverse finale du 04/12, point 2 : l'age du depot de l'image
  /// [imageId], calcule par la base (`age_s` de `message_image_lire_depot`),
  /// ou `null` s'il ne se lit pas.
  Future<Duration?> ageDepotImage(String imageId);

  /// Relecture adverse du 04/12, point 2 : abandonne le depot en attente de
  /// [imageId] et dit ce qu'il est devenu (verification du 04/12, point 1).
  Future<IssueAbandon> abandonnerDepotImage(String imageId);
}

/// Les cinq gestes d'images et de coeurs, tous refuses : pour les faux et les
/// ports qui ne portent pas encore le lot.
mixin SansImagesMessages {
  /// Aucun envoi d'image.
  Future<void> envoyerImage(
    String filId,
    String texte,
    String cleIdempotence,
    ImagePrete image, {
    ProgressionImage? progression,
  }) => Future<void>.error(const CapaciteIndisponible('COM-BR-02'));

  /// Aucun depot a annuler.
  Future<void> annulerImage(String imageId) => Future<void>.value();

  /// Aucune miniature.
  Future<Map<String, AdresseImage>> urlsMiniatures(
    String filId, {
    bool frais = false,
  }) => Future<Map<String, AdresseImage>>.value(const <String, AdresseImage>{});

  /// Aucune image.
  Future<AdresseImage?> urlImage(String filId, String imageId) =>
      Future<AdresseImage?>.value();

  /// Aucun coeur.
  Future<EtatCoeur> aimer(String messageId) =>
      Future<EtatCoeur>.error(const CapaciteIndisponible('COM-BR-02'));

  /// Aucun coeur.
  Future<EtatCoeur> nePlusAimer(String messageId) =>
      Future<EtatCoeur>.error(const CapaciteIndisponible('COM-BR-02'));
}

/// Les Messages metier tant qu'aucun contrat n'existe : tout rend
/// [CapaciteIndisponible], jamais une liste vide ni un faux succes.
class MessagesMetierIndisponibles
    with SansImagesMessages
    implements PortMessagesMetier {
  /// Cree l'implementation.
  const MessagesMetierIndisponibles();

  @override
  Future<List<ResumeFil>> fils() =>
      Future<List<ResumeFil>>.error(const CapaciteIndisponible('COM-BR-01'));

  @override
  Future<FilMetier?> fil(String filId) =>
      Future<FilMetier?>.error(const CapaciteIndisponible('COM-BR-01'));

  @override
  Future<FilMetier?> filPourObjet(TypeObjetLie type, String objetId) =>
      Future<FilMetier?>.error(const CapaciteIndisponible('COM-BR-01'));

  @override
  Future<FilMetier?> ouvrirConversation(ConversationPossible conversation) =>
      Future<FilMetier?>.error(const CapaciteIndisponible('COM-BR-01'));

  @override
  Future<List<ConversationPossible>> conversationsPourObjet(
    TypeObjetLie type,
    String objetId,
  ) => Future<List<ConversationPossible>>.error(
    const CapaciteIndisponible('COM-BR-01'),
  );

  @override
  Future<void> marquerLu(String filId) =>
      Future<void>.error(const CapaciteIndisponible('COM-BR-01'));

  @override
  Future<void> envoyer(String filId, String texte, String cleIdempotence) =>
      Future<void>.error(const CapaciteIndisponible('COM-BR-02'));
}

/// Les Messages metier employes par l'application. `lib/main.dart` ne
/// branche rien avant BR-1 ; la demonstration le remplace par
/// `overrideWithValue`, sous `environnementAutoriseDemo`.
final Provider<PortMessagesMetier> portMessagesMetierProvider =
    Provider<PortMessagesMetier>(
      (Ref ref) => const MessagesMetierIndisponibles(),
    );
