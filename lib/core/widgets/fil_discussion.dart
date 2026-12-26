// Un fil de discussion generique : messages, champ de saisie, envoi honnete
// (CT-6, premier composant de fil du depot, prouve absent dans
// `14_controleur/CONTROLEUR_EXISTING_MAPPING.md`).
//
// Aucune logique de role ici : les textes, les messages et l'envoi viennent
// de l'ecran appelant. Le composant ne promet rien qu'il ne tient : un
// message ecrit reste « en cours » tant que l'envoi n'a pas repondu, passe a
// « envoye » sur reponse, et a « echec » avec « Reessayer » sinon, sa saisie
// gardee (jamais de faux succes).
//
// COM-FUS : chaque message ecrit porte un identifiant local unique, transmis
// a l'envoi ([FilDiscussion.onEnvoyerMessage]) : l'ecran y attache sa cle
// d'idempotence (COM-BR-02), rejouee au nouvel essai de CETTE bulle, meme si
// deux bulles ont le meme texte. Un message peut porter un complement sous
// son texte ([MessageFil.complement], par exemple le lecteur d'un vocal).
//
// COM-RC (revue COM-R) :
// - R-02 : a texte agrandi ou sur une vue basse, l'en-tete defile avec les
//   messages (premier element de la liste), et la saisie aussi, apres le
//   dernier message (COM-RC tour 3) ; les actions de l'espace de travail
//   (retour, panneau de contexte) se posent dans la rangee de l'en-tete ;
//   sinon, la saisie, vocal compris, est bornee a 40 % de la hauteur et
//   defile elle-meme ;
// - R-04 : pendant l'enregistrement et la pre-ecoute d'un vocal, son
//   panneau remplace la rangee texte (un seul « Envoyer » a l'ecran) ;
// - R-22 : le fil porte la persistance du brouillon de son champ
//   ([FilDiscussion.cleBrouillon]) et accepte un controleur exterieur ; la
//   persistance (`PersistanceBrouillon`) est celle qu'emploie aussi le
//   composer de reponse de la Communaute (COM-RC tour 2) ;
// - R-24 : un fil sans message le dit (« Aucun message pour le moment ») ;
// - R-25 : Ctrl+Entree (Cmd+Entree) envoie, Entree garde le saut de ligne ;
// - R-07 : un mode lecture seule ([FilDiscussion.lectureSeule]) : les memes
//   bulles, l'en-tete qui defile avec elles, puis la phrase qui dit la
//   limite ; ni champ ni bouton. Messages metier et canaux du Studio le
//   lisent tous deux, au lieu de leurs deux copies.
//
// COM-RC tour 4 (contre-verification COM-R-2) :
// - N-1 : quand l'en-tete defile (texte agrandi, vue basse, lecture seule),
//   une ligne compacte de contexte ([FilDiscussion.enteteCompacte] :
//   interlocuteur, objet, et les actions de l'espace dont (i)) reste fixe
//   au-dessus de la liste ; le reste de l'en-tete
//   ([FilDiscussion.enteteSuite]) defile. Le fil ne s'ouvre plus jamais
//   sans son contexte, a 390 en texte x1 comme a 320 en texte x2 ;
// - N-3 : vider le champ a l'envoi n'efface pas le brouillon ; il n'est
//   efface qu'a l'accuse, si le champ est encore vide et que plus rien
//   n'attend ;
// - N-4 : [FilDiscussion.demandeSaisieVisible] ramene la saisie a l'ecran
//   quand elle defile avec les messages (entree dans le Focus du Studio) ;
// - N-6 : les seuils de bascule viennent de `SeuilsTexteAgrandi` ;
// - N-9 : une marge basse sous la saisie bornee quand le panneau vocal
//   l'occupe : il ne touche plus la barre de navigation ni le bord.
//
// COM-RC tour 5, lot H (COM-R-3, section 7.3, et decisions du directeur) :
// - constat 1 : le brouillon d'un message s'efface a SON accuse, meme
//   arrive apres la fermeture du fil, s'il garde encore ce texte ; un echec
//   ne bloque plus rien, et un texte envoye ne revient jamais dans le champ ;
// - constat 2 : en lecture seule, l'en-tete complet reste fixe hors texte
//   agrandi et hors vue basse ; la ligne compacte n'y sert que quand la
//   hauteur l'exige ;
// - constat 3 (N-9) : quand le panneau vocal occupe la saisie bornee, sa
//   borne monte et la saisie va a son bas : le panneau se lit en entier ;
//   dans la liste, le fil va a son bas ;
// - constat 8 : la ligne compacte porte le retour de la page
//   ([FilDiscussion.retourCompacte]) quand la tete de la page defile ;
// - decision « Focus a 320 » : [FilDiscussion.saisieReduite] reduit la
//   saisie a une ligne a texte agrandi sur un telephone etroit, tant que le
//   champ est vide et sans focus : une bulle au moins reste a l'ecran ;
// - decision R-28 : un micro a cote d'« Envoyer » ouvre l'enregistrement
//   ([MicroVocalFil], [DemandeVocalFil]), a la place du lien sous le champ.
// - contre-verification du lot H : un texte en attente d'accuse est tenu
//   par la persistance (`PersistanceBrouillon.marquerEnAttente`) ; un fil
//   rouvert avant l'accuse ne le remet pas dans son champ, et a l'accuse un
//   fil qui montre encore ce texte remis, sans modification, vide son champ.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart'
    show ValueListenable, precisionErrorTolerance;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show
        RenderSliverList,
        RenderSliverMultiBoxAdaptor,
        SliverGeometry,
        SliverMultiBoxAdaptorParentData;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../accessibilite/sens_du_contenu.dart';
import '../accessibilite/texte_agrandi.dart';
import '../communications/apercu_image.dart';
import '../communications/image_bulle.dart';
import '../communications/image_message.dart';
import '../communications/pastille_coeur.dart';
import '../communications/persistance_brouillon.dart';
import '../communications/phrases_images.dart';
import '../communications/port_brouillons.dart';
import '../communications/texte_contact_masque.dart';
import '../communications/trace_envoi_image.dart';
import '../communications/visibilite_onglet.dart';
import '../fichiers/compression_image.dart';
import '../fichiers/selecteur_image.dart';
import '../fluidite/action_anticipee.dart';
import '../fraicheur/avis_ephemere.dart';
import '../fraicheur/avis_flottant.dart' show PorteeAvis;
import '../i18n/dates_appareil.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../mouvement/apparition_douce.dart';
import '../mouvement/mouvement.dart';
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../tc_horloge/mon_horloge.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_delais.dart';
import '../theme/app_elevation.dart';
import '../theme/app_gabarit.dart';
import '../theme/app_metriques.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../video/garde_fermeture.dart';
import 'avatar_tile.dart' show AppAvatar;
import 'bouton_icone.dart';
import 'empty_state.dart';
import 'espace_travail_adaptatif.dart';
import 'lien_fleche.dart' show EncreLienSurFond, LienFleche;
import 'menu_actions.dart';
import 'menu_commun.dart' show MenuAncreControleur;
import 'page_shell.dart';
import 'pressable.dart';
import 'zone_saisie.dart';

/// Le raccourci d'envoi au clavier (R-25) : Ctrl+Entree, ou Cmd+Entree sur
/// Mac, declenche [onEnvoyer] quand le focus est dans [child]. Entree seule
/// n'est pas prise : elle garde le saut de ligne du champ.
Widget raccourciEnvoi({
  required VoidCallback onEnvoyer,
  required Widget child,
}) => CallbackShortcuts(
  bindings: <ShortcutActivator, VoidCallback>{
    const SingleActivator(LogicalKeyboardKey.enter, control: true): onEnvoyer,
    const SingleActivator(LogicalKeyboardKey.enter, meta: true): onEnvoyer,
    const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
        onEnvoyer,
    const SingleActivator(LogicalKeyboardKey.numpadEnter, meta: true):
        onEnvoyer,
  },
  child: child,
);

/// Ce qu'un panneau vocal pose dans [FilDiscussion.emplacementVocal] dit au
/// fil (R-04) : [ouvert] pendant l'enregistrement, la pre-ecoute et l'envoi,
/// la rangee texte s'efface ; ferme, elle revient, son texte garde.
class PanneauVocalFil extends Notification {
  /// Cree l'avis.
  const PanneauVocalFil({required this.ouvert});

  /// Vrai quand le panneau vocal occupe la saisie.
  final bool ouvert;
}

/// Ce que le composer vocal pose dans [FilDiscussion.emplacementVocal] dit
/// de son micro (decision R-28) : [disponible], le fil pose le bouton micro
/// a cote d'« Envoyer » ; sinon, aucun bouton qui ne peut aboutir.
class MicroVocalFil extends Notification {
  /// Cree l'avis.
  const MicroVocalFil({required this.disponible});

  /// Vrai quand un enregistreur repond et qu'un enregistrement peut partir.
  final bool disponible;
}

/// La portee par laquelle le micro de la rangee d'envoi demande un
/// enregistrement au composer vocal (decision R-28) : chaque toucher
/// incremente [demandes]. Hors d'un fil, le composer garde son entree
/// « Enregistrer un message vocal ».
class DemandeVocalFil extends InheritedWidget {
  /// Cree la portee.
  const DemandeVocalFil({
    required this.demandes,
    required super.child,
    super.key,
  });

  /// Le compteur des touchers du micro.
  final ValueListenable<int> demandes;

  /// Les demandes du fil qui entoure [context], ou `null` hors d'un fil.
  static ValueListenable<int>? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DemandeVocalFil>()?.demandes;

  @override
  bool updateShouldNotify(DemandeVocalFil ancien) =>
      !identical(ancien.demandes, demandes);
}

/// Un message deja connu du fil (lu depuis le serveur ou la demonstration).
@immutable
class MessageFil {
  /// Cree le message.
  const MessageFil({
    required this.id,
    required this.auteur,
    required this.texte,
    required this.horodatage,
    required this.deSoi,
    this.complement,
    this.annonceTexte,
    this.remise,
    this.instant,
    this.image,
    this.coeurs = 0,
    this.aimeParMoi = false,
    this.avatarAuteur,
    this.idLocal,
    this.cleEnvoiConnue = false,
  });

  /// PE-D1 : l'identifiant de la bulle locale dont ce message est la copie
  /// confirmee, retrouve par la CLE D'ENVOI que le serveur rend (jamais par le
  /// texte) ; `null` sinon. La bulle locale s'efface devant lui, quel que soit
  /// son etat (en cours, en echec) : le message est parti.
  final String? idLocal;

  /// PE-D1 : vrai quand le serveur a rendu la cle d'envoi de ce message (un
  /// message de soi lu par `com_lire_fil_page`). Il n'est alors jamais
  /// rapproche d'une bulle locale par son texte : deux messages au meme texte
  /// restent deux messages.
  final bool cleEnvoiConnue;

  /// PX-BULLE : l'avatar d'un compte officiel (Praxis) qui parle, de
  /// [AppAvatar.petit] de diametre, ou `null` : une bulle ordinaire, sans
  /// avatar. Quand il est donne, la bulle porte aussi le nom de son auteur,
  /// meme dans une conversation a deux ; le toucher du nom ou de l'avatar ouvre
  /// le panneau de contexte (le profil du compte officiel).
  final Widget? avatarAuteur;

  /// L'image du message, ou `null`.
  final ImageMessage? image;

  /// Le nombre de coeurs donnes.
  final int coeurs;

  /// La personne qui lit a donne le sien.
  final bool aimeParMoi;

  /// Identifiant stable, pour qu'un message ne soit jamais annonce deux fois.
  final String id;

  /// Le nom de l'auteur tel qu'il s'affiche : « Vous », « Administration ».
  final String auteur;

  /// Le texte du message.
  final String texte;

  /// La date et l'heure, deja mises en mots par l'ecran.
  final String horodatage;

  /// Vrai pour un message de la personne qui lit le fil.
  final bool deSoi;

  /// Ce qui se pose sous le texte dans la bulle, ou `null` : rien.
  final Widget? complement;

  /// Le texte annonce a l'arrivee du message, quand il differe de [texte]
  /// (un vocal se dit par sa duree) ; `null` : [texte].
  final String? annonceTexte;

  /// Pour un message de soi, envoye ou lu par l'autre partie ; `null` : aucun
  /// signe (le fil ne connait pas la lecture de l'autre).
  final RemiseMessage? remise;

  /// L'instant du message (UTC), d'ou viennent l'heure sous la bulle, les
  /// groupes de messages rapproches et les separateurs de jour ; `null` : le
  /// fil ne les calcule pas et garde [horodatage] sous la bulle.
  final DateTime? instant;
}

/// Ou en est un message de soi. Trois signaux, jamais la couleur seule :
/// l'icone (horloge, une coche, deux coches), le mot (« Envoi en cours », «
/// Envoye », « Lu ») et l'encre (pale tant qu'il n'est pas lu, foncee une fois
/// lu).
enum RemiseMessage {
  /// L'envoi n'a pas encore repondu.
  enCours,

  /// Le serveur l'a recu ; l'autre partie ne l'a pas encore lu.
  envoye,

  /// L'autre partie l'a lu.
  lu,
}

/// Les textes du fil, fournis par l'ecran (cles i18n de son role).
@immutable
class TextesFilDiscussion {
  /// Cree les textes.
  const TextesFilDiscussion({
    required this.aideChamp,
    required this.libelleChamp,
    required this.envoyer,
    required this.champVide,
    required this.enCours,
    required this.envoye,
    required this.echec,
    required this.reessayer,
    required this.auteurSoi,
    required this.annonce,
    this.aucunMessageTitre,
    this.aucunMessage,
    this.brouillonRestaure,
    this.lu,
  });

  /// L'aide dans le champ vide : « Repondre a l'administration… ».
  final String aideChamp;

  /// L'etiquette du champ, lue par le lecteur d'ecran.
  final String libelleChamp;

  /// Le libelle du bouton d'envoi.
  final String envoyer;

  /// Pourquoi le bouton est inactif quand le champ est vide.
  final String champVide;

  /// Etat d'un message en cours d'envoi.
  final String enCours;

  /// Etat d'un message envoye (sur reponse seulement).
  final String envoye;

  /// Etat d'un message en echec, sa saisie gardee.
  final String echec;

  /// Le libelle du nouvel essai.
  final String reessayer;

  /// Le nom de l'auteur des messages ecrits ici : « Vous ».
  final String auteurSoi;

  /// L'annonce d'un message arrive pendant la lecture du fil.
  final String Function(String auteur, String texte) annonce;

  /// Le titre de l'etat vide (R-24) ; `null` : « Aucun message pour le
  /// moment ».
  final String? aucunMessageTitre;

  /// La phrase de l'etat vide ; `null` : celle du socle.
  final String? aucunMessage;

  /// La phrase dite tant qu'un brouillon remis n'a pas ete touche ; `null` :
  /// « Brouillon restaure ».
  final String? brouillonRestaure;

  /// L'etat d'un message de soi lu par l'autre partie ; `null` : « Lu ».
  final String? lu;
}

/// L'etat d'envoi d'un message ecrit dans le fil.
/// Un envoi refuse pour une cause que « Reessayer » ne change pas (une limite
/// du jour, par exemple) : [phrase] dit la cause en mots simples sous le
/// message gardé, sans bouton qui ne pourrait pas aboutir (K-56, K-59).
class EnvoiRefuse implements Exception {
  /// Cree le refus.
  const EnvoiRefuse(this.phrase);

  /// La phrase du refus, deja traduite.
  final String phrase;
}

/// PE-D1 (relecture adverse 2) : un envoi non confirme dont la cause est
/// connue et qu'un nouvel essai peut lever (la session a pris fin, par
/// exemple) : un echec ordinaire, brouillon garde et « Reessayer », avec
/// [cause] dite au-dessus. Jamais reessaye seul.
class EnvoiNonConfirme implements Exception {
  /// Cree l'echec ; [cause] : la phrase deja traduite.
  const EnvoiNonConfirme(this.cause);

  /// La cause, en mots simples.
  final String cause;

  @override
  String toString() => 'EnvoiNonConfirme($cause)';
}

/// PE-D1 : un envoi coupe en route (reseau, delai depasse), sans reponse du
/// serveur. Le fil le reessaie seul, sous la meme cle d'envoi
/// ([FilDiscussion.delaisReessai]), puis propose « Reessayer » : jamais deux
/// messages, puisque la cle est la meme. Un refus du serveur, lui, est un
/// [EnvoiRefuse] et n'est jamais reessaye.
class EnvoiCoupe implements Exception {
  /// Cree la coupure ; [cause] sert au journal seulement, jamais a l'ecran.
  const EnvoiCoupe([this.cause]);

  /// L'erreur d'origine.
  final Object? cause;

  @override
  String toString() => 'EnvoiCoupe($cause)';
}

enum EtatEnvoiMessage {
  /// L'envoi n'a pas encore repondu.
  enCours,

  /// L'envoi a repondu.
  envoye,

  /// L'envoi a echoue : le texte est garde, « Reessayer » est propose.
  echec,
}

class _MessageLocal {
  _MessageLocal(
    this.id,
    this.texte,
    this.brut,
    this.action, {
    required this.cree,
    this.source,
  });

  /// L'heure de l'envoi : la bulle garde sa place dans l'ordre du fil, meme en
  /// echec.
  final DateTime cree;

  /// L'identifiant du message serveur des qu'il est cree, et celui du depot de
  /// l'image. La bulle locale le garde : la copie serveur du meme message ne
  /// s'affiche pas a cote d'elle.
  String? idMessage;
  String? idImage;

  /// La photo choisie, pour une bulle d'image.
  final Uint8List? source;

  /// Prete (reduite, miniature faite) : la place de l'image est connue.
  ImagePrete? prete;

  /// La preparation en cours, gardee apres sa borne : « Reessayer » l'attend de
  /// nouveau au lieu de relancer une compression. Oubliee si elle echoue.
  Future<ImagePrete>? preparation;

  /// L'envoi de l'image, de 0 a 1.
  final ValueNotifier<double> progression = ValueNotifier<double>(0);

  /// La phrase d'un echec que « Reessayer » peut changer (panne passagere).
  String? precision;

  final String id;
  final String texte;

  /// Le texte du champ tel qu'il etait a l'envoi, donc tel que le brouillon
  /// le garde (constat 1).
  final String brut;

  /// L'envoi passe par l'outil commun d'affichage anticipe
  /// (`lib/core/fluidite/action_anticipee.dart`), sous la cle fixe [id] : «
  /// Reessayer » rejoue la meme. Un message est un CONTENU : en echec, sa bulle
  /// reste a sa place, « non confirme », avec « Reessayer » et « Supprimer »
  /// (menu de la bulle).
  final ActionAnticipee action;

  EtatEnvoiMessage get etat => switch (action.etat) {
    EtatAnticipe.enCours => EtatEnvoiMessage.enCours,
    EtatAnticipe.confirme => EtatEnvoiMessage.envoye,
    EtatAnticipe.echec => EtatEnvoiMessage.echec,
  };

  /// PE-D1 : la copie confirmee de ce message est revenue du serveur (meme cle
  /// d'envoi) : la bulle s'efface et les essais automatiques s'arretent.
  bool vuSurServeur = false;

  /// La phrase du refus quand l'envoi est refuse pour une cause que
  /// reessayer ne change pas (K-59) ; `null` : echec ordinaire. Notee par
  /// l'envoi lui-meme (voir `_envoyer`), avant que l'outil ne passe la bulle
  /// en echec.
  String? refus;
}

/// Le fil : la liste des messages, puis le champ et le bouton d'envoi ; ou, en
/// lecture seule ([lectureSeule]), la phrase qui dit la limite.
///
/// A poser dans une zone de hauteur bornee (`PageShell(defilante: false)`) : la
/// liste defile, le champ reste visible au-dessus du clavier (W-2411). Entree
/// fait un retour a la ligne ; le bouton envoie, et Ctrl+Entree (Cmd+Entree)
/// aussi (UX_REVIEW_08 ligne 12 e, R-25). Un message arrive ou ecrit apres
/// l'ouverture est annonce une fois (region live polie) ; ceux presents a
/// l'ouverture ne le sont pas.
///
/// A texte agrandi (au moins 150 %) ou sous 480 points de hauteur
/// (`SeuilsTexteAgrandi`), l'en-tete defile avec les messages, et la saisie
/// aussi, apres le dernier message : le fil s'ouvre sur le bas de la saisie, «
/// Envoyer » entier. La ligne compacte de contexte ([enteteCompacte]), elle,
/// reste fixe au-dessus (N-1). Sinon, la saisie reste sous la liste et ne prend
/// jamais plus de [partSaisieMax] de la hauteur de l'ecran, ni plus de
/// [partSaisieFilMax] de celle du fil (clavier ouvert) : au-dela, elle defile
/// (R-02).
class FilDiscussion extends StatefulWidget {
  /// Cree le fil, avec [onEnvoyer] ou [onEnvoyerMessage], ou en lecture
  /// seule avec [lectureSeule].
  const FilDiscussion({
    required this.messages,
    required this.textes,
    super.key,
    this.onEnvoyer,
    this.onEnvoyerMessage,
    this.entete,
    this.enteteCompacte,
    this.enteteSuite,
    this.demandeSaisieVisible = 0,
    this.emplacementPieceJointe,
    this.emplacementVocal,
    this.controleur,
    this.defilement,
    this.cleBrouillon,
    this.lectureSeule,
    this.retourCompacte,
    this.saisieReduite = false,
    this.pleinEcran = false,
    this.afficherAuteur = true,
    this.horloge = DateTime.now,
    this.prendTeteDePage = true,
    this.images,
    this.onAimer,
    this.onEnvoyerImage,
    this.onAnnulerImage,
    this.choisirImage = choisirImageSysteme,
    this.preparer = preparerImage,
    this.deuxChoixPhoto,
    this.plusAnciens = false,
    this.onPlusAnciens,
    this.delaisReessai = delaisReessaiParDefaut,
    this.recalage = 0,
    this.onVu,
  }) : assert(
         lectureSeule != null || onEnvoyer != null || onEnvoyerMessage != null,
         'FilDiscussion demande onEnvoyer, onEnvoyerMessage ou lectureSeule.',
       );

  /// Les messages connus, du plus ancien au plus recent.
  final List<MessageFil> messages;

  /// Les adresses des images du fil (miniatures en UNE demande par fil, image
  /// complete a l'ouverture) ; `null` : aucune image.
  final SourceImagesFil? images;

  /// Pose (`true`) ou retire (`false`) son coeur sur le message ; l'affichage
  /// est immediat, retour arriere si l'appel echoue. `null` : pas de coeur.
  final Future<EtatCoeur> Function(String messageId, bool aime)? onAimer;

  /// Envoie un message avec son image (texte, image prete, progression). `null`
  /// : l'icone image n'est pas rendue (fil en lecture seule, ou compte eleve de
  /// moins de 18 ans : le serveur refuse de toute facon, l'ecran ne montre pas
  /// un bouton voue a l'echec).
  final Future<void> Function(
    String idLocal,
    String texte,
    ImagePrete image,
    ProgressionImage progression,
  )?
  onEnvoyerImage;

  /// Abandonne le depot d'une bulle d'image supprimee apres un echec
  /// (`message_image_annuler`). `null` : la bulle disparait seule.
  final Future<void> Function(String imageId)? onAnnulerImage;

  /// Le choix d'une photo (le selecteur du systeme ; les tests le remplacent).
  final ChoixImage choisirImage;

  /// La preparation d'une photo sur l'appareil ([preparerImage] ; les tests la
  /// remplacent).
  final Future<ImagePrete> Function(Uint8List source) preparer;

  /// Vrai : l'icone image ouvre deux choix (« Prendre une photo », « Choisir
  /// dans la galerie »). `null` : vrai sur Android et iOS hors navigateur.
  final bool? deuxChoixPhoto;

  /// Les textes du fil.
  final TextesFilDiscussion textes;

  /// PE-D1 (chargement par pages) : il reste des messages plus anciens que
  /// [messages] sur le serveur. Le haut du fil porte alors une rangee
  /// « Chargement des messages precedents », et [onPlusAnciens] est appele
  /// quand la lecture s'en approche.
  final bool plusAnciens;

  /// PE-D1 : charge la page precedente ; le futur se termine quand l'ecran a
  /// ajoute ses messages en tete de [messages], et echoue sinon (« Les
  /// messages precedents ne se sont pas charges. », « Reessayer »). La
  /// position de lecture ne saute pas. `null` : rien a charger.
  final Future<void> Function()? onPlusAnciens;

  /// PE-D1 (reessai automatique) : les attentes entre deux essais d'un envoi
  /// coupe ([EnvoiCoupe]), sous la meme cle ; vide : aucun essai automatique.
  /// Seulement pour [onEnvoyerMessage] (une cle par bulle) : [onEnvoyer] n'a
  /// pas de cle, un nouvel essai pourrait doubler le message.
  final List<Duration> delaisReessai;

  /// PE-D1 (relecture adverse 2) : change quand l'ecran a du repartir des
  /// messages les plus recents (trop de messages arrives d'un coup pour
  /// combler l'ecart) : la lecture se cale alors sur le dernier message, la
  /// ou la personne retrouve le fil, et la rangee du haut ramene la suite.
  final int recalage;

  /// Le dernier message recu vient d'etre vu : sa fin a ete a l'ecran, ou la
  /// conversation, deja en bas, descend jusqu'a lui ; l'application au premier
  /// plan. Dit une fois a l'ouverture, puis une fois par arrivee ; tant qu'on
  /// lit plus haut, il attend.
  final VoidCallback? onVu;

  /// Les attentes par defaut : trois essais de plus, en douze secondes.
  static const List<Duration> delaisReessaiParDefaut = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 8),
  ];

  /// La rangee des messages precedents (chargement ou echec), pour les tests.
  static const Key clePlusAnciens = ValueKey<String>('fil-discussion-anciens');

  /// L'envoi d'un texte : le futur se termine sur la reponse, et echoue si
  /// le message n'est pas parti. Ignore si [onEnvoyerMessage] est donne.
  final Future<void> Function(String texte)? onEnvoyer;

  /// L'envoi d'un message avec son identifiant local, unique et stable d'un
  /// essai a l'autre de la meme bulle : l'ecran y attache sa cle d'idempotence.
  final Future<void> Function(String idLocal, String texte)? onEnvoyerMessage;

  /// Un en-tete pose au-dessus des messages, ou `null` : rien n'est rendu, le
  /// fil reste celui du controleur.
  final Widget? entete;

  /// La ligne compacte du contexte (interlocuteur, objet), ou `null`. Quand
  /// l'en-tete defile avec les messages (texte agrandi, vue basse, lecture
  /// seule), elle remplace [entete] et reste FIXE au-dessus de la liste, avec
  /// les actions de l'espace (retour, (i)) : le fil s'ouvre toujours sur son
  /// contexte (N-1). Sans elle, [entete] defile, comme avant.
  final Widget? enteteCompacte;

  /// Ce qui, de l'en-tete, defile avec les messages sous [enteteCompacte]
  /// (badge d'attention, « Mode focus »), ou `null` : rien.
  final Widget? enteteSuite;

  /// Un jeton : quand il change et que la saisie defile avec les messages,
  /// le fil va a son bas, la saisie entiere a l'ecran (N-4, entree dans le
  /// Focus du Studio). Hors de ce cas, rien ne bouge.
  final int demandeSaisieVisible;

  /// Ce qui se joint au message en preparation (cartes des pieces, entree
  /// « Joindre un fichier »), pose juste au-dessus du champ ; `null` : rien.
  final Widget? emplacementPieceJointe;

  /// L'emplacement du message vocal, pose sous le champ ; `null` par defaut :
  /// rien n'est rendu, aucune place n'est reservee.
  final Widget? emplacementVocal;

  /// Le controleur du champ, quand l'ecran doit le tenir (restauration du
  /// Focus) ; `null` : le fil a le sien. Un controleur donne n'est jamais
  /// libere par le fil.
  final TextEditingController? controleur;

  /// Le controleur de la liste des messages, quand l'ecran doit la suivre
  /// (garder la fin du fil visible a l'ouverture du clavier) ; `null` : le
  /// fil a le sien. Un controleur donne n'est jamais libere par le fil.
  final DefilementFil? defilement;

  /// L'endroit du brouillon du champ, ou `null` : aucun brouillon. Le texte est
  /// garde a chaque frappe et remis a la reouverture, avec la phrase «
  /// Brouillon restaure » ; un envoi vide le champ, donc efface le brouillon
  /// (R-22).
  final CleBrouillon? cleBrouillon;

  /// La phrase qui dit pourquoi on ne peut pas ecrire ici (« Vous pouvez lire
  /// ce canal. L'ecriture n'y est pas ouverte pour vous. »), ou `null` : le
  /// fil s'ecrit. Donnee, le fil se lit seulement : ni champ, ni bouton
  /// grise, ni brouillon ; l'en-tete defile avec les messages, la phrase se
  /// pose sous eux (R-07).
  final String? lectureSeule;

  /// Le retour de la page (vers la liste des conversations), ou `null`.
  /// Quand la tete de la page defile avec les messages (texte agrandi, vue
  /// basse), son disque retour quitte l'ecran : le fil pose alors ce retour
  /// au debut de la ligne compacte, qui reste fixe (constat 8). Inutile
  /// quand l'espace de travail confie deja son retour a l'en-tete.
  final VoidCallback? retourCompacte;

  /// Vrai en Focus du Studio : a texte agrandi sur un telephone etroit (ecran
  /// de moins de [largeurReduite]), la saisie se reduit a une ligne (le champ,
  /// et le micro) tant que le champ est vide et n'a pas le focus ; elle reprend
  /// sa forme entiere des qu'on y ecrit ou qu'il prend le focus. Une bulle au
  /// moins reste a l'ecran.
  final bool saisieReduite;

  /// Le fil est une page a lui, comme dans toute messagerie. Aucun en-tete ni
  /// tete de page : la barre de la conversation est posee au-dessus par
  /// l'appelant. Les messages sont la seule zone qui defile, en ordre inverse
  /// (le dernier message est le bas de la liste, il y reste quand le clavier
  /// s'ouvre) ; la saisie est fixe en bas, sans phrase d'aide, et grandit
  /// jusqu'a cinq lignes puis defile en elle-meme.
  final bool pleinEcran;

  /// Vrai (par defaut), le nom de l'auteur se lit sur les messages recus
  /// (conversation de groupe, canal) ; faux dans une conversation a deux, ou le
  /// nom de l'autre est deja dans la barre. Les messages de soi ne portent
  /// jamais de nom ; le lecteur d'ecran annonce toujours l'auteur.
  final bool afficherAuteur;

  /// Vrai (par defaut), un fil qui porte son en-tete prend la tete de la page
  /// qui la lui confie (`PageShell(teteAvecLaListe:)`) ; faux, il la laisse a
  /// la page : sur ordinateur et tablette, la liste des conversations est a
  /// cote du fil, la tete reste au-dessus des deux colonnes, une seule fois.
  final bool prendTeteDePage;

  /// L'heure courante, pour dire « Aujourd'hui » et « Hier » sur les
  /// separateurs de jour.
  final DateTime Function() horloge;

  /// A cette distance de la fin au plus, on y est encore : un message recu fait
  /// descendre jusqu'a lui. Plus haut, on lit : rien ne bouge.
  static const double presDeLaFin = AppSpacing.xxxl * 2;

  /// La largeur sous laquelle [saisieReduite] s'applique (320 oui, 360 et
  /// 390 non).
  static const double largeurReduite = 360;

  /// La part de la colonne qu'une bulle prend au plus.
  static const double partBulle = 0.75;

  /// La largeur qu'une bulle ne depasse jamais sur ordinateur.
  static const double largeurBulleMax = 560;

  /// La marge toujours libre du cote oppose a la bulle.
  static const double margeOpposee = AppSpacing.respiration;

  /// L'ecart au plus entre deux messages d'un meme auteur pour qu'ils forment
  /// un groupe.
  static const Duration ecartGroupe = Duration(minutes: 5);

  /// La part de la hauteur de l'ecran que la saisie occupe au plus (R-02).
  static const double partSaisieMax = 0.4;

  /// La part de la hauteur de l'ecran que la saisie occupe au plus quand le
  /// panneau vocal l'occupe (N-9) : le panneau, borne a la moitie de
  /// l'ecran, s'y lit en entier.
  static const double partSaisieVocalMax = 0.6;

  /// La part de la hauteur du fil que la saisie occupe au plus quand le
  /// panneau vocal l'occupe (N-9).
  static const double partSaisieFilVocalMax = 0.75;

  /// La part de la hauteur du fil que la saisie occupe au plus, quand le
  /// clavier logiciel la reduit : les messages gardent le reste.
  static const double partSaisieFilMax = 0.6;

  /// L'etat vide, pour les tests.
  static const Key cleAucunMessage = ValueKey<String>('fil-discussion-vide');

  /// La phrase « Brouillon restaure », pour les tests.
  static const Key cleBrouillonRestaure = ValueKey<String>(
    'fil-discussion-brouillon-restaure',
  );

  /// La zone de saisie (bornee, defilante), pour les tests.
  static const Key cleSaisie = ValueKey<String>('fil-discussion-saisie');

  /// La ligne compacte du contexte, fixe au-dessus de la liste, pour les
  /// tests (N-1).
  static const Key cleEnteteCompacte = ValueKey<String>(
    'fil-discussion-entete-compacte',
  );

  /// La marge sous la saisie bornee quand le panneau vocal l'occupe, pour
  /// les tests (N-9).
  static const Key cleMargeVocal = ValueKey<String>(
    'fil-discussion-marge-vocal',
  );

  /// La liste des messages, pour les tests.
  static const Key cleMessages = ValueKey<String>('fil-discussion-messages');

  /// La phrase de la lecture seule, pour les tests.
  static const Key cleLectureSeule = ValueKey<String>(
    'fil-discussion-lecture-seule',
  );

  /// Le champ de saisie, pour les tests.
  static const Key champKey = ValueKey<String>('fil-discussion-champ');

  /// Le bouton d'envoi, pour les tests.
  static const Key envoyerKey = ValueKey<String>('fil-discussion-envoyer');

  /// La hauteur sous laquelle la liste des messages n'est plus lisible : une
  /// bulle entiere, a l'echelle de texte de [context]. La bulle comptee est
  /// celle d'un message de deux lignes : son auteur, son texte, son pied, ses
  /// marges, et la respiration sous la liste. Un minimum fixe (96) ne laissait
  /// voir a 320 en texte double qu'une tranche de bulle (une bulle y mesure
  /// environ 200).
  static double minimumListe(BuildContext context) {
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    final TextTheme textes = Theme.of(context).textTheme;
    double ligne(TextStyle? style) {
      final double taille = style?.fontSize ?? 14;
      return echelle.scale(taille) * (style?.height ?? 1.2);
    }

    return AppSpacing.lg * 2 +
        ligne(textes.labelMedium) +
        AppSpacing.xs +
        ligne(textes.bodyLarge) * 2 +
        AppSpacing.sm +
        ligne(textes.bodySmall) +
        AppSpacing.lg;
  }

  /// Le micro a cote d'« Envoyer » (decision R-28), pour les tests. L'icone
  /// d'alerte et la ligne « Non confirme » d'une bulle en echec, qui ouvrent
  /// toutes deux le menu (tests).
  static const Key cleIconeEchec = ValueKey<String>(
    'fil-discussion-echec-icone',
  );
  static const Key cleLigneEchec = ValueKey<String>(
    'fil-discussion-echec-ligne',
  );

  /// La cle de l'icone « Joindre une image », pour les tests.
  static const Key cleImage = ValueKey<String>('fil-discussion-image');

  /// La phrase d'une photo dont l'envoi n'a pas abouti (image « en attente »
  /// rendue a son auteur, sans brouillon local : application fermee pendant
  /// l'envoi).
  static const Key cleEnvoiInabouti = ValueKey<String>(
    'fil-discussion-envoi-inabouti',
  );

  static const Key cleEnvoiEnAttente = ValueKey<String>(
    'fil-discussion-envoi-en-attente',
  );

  /// La phrase d'un choix de photo en echec.
  static const Key cleChoixEchec = ValueKey<String>(
    'fil-discussion-choix-echec',
  );

  static const Key cleMicro = ValueKey<String>('fil-discussion-micro');

  /// Le retour de la ligne compacte (constat 8), pour les tests.
  static const Key cleRetourCompacte = ValueKey<String>(
    'fil-discussion-retour-compacte',
  );

  @override
  State<FilDiscussion> createState() => _FilDiscussionState();
}

class _FilDiscussionState extends State<FilDiscussion>
    with PreneuseDeTete<FilDiscussion> {
  /// Le compteur des identifiants locaux, commun a tous les fils ouverts
  /// pendant la session : deux bulles, meme de deux fils, n'ont jamais le
  /// meme identifiant (une cle d'idempotence ne passe jamais de l'une a
  /// l'autre).
  static int _compteurSession = 0;

  static const Key _cleEntete = ValueKey<String>('fil-discussion-entete');

  /// La saisie garde son etat (texte, focus, panneau vocal) quand elle passe
  /// de sous la liste a dans la liste (texte agrandi, rotation).
  final GlobalKey _cleZoneSaisie = GlobalKey(
    debugLabel: 'FilDiscussion.saisie',
  );

  TextEditingController? _proprio;
  DefilementFil? _defilementPropre;
  DefilementFil get _defilement =>
      widget.defilement ?? (_defilementPropre ??= DefilementFil());

  final List<_MessageLocal> _locaux = <_MessageLocal>[];

  /// Les miniatures du fil, lues UNE fois (renouvelees a l'expiration, ou quand
  /// un message a une image que la lecture ne connait pas encore), et les
  /// images deja demandees.
  Map<String, AdresseImage> _miniatures = const <String, AdresseImage>{};
  final Set<String> _idsDemandes = <String>{};
  bool _miniaturesEnCours = false;

  /// Une lecture des miniatures a abouti : une image sans adresse n'en aura
  /// pas, l'image complete prend le relais.
  bool _miniaturesLues = false;

  /// Revue adverse finale du 04/12, point 4 : la derniere lecture de la
  /// liste a echoue (delai, refus du serveur, reseau). Les photos sans
  /// adresse lancent alors leur repli et le secours du serveur, et disent
  /// leur phrase avec « Reessayer » s'ils echouent aussi ; la liste est
  /// relue au retour du reseau.
  bool _listeEnEchec = false;
  ProviderSubscription<AsyncValue<bool>>? _reseauListe;
  DateTime _derniereLectureMiniatures = DateTime.fromMillisecondsSinceEpoch(0);

  /// Les coeurs affiches tout de suite, avant la reponse du serveur, et les
  /// appels en vol.
  final Map<String, EtatCoeur> _coeursLocaux = <String, EtatCoeur>{};
  final Set<String> _coeursEnVol = <String>{};
  bool _coeurEchec = false;

  /// Le selecteur de photo a echoue ; la phrase vraie reste sous le champ
  /// jusqu'au prochain choix.
  String? _choixEchec;
  // Lu a l'ouverture, dans [initState]. Un `late final` paresseux n'etait lu
  // qu'au premier besoin : dans une conversation vide, ce besoin venait avec le
  // retour du serveur du premier message envoye, qui passait alors pour «
  // present a l'ouverture » et gardait sa bulle locale a cote (deux bulles).
  // PE-D1 : une page plus ancienne chargee ensuite y entre aussi (ses messages
  // etaient la avant l'ouverture, ils ne sont ni annonces ni rapproches).
  late final Set<String> _presentsALOuverture;

  /// PE-D1 : la page precedente est demandee, ou sa derniere demande a echoue.
  bool _anciensEnCours = false;
  bool _anciensEchec = false;

  /// PE-D1 : la liste (non inversee), et ce qu'elle montre : ses rangees avant
  /// les messages, puis ses lignes.
  final GlobalKey _cleListe = GlobalKey(debugLabel: 'FilDiscussion.liste');
  int _rangeesAvant = 0;
  List<_Ligne> _lignesMontrees = const <_Ligne>[];

  /// PE-D1 : la page precedente s'ajoute, le message lu est tenu a sa place.
  bool _lectureTenue = false;

  /// On lit plus haut, et un message d'un autre est arrive dessous : le premier
  /// qu'on n'a pas vu, jusqu'a ce que la fin de la conversation soit a l'ecran.
  String? _premierNonVu;

  /// Ou cela a ete dit, une seule fois jusque-la, meme si cinq messages arrivent.
  AvisEphemereControleur? _avis;

  /// Faux sous une autre page, ou dans un onglet cache : l'avis attend.
  bool _aLEcran = true;

  /// L'application est-elle vue ? Cachee, ce qui arrive attend son retour.
  PortVisibilite? _visibilite;
  StreamSubscription<bool>? _retours;

  /// Le panneau vocal occupe-t-il la saisie (R-04) ?
  bool _vocalOuvert = false;

  /// La saisie defile-t-elle avec les messages, au dernier rendu (N-4) ?
  bool _saisieDansListe = false;

  /// La persistance du brouillon (R-22, commune avec le composer de
  /// reponse de la Communaute), lue une fois si le fil en garde un.
  PersistanceBrouillon? _persistance;

  /// Vrai tant que le brouillon remis n'a pas ete touche.
  bool _restaure = false;

  /// Le texte que le brouillon garde, tel que le fil l'a ecrit ou remis
  /// (constat 1) : un accuse n'efface que le brouillon de SON texte.
  String _garde = '';

  /// Arrete l'ecoute des issues d'envoi (accuse, echec) de la persistance.
  VoidCallback? _arreterIssues;

  /// Le composer vocal dit-il son micro disponible (decision R-28) ?
  bool _microDisponible = false;

  /// Les touchers du micro, ecoutes par le composer vocal (R-28).
  final ValueNotifier<int> _demandesVocal = ValueNotifier<int>(0);

  /// Le focus clavier du champ : la saisie reduite reprend sa forme entiere
  /// quand il le prend (decision « Focus a 320 »).
  final FocusNode _noeudChamp = FocusNode(debugLabel: 'FilDiscussion.champ');

  /// Le champ garde son etat (texte, focus) quand sa rangee change de forme
  /// (reduite, empilee, en ligne).
  final GlobalKey _cleChamp = GlobalKey(debugLabel: 'FilDiscussion.champ');

  /// La saisie bornee sous la liste, qui va a son bas quand le panneau
  /// vocal s'ouvre ou grandit (N-9).
  final ScrollController _defilementSaisie = ScrollController();

  TextEditingController get _champ => widget.controleur ?? _proprio!;

  @override
  void initState() {
    super.initState();
    _presentsALOuverture = <String>{
      for (final MessageFil m in widget.messages) m.id,
    };
    if (widget.controleur == null) _proprio = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _lireMiniatures());
    _champ.addListener(_auChangement);
    _noeudChamp.addListener(_auFocusChamp);
    if (widget.onVu != null) {
      final PortVisibilite visibilite = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(portVisibiliteProvider);
      _visibilite = visibilite;
      _retours = visibilite.changements().listen(
        (bool _) => _verifierVuApresImage(),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _allerEnBas(false);
      _montrerSaisie();
      _verifierAnciensApresImage();
    });
  }

  /// Quand la page entiere defile (texte double, vue basse) et que le fil n'a
  /// pas pris sa tete (le Controleur), l'arrivee dans le fil montre la saisie
  /// et le dernier message, l'en-tete de la page passant au-dessus, comme dans
  /// toute messagerie. Sans effet quand tout tient deja dans l'ecran, ni pour
  /// un fil qui porte son en-tete (sa saisie est dans la liste, deja au bas).
  void _montrerSaisie() {
    if (widget.pleinEcran) return;
    if (widget.entete != null || widget.enteteCompacte != null) return;
    final BuildContext? saisie = _cleZoneSaisie.currentContext;
    if (!mounted || saisie == null) return;
    Scrollable.ensureVisible(
      saisie,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  void _auFocusChamp() {
    if (!mounted) return;
    // Au focus (clavier qui s'ouvre, « Envoyer » qui revient en saisie
    // reduite), si la fin du fil etait a l'ecran, elle y reste.
    final bool enBas =
        _defilement.hasClients &&
        (widget.pleinEcran
            ? _defilement.position.pixels <= 1
            : _defilement.position.pixels >=
                  _defilement.position.maxScrollExtent - 1);
    setState(() {});
    if (enBas && _noeudChamp.hasFocus) {
      // Une seule fois, a l'image suivante (la disposition du focus) : aucune
      // reprise qui viendrait defaire une position restauree ensuite.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _allerEnBas(false, 0),
      );
    }
  }

  /// R-02 : dans une page non defilante, le fil prend la tete de la page.
  /// Quand la page la lui confie (texte agrandi sur telephone, vue basse), elle
  /// defile avec les messages, avant l'en-tete du fil ; le premier ecran montre
  /// la fin du fil et son champ. Seul un fil qui porte son propre en-tete
  /// (Messages, Studio : [FilDiscussion.entete] ou
  /// [FilDiscussion.enteteCompacte]) prend la tete de la page. Le fil du
  /// Controleur n'en a pas : la page garde sa tete, compacte et fixe, au-dessus
  /// du fil et de sa saisie.
  @override
  bool get prendLaTete =>
      !widget.pleinEcran &&
      widget.prendTeteDePage &&
      (widget.entete != null || widget.enteteCompacte != null);

  @override
  void didChangeDependencies() {
    final bool avait = tetePage != null;
    super.didChangeDependencies();
    _aLEcran = TickerMode.valuesOf(context).enabled;
    if (_premierNonVu != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _direPlusBas());
    }
    _verifierVuApresImage();
    if ((tetePage != null) != avait) {
      // La liste gagne ou perd la tete en haut : la fin du fil reste a
      // l'ecran.
      WidgetsBinding.instance.addPostFrameCallback((_) => _allerEnBas(false));
    }
    _preparerBrouillon();
  }

  /// Branche la memoire des brouillons des que le fil peut s'ecrire. Appelee
  /// aussi quand la page ouvre l'ecriture apres coup (la capacite arrive
  /// apres le premier rendu : le fil se lisait d'abord seulement), pour que
  /// le brouillon deja garde, ou le message modele d'une relance, soit remis.
  void _preparerBrouillon() {
    final CleBrouillon? cle = widget.lectureSeule == null
        ? widget.cleBrouillon
        : null;
    if (cle != null && _persistance == null) {
      // Aucune memoire de brouillons lisible (pas de session) : le champ
      // fonctionne, rien n'est garde ni remis.
      final PersistanceBrouillon persistance = PersistanceBrouillon.depuis(
        context,
      )..caler(_champ.text);
      _persistance = persistance;
      _arreterIssues = persistance.ecouterIssues(_aLIssueDUnEnvoi);
      if (persistance.port != null) unawaited(_restaurer(persistance, cle));
    }
  }

  @override
  void didUpdateWidget(FilDiscussion ancien) {
    super.didUpdateWidget(ancien);
    if (!identical(ancien.controleur, widget.controleur)) {
      (ancien.controleur ?? _proprio)?.removeListener(_auChangement);
      if (widget.controleur == null) _proprio ??= TextEditingController();
      _champ.addListener(_auChangement);
      _persistance?.caler(_champ.text);
    }
    _preparerBrouillon();
    if (widget.emplacementVocal == null) {
      _vocalOuvert = false;
      _microDisponible = false;
    }
    if (!identical(ancien.messages, widget.messages)) {
      // Un coeur dont l'appel est fini est desormais dans la liste lue.
      _coeursLocaux.removeWhere(
        (String id, EtatCoeur _) => !_coeursEnVol.contains(id),
      );
      _lireMiniatures();
      _accueillirAnciens(ancien.messages);
      _rapprocherParCle();
      _verifierVuApresImage();
    }
    if (ancien.recalage != widget.recalage) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _allerEnBas(false));
    }
    if (ancien.plusAnciens != widget.plusAnciens ||
        !identical(ancien.messages, widget.messages)) {
      _verifierAnciensApresImage();
    }
    // Un message arrive en direct descend la lecture jusqu'a lui, si elle etait
    // deja en bas (un lecteur remonte dans l'historique n'est pas deplace).
    // PE-D1 : « arrive » se lit au dernier message (une page plus ancienne
    // allonge aussi la liste).
    final String? dernierAvant = ancien.messages.isEmpty
        ? null
        : ancien.messages.last.id;
    final String? dernierApres = widget.messages.isEmpty
        ? null
        : widget.messages.last.id;
    if (dernierApres != null &&
        dernierApres != dernierAvant &&
        _defilement.hasClients) {
      final ScrollPosition p = _defilement.position;
      final double distanceDuBas = widget.pleinEcran
          ? p.pixels
          : p.maxScrollExtent - p.pixels;
      if (p.hasContentDimensions &&
          distanceDuBas <= FilDiscussion.presDeLaFin) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _allerEnBas(true);
          // Sans attendre la fin de la descente : a cote, la ligne de la
          // conversation montrerait un message non lu pendant ce temps.
          _direVu();
        });
      } else {
        _premierNonVu ??= _premierRecu(ancien.messages);
        WidgetsBinding.instance.addPostFrameCallback((_) => _direPlusBas());
      }
    }
    if (ancien.demandeSaisieVisible != widget.demandeSaisieVisible) {
      // N-4 : la saisie dans la liste revient a l'ecran (le Focus montre
      // le champ a l'entree). Bornee sous la liste, elle y est deja.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_saisieDansListe) _allerEnBas(false);
      });
    }
  }

  /// Le premier des messages arrives a la fin qui n'est pas de soi, ou `null`.
  String? _premierRecu(List<MessageFil> avant) {
    final Set<String> connus = <String>{for (final MessageFil m in avant) m.id};
    return widget.messages.reversed
        .takeWhile((MessageFil m) => !connus.contains(m.id))
        .where((MessageFil m) => !m.deSoi)
        .lastOrNull
        ?.id;
  }

  /// La lecture n'a pas bouge : un avis dit qu'un message est arrive plus bas.
  /// Le toucher y mene. Rien pendant une seance (directeur, 23/12/2026).
  void _direPlusBas() {
    if (!mounted || _premierNonVu == null || _avis != null) return;
    if (!_aLEcran || _defilement.descend || _finALEcran) return;
    if (GardeFermeture.armee || !PorteeAvis.presente(context)) return;
    final AvisEphemereControleur avis = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(avisEphemereProvider.notifier);
    avis.dire(t.com.messages.direct.nouveau, onToucher: _allerAuNonVu);
    _avis = avis;
  }

  /// Le bas du dernier message est a l'ecran.
  bool get _finALEcran {
    if (!_defilement.hasClients) return false;
    final ScrollPosition p = _defilement.position;
    if (widget.pleinEcran) {
      return p.pixels <= _margeListe + precisionErrorTolerance;
    }
    final RenderSliverMultiBoxAdaptor? liste = _liste;
    final RenderBox? derniere = liste?.lastChild;
    return derniere != null &&
        liste!.indexOf(derniere) ==
            _rangeesAvant + _lignesMontrees.length - 1 &&
        liste.childScrollOffset(derniere)! + derniere.size.height <=
            p.pixels + p.viewportDimension + precisionErrorTolerance;
  }

  /// Le dernier message recu, vide si personne d'autre n'a ecrit.
  String get _dernierRecu =>
      widget.messages.reversed
          .where((MessageFil m) => !m.deSoi)
          .firstOrNull
          ?.id ??
      '';

  /// La fin de la conversation est-elle a l'ecran ? Tout y est alors vu.
  void _verifierVuApresImage() {
    if (_premierNonVu == null && _defilement._vu == _dernierRecu) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && _finALEcran) _direVu();
      })
      ..scheduleFrame();
  }

  /// L'avis se retire, et le dernier message recu est vu ([FilDiscussion.onVu]),
  /// sauf sous une autre page ou quand l'application est cachee : au retour.
  void _direVu() {
    if (!mounted) return;
    _premierNonVu = null;
    _avis?.retirer(_allerAuNonVu);
    _avis = null;
    final String dernier = _dernierRecu;
    if (_defilement._vu == dernier || !_aLEcran) return;
    if (!(_visibilite?.visible ?? true)) return;
    _defilement._vu = dernier;
    widget.onVu?.call();
  }

  /// Le toucher de l'avis : la lecture descend au premier message non vu, en
  /// haut de l'ecran, ou jusqu'a la fin si tout ce qui le suit y tient.
  void _allerAuNonVu() {
    final RenderSliverMultiBoxAdaptor? liste = mounted ? _liste : null;
    if (liste == null) return;
    _defilement._vise = _premierNonVu;
    liste.markNeedsLayout();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final double? but = _defilement._but;
      _defilement._but = null;
      _allerEnBas(true, 3, but);
    });
  }

  /// PE-D1 : des messages sont arrives AVANT le premier deja connu (page
  /// precedente) : ils comptent comme presents a l'ouverture, et la lecture
  /// d'une liste non inversee est recalee de leur hauteur (aucun saut).
  void _accueillirAnciens(List<MessageFil> avant) {
    if (avant.isEmpty || widget.messages.isEmpty) return;
    final String premier = avant.first.id;
    final int rang = widget.messages.indexWhere(
      (MessageFil m) => m.id == premier,
    );
    if (rang <= 0) return;
    for (int i = 0; i < rang; i++) {
      _presentsALOuverture.add(widget.messages[i].id);
    }
    if (!widget.pleinEcran && !_lectureTenue) _tenirLaLecture();
  }

  RenderSliverMultiBoxAdaptor? get _liste =>
      _cleListe.currentContext?.findRenderObject()
          as RenderSliverMultiBoxAdaptor?;

  /// Liste non inversee : ce qui s'ajoute en haut pousse la lecture vers le bas.
  /// Le message lu, le dernier qui commence dans la fenetre, reste ou il est ;
  /// une liste a sa fin y reste.
  void _tenirLaLecture() {
    final RenderSliverMultiBoxAdaptor? liste = _liste;
    if (liste == null || !_defilement.hasClients) return;
    final ScrollPosition p = _defilement.position;
    if (p.pixels >= p.maxScrollExtent) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _allerEnBas(false));
      return;
    }
    String? lu;
    double fin = 0;
    for (RenderBox? r = liste.lastChild; r != null; r = liste.childBefore(r)) {
      final int rang = liste.indexOf(r) - _rangeesAvant;
      final String? id = rang < 0 ? null : _lignesMontrees[rang].message?.id;
      if (id == null) continue;
      final double debut = liste.childScrollOffset(r)!;
      (lu, fin) = (id, debut + r.size.height);
      if (debut < p.pixels + p.viewportDimension) break;
    }
    if (lu != null) _ramener(lu, fin, 6);
  }

  /// Le message [id] finissait a [avant] dans la liste : il y revient. Elle est
  /// paresseuse : la place d'une ligne qu'elle n'a pas posee n'est qu'une
  /// estimation, reprise a l'image suivante ([images] au plus).
  void _ramener(String id, double avant, int images) {
    _lectureTenue = images > 0;
    if (!_lectureTenue) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _lectureTenue = false;
        final RenderSliverMultiBoxAdaptor? liste = mounted ? _liste : null;
        final int rang = _lignesMontrees.indexWhere(
          (_Ligne l) => l.message?.id == id,
        );
        if (liste == null || rang < 0 || !_defilement.hasClients) return;
        if (_defilement.descend) return;
        final ScrollPosition p = _defilement.position;
        double fin(RenderBox r) => liste.childScrollOffset(r)! + r.size.height;
        final RenderBox derniere = liste.lastChild!;
        final double hauteur =
            (fin(derniere) - liste.childScrollOffset(liste.firstChild!)!) /
            liste.childCount;
        final int apres = liste.indexOf(derniere) - _rangeesAvant - rang;
        RenderBox? ligne = derniere;
        for (int i = 0; i < apres && ligne != null; i++) {
          ligne = liste.childBefore(ligne);
        }
        final bool posee = apres >= 0 && ligne != null;
        final double ici = posee ? fin(ligne) : fin(derniere) - hauteur * apres;
        final double place = p.pixels;
        final double lecture = (place + ici - avant).clamp(
          0,
          p.maxScrollExtent,
        );
        if (lecture != place) p.jumpTo(lecture);
        if (!posee) _ramener(id, avant + lecture - place, images - 1);
      })
      ..scheduleFrame();
  }

  /// PE-D1 (rapprochement par cle d'envoi) : une bulle locale dont la copie
  /// confirmee est revenue du serveur (meme cle, [MessageFil.idLocal]) est
  /// finie, quel que soit son etat : ses essais s'arretent, son brouillon
  /// s'efface comme a un accuse, et elle ne s'affiche plus (voir [build]).
  void _rapprocherParCle() {
    final Set<String> revenus = <String>{
      for (final MessageFil m in widget.messages)
        if (m.idLocal case final String id) id,
    };
    if (revenus.isEmpty) return;
    final CleBrouillon? cle = widget.cleBrouillon;
    final PersistanceBrouillon? persistance = _persistance;
    for (final _MessageLocal m in _locaux) {
      // Une bulle d'image suit son message par son identifiant ([idMessage])
      // jusqu'a l'image confirmee : sa legende reste a l'ecran si le depot
      // echoue apres le retour du message.
      if (m.source != null) continue;
      if (m.vuSurServeur || !revenus.contains(m.id)) continue;
      m.vuSurServeur = true;
      if (m.etat == EtatEnvoiMessage.envoye) continue;
      _effacerBrouillonDe(m, cle, persistance);
      if (cle != null) persistance?.terminerEnvoi(cle, m.brut, accuse: true);
    }
  }

  /// PE-D1 : la liste des messages ecoute sa lecture (defilement et
  /// changement de taille) pour demander la page precedente a temps.
  Widget _ecouterAnciens(Widget liste) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (ScrollMetricsNotification n) =>
            _surDefilementAnciens(n.asScrollUpdate()),
        child: NotificationListener<ScrollNotification>(
          onNotification: _surDefilementAnciens,
          child: liste,
        ),
      );

  /// PE-D1 : apres une image, si la liste est trop courte pour defiler (ou deja
  /// pres du haut), la page precedente est demandee sans attendre un geste.
  void _verifierAnciensApresImage() {
    if (!widget.plusAnciens || widget.onPlusAnciens == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_defilement.hasClients) return;
      final ScrollPosition p = _defilement.position;
      if (!p.hasContentDimensions) return;
      final double reste = widget.pleinEcran ? p.extentAfter : p.extentBefore;
      if (reste <= p.viewportDimension / 2) _chargerAnciens();
    });
  }

  /// PE-D1 : la lecture approche du plus ancien message montre : la page
  /// precedente est demandee (une fois a la fois ; apres un echec, seulement
  /// par « Reessayer »).
  bool _surDefilementAnciens(ScrollNotification n) {
    if (n.depth != 0) return false;
    final ScrollMetrics m = n.metrics;
    final double resteVersLesAnciens = widget.pleinEcran
        ? m.extentAfter
        : m.extentBefore;
    if (resteVersLesAnciens <= m.viewportDimension / 2) {
      _chargerAnciens();
    }
    _verifierVuApresImage();
    return false;
  }

  void _chargerAnciens({bool force = false}) {
    final Future<void> Function()? charger = widget.onPlusAnciens;
    if (charger == null || !widget.plusAnciens || _anciensEnCours) return;
    if (_anciensEchec && !force) return;
    // Hors construction : la notification arrive pendant la mise en page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _anciensEnCours = true;
        _anciensEchec = false;
      });
      charger().then<void>(
        (_) {
          if (mounted) setState(() => _anciensEnCours = false);
        },
        onError: (Object _) {
          if (!mounted) return;
          setState(() {
            _anciensEnCours = false;
            _anciensEchec = true;
          });
        },
      );
    });
    _anciensEnCours = true;
  }

  /// PE-D1 : la rangee du haut du fil quand il reste des messages plus
  /// anciens : un cercle et sa phrase pendant le chargement, ou la phrase de
  /// l'echec et « Reessayer ». `null` : rien a charger.
  Widget? _rangeeAnciens(BuildContext context) {
    if (!widget.plusAnciens || widget.onPlusAnciens == null) return null;
    final TextTheme styles = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final m = t.com.messages.fil;
    final Widget contenu = _anciensEchec
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                m.anciensEchec,
                textAlign: TextAlign.center,
                style: palette.inkMuted.applyTo(
                  styles.bodySmall ?? const TextStyle(),
                ),
              ),
              LienFleche(
                libelle: widget.textes.reessayer,
                fleche: false,
                onPress: () => _chargerAnciens(force: true),
              ),
            ],
          )
        : Semantics(
            label: m.anciensChargement,
            child: const ExcludeSemantics(
              child: SizedBox.square(
                dimension: AppSpacing.xl,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
    return Padding(
      key: FilDiscussion.clePlusAnciens,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Center(child: contenu),
    );
  }

  @override
  void dispose() {
    for (final Timer m in <Timer>[
      ..._relecturesAge.values,
      ..._relancesAbandon.values,
    ]) {
      m.cancel();
    }
    _reseauListe?.close();
    unawaited(_retours?.cancel());
    if (_avis case final AvisEphemereControleur avis) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => avis.retirer(_allerAuNonVu),
      );
    }
    // Un envoi encore en vol se termine (brouillon compris) ; plus personne
    // n'ecoute sa bulle.
    for (final _MessageLocal m in _locaux) {
      m.action.dispose();
      m.progression.dispose();
    }
    // Retirer une ecoute d'un controleur exterieur deja libere est permis.
    _champ.removeListener(_auChangement);
    _arreterIssues?.call();
    _proprio?.dispose();
    _defilementPropre?.dispose();
    _defilementSaisie.dispose();
    _noeudChamp
      ..removeListener(_auFocusChamp)
      ..dispose();
    _demandesVocal.dispose();
    super.dispose();
  }

  /// Remet le brouillon de [cle] dans un champ encore vide.
  Future<void> _restaurer(
    PersistanceBrouillon persistance,
    CleBrouillon cle,
  ) async {
    final bool remis = await persistance.restaurer(
      cle,
      _champ,
      encoreMonte: () => mounted,
    );
    if (!remis) return;
    _garde = _champ.text;
    if (mounted) setState(() => _restaure = true);
  }

  /// Un envoi de [cle] s'est termine, peut-etre depuis un fil deja ferme.
  /// Accuse : si le champ montre encore ce texte remis, sans modification,
  /// il se vide (le texte est parti, il ne doit pas repartir en double).
  void _aLIssueDUnEnvoi(CleBrouillon cle, String texte, bool accuse) {
    final PersistanceBrouillon? persistance = _persistance;
    if (!accuse || !mounted || persistance == null) return;
    if (cle != widget.cleBrouillon || !_restaure || _champ.text != texte) {
      return;
    }
    persistance.caler('');
    _champ.clear();
    setState(() {
      _restaure = false;
      _garde = '';
    });
  }

  void _auChangement() {
    final CleBrouillon? cle = widget.cleBrouillon;
    // Un texte vide (apres un envoi, ou tout efface) efface le brouillon.
    if (cle != null && (_persistance?.noter(cle, _champ.text) ?? false)) {
      _restaure = false;
      _garde = _champ.text;
    }
    setState(() {});
  }

  bool get _vide => _champ.text.trim().isEmpty;

  /// Mene la lecture a la fin de la conversation, ou a [but] s'il est plus haut.
  void _allerEnBas(bool anime, [int reprises = 3, double? but]) {
    if (!mounted || !_defilement.hasClients) return;
    // Liste inversee (plein ecran) : le bas est le point zero, sans estimation
    // a rattraper.
    final bool inverse = widget.pleinEcran;
    final DefilementFil liste = _defilement;
    double finIci() => inverse
        ? math.max(0, but ?? 0)
        : math.min(but ?? double.infinity, liste.position.maxScrollExtent);
    final double fin = finIci();
    final Duration duree = Mouvement.duree(context, Mouvement.moyen);
    liste._rejoint = but != null && fin == but;
    if (anime && duree > Duration.zero) {
      // Arrivee la ou elle croyait finir, elle rejoint sa vraie fin ; arretee en
      // route par le doigt, elle reste sous lui. On le note pendant qu'elle
      // bouge : un navigateur ne dit l'animation finie qu'apres la mise en page,
      // qui a parfois repousse la fin.
      bool arrivee = false;
      void noter() {
        final ScrollPosition p = liste.position;
        if (inverse) {
          liste._aLaFin = p.pixels <= precisionErrorTolerance;
          return;
        }
        final double ici = math.min(fin, p.maxScrollExtent);
        arrivee = arrivee || p.pixels >= ici - precisionErrorTolerance;
      }

      liste._descentes++;
      liste
        ..addListener(noter)
        ..animateTo(fin, duration: duree, curve: Mouvement.entree).whenComplete(
          () {
            liste.removeListener(noter);
            liste._rejoint = false;
            liste._descentes--;
            if (inverse || !mounted || !liste.hasClients) return;
            noter();
            if (arrivee) _allerEnBas(false, 3, but);
          },
        );
    } else {
      liste
        .._aLaFin = inverse && fin == 0
        ..jumpTo(fin)
        .._rejoint = false;
      // La liste est paresseuse : sa fin est estimee tant que les derniers
      // messages (cartes de pieces, lecteurs) ne sont pas mesures. On rejoint
      // la vraie une fois ceux-ci poses, et d'un coup : sautee trop loin, la
      // liste restait vide le temps d'y revenir en glissant.
      if (reprises > 0 && !inverse) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_defilement.hasClients) return;
          if (_defilement.position.pixels != finIci()) {
            _allerEnBas(false, reprises - 1, but);
          }
        });
      }
    }
  }

  /// Lit les miniatures du fil (UNE demande), seulement si un message a une
  /// image dont l'adresse manque ou est perimee. Une relecture n'a pas lieu
  /// deux fois en moins de trente secondes.
  void _lireMiniatures() {
    final SourceImagesFil? source = widget.images;
    if (source == null || !mounted || _miniaturesEnCours) return;
    final DateTime maintenant = DateTime.now();
    final Set<String> visibles = <String>{
      for (final MessageFil m in widget.messages)
        if (_imageDe(m) case final ImageMessage i
            when i.etat == EtatImageMessage.confirmee)
          i.id,
    };
    final bool neuves = visibles.any((String id) => !_idsDemandes.contains(id));
    final bool perimees = _miniatures.values.any(
      (AdresseImage a) => !a.expireLe.isAfter(maintenant),
    );
    if (!neuves && !perimees) return;
    if (!neuves &&
        maintenant.difference(_derniereLectureMiniatures) <
            const Duration(seconds: 30)) {
      return;
    }
    _miniaturesEnCours = true;
    _derniereLectureMiniatures = maintenant;
    _idsDemandes.addAll(visibles);
    // La liste gardee par le port ne connait pas une image arrivee depuis sa
    // lecture (cache d'une heure). Si une image visible n'y figure pas, on
    // relit une fois le serveur sans le cache.
    Future<Map<String, AdresseImage>> lecture() async {
      final Map<String, AdresseImage> lues = await source.miniatures();
      if (visibles.every(lues.containsKey)) return lues;
      return source.miniatures(frais: true);
    }

    lecture().then<void>(
      (Map<String, AdresseImage> lues) {
        if (!mounted) return;
        _reseauListe?.close();
        _reseauListe = null;
        setState(() {
          _miniatures = lues;
          _miniaturesLues = true;
          _listeEnEchec = false;
          _miniaturesEnCours = false;
        });
      },
      onError: (Object _) {
        _miniaturesEnCours = false;
        _idsDemandes.removeAll(visibles);
        if (!mounted) return;
        setState(() => _listeEnEchec = true);
        _ecouterReseauListe();
      },
    );
  }

  /// Sans `ProviderScope` (tests isoles), rien.
  void _ecouterReseauListe() {
    if (_reseauListe != null) return;
    final ProviderContainer conteneur;
    try {
      conteneur = ProviderScope.containerOf(context, listen: false);
    } on Object {
      return;
    }
    _reseauListe = conteneur.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      final bool etaitHors = avant?.hasValue == true && avant!.value == true;
      final bool revenu = apres.hasValue && apres.value == false;
      if (etaitHors && revenu && _listeEnEchec) _lireMiniatures();
    });
  }

  /// Un message dont le texte n'est que le remplissage d'une image (« [image]
  /// ») et qui ne porte aucune image n'est montre a personne : le texte brut
  /// n'a aucun sens a lire. Le serveur le masque deja (`com_fil_json`) ; ceci
  /// couvre un serveur pas encore a jour et la bulle arrivee avant son image.
  /// L'auteur voit l'echec dans sa bulle locale.
  static bool _imageFantome(MessageFil m) =>
      m.image == null && m.texte.trim() == texteImageSeule;

  /// Le texte d'un message qui ne porte qu'une image n'est pas ecrit.
  static String _texteAffiche(MessageFil m) =>
      m.image != null && estTexteImageSeule(m.texte) ? '' : m.texte;

  /// L'affichage est immediat ; il revient en arriere si l'appel echoue.
  Future<void> _basculerCoeur(MessageFil m) async {
    final Future<EtatCoeur> Function(String, bool)? aimer = widget.onAimer;
    if (aimer == null || _coeursEnVol.contains(m.id)) return;
    final EtatCoeur? avant = _coeursLocaux[m.id];
    final EtatCoeur actuel =
        avant ?? EtatCoeur(coeurs: m.coeurs, aimeParMoi: m.aimeParMoi);
    final bool veut = !actuel.aimeParMoi;
    setState(() {
      _coeurEchec = false;
      _coeursLocaux[m.id] = EtatCoeur(
        coeurs: math.max(0, actuel.coeurs + (veut ? 1 : -1)),
        aimeParMoi: veut,
      );
    });
    _coeursEnVol.add(m.id);
    try {
      final EtatCoeur rendu = await aimer(m.id, veut);
      if (mounted) setState(() => _coeursLocaux[m.id] = rendu);
    } on Object {
      if (mounted) {
        setState(() {
          if (avant == null) {
            _coeursLocaux.remove(m.id);
          } else {
            _coeursLocaux[m.id] = avant;
          }
          _coeurEchec = true;
        });
      }
    } finally {
      _coeursEnVol.remove(m.id);
    }
  }

  void _ouvrirImage(MessageFil m) {
    final SourceImagesFil? source = widget.images;
    final ImageMessage? image = _imageDe(m);
    if (source == null ||
        image == null ||
        image.etat != EtatImageMessage.confirmee) {
      return;
    }
    unawaited(
      ouvrirApercuImage(
        context,
        image: image,
        adresseComplete: () => source.image(image.id),
        secoursComplet: source is SecoursImagesFil
            ? () => (source as SecoursImagesFil).octetsImage(image.id)
            : null,
        // C3 (revue) : les octets de miniature deja lus par le serveur
        // remplissent l'apercu en attendant (l'adresse, elle, ne se lisait pas).
        miniature:
            switch (source) {
              final SecoursImagesFil s => s.miniatureGardee(image.id),
              _ => null,
            } ??
            _miniatures[image.id],
        texte: _texteAffiche(m),
      ),
    );
  }

  /// Choisit une photo ; sa bulle apparait tout de suite (cercle de preparation
  /// puis d'envoi), la photo est reduite sur l'appareil avant l'envoi. Le texte
  /// du champ part dans le meme message.
  Future<void> _joindreImage([SourceImage source = SourceImage.galerie]) async {
    if (_vocalOuvert || widget.onEnvoyerImage == null) return;
    // C3 (revue) : chaque etape laisse une trace, sans donnee personnelle.
    debutEtapeEnvoiImage(EtapeEnvoiImage.choix);
    if (_choixEchec != null) setState(() => _choixEchec = null);
    final Uint8List? octets;
    try {
      octets = await widget.choisirImage(source);
    } on Object catch (e) {
      // Un selecteur qui echoue ne laissait aucune trace ni aucune phrase :
      // permission refusee, selecteur deja ouvert...
      echecEtapeEnvoiImage(EtapeEnvoiImage.choix, e);
      if (mounted) {
        setState(
          () => _choixEchec = accesPhotosRefuse(e)
              ? t.com.messages.images.choixRefuse
              : t.com.messages.images.choixEchec,
        );
      }
      return;
    }
    if (octets == null || !mounted) return;
    final Uint8List choisie = octets;
    final String id = 'local-${_compteurSession++}';
    final String saisi = _champ.text.trim();
    final String texte = saisi.isEmpty ? texteImageSeule : saisi;
    late final _MessageLocal m;
    m = _MessageLocal(
      id,
      texte,
      _champ.text,
      ActionAnticipee(
        nature: NatureAction.instantanee,
        cle: id,
        envoi: (String cle) async {
          m.refus = null;
          m.precision = null;
          try {
            ImagePrete? prete = m.prete;
            if (prete == null) {
              debutEtapeEnvoiImage(EtapeEnvoiImage.preparation);
              // « Reessayer » reprend la preparation deja en cours, jamais une
              // seconde compression.
              final Future<ImagePrete> preparation = m.preparation ??=
                  widget.preparer(choisie)..ignore();
              try {
                // Une preparation figee s'arrete a sa borne (TimeoutException),
                // avec sa phrase et « Reessayer ».
                prete = m.prete = await preparation.timeout(
                  AppDelais.preparationImageMax,
                );
              } on TimeoutException catch (e) {
                echecEtapeEnvoiImage(EtapeEnvoiImage.preparation, e);
                m.precision = t.com.messages.images.preparationBloquee;
                rethrow;
              } on Object catch (e) {
                m.preparation = null;
                echecEtapeEnvoiImage(EtapeEnvoiImage.preparation, e);
                rethrow;
              }
            }
            if (mounted) setState(() {});
            await widget.onEnvoyerImage!(
              cle,
              texte,
              prete,
              ProgressionImage(
                (double f) => m.progression.value = f,
                surMessage: (String id) {
                  m.idMessage = id;
                  if (mounted) setState(() {});
                },
                surDepot: (String id) => m.idImage = id,
              ),
            );
          } on EchecImage catch (e) {
            final String phrase = phraseRefusImage(e.refus);
            if (e.refus.reessayable) {
              m.precision = phrase;
            } else {
              m.refus = phrase;
            }
            rethrow;
          } on EnvoiRefuse catch (e) {
            m.refus = e.phrase;
            rethrow;
          } on EnvoiNonConfirme catch (e) {
            m.precision = e.cause;
            rethrow;
          }
        },
      ),
      cree: widget.horloge(),
      source: choisie,
    );
    m.action.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() => _locaux.add(m));
    _persistance?.caler('');
    _champ.clear();
    unawaited(_tenter(m));
    WidgetsBinding.instance.addPostFrameCallback((_) => _allerEnBas(true));
  }

  void _envoyer() {
    if (_vide || _vocalOuvert) return;
    final String id = 'local-${_compteurSession++}';
    final String texte = _champ.text.trim();
    // `late` : l'envoi note le refus sur le message, qu'il n'appelle
    // qu'apres sa creation (au premier `tenter`).
    late final _MessageLocal m;
    m = _MessageLocal(
      id,
      texte,
      _champ.text,
      ActionAnticipee(
        // Un message est une action instantanee.
        nature: NatureAction.instantanee,
        cle: id,
        envoi: (String cle) async {
          final Future<void> Function(String, String)? identifie =
              widget.onEnvoyerMessage;
          // K-59 : un refus dont « Reessayer » ne change pas la cause est dit
          // par sa phrase, sans « Reessayer » ; tout autre echec reste
          // ordinaire.
          m.refus = null;
          m.precision = null;
          // PE-D1 : un envoi coupe est reessaye seul, sous la meme cle ; un
          // refus du serveur ne l'est jamais. Si la copie confirmee revient
          // entre deux essais (relecture du fil), l'envoi est fini.
          final List<Duration> attentes = identifie == null
              ? const <Duration>[]
              : widget.delaisReessai;
          for (int essai = 0; ; essai++) {
            try {
              await (identifie != null
                  ? identifie(cle, texte)
                  : widget.onEnvoyer!(texte));
              return;
            } on EnvoiRefuse catch (e) {
              m.refus = e.phrase;
              rethrow;
            } on EnvoiNonConfirme catch (e) {
              m.precision = e.cause;
              rethrow;
            } on EnvoiCoupe {
              if (m.vuSurServeur) return;
              if (essai >= attentes.length) rethrow;
            }
            await Future<void>.delayed(attentes[essai]);
            if (m.vuSurServeur) return;
          }
        },
      ),
      cree: widget.horloge(),
    );
    m.action.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() => _locaux.add(m));
    // N-3 : le champ se vide tout de suite, mais le brouillon reste jusqu'a
    // l'accuse (comme la reponse de la Communaute) : quitter le fil avant
    // lui ne perd pas le message. Le champ vide n'est pas note.
    _persistance?.caler('');
    _champ.clear();
    _tenter(m);
    WidgetsBinding.instance.addPostFrameCallback((_) => _allerEnBas(true));
  }

  /// Les messages dont l'auteur a supprime la photo en attente ; le serveur ne
  /// les rend plus (depot abandonne, `com_fil_json`), ils disparaissent ici
  /// tout de suite.
  final Set<String> _inaboutisSupprimes = <String>{};

  /// Jamais l'horloge de l'appareil : l'abandon n'est declare que sur un age
  /// rendu par la base ; une minuterie fait seulement relire cet age au moment
  /// ou il devrait passer la borne.
  final Map<String, Duration?> _agesDepots = <String, Duration?>{};
  final Map<String, Timer> _relecturesAge = <String, Timer>{};

  final Map<String, Timer> _relancesAbandon = <String, Timer>{};

  /// Les messages dont la suppression a echoue pour une cause vraie : la
  /// bulle revient avec sa phrase et « Supprimer ».
  final Set<String> _suppressionsEchouees = <String>{};

  final Map<String, String> _inaboutisErreurs = <String, String>{};
  final Set<String> _inaboutisConfirmes = <String>{};
  final Set<String> _inaboutisEnVol = <String>{};

  DepotsEnAttenteFil? get _depots => switch (widget.images) {
    final DepotsEnAttenteFil d => d,
    _ => null,
  };

  /// L'abandon d'un depot : par la source du fil quand elle le sait, sinon
  /// par l'annulation donnee au fil.
  Future<IssueAbandon> Function(String imageId)? get _abandonner {
    final DepotsEnAttenteFil? d = _depots;
    if (d != null) return d.abandonnerDepot;
    final Future<void> Function(String)? annuler = widget.onAnnulerImage;
    if (annuler == null) return null;
    return (String imageId) =>
        annuler(imageId).then((_) => IssueAbandon.abandonne);
  }

  /// L'image de [m] telle qu'elle s'affiche : confirmee si le serveur l'a dit
  /// pendant « Supprimer ».
  ImageMessage? _imageDe(MessageFil m) {
    final ImageMessage? i = m.image;
    if (i == null || !_inaboutisConfirmes.contains(i.id)) return i;
    return ImageMessage(
      id: i.id,
      largeur: i.largeur,
      hauteur: i.hauteur,
      couleurMoyenne: i.couleurMoyenne,
    );
  }

  /// Relecture adverse du 04/12, point 1 : l'abandon n'est prouve que si le
  /// depot a plus que la borne totale d'un envoi, avec une marge large
  /// ([AppDelais.depotImageAbandonne]). Revue adverse finale du 04/12, point
  /// 2 : cet age est celui que rend la BASE ; sans lui, jamais.
  bool _abandonProuve(ImageMessage i) {
    final Duration? age = _agesDepots[i.id];
    return age != null && age >= AppDelais.depotImageAbandonne;
  }

  /// Lit l'age du depot de [i] (une fois), puis le relit quand il devrait
  /// passer la borne ; illisible, il est relu apres
  /// [AppDelais.relectureAgeDepot].
  void _lireAgeDepot(ImageMessage i) {
    final DepotsEnAttenteFil? depots = _depots;
    if (depots == null || _agesDepots.containsKey(i.id)) return;
    _agesDepots[i.id] = null;
    depots
        .ageDepot(i.id)
        .then<void>(
          (Duration? age) => _ageLu(i.id, age),
          onError: (Object _) => _ageLu(i.id, null),
        );
  }

  void _ageLu(String imageId, Duration? age) {
    if (!mounted) return;
    if (age != null && age >= AppDelais.depotImageAbandonne) {
      setState(() => _agesDepots[imageId] = age);
      return;
    }
    final Duration attente = age == null
        ? AppDelais.relectureAgeDepot
        : AppDelais.depotImageAbandonne - age + AppDelais.margeAgeDepot;
    _relecturesAge[imageId]?.cancel();
    _relecturesAge[imageId] = Timer(attente, () {
      _relecturesAge.remove(imageId);
      if (!mounted) return;
      // L'age est relu a la prochaine image du fil, si elle est toujours en
      // attente.
      setState(() => _agesDepots.remove(imageId));
    });
  }

  /// La phrase vraie d'un abandon refuse, par cause ; la connexion n'est nommee
  /// que pour un echec du reseau.
  String _phraseAbandon(Object e) {
    final images = t.com.messages.images;
    return switch (e) {
      EchecImage(refus: RefusImage.depotEnCours) => images.abandonEnCours,
      EchecImage(refus: RefusImage.depotIndisponible) =>
        images.abandonIndisponible,
      EchecImage(refus: RefusImage.demandeInvalide) =>
        images.abandonApplication,
      EchecImage(refus: RefusImage.reseau) => images.abandonReseau,
      EchecImage() => images.abandonServeur,
      TimeoutException() => images.abandonDelai,
      _ => images.abandonReseau,
    };
  }

  /// « Supprimer » sur une photo dont l'abandon est prouve, ou dont la
  /// suppression a echoue. La reponse du serveur est attendue : depot
  /// abandonne, le message disparait ; image confirmee entre-temps, elle
  /// s'affiche ; abandon differe par le serveur, le message reste masque et
  /// l'abandon est relance ; echec, une phrase vraie par cause sous la bulle.
  Future<void> _supprimerInabouti(MessageFil m, ImageMessage image) async {
    if (_abandonner == null || !_inaboutisEnVol.add(m.id)) return;
    setState(() => _inaboutisErreurs.remove(m.id));
    try {
      await _abandonnerDepot(m.id, image.id);
    } finally {
      _inaboutisEnVol.remove(m.id);
    }
  }

  /// La source pose d'abord l'intention en base (revue adverse finale 2, point
  /// 1) ; le serveur differe le retrait d'un depot de moins de 10 minutes
  /// (`depot_en_cours`) : le message reste masque pour son auteur et l'abandon
  /// est relance quand l'age rendu par la base passe la borne. Un echec vrai
  /// (intention non enregistree) fait revenir la bulle, avec sa phrase et «
  /// Supprimer ».
  Future<void> _abandonnerDepot(String idMessage, String imageId) async {
    final Future<IssueAbandon> Function(String)? abandonner = _abandonner;
    if (abandonner == null) return;
    _relancesAbandon.remove(idMessage)?.cancel();
    try {
      final IssueAbandon issue = await abandonner(imageId);
      if (!mounted) return;
      final bool confirmee = issue == IssueAbandon.confirmee;
      setState(() {
        _suppressionsEchouees.remove(idMessage);
        if (confirmee) {
          _inaboutisSupprimes.remove(idMessage);
          _inaboutisConfirmes.add(imageId);
        } else {
          // Abandonne, ou deja retiree : le message n'est plus montre.
          _inaboutisSupprimes.add(idMessage);
        }
      });
      if (confirmee) _lireMiniatures();
    } on EchecImage catch (e) {
      if (e.refus == RefusImage.depotEnCours) {
        await _differerAbandon(idMessage, imageId);
      } else {
        _abandonEchoue(idMessage, e);
      }
    } on Object catch (e) {
      _abandonEchoue(idMessage, e);
    }
  }

  /// Le serveur a differe le retrait (`depot_en_cours`) : l'intention
  /// d'abandon est deja posee EN BASE (revue adverse finale 2, point 1), le
  /// message n'est plus rendu a son auteur, fil ferme ou non, et la purge
  /// retirera les objets. Le message reste masque ici, et l'abandon repart
  /// quand l'age du depot rendu par la base passe la borne, pour retirer les
  /// objets plus tot : une acceleration, rien de plus. Age illisible : apres
  /// [AppDelais.relectureAgeDepot].
  Future<void> _differerAbandon(String idMessage, String imageId) async {
    if (!mounted) return;
    setState(() {
      _inaboutisSupprimes.add(idMessage);
      _suppressionsEchouees.remove(idMessage);
      _inaboutisErreurs.remove(idMessage);
    });
    Duration? age;
    try {
      age = await _depots?.ageDepot(imageId);
    } on Object {
      age = null;
    }
    if (!mounted) return;
    final Duration attente = age == null
        ? AppDelais.relectureAgeDepot
        : age >= AppDelais.depotImageAbandonne
        ? AppDelais.margeAgeDepot
        : AppDelais.depotImageAbandonne - age + AppDelais.margeAgeDepot;
    _relancesAbandon.remove(idMessage)?.cancel();
    _relancesAbandon[idMessage] = Timer(attente, () {
      _relancesAbandon.remove(idMessage);
      if (mounted) unawaited(_abandonnerDepot(idMessage, imageId));
    });
  }

  void _abandonEchoue(String idMessage, Object e) {
    if (!mounted) return;
    setState(() {
      _inaboutisSupprimes.remove(idMessage);
      _suppressionsEchouees.add(idMessage);
      _inaboutisErreurs[idMessage] = _phraseAbandon(e);
    });
  }

  /// « Supprimer » sur une bulle en echec. La bulle disparait tout de suite ;
  /// le texte n'est pas remis dans le champ.
  void _supprimerLocal(_MessageLocal m) {
    final String? imageId = m.idImage;
    final String? idMessage = m.idMessage;
    final bool abandon = imageId != null && _abandonner != null;
    final CleBrouillon? cle = widget.cleBrouillon;
    if (cle != null && m.source == null) {
      unawaited(_persistance?.effacerSi(cle, m.brut) ?? Future<void>.value());
    }
    setState(() {
      _locaux.remove(m);
      if (abandon && idMessage != null) _inaboutisSupprimes.add(idMessage);
    });
    if (abandon) {
      // Sans identifiant de message (cas qui ne se produit pas : l'image est
      // demandee pour un message deja cree), l'abandon part quand meme ; il
      // n'y a aucune copie du serveur ou dire un echec.
      unawaited(_abandonnerDepot(idMessage ?? 'local:${m.id}', imageId));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      m.action.dispose();
      m.progression.dispose();
    });
  }

  Future<void> _tenter(_MessageLocal m) async {
    // Lus avant l'attente : l'accuse peut arriver fil ferme (constat 1).
    final CleBrouillon? cle = widget.cleBrouillon;
    final PersistanceBrouillon? persistance = _persistance;
    // Le texte attend son accuse (premier envoi comme nouvel essai) : un fil
    // rouvert d'ici la ne le remet pas dans son champ.
    if (cle != null) persistance?.marquerEnAttente(cle, m.brut);
    // L'outil passe la bulle a « en cours », puis a « envoye » ou a
    // « echec » ; le brouillon se regle avant, meme fil ferme.
    await m.action.tenter(
      siConfirme: () {
        _effacerBrouillonDe(m, cle, persistance);
        if (cle != null) persistance?.terminerEnvoi(cle, m.brut, accuse: true);
      },
      siEchec: () {
        if (cle != null) {
          persistance?.terminerEnvoi(cle, m.brut, accuse: false);
        }
      },
    );
  }

  /// N-3, constat 1 : a l'accuse de [m], le brouillon s'efface s'il garde
  /// encore le texte de [m] (rien n'a ete ecrit depuis) et que le champ ne
  /// le montre pas a nouveau. Un autre message en echec ou en attente ne
  /// bloque rien : chaque accuse efface le brouillon de SON texte, meme
  /// arrive apres la fermeture du fil. Un texte envoye ne revient donc
  /// jamais dans le champ a la reouverture ; un texte en echec, lui, reste
  /// garde tant que rien ne l'a remplace.
  void _effacerBrouillonDe(
    _MessageLocal m,
    CleBrouillon? cle,
    PersistanceBrouillon? persistance,
  ) {
    if (cle == null || persistance == null || _garde != m.brut) return;
    if (mounted && !_vide) return;
    _garde = '';
    unawaited(persistance.effacerSi(cle, m.brut));
  }

  /// R-28 : le micro demande un enregistrement au composer vocal.
  void _demanderVocal() => _demandesVocal.value++;

  bool _surMicroVocal(MicroVocalFil avis) {
    if (avis.disponible != _microDisponible) {
      setState(() => _microDisponible = avis.disponible);
    }
    return true;
  }

  /// N-9 : le panneau vocal ouvert (ou qui grandit) se lit jusqu'en bas :
  /// la saisie bornee va a son bas ; dans la liste, le fil va a son bas.
  void _montrerBasDuPanneau() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_vocalOuvert) return;
      if (_saisieDansListe) {
        _allerEnBas(false);
      } else if (_defilementSaisie.hasClients) {
        _defilementSaisie.jumpTo(_defilementSaisie.position.maxScrollExtent);
      }
    });
  }

  bool _surPanneauVocal(PanneauVocalFil avis) {
    if (avis.ouvert != _vocalOuvert) {
      setState(() => _vocalOuvert = avis.ouvert);
      if (avis.ouvert) _montrerBasDuPanneau();
    }
    return true;
  }

  bool _surTailleVocal(SizeChangedLayoutNotification _) {
    if (_vocalOuvert) _montrerBasDuPanneau();
    return true;
  }

  /// Constat 8 : quand la tete de la page defile avec les messages, son
  /// disque retour quitte l'ecran ; le retour de la page se pose alors au
  /// debut de la ligne compacte, fixe.
  Widget _avecRetourCompacte(Widget ligne) {
    final VoidCallback? retour = widget.retourCompacte;
    if (retour == null || tetePage == null) return ligne;
    final String libelle = t.com.socle.composants.espace.retourListe;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        BoutonIcone(
          key: FilDiscussion.cleRetourCompacte,
          icone: AppIcons.retour,
          libelle: libelle,
          infobulle: libelle,
          onPress: retour,
        ),
        Ecart.hSm,
        Expanded(child: ligne),
      ],
    );
  }

  /// Le fil plein ecran : les messages (seule zone qui defile, liste
  /// inversee) au-dessus, la saisie fixe en bas. Le clavier raccourcit la
  /// zone des messages par le bas (`resizeToAvoidBottomInset` de la page) ; le
  /// dernier message reste collé au champ, la liste etant ancree en bas.
  Widget _pleinEcran(
    BuildContext context, {
    required List<_Ligne> lignes,
    required Widget Function({required bool reduite}) zoneSaisie,
    required String? limite,
    required TextTheme styles,
  }) {
    final Widget saisie = KeyedSubtree(
      key: _cleZoneSaisie,
      child: zoneSaisie(reduite: false),
    );
    final Widget? anciens = _rangeeAnciens(context);
    final Map<String, int> rangs = _rangsGardes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          key: FilDiscussion.cleMessages,
          // Le fond du fil, un peu plus sombre que les bulles recues, de bord a
          // bord.
          child: ColoredBox(
            color: AppPalette.of(context).fondFil.background,
            child: _ecouterAnciens(
              CustomScrollView(
                controller: _defilement,
                reverse: true,
                slivers: <Widget>[
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(vertical: _margeListe),
                    // Construites au fur et a mesure du defilement ; la liste
                    // etant inversee, l'element 0 est le dernier message.
                    // PE-D1 : la rangee des messages precedents est la
                    // derniere, donc en haut ; une page qui s'ajoute la ne
                    // deplace pas la lecture (la liste est ancree en bas).
                    // Chaque message garde sa rangee quand un autre arrive
                    // dessous : sans cela, toutes les bulles a l'ecran etaient
                    // refaites, et rejouaient leur entree.
                    sliver: _ListeTenue(
                      key: _cleListe,
                      inverse: true,
                      lignes: lignes,
                      rangs: rangs,
                      defilement: _defilement,
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext _, int i) {
                          if (i == lignes.length) return anciens!;
                          final int rang = lignes.length - 1 - i;
                          final String? nom = lignes[rang].nom;
                          return KeyedSubtree(
                            key: nom == null || rangs[nom] != i
                                ? null
                                : ValueKey<String>(nom),
                            child: _item(lignes, rang),
                          );
                        },
                        childCount: lignes.length + (anciens == null ? 0 : 1),
                        findChildIndexCallback: (Key cle) =>
                            rangs[(cle as ValueKey<String>).value],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // La saisie prend sa hauteur naturelle : le champ grandit jusqu'a cinq
        // lignes puis defile en lui-meme (seule exception admise, comme dans
        // toute messagerie) ; les messages gardent tout le reste. Aucun bandeau
        // derriere la saisie, le champ repose sur le fond du fil.
        KeyedSubtree(
          key: FilDiscussion.cleSaisie,
          child: ColoredBox(
            color: AppPalette.of(context).fondFil.background,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: limite == null
                  ? saisie
                  : Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      child: Text(
                        limite,
                        key: FilDiscussion.cleLectureSeule,
                        style: AppPalette.of(context).inkMuted
                            .applyTo(styles.bodyMedium ?? const TextStyle()),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  /// Plein ecran, la marge sous le dernier message (et au-dessus du premier).
  static const double _margeListe = AppSpacing.md;

  /// Une ligne du fil, avec son ecart au-dessus : quatre points dans un
  /// groupe de messages rapproches, douze ailleurs. [apresEntete] : une
  /// ligne precede la premiere (l'en-tete qui defile).
  Widget _item(List<_Ligne> lignes, int i, {bool apresEntete = false}) {
    final _Ligne l = lignes[i];
    return Padding(
      padding: EdgeInsetsDirectional.only(
        top: i == 0 && !apresEntete ? 0 : l.ecartAvant,
        start: _retrait(),
        end: _retrait(),
      ),
      child: _contenuLigne(l),
    );
  }

  /// Le retrait des bulles au bord du fil : 16 en plein ecran (la page du
  /// telephone), 12 sur tablette et ordinateur ; aucun sous 600 hors plein
  /// ecran, ou la place se compte (nom d'une piece jointe a 320 en texte x2).
  double _retrait() => widget.pleinEcran
      ? AppSpacing.lg
      : MediaQuery.sizeOf(context).width < AppGabarit.seuilTablette
      ? 0
      : AppSpacing.md;

  Widget _contenuLigne(_Ligne l) {
    final TextesFilDiscussion x = widget.textes;
    if (l.vide) {
      // R-24 : un fil sans message le dit, jamais une zone blanche.
      return EmptyState(
        key: FilDiscussion.cleAucunMessage,
        message:
            x.aucunMessageTitre ??
            t.com.socle.composants.composer.aucunMessageTitre,
        invitation:
            x.aucunMessage ?? t.com.socle.composants.composer.aucunMessage,
        registre: RegistreVide.subi,
      );
    }
    if (l.jour != null) return _PastilleJour(libelle: l.jour!);
    final MessageFil? m = l.message;
    if (m != null) {
      final String heure = m.instant == null
          ? m.horodatage
          : heureChezMoi(m.instant!);
      final String? mot = switch (m.remise) {
        null => null,
        RemiseMessage.lu => x.lu ?? t.com.socle.composants.composer.lu,
        RemiseMessage.envoye || RemiseMessage.enCours => x.envoye,
      };
      // Une photo « en attente » rendue par le serveur, sans brouillon local
      // (ceux-la masquent la copie du serveur). Elle avance peut-etre ailleurs
      // (autre appareil, fil rouvert) : tant que l'abandon n'est pas prouve par
      // son age, une ligne d'attente honnete, sans reflet ; ensuite la phrase
      // de l'envoi qui n'a pas abouti, et « Supprimer » pour son auteur.
      final ImageMessage? image = _imageDe(m);
      final ImageMessage? enAttente = image?.etat == EtatImageMessage.enAttente
          ? image
          : null;
      // Revue adverse finale 2 du 04/12, point 5 : l'age d'un depot ne se lit
      // que pour un message de soi (la base ne le rend qu'a son auteur).
      if (enAttente != null && m.deSoi) _lireAgeDepot(enAttente);
      final bool inaboutie =
          enAttente != null &&
          (_abandonProuve(enAttente) || _suppressionsEchouees.contains(m.id));
      final bool supprimable = inaboutie && m.deSoi && _abandonner != null;
      return _Bulle(
        key: ValueKey<String>('message-${m.id}'),
        envoiInabouti: inaboutie,
        envoiEnAttente: enAttente != null && !inaboutie,
        echec: supprimable,
        ligneEchec: _inaboutisErreurs[m.id],
        actionsEchec: !supprimable
            ? null
            : <EntreeAction>[
                EntreeAction(
                  libelle: t.com.messages.images.supprimerEchec,
                  destructif: true,
                  onChoix: () => unawaited(_supprimerInabouti(m, enAttente)),
                ),
              ],
        auteur: m.auteur,
        afficherNom: l.avecNom || m.avatarAuteur != null,
        avatar: m.avatarAuteur,
        onOuvrirAuteur: m.avatarAuteur == null
            ? null
            : EspaceTravailAdaptatif.ouvrirContexteDe(context),
        texte: _texteAffiche(m),
        image: image,
        adresse: image == null ? null : _miniatures[image.id],
        repli: widget.images == null || image == null
            ? null
            : () => widget.images!.image(image.id),
        // C3 PHOTOS DU CHAT : les octets par le serveur, si l'adresse ne se
        // lit pas dans le navigateur.
        secours: image == null
            ? null
            : switch (widget.images) {
                final SecoursImagesFil s => () => s.octetsMiniature(image.id),
                _ => null,
              },
        secoursComplet: image == null
            ? null
            : switch (widget.images) {
                final SecoursImagesFil s => () => s.octetsImage(image.id),
                _ => null,
              },
        ecouteOctets: switch (widget.images) {
          final EcouteImagesFil e when image != null => e.octetsArrives,
          _ => null,
        },
        octetsGardes: switch (widget.images) {
          final EcouteImagesFil e when image != null => () => e.octetsGardes(
            image.id,
          ),
          _ => null,
        },
        abandonComplet: switch (widget.images) {
          final AbandonImagesFil a when image != null =>
            () => a.abandonnerImage(image.id),
          _ => null,
        },
        adresseIntrouvable:
            (_miniaturesLues || _listeEnEchec) &&
            image != null &&
            image.etat == EtatImageMessage.confirmee &&
            _miniatures[image.id] == null,
        coeurs: _coeursLocaux[m.id]?.coeurs ?? m.coeurs,
        aime: _coeursLocaux[m.id]?.aimeParMoi ?? m.aimeParMoi,
        groupe: widget.afficherAuteur,
        onOuvrirImage:
            image != null &&
                image.etat == EtatImageMessage.confirmee &&
                widget.images != null
            ? () => _ouvrirImage(m)
            : null,
        onAimer: widget.onAimer == null ? null : () => _basculerCoeur(m),
        onCopier: _texteAffiche(m).isEmpty
            ? null
            : () => unawaited(
                Clipboard.setData(ClipboardData(text: _texteAffiche(m))),
              ),
        heure: l.dernier ? heure : null,
        mot: l.dernier ? mot : null,
        remise: l.dernier ? m.remise : null,
        deSoi: m.deSoi,
        coinPetit: l.dernier,
        complement: m.complement,
        // Son propre message, revenu du serveur, a deja ete annonce par sa
        // bulle locale : il ne l'est pas une seconde fois.
        annonce: _presentsALOuverture.contains(m.id) || m.deSoi
            ? null
            : x.annonce(
                m.auteur,
                texteSansSigneMasque(
                  m.annonceTexte ?? m.texte,
                  t.ge.antifuite.masque,
                ),
              ),
      );
    }
    final _MessageLocal local = l.local!;
    final bool echec = local.etat == EtatEnvoiMessage.echec;
    final String mots = t.com.messages.images.nonConfirmeToucher;
    // Une cause que « Reessayer » ne change pas se dit par sa phrase et ne
    // propose que « Supprimer » (K-56, K-59) ; sinon la ligne courte invite a
    // toucher, et la cause connue (stockage, connexion) se lit au-dessus.
    final bool reessayable = echec && local.refus == null;
    return _Bulle(
      key: ValueKey<String>('message-${local.id}'),
      auteur: x.auteurSoi,
      afficherNom: false,
      texte: local.source != null && estTexteImageSeule(local.texte)
          ? ''
          : local.texte,
      // La bulle porte l'image locale des que sa place est connue ; avant, un
      // cercle de preparation sur un cadre 4 / 3.
      image: local.source == null
          ? null
          : ImageMessage(
              id: local.id,
              largeur: local.prete?.largeur ?? 4,
              hauteur: local.prete?.hauteur ?? 3,
              couleurMoyenne: local.prete?.couleurMoyenne,
            ),
      adresse: local.prete == null
          ? null
          : AdresseImage(
              url: local.id,
              expireLe: DateTime.fromMillisecondsSinceEpoch(0),
              octets: local.prete!.miniature,
            ),
      progression:
          local.source == null || local.etat != EtatEnvoiMessage.enCours
          ? null
          : local.progression,
      enPreparation:
          local.source != null &&
          local.prete == null &&
          local.etat == EtatEnvoiMessage.enCours,
      // En cours ou envoye : le mot et l'horloge ou la coche, comme avant ; en
      // echec, la ligne d'echec prend leur place.
      mot: switch (local.etat) {
        EtatEnvoiMessage.enCours => x.enCours,
        EtatEnvoiMessage.envoye => x.envoye,
        EtatEnvoiMessage.echec => null,
      },
      remise: switch (local.etat) {
        EtatEnvoiMessage.enCours => RemiseMessage.enCours,
        EtatEnvoiMessage.envoye => RemiseMessage.envoye,
        EtatEnvoiMessage.echec => null,
      },
      deSoi: true,
      coinPetit: true,
      // L'etat change sous les yeux : il est annonce a chaque etape.
      etatVivant: true,
      attendImage: !echec,
      echec: echec,
      ligneEchec: !echec ? null : (reessayable ? mots : local.refus),
      causeEchec: reessayable ? local.precision : null,
      actionsEchec: !echec
          ? null
          : <EntreeAction>[
              if (reessayable)
                EntreeAction(
                  libelle: x.reessayer,
                  onChoix: () => unawaited(_tenter(local)),
                ),
              EntreeAction(
                libelle: t.com.messages.images.supprimerEchec,
                destructif: true,
                onChoix: () => _supprimerLocal(local),
              ),
            ],
    );
  }

  /// Les lignes du fil (messages, separateurs de jour, groupes), calculees UNE
  /// fois quand la liste des messages ou l'etat d'un envoi change : un nouvel
  /// appel avec les memes messages (frappe dans le champ) rend la liste
  /// gardee. Jamais calculees dans la construction d'une bulle.
  List<_Ligne> _lignesDuFil(List<_MessageLocal> locaux, Set<String> masques) {
    final int empreinteLocaux = Object.hashAll(<Object?>[
      for (final _MessageLocal m in locaux) ...<Object?>[
        m.id,
        m.etat,
        m.refus,
        m.precision,
        m.prete != null,
      ],
      for (final String id in masques) id,
    ]);
    final List<_Ligne>? gardees = _lignesGardees;
    if (gardees != null &&
        identical(_messagesGardes, widget.messages) &&
        _empreinteGardee == empreinteLocaux &&
        _auteurGarde == widget.afficherAuteur &&
        _jourGarde == _aujourdhui()) {
      return gardees;
    }
    // UNE seule liste, triee par date. Une bulle locale (en cours ou en echec)
    // garde sa place a l'heure de son envoi ; les messages arrives ensuite
    // passent en dessous. La copie serveur d'un message dont la bulle locale
    // est encore la est ecartee (jamais deux bulles).
    final List<Object> entrees = <Object>[
      for (final MessageFil m in widget.messages)
        if (!masques.contains(m.id) && !_imageFantome(m)) m,
    ];
    for (final _MessageLocal local in locaux) {
      int place = entrees.length;
      while (place > 0) {
        final Object avant = entrees[place - 1];
        final DateTime? instant = avant is MessageFil
            ? avant.instant
            : (avant as _MessageLocal).cree;
        if (instant == null || !instant.isAfter(local.cree)) break;
        place -= 1;
      }
      entrees.insert(place, local);
    }
    final DateTime aujourdhui = _aujourdhui();
    final List<_Ligne> lignes = <_Ligne>[];
    DateTime? jourPrecedent;
    for (int i = 0; i < entrees.length; i++) {
      final Object e = entrees[i];
      final DateTime? instant = e is MessageFil
          ? e.instant
          : (e as _MessageLocal).cree;
      DateTime? jour;
      if (instant != null) {
        final DateTime ici = chezMoi(instant);
        jour = DateTime(ici.year, ici.month, ici.day);
      }
      final bool nouveauJour = jour != null && jour != jourPrecedent;
      if (nouveauJour) {
        lignes.add(_Ligne.pastilleJour(_libelleJour(jour, aujourdhui)));
      }
      jourPrecedent = jour ?? jourPrecedent;
      if (e is _MessageLocal) {
        lignes.add(_Ligne.local(e, ecartAvant: AppSpacing.md));
        continue;
      }
      final MessageFil m = e as MessageFil;
      final Object? avant = i > 0 ? entrees[i - 1] : null;
      final Object? apres = i + 1 < entrees.length ? entrees[i + 1] : null;
      final bool suitLeGroupe =
          !nouveauJour && avant is MessageFil && _rapproches(avant, m);
      final bool precedeLeGroupe = apres is MessageFil && _rapproches(m, apres);
      lignes.add(
        _Ligne.message(
          m,
          ecartAvant: suitLeGroupe ? AppSpacing.xs : AppSpacing.md,
          dernier: !precedeLeGroupe,
          avecNom: widget.afficherAuteur && !m.deSoi,
        ),
      );
    }
    if (lignes.isEmpty) lignes.add(const _Ligne.videLigne());
    _lignesGardees = lignes;
    _rangsGardes = <String, int>{
      for (final (int i, _Ligne l) in lignes.indexed)
        ?l.nom: lignes.length - 1 - i,
    };
    _messagesGardes = widget.messages;
    _empreinteGardee = empreinteLocaux;
    _auteurGarde = widget.afficherAuteur;
    _jourGarde = aujourdhui;
    return lignes;
  }

  List<_Ligne>? _lignesGardees;

  /// Le rang de chaque message dans la liste inversee : zero, le dernier.
  Map<String, int> _rangsGardes = const <String, int>{};
  List<MessageFil>? _messagesGardes;
  int? _empreinteGardee;
  bool? _auteurGarde;
  DateTime? _jourGarde;

  DateTime _aujourdhui() {
    final DateTime ici = chezMoi(widget.horloge());
    return DateTime(ici.year, ici.month, ici.day);
  }

  DateTime? _jourDe(MessageFil m) {
    final DateTime? instant = m.instant;
    if (instant == null) return null;
    final DateTime ici = chezMoi(instant);
    return DateTime(ici.year, ici.month, ici.day);
  }

  /// Deux messages consecutifs du meme auteur, a cinq minutes au plus l'un de
  /// l'autre et du meme jour, forment un groupe.
  bool _rapproches(MessageFil a, MessageFil b) {
    final DateTime? ia = a.instant;
    final DateTime? ib = b.instant;
    if (ia == null || ib == null) return false;
    return a.deSoi == b.deSoi &&
        a.auteur == b.auteur &&
        ib.difference(ia).abs() <= FilDiscussion.ecartGroupe &&
        _jourDe(a) == _jourDe(b);
  }

  String _libelleJour(DateTime jour, DateTime aujourdhui) {
    final int ecart = aujourdhui.difference(jour).inDays;
    if (ecart == 0) return t.com.socle.lexique.aujourdhui;
    if (ecart == 1) return t.com.socle.lexique.hier;
    return dateDeLAppareil(jour);
  }

  @override
  Widget build(BuildContext context) {
    final TextesFilDiscussion x = widget.textes;
    // Le fil ouvert se relit en direct ; un message envoye d'ici revient alors
    // du serveur. Sa bulle locale confirmee s'efface devant lui (meme texte, un
    // pour un) : jamais deux bulles pour un message. Une bulle non confirmee
    // (echec) reste. Le serveur renvoie souvent le message AVANT que l'envoi
    // ait repondu ; la bulle encore « en cours » s'efface donc aussi devant
    // lui, puisque son retour prouve qu'il est arrive. PE-D1 : quand le serveur
    // rend la cle d'envoi, le rapprochement se fait par elle seule
    // ([MessageFil.idLocal]) : la bulle locale s'efface devant sa copie
    // confirmee, MEME en echec (le message etait en fait parti), et un message
    // au meme texte n'efface rien. Le texte ne sert plus que pour un serveur
    // qui ne rend pas la cle.
    final Set<String> revenusParCle = <String>{
      for (final MessageFil m in widget.messages)
        if (m.idLocal case final String id) id,
    };
    final List<String> revenusDuServeur = <String>[
      for (final MessageFil m in widget.messages)
        if (m.deSoi &&
            m.image == null &&
            !m.cleEnvoiConnue &&
            m.idLocal == null &&
            !_presentsALOuverture.contains(m.id))
          m.texte.trim(),
    ];
    // Une bulle d'image garde l'identifiant du message serveur ; elle s'efface
    // devant lui seulement une fois l'image confirmee et relue. Jusque-la (en
    // cours, en echec) la copie serveur est ecartee : une seule bulle a tout
    // moment.
    final Map<String, MessageFil> serveur = <String, MessageFil>{
      for (final MessageFil m in widget.messages) m.id: m,
    };
    final List<_MessageLocal> locauxMontres = <_MessageLocal>[
      for (final _MessageLocal m in _locaux)
        if (!(m.source == null &&
                (m.vuSurServeur || revenusParCle.contains(m.id))) &&
            (m.source != null
                ? !(m.etat == EtatEnvoiMessage.envoye &&
                      serveur[m.idMessage]?.image?.etat ==
                          EtatImageMessage.confirmee)
                : m.etat == EtatEnvoiMessage.echec ||
                      !revenusDuServeur.remove(m.texte.trim())))
          m,
    ];
    final Set<String> masques = <String>{
      for (final _MessageLocal m in locauxMontres)
        if (m.idMessage != null) m.idMessage!,
      ..._inaboutisSupprimes,
    };
    final List<_Ligne> lignes = _lignesDuFil(locauxMontres, masques);
    final Widget? enteteDonne = widget.entete;
    final Widget? entete = enteteDonne == null
        ? null
        : KeyedSubtree(
            key: _cleEntete,
            child: RangeeEnteteEspace(child: enteteDonne),
          );
    final Widget? compacteDonnee = widget.enteteCompacte;
    // N-1 : la ligne compacte porte les actions de l'espace (retour, (i)),
    // dans la meme rangee : elles restent a l'ecran avec le contexte.
    final Widget? compacte = compacteDonnee == null
        ? null
        : KeyedSubtree(
            key: FilDiscussion.cleEnteteCompacte,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              // Une ligne, qui ne grandit pas au-dela de 150 % : a texte
              // double, elle prenait le quart de l'ecran a 320. Le contexte
              // entier reste lu (semantique de la ligne) et ecrit dans le
              // panneau (i).
              child: RangeeEnteteEspace(
                child: _avecRetourCompacte(
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: SeuilsTexteAgrandi.echelle,
                    child: compacteDonnee,
                  ),
                ),
              ),
            ),
          );
    final Widget? suite = widget.enteteSuite;
    final Widget? pieceJointe = widget.emplacementPieceJointe;
    final Widget? vocal = widget.emplacementVocal;
    final TextTheme styles = Theme.of(context).textTheme;
    Widget zoneSaisie({required bool reduite}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_choixEchec case final String phrase)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Semantics(
              liveRegion: true,
              child: Text(
                phrase,
                key: FilDiscussion.cleChoixEchec,
                style: AppPalette.of(context).inkAlert
                    .applyTo(styles.bodySmall ?? const TextStyle()),
              ),
            ),
          ),
        if (_coeurEchec)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Semantics(
              liveRegion: true,
              child: Text(
                t.com.messages.images.coeurEchec,
                style: AppPalette.of(context).inkAlert
                    .applyTo(styles.bodySmall ?? const TextStyle()),
              ),
            ),
          ),
        if (_restaure)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Semantics(
              liveRegion: true,
              child: Text(
                x.brouillonRestaure ??
                    t.com.socle.composants.composer.brouillonRestaure,
                key: FilDiscussion.cleBrouillonRestaure,
                style: AppPalette.of(context).inkMuted
                    .applyTo(styles.bodySmall ?? const TextStyle()),
              ),
            ),
          ),
        if (pieceJointe != null && !_vocalOuvert)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: pieceJointe,
          ),
        _Saisie(
          champ: _champ,
          cleChamp: _cleChamp,
          noeudChamp: _noeudChamp,
          vide: _vide,
          textes: x,
          onEnvoyer: _envoyer,
          reduite: reduite,
          sansExplication: widget.pleinEcran,
          onImage: widget.onEnvoyerImage != null && !_vocalOuvert
              ? _joindreImage
              : null,
          deuxChoixPhoto:
              widget.deuxChoixPhoto ?? appareilPhotoProposeParDefaut,
          onMicro: vocal != null && _microDisponible && !_vocalOuvert
              ? _demanderVocal
              : null,
          vocalOuvert: vocal != null && _vocalOuvert,
          vocal: vocal == null
              ? null
              : DemandeVocalFil(
                  demandes: _demandesVocal,
                  child: NotificationListener<MicroVocalFil>(
                    onNotification: _surMicroVocal,
                    child: NotificationListener<PanneauVocalFil>(
                      onNotification: _surPanneauVocal,
                      child:
                          NotificationListener<SizeChangedLayoutNotification>(
                            onNotification: _surTailleVocal,
                            child: SizeChangedLayoutNotifier(child: vocal),
                          ),
                    ),
                  ),
                ),
        ),
      ],
    );
    final String? limite = widget.lectureSeule;
    if (widget.pleinEcran) {
      return _pleinEcran(
        context,
        lignes: lignes,
        zoneSaisie: zoneSaisie,
        limite: limite,
        styles: styles,
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final double hauteur = contraintes.maxHeight;
        // R-02 : a texte agrandi ou sur une vue basse, l'en-tete defile avec
        // les messages au lieu de leur prendre la hauteur. La vue se mesure
        // sans le clavier logiciel : l'ouvrir ne deplace pas l'en-tete. Le
        // `Scaffold` retire le clavier de la `MediaQuery` de son corps : on
        // le lit sur la vue.
        final FlutterView vue = View.of(context);
        final double hauteurSansClavier =
            hauteur + vue.viewInsets.bottom / vue.devicePixelRatio;
        // Constat 2 : en lecture seule comme ailleurs, l'en-tete ne defile (et
        // la ligne compacte ne le remplace) que quand la hauteur l'exige :
        // texte agrandi ou vue basse. A 1440, le canal en lecture seule garde
        // son en-tete complet, fixe.
        final bool texteAgrandi = SeuilsTexteAgrandi.texteAgrandi(context);
        final bool enteteDefilante =
            texteAgrandi ||
            hauteurSansClavier < SeuilsTexteAgrandi.hauteurBasse;
        // N-1 : quand l'en-tete defile, sa ligne compacte reste fixe ; le
        // reste de l'en-tete defile, apres la tete de la page.
        final bool compacteFixe = compacte != null && enteteDefilante;
        final Widget? teteDePage = tetePage;
        final List<Widget> debut = <Widget>[
          ?teteDePage,
          if (compacteFixe)
            ?suite
          else if (entete != null && enteteDefilante)
            entete,
          // PE-D1 : la rangee des messages precedents, juste avant le plus
          // ancien message montre.
          ?_rangeeAnciens(context),
        ];
        // Bornee sous la liste, elle depassait sa borne a 320 et texte x2 et
        // coupait « Envoyer » au bas de l'ecran ; dans la liste, le defilement
        // initial va jusqu'au bas de la saisie : le dernier message, le champ
        // et « Envoyer » entier au premier ecran. Elle est une tranche a part
        // de la liste : un message ajoute ne la reconstruit pas (le champ garde
        // son focus).
        final bool saisieDansListe =
            limite == null &&
            enteteDefilante &&
            (widget.entete != null || widget.enteteCompacte != null);
        _saisieDansListe = saisieDansListe;
        _rangeesAvant = debut.length;
        _lignesMontrees = lignes;
        // Decision « Focus a 320 » : en Focus, a texte agrandi sur un
        // telephone etroit, la saisie dans la liste se reduit a une ligne
        // tant que le champ est vide et sans focus.
        final bool reduite =
            widget.saisieReduite &&
            saisieDansListe &&
            texteAgrandi &&
            MediaQuery.sizeOf(context).width < FilDiscussion.largeurReduite &&
            _vide &&
            !_noeudChamp.hasFocus &&
            !_vocalOuvert &&
            !_restaure;
        final Widget saisie = KeyedSubtree(
          key: _cleZoneSaisie,
          child: zoneSaisie(reduite: reduite),
        );
        final bool vocalBorne = limite == null && _vocalOuvert;
        // Une colonne de corps qui dit a `PageShell` la hauteur qui lui manque
        // (clavier ouvert, texte double) : la page defile au lieu d'ecraser la
        // liste, qui garde au moins une bulle entiere.
        return ColonneCorps(
          minimumEtire: FilDiscussion.minimumListe(context),
          children: <Widget>[
            if (compacteFixe)
              compacte
            else if (entete != null && !enteteDefilante)
              entete,
            Expanded(
              key: FilDiscussion.cleMessages,
              child: ColoredBox(
                color: AppPalette.of(context).fondFil.background,
                child: _ecouterAnciens(
                  CustomScrollView(
                    controller: _defilement,
                    slivers: <Widget>[
                      // Les bulles se construisent au fil du defilement ;
                      // l'en-tete qui defile les precede.
                      _ListeTenue(
                        key: _cleListe,
                        inverse: false,
                        lignes: lignes,
                        rangs: _rangsGardes,
                        defilement: _defilement,
                        delegate: SliverChildBuilderDelegate(
                          (BuildContext _, int i) => i < debut.length
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.md,
                                  ),
                                  child: debut[i],
                                )
                              : _item(
                                  lignes,
                                  i - debut.length,
                                  apresEntete: debut.isNotEmpty,
                                ),
                          childCount: debut.length + lignes.length,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: saisieDansListe
                            ? Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.lg,
                                ),
                                child: KeyedSubtree(
                                  key: FilDiscussion.cleSaisie,
                                  child: saisie,
                                ),
                              )
                            : Ecart.vLg,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Hors de ce cas, la saisie, vocal compris, reste sous la liste et
            // ne prend jamais plus de 40 % de la hauteur de l'ecran (60 % du
            // fil, clavier ouvert) : au-dela, elle defile elle-meme. Le champ
            // et le bouton image flottent sur le fond du fil, jamais sur une
            // bande a part : le meme fond que la liste des messages, aucun
            // bord, aucune ombre (`FilDiscussion` pose ici le fond du fil
            // derriere la saisie, comme au telephone).
            if (!saisieDansListe)
              _SurFondDuFil(
                child: ConstrainedBox(
                  key: FilDiscussion.cleSaisie,
                  // N-9 : le panneau vocal releve la borne ; la saisie va a son
                  // bas a l'ouverture du panneau.
                  constraints: BoxConstraints(
                    maxHeight: math.min(
                      MediaQuery.sizeOf(context).height *
                          (vocalBorne
                              ? FilDiscussion.partSaisieVocalMax
                              : FilDiscussion.partSaisieMax),
                      hauteur.isFinite
                          ? hauteur *
                                (vocalBorne
                                    ? FilDiscussion.partSaisieFilVocalMax
                                    : FilDiscussion.partSaisieFilMax)
                          : double.infinity,
                    ),
                  ),
                  child: SingleChildScrollView(
                    controller: _defilementSaisie,
                    child: limite == null
                        ? saisie
                        : Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.lg,
                            ),
                            child: Text(
                              limite,
                              key: FilDiscussion.cleLectureSeule,
                              style: AppPalette.of(context).inkMuted.applyTo(
                                styles.bodyMedium ?? const TextStyle(),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            // N-9 : sous la saisie bornee qu'occupe le panneau vocal, une
            // marge : il ne touche ni la barre de navigation ni le bord.
            if (!saisieDansListe && vocalBorne)
              const _SurFondDuFil(
                child: SizedBox(
                  key: FilDiscussion.cleMargeVocal,
                  height: AppSpacing.lg,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Le fond du fil derriere la saisie : le meme fond que la liste des messages,
/// sans bord ni ombre. Les bords du champ ne bougent pas (ils restent alignes
/// sur ceux des bulles) : seul le fond se prolonge. C'est le SEUL paint admis
/// entre le champ et le fil : le test de rendu
/// (`fil_saisie_sans_rectangle_test.dart`) refuse tout autre fond, bord ou
/// ombre.
class _SurFondDuFil extends StatelessWidget {
  const _SurFondDuFil({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppPalette.of(context).fondFil.background,
    child: child,
  );
}

/// La liste des messages d'un fil.
class DefilementFil extends ScrollController {
  int _descentes = 0;

  /// Un message vient de partir ou d'arriver, la liste descend jusqu'a lui :
  /// rien ne l'arrete en route, sauf la personne.
  bool get descend => _descentes > 0;

  /// La lecture vient d'etre menee a la fin de la conversation : la liste
  /// inversee y repart du dernier message (voir [_RenduListeTenue]).
  bool _aLaFin = false;

  /// Le dernier message recu que l'on a vu, ou `null` : rien encore. Ici, il
  /// survit au fil refait sous une autre forme (l'ecriture s'ouvre apres coup).
  String? _vu;

  /// Le message que la lecture va rejoindre ; mesuree, la place ou elle s'arrete.
  String? _vise;
  double? _but;

  /// La lecture descend a un message plus haut que la fin.
  bool get rejoint => _rejoint;
  bool _rejoint = false;
}

/// La liste des messages. Plein ecran, elle est inversee, ancree a sa fin : ce
/// qui arrive, grandit ou disparait sous la lecture la poussait d'autant. Quand
/// on lit plus haut que [FilDiscussion.presDeLaFin], le message lu garde sa
/// place, dans l'image meme ou la conversation change.
class _ListeTenue extends SliverList {
  const _ListeTenue({
    required super.delegate,
    required this.inverse,
    required this.lignes,
    required this.rangs,
    required this.defilement,
    super.key,
  });

  final bool inverse;

  /// Les lignes du fil, de la plus ancienne a la derniere.
  final List<_Ligne> lignes;

  /// Le rang de chaque message, compte depuis la fin : zero, le dernier.
  final Map<String, int> rangs;
  final DefilementFil defilement;

  @override
  RenderSliverList createRenderObject(BuildContext context) => _RenduListeTenue(
    childManager: context as SliverMultiBoxAdaptorElement,
    inverse: inverse,
    lignes: lignes,
    rangs: rangs,
    defilement: defilement,
  );

  @override
  void updateRenderObject(BuildContext context, _RenduListeTenue rendu) =>
      rendu.changer(lignes, rangs, defilement);
}

class _RenduListeTenue extends RenderSliverList {
  _RenduListeTenue({
    required super.childManager,
    required this._inverse,
    required this._lignes,
    required this._rangs,
    required this._defilement,
  });

  final bool _inverse;
  List<_Ligne> _lignes;
  Map<String, int> _rangs;
  DefilementFil _defilement;

  /// Les messages a l'ecran, du plus bas au plus haut, et la place du haut de
  /// leur bulle dans la liste.
  List<(String, double)> _lus = const <(String, double)>[];

  void changer(
    List<_Ligne> lignes,
    Map<String, int> rangs,
    DefilementFil defilement,
  ) {
    _defilement = defilement;
    if (identical(lignes, _lignes)) return;
    _lignes = lignes;
    _rangs = rangs;
    markNeedsLayout();
  }

  double get _lecture =>
      constraints.precedingScrollExtent + constraints.scrollOffset;

  @override
  void performLayout() {
    if (_viser()) return;
    if (!_inverse) return super.performLayout();
    _finir();
    if (_tenir()) return;
    super.performLayout();
    if (geometry!.scrollOffsetCorrection case final double recalage) {
      // La liste a deplace ses places d'autant, et repasse ici.
      _lus = <(String, double)>[
        for (final (String nom, double haut) in _lus) (nom, haut + recalage),
      ];
    } else if (!_tenir()) {
      _lus = _aLEcran().toList();
    }
  }

  /// La lecture va rejoindre [DefilementFil._vise] : les rangees qui l'en
  /// separent sont mesurees, sa place est exacte. De plus loin qu'un ecran, elle
  /// repart d'un ecran de la : descendre ne traverse pas toute la conversation.
  /// Vrai si la lecture se recale.
  bool _viser() {
    final int? rang = _rangs[_defilement._vise];
    _defilement._vise = null;
    if (rang == null || firstChild == null) return false;
    final int index = _inverse ? rang : childManager.childCount - 1 - rang;
    final BoxConstraints boite = constraints.asBoxConstraints();
    final double vue = constraints.viewportMainAxisExtent;
    final RenderBox repere = firstChild!;
    final double avant = childScrollOffset(repere)!;
    // Inversee, sa fin est a zero : ce qui en separe est mesure, sur un ecran au
    // plus. De plus loin, la liste repart de la fin, sans poser le reste.
    double dessous = constraints.scrollOffset - avant;
    for (
      int i = _inverse ? indexOf(repere) : 0;
      i > 0 && (i <= index || dessous <= vue);
      i--
    ) {
      insertAndLayoutLeadingChild(boite, parentUsesSize: true);
      dessous += paintExtentOf(firstChild!);
    }
    final bool loin = _inverse && indexOf(firstChild!) > 0;
    if (loin) {
      collectGarbage(childCount, 0);
      addInitialChild();
    }
    if (loin || !_inverse) {
      for (int i = indexOf(lastChild!); i < index; i++) {
        insertAndLayoutChild(boite, after: lastChild, parentUsesSize: true);
      }
    }
    double place = _inverse ? 0 : avant;
    double? but;
    for (RenderBox? r = firstChild; r != null; r = childAfter(r)) {
      (r.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset = place;
      final double fin = place + _hauteur(r);
      if (indexOf(r) == index) {
        but =
            constraints.precedingScrollExtent + (_inverse ? fin - vue : place);
      }
      place = fin;
    }
    double depart = loin
        ? double.infinity
        : _lecture + childScrollOffset(repere)! - avant;
    // Deja plus bas que lui : on ne remonte pas, on va a la fin.
    if (but != null && (_inverse ? but < depart : but > depart)) {
      depart = _inverse
          ? math.min(depart, math.max(0, but) + vue)
          : math.max(depart, but - vue);
      _defilement._but = but;
    }
    _lus = const <(String, double)>[];
    if ((depart - _lecture).abs() <= precisionErrorTolerance) return false;
    geometry = SliverGeometry(scrollOffsetCorrection: depart - _lecture);
    return true;
  }

  /// Menee a la fin, la liste repart du dernier message : ceux qui sont arrives
  /// pendant qu'on lisait plus haut n'ont pas tous ete mesures, zero n'etait pas
  /// encore la fin.
  void _finir() {
    if (!_defilement._aLaFin) return;
    _defilement._aLaFin = false;
    final RenderBox? premiere = firstChild;
    if (premiere == null || indexOf(premiere) == 0) return;
    if (constraints.scrollOffset == 0) collectGarbage(childCount, 0);
  }

  /// Le message lu le plus bas reste ou il est : la premiere rangee posee prend
  /// la place que cela lui donne. Vrai si elle ne peut pas la prendre (la fin de
  /// la conversation est a zero) : c'est alors la lecture qui se recale.
  bool _tenir() {
    if (_lecture <= FilDiscussion.presDeLaFin || _defilement.descend) {
      return false;
    }
    for (final (String nom, double haut) in _lus) {
      RenderBox? premiere = _posee(_rangs[nom]);
      if (premiere == null) continue;
      final double ecartAvant = _ecartAvant(premiere);
      double place = haut + ecartAvant - _hauteur(premiere);
      RenderBox? avant = childBefore(premiere);
      while (avant != null && indexOf(avant) == indexOf(premiere!) - 1) {
        place -= _hauteur(avant);
        premiere = avant;
        avant = childBefore(premiere);
      }
      // Beaucoup de messages d'un coup laissent un trou entre les rangees du
      // bas et celles qu'on lit : celles du bas seront reposees au besoin.
      int perdues = 0;
      for (; avant != null; avant = childBefore(avant)) {
        perdues++;
      }
      collectGarbage(perdues, 0);
      final double debut = indexOf(premiere!) == 0 ? 0 : math.max(0, place);
      (premiere.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset =
          debut;
      final double recalage = debut - place;
      if (recalage.abs() <= precisionErrorTolerance) return false;
      _lus = <(String, double)>[(nom, haut + recalage)];
      geometry = SliverGeometry(
        scrollOffsetCorrection: math.max(recalage, -_lecture),
      );
      return true;
    }
    return false;
  }

  RenderBox? _posee(int? rang) {
    RenderBox? r = firstChild;
    while (r != null && indexOf(r) != rang) {
      r = childAfter(r);
    }
    return r;
  }

  double _hauteur(RenderBox r) {
    r.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    return paintExtentOf(r);
  }

  /// L'ecart au-dessus de la bulle (`_item`) : il change avec sa voisine, le
  /// haut de la bulle, lui, ne bouge pas.
  double _ecartAvant(RenderBox r) {
    final int rang = _lignes.length - 1 - indexOf(r);
    return rang == 0 ? 0 : _lignes[rang].ecartAvant;
  }

  Iterable<(String, double)> _aLEcran() sync* {
    final double bas = constraints.scrollOffset;
    final double haut = bas + constraints.remainingPaintExtent;
    for (RenderBox? r = firstChild; r != null; r = childAfter(r)) {
      final double place = childScrollOffset(r)!;
      final double fin = place + paintExtentOf(r);
      if (place >= haut || indexOf(r) >= _lignes.length) return;
      if (fin <= bas) continue;
      if (_lignes[_lignes.length - 1 - indexOf(r)].nom case final String nom) {
        yield (nom, fin - _ecartAvant(r));
      }
    }
  }
}

/// Une ligne du fil, calculee une fois (voir `_lignesDuFil`) : un message, un
/// message local, un separateur de jour, ou l'etat vide.
@immutable
class _Ligne {
  const _Ligne.message(
    MessageFil this.message, {
    required this.ecartAvant,
    required this.dernier,
    required this.avecNom,
  }) : local = null,
       jour = null,
       vide = false;

  const _Ligne.local(_MessageLocal this.local, {required this.ecartAvant})
    : message = null,
      jour = null,
      dernier = true,
      avecNom = false,
      vide = false;

  const _Ligne.pastilleJour(String this.jour)
    : message = null,
      local = null,
      ecartAvant = AppSpacing.md,
      dernier = true,
      avecNom = false,
      vide = false;

  const _Ligne.videLigne()
    : message = null,
      local = null,
      jour = null,
      ecartAvant = 0,
      dernier = true,
      avecNom = false,
      vide = true;

  final MessageFil? message;
  final _MessageLocal? local;
  final String? jour;
  final bool vide;

  /// Ce qui reste le meme d'un message : la bulle envoyee d'ici et sa copie
  /// revenue du serveur n'en font qu'un.
  String? get nom => message?.idLocal ?? message?.id ?? local?.id;

  /// L'espace au-dessus de la ligne.
  final double ecartAvant;

  /// Le dernier message de son groupe : il porte l'heure et le coin a 4.
  final bool dernier;

  /// Le nom de l'auteur se lit sur cette bulle.
  final bool avecNom;
}

/// Le separateur de jour : une pastille centree (« Aujourd'hui », « Hier »,
/// ou la date).
class _PastilleJour extends StatelessWidget {
  const _PastilleJour({required this.libelle});

  final String libelle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: palette.surfaceRaised.background,
          borderRadius: AppRadius.arrondiFull,
        ),
        child: Text(
          libelle,
          style: palette.inkMuted.applyTo(
            Theme.of(context).textTheme.labelMedium ?? const TextStyle(),
          ),
        ),
      ),
    );
  }
}

/// La bulle d'un message : la taille de son contenu sans depasser les trois
/// quarts de la colonne, une marge toujours libre du cote oppose, le recu cote
/// debut sur une carte claire a une ombre legere, le sien cote fin sur un
/// violet profond a texte casse. Aucune bordure ; l'heure se pose sous la
/// bulle, de son cote.
class _Bulle extends StatelessWidget {
  const _Bulle({
    required this.auteur,
    required this.afficherNom,
    required this.texte,
    required this.deSoi,
    required this.coinPetit,
    super.key,
    this.heure,
    this.mot,
    this.complement,
    this.annonce,
    this.etatVivant = false,
    this.echec = false,
    this.ligneEchec,
    this.causeEchec,
    this.actionsEchec,
    this.remise,
    this.image,
    this.adresse,
    this.progression,
    this.enPreparation = false,
    this.repli,
    this.secours,
    this.secoursComplet,
    this.ecouteOctets,
    this.octetsGardes,
    this.abandonComplet,
    this.adresseIntrouvable = false,
    this.attendImage = true,
    this.envoiInabouti = false,
    this.envoiEnAttente = false,
    this.coeurs = 0,
    this.aime = false,
    this.groupe = false,
    this.avatar,
    this.onOuvrirAuteur,
    this.onOuvrirImage,
    this.onAimer,
    this.onCopier,
  });

  /// L'image, son adresse, l'envoi en cours.
  final ImageMessage? image;
  final AdresseImage? adresse;
  final ValueListenable<double>? progression;
  final bool enPreparation;
  final Future<AdresseImage?> Function()? repli;
  final Future<AdresseImage?> Function()? secours;
  final Future<AdresseImage?> Function()? secoursComplet;
  final Listenable? ecouteOctets;
  final AdresseImage? Function()? octetsGardes;
  final VoidCallback? abandonComplet;
  final bool adresseIntrouvable;
  final bool attendImage;

  /// L'envoi de la photo n'a pas abouti ; une phrase a la place du cadre,
  /// jamais un reflet sans fin.
  final bool envoiInabouti;

  final bool envoiEnAttente;

  /// Le coeur : son compte, le mien, et si le fil a plus de deux personnes.
  final int coeurs;
  final bool aime;
  final bool groupe;

  /// PX-BULLE : l'avatar d'un compte officiel, a cote de la bulle (cote de
  /// l'autre partie), et ce que le toucher du nom ou de l'avatar ouvre.
  final Widget? avatar;
  final VoidCallback? onOuvrirAuteur;

  /// Toucher l'image, double toucher, menu « Copier le texte ».
  final VoidCallback? onOuvrirImage;
  final VoidCallback? onAimer;
  final VoidCallback? onCopier;

  final String auteur;
  final bool afficherNom;
  final String texte;

  /// L'heure sous la bulle, ou `null` : aucune (message au milieu d'un groupe).
  final String? heure;

  /// Le mot de l'etat (« Envoye », « Lu », « Envoi en cours »), dit au lecteur
  /// d'ecran ; sous la bulle, quand il n'y a pas d'heure, il s'ecrit.
  final String? mot;
  final bool deSoi;

  /// Le dernier message de son groupe : le coin du cote de celui qui parle
  /// passe au plus petit rayon.
  final bool coinPetit;
  final RemiseMessage? remise;
  final Widget? complement;
  final String? annonce;
  final bool etatVivant;
  final bool echec;

  /// En echec, la ligne courte sous la bulle, a la place de l'heure (« Non
  /// confirme · Toucher pour reessayer »), la cause connue au-dessus d'elle, et
  /// le menu que la ligne et l'icone d'alerte ouvrent (« Reessayer », «
  /// Supprimer »).
  final String? ligneEchec;
  final String? causeEchec;
  final List<EntreeAction>? actionsEchec;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair fond = deSoi
        ? palette.surfaceBulleSoi
        : palette.surfaceRaised;
    final TextDirection sens = sensDuContenu(context, texte);
    const Radius grand = Radius.circular(AppRadius.md);
    const Radius petit = Radius.circular(AppRadius.xs);
    final BorderRadiusDirectional forme = BorderRadiusDirectional.only(
      topStart: grand,
      topEnd: grand,
      bottomStart: !deSoi && coinPetit ? petit : grand,
      bottomEnd: deSoi && coinPetit ? petit : grand,
    );
    // Le texte du message : l'encre forte du corps (recu), ou le blanc casse
    // de la paire (le sien), en graisse normale (`bodyLarge`, 400), jamais en gras.
    final TextStyle base = textes.bodyLarge ?? const TextStyle();
    final TextStyle styleTexte = deSoi
        ? fond.applyTo(base)
        : palette.inkStrong.applyTo(base);
    Widget construireBulle(double largeurImageMax) {
      final ImageMessage? image = this.image;
      final bool imageRetiree =
          image != null && image.etat == EtatImageMessage.supprimee;
      final bool inaboutie = image != null && (envoiInabouti || envoiEnAttente);
      final bool imageVisible = image != null && !imageRetiree && !inaboutie;
      final TailleImageBulle? tailleImage = !imageVisible
          ? null
          : tailleImageBulle(
              image,
              largeurMax: largeurImageMax,
              hauteurMax: hauteurMaxImageBulle(
                MediaQuery.sizeOf(context).width,
              ),
            );
      final bool aDuContenu =
          afficherNom ||
          texte.isNotEmpty ||
          complement != null ||
          imageRetiree ||
          inaboutie;
      final Widget? contenu = !aDuContenu
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              // Le sens du texte suit la langue du message (premiere lettre
              // forte) : un texte arabe dans l'interface francaise s'aligne a
              // droite, et l'inverse.
              // Le nom n'est pas ecrit quand [afficherNom] est faux, il reste
              // dit : le lecteur d'ecran annonce toujours l'auteur.
              child: Semantics(
                container: !afficherNom,
                label: afficherNom ? null : auteur,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Une image retiree n'est pas un cadre vide, une fine ligne
                    // discrete la dit ; le texte reste lisible dessous.
                    if (imageRetiree) ...<Widget>[
                      LigneImageRetiree(
                        encre: deSoi ? fond.onBackground : null,
                      ),
                      if (afficherNom || texte.isNotEmpty) Ecart.vSm,
                    ],
                    if (inaboutie) ...<Widget>[
                      LigneImageRetiree(
                        key: envoiInabouti
                            ? FilDiscussion.cleEnvoiInabouti
                            : FilDiscussion.cleEnvoiEnAttente,
                        texte: envoiInabouti
                            ? t.com.messages.images.envoiInabouti
                            : t.com.messages.images.envoiAttente,
                        // Verification du 04/12, point 5 : une photo pas
                        // encore arrivee porte l'horloge, jamais l'icone de
                        // l'image retiree.
                        icone: envoiInabouti ? null : AppIcons.horloge,
                        encre: deSoi ? fond.onBackground : null,
                      ),
                      if (afficherNom || texte.isNotEmpty) Ecart.vSm,
                    ],
                    // Seuls le nom et le texte suivent le sens du message : la
                    // piece jointe garde le sens de l'interface.
                    if (afficherNom || texte.isNotEmpty)
                      Directionality(
                        textDirection: sens,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (afficherNom)
                              _NomAuteur(
                                auteur: auteur,
                                // Sur la bulle de soi (violet), l'encre de la
                                // paire, sinon le nom est illisible.
                                style: deSoi
                                    ? fond.applyTo(
                                        textes.labelMedium ?? const TextStyle(),
                                      )
                                    : palette.inkMuted.applyTo(
                                        textes.labelMedium ?? const TextStyle(),
                                      ),
                                onOuvrir: onOuvrirAuteur,
                              ),
                            if (texte.isNotEmpty) ...<Widget>[
                              if (afficherNom) Ecart.vXs,
                              // GE V1-S-ANTIFUITE : un contact masque par le
                              // serveur devient une pastille (un seul
                              // endroit : texte_contact_masque.dart).
                              TexteDeMessage(
                                texte: texte,
                                sens: sens,
                                style: styleTexte,
                                libelleMasque: t.ge.antifuite.masque,
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (complement case final Widget complement) ...<Widget>[
                      if (afficherNom ||
                          texte.isNotEmpty ||
                          imageRetiree ||
                          inaboutie)
                        Ecart.vSm,
                      // Dans MA bulle (fond violet), les liens prennent l'encre
                      // de la bulle, la meme que le texte.
                      deSoi
                          ? EncreLienSurFond(
                              encre: fond.applyTo,
                              child: complement,
                            )
                          : complement,
                    ],
                  ],
                ),
              ),
            );
      final DecoratedBox fondBulle = DecoratedBox(
        decoration: BoxDecoration(
          color: fond.background,
          borderRadius: forme,
          boxShadow: deSoi
              ? AppElevation.niveau0
              : AppElevation.bulle(palette.ombre),
        ),
        child: tailleImage == null
            ? contenu
            : ClipRRect(
                borderRadius: forme,
                child: SizedBox(
                  width: tailleImage.largeur,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      ImageDeBulle(
                        image: image!,
                        taille: tailleImage,
                        adresse: adresse,
                        progression: progression,
                        enPreparation: enPreparation,
                        repli: repli,
                        secours: secours,
                        secoursComplet: secoursComplet,
                        ecouteOctets: ecouteOctets,
                        octetsGardes: octetsGardes,
                        abandonComplet: abandonComplet,
                        adresseIntrouvable: adresseIntrouvable,
                        attend: attendImage,
                      ),
                      ?contenu,
                    ],
                  ),
                ),
              ),
      );
      final bool interactive =
          onAimer != null || onOuvrirImage != null || onCopier != null;
      Widget bulle = !interactive
          ? fondBulle
          : _PorteMenu(
              construire: (BuildContext _, MenuAncreControleur menu) => Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  // Toucher l'image l'ouvre ; double toucher = coeur ; appui
                  // long = menu (J'aime, Copier le texte).
                  Pressable(
                    onPress: onOuvrirImage,
                    onDoubleTap: onAimer,
                    onLongPress: menu.ouvrir,
                    respecterCibleTactile: false,
                    arrondiFocus: forme.resolve(Directionality.of(context)),
                    libelleSemantique: onOuvrirImage != null
                        ? t.com.messages.images.imageJointe
                        : null,
                    child: fondBulle,
                  ),
                  // Le menu : un declencheur vide, ouvert par l'appui long.
                  PositionedDirectional(
                    bottom: 0,
                    start: 0,
                    child: ExcludeSemantics(
                      child: IgnorePointer(
                        child: MenuActions(
                          controleur: menu,
                          libelle: t.com.messages.images.actionsMessage,
                          declencheur: (BuildContext _, EtatPression _) =>
                              const SizedBox.shrink(),
                          actions: <EntreeAction>[
                            if (onAimer != null)
                              EntreeAction(
                                libelle: aime
                                    ? t.com.messages.images.nePlusAimer
                                    : t.com.messages.images.jaime,
                                icone: AppIcons.coeur,
                                onChoix: onAimer!,
                              ),
                            if (onCopier != null)
                              EntreeAction(
                                libelle: t.com.messages.images.copierTexte,
                                icone: AppIcons.copier,
                                onChoix: onCopier!,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
      if (coeurs > 0) {
        // La pastille de coeur pend au coin bas, cote exterieur ; la place
        // qu'elle prend sous la bulle est reservee.
        bulle = Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: bulle,
            ),
            PositionedDirectional(
              bottom: 0,
              end: deSoi ? AppSpacing.sm : null,
              start: deSoi ? null : AppSpacing.sm,
              child: PastilleCoeur(
                coeurs: coeurs,
                aimeParMoi: aime,
                avecCompte: groupe,
              ),
            ),
          ],
        );
      }
      if (annonce != null) {
        // Arrive pendant la lecture : une annonce polie, sans voler le focus.
        bulle = Semantics(liveRegion: true, label: annonce, child: bulle);
      }
      return bulle;
    }

    final Widget? pied = heure == null && mot == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: _PiedMessage(
              heure: heure,
              mot: mot,
              remise: remise,
              echec: echec,
              etatVivant: etatVivant,
              style: textes.bodySmall ?? const TextStyle(),
            ),
          );
    final List<EntreeAction>? menuEchec = actionsEchec;
    final String? ligne = ligneEchec;
    final double cibleEchec = AppMetriques.of(context).cibleTactile;
    final Widget? piedEchec = !echec || menuEchec == null || ligne == null
        ? null
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: deSoi
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: <Widget>[
              MenuActions(
                key: FilDiscussion.cleLigneEchec,
                // La cause connue n'est plus ecrite sous la bulle : elle reste
                // dite au lecteur d'ecran.
                libelle: <String>[ligne, ?causeEchec].join('. '),
                actions: menuEchec,
                declencheur: (BuildContext _, EtatPression _) => ConstrainedBox(
                  constraints: BoxConstraints(minHeight: cibleEchec),
                  child: Align(
                    alignment: deSoi
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    widthFactor: 1,
                    child: Text(
                      ligne,
                      style: palette.inkAlert.applyTo(
                        textes.bodySmall ?? const TextStyle(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
    // L'icone d'alerte ronde, dans la marge libre du cote de l'autre
    // partie : une cible de 48 qui ouvre le meme menu que la ligne.
    final Widget? iconeEchec = !echec || menuEchec == null
        ? null
        : MenuActions(
            key: FilDiscussion.cleIconeEchec,
            libelle: t.com.messages.images.actionsEchec,
            actions: menuEchec,
            declencheur: (BuildContext _, EtatPression _) => SizedBox.square(
              dimension: cibleEchec,
              child: Center(
                child: Icon(
                  AppIcons.avertissement.repos,
                  size: AppSpacing.xxl,
                  color: palette.inkAlert.asIconTheme().color,
                ),
              ),
            ),
          );
    return ApparitionDouce(
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints colonne) {
          final double l = colonne.maxWidth;
          // PX-BULLE : la place de l'avatar d'un compte officiel, prise sur la
          // largeur de la bulle (le total ne depasse pas la limite d'avant).
          final double reserve = avatar == null
              ? 0
              : AppAvatar.petit + AppSpacing.sm;
          // Au plus 75 % de la colonne (560 sur ordinateur), et toujours 64
          // de libres du cote oppose.
          final double maxi = math.max(
            0,
            math.min(
                  math.min(
                    FilDiscussion.largeurBulleMax,
                    // Une bulle qui porte une piece (carte, lecteur vocal) prend
                    // la colonne moins la marge : le nom d'un fichier garde son
                    // debut (R-11).
                    l * (complement == null ? FilDiscussion.partBulle : 1),
                  ),
                  l - FilDiscussion.margeOpposee,
                ) -
                reserve,
          );
          return Align(
            alignment: deSoi
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              // Avec l'icone d'alerte, la colonne prend sa place en plus : elle
              // tient dans la marge libre de 64 du cote oppose.
              constraints: BoxConstraints(
                maxWidth:
                    reserve +
                    (iconeEchec == null
                        ? maxi
                        : math.min(l, maxi + cibleEchec + AppSpacing.xs)),
              ),
              child: _AvecAvatar(
                avatar: reserve == 0 ? null : avatar,
                aDroite: deSoi,
                onOuvrir: onOuvrirAuteur,
                libelle: auteur,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: deSoi
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: <Widget>[
                    if (iconeEchec == null)
                      construireBulle(maxi)
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          iconeEchec,
                          Ecart.hXs,
                          Flexible(child: construireBulle(maxi)),
                        ],
                      ),
                    ?pied,
                    ?piedEchec,
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// PX-BULLE : le nom de l'auteur d'une bulle ; pour un compte officiel, un
/// toucher ouvre son profil (le panneau de contexte). Sans [onOuvrir], un
/// simple texte.
class _NomAuteur extends StatelessWidget {
  const _NomAuteur({
    required this.auteur,
    required this.style,
    required this.onOuvrir,
  });

  final String auteur;
  final TextStyle style;
  final VoidCallback? onOuvrir;

  /// La cle du nom touchable d'un compte officiel, pour les tests.
  static const Key cle = ValueKey<String>('bulle-nom-officiel');

  @override
  Widget build(BuildContext context) {
    final Text nom = Text(auteur, style: style);
    if (onOuvrir == null) return nom;
    return Pressable(
      key: cle,
      onPress: onOuvrir,
      libelleSemantique: auteur,
      // Sans la cible minimale : elle ouvrirait un vide de 48 entre le nom et
      // le texte de la bulle ; l'avatar, a cote, est l'autre cible du profil.
      respecterCibleTactile: false,
      child: nom,
    );
  }
}

/// PX-BULLE : l'avatar d'un compte officiel a cote de la bulle (cote debut),
/// aligne sur le haut ; le toucher de l'avatar ouvre le profil. Sans avatar,
/// l'enfant tel quel.
class _AvecAvatar extends StatelessWidget {
  const _AvecAvatar({
    required this.avatar,
    required this.aDroite,
    required this.onOuvrir,
    required this.libelle,
    required this.child,
  });

  final Widget? avatar;

  /// Bulle « de soi » : l'avatar passe cote fin (droite en LTR).
  final bool aDroite;
  final VoidCallback? onOuvrir;
  final String libelle;
  final Widget child;

  /// La cle de l'avatar d'un compte officiel, pour les tests.
  static const Key cle = ValueKey<String>('bulle-avatar-officiel');

  @override
  Widget build(BuildContext context) {
    final Widget? a = avatar;
    if (a == null) return child;
    final Widget avatarEtLien = KeyedSubtree(
      key: cle,
      child: onOuvrir == null
          ? ExcludeSemantics(child: a)
          : Pressable(
              onPress: onOuvrir,
              libelleSemantique: libelle,
              respecterCibleTactile: false,
              arrondiFocus: BorderRadius.circular(AppAvatar.petit),
              child: a,
            ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: aDroite
          ? <Widget>[Flexible(child: child), Ecart.hSm, avatarEtLien]
          : <Widget>[avatarEtLien, Ecart.hSm, Flexible(child: child)],
    );
  }
}

/// Porte le controleur du menu d'une bulle (ouvert par l'appui long).
class _PorteMenu extends StatefulWidget {
  const _PorteMenu({required this.construire});

  final Widget Function(BuildContext context, MenuAncreControleur menu)
  construire;

  @override
  State<_PorteMenu> createState() => _PorteMenuEtat();
}

class _PorteMenuEtat extends State<_PorteMenu> {
  final MenuAncreControleur _menu = MenuAncreControleur();

  @override
  Widget build(BuildContext context) => widget.construire(context, _menu);
}

/// Le pied d'un message : l'heure en petit, et pour un message de soi les
/// coches « envoye / lu ». Trois signaux, jamais la couleur seule : l'icone
/// (horloge, une coche, deux coches), le mot (dit au lecteur d'ecran, ecrit
/// quand il n'y a pas d'heure) et l'encre (discrete tant que le message n'est
/// pas lu, d'accent une fois lu). L'icone reste au trait : la graisse pleine de
/// `checks` dessine un carre plein, illisible a 16.
class _PiedMessage extends StatelessWidget {
  const _PiedMessage({
    required this.heure,
    required this.mot,
    required this.remise,
    required this.echec,
    required this.etatVivant,
    required this.style,
  });

  final String? heure;
  final String? mot;
  final RemiseMessage? remise;
  final bool echec;
  final bool etatVivant;
  final TextStyle style;

  /// La cle du signe, pour les tests.
  static Key cle(RemiseMessage r) => ValueKey<String>('remise-${r.name}');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool lu = remise == RemiseMessage.lu;
    final AppInkColor encre = echec
        ? palette.inkAlert
        : lu
        ? palette.inkAccent
        : palette.inkMuted;
    final AppIcon? icone = switch (remise) {
      null => null,
      RemiseMessage.enCours => AppIcons.horloge,
      RemiseMessage.envoye => AppIcons.messageEnvoye,
      RemiseMessage.lu => AppIcons.messageLu,
    };
    // Le texte ecrit : l'heure ; sans heure (message local), le mot.
    final String ecrit = heure ?? mot ?? '';
    final String dit = <String>[?heure, ?mot].join(', ');
    return Semantics(
      liveRegion: etatVivant,
      label: dit,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(child: Text(ecrit, style: encre.applyTo(style))),
            if (icone != null) ...<Widget>[
              Ecart.hXs,
              Icon(
                icone.repos,
                key: cle(remise!),
                size: AppSpacing.lg,
                color: encre.asBorderSide().color,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Saisie extends StatelessWidget {
  const _Saisie({
    required this.champ,
    required this.cleChamp,
    required this.noeudChamp,
    required this.vide,
    required this.textes,
    required this.onEnvoyer,
    this.reduite = false,
    this.onMicro,
    this.onImage,
    this.deuxChoixPhoto = false,
    this.vocal,
    this.vocalOuvert = false,
    this.sansExplication = false,
  });

  final TextEditingController champ;

  /// La cle globale du champ : il garde son etat (texte, focus) quand sa
  /// rangee change de forme.
  final GlobalKey cleChamp;
  final FocusNode noeudChamp;
  final bool vide;
  final TextesFilDiscussion textes;
  final VoidCallback onEnvoyer;

  /// Vrai quand la saisie est reduite a une ligne (Focus a 320, texte x2) :
  /// le champ seul (et le micro), sans aide ni « Envoyer » inerte.
  final bool reduite;

  /// Le toucher du micro (R-28), ou `null` : aucun micro (pas de composer
  /// vocal, capacite `envoyerVocal` fermee, enregistreur absent).
  final VoidCallback? onMicro;

  /// Le choix d'une photo, ou `null` : aucune icone (fil en lecture seule, ou
  /// compte eleve de moins de 18 ans).
  final void Function([SourceImage source])? onImage;

  /// Deux choix au toucher de l'icone : appareil photo ou galerie.
  final bool deuxChoixPhoto;
  final Widget? vocal;

  /// Vrai pendant l'enregistrement et la pre-ecoute : le panneau vocal
  /// remplace la rangee texte (R-04), qui revient ensuite avec son texte.
  final bool vocalOuvert;

  /// Plein ecran : aucune phrase d'aide sous le champ.
  final bool sansExplication;

  static const Key _cleVocal = ValueKey<String>('fil-discussion-vocal');

  @override
  Widget build(BuildContext context) {
    final Widget? vocal = this.vocal;
    final Widget rangee = _rangee();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: vocal == null
          ? rangee
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (!vocalOuvert) ...<Widget>[rangee, Ecart.vSm],
                // Toujours le dernier enfant, sous sa cle : le composer vocal
                // garde son etat quand la rangee texte s'efface ou revient.
                KeyedSubtree(
                  key: _cleVocal,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: vocal,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _rangee() {
    // L'envoi est une icone nommee DANS le champ, centree en hauteur ; tant que
    // le champ est vide, elle n'est pas rendue (jamais grisee, ni « Envoyer »
    // inerte) et la raison est ecrite sous le champ. Le champ prend toute la
    // largeur, moins le micro : a 320 en texte double, il ne cede plus la
    // moitie de la ligne a un bouton, et la saisie n'a plus a s'empiler.
    final Widget saisie = KeyedSubtree(
      key: cleChamp,
      child: raccourciEnvoi(
        onEnvoyer: onEnvoyer,
        child: LayoutBuilder(
          builder: (BuildContext contexte, BoxConstraints contraintes) {
            // Point 4 : l'aide ne se peint que si elle tient entiere sur une
            // ligne du champ, place de l'envoi deduite ; le champ garde une
            // ligne au repos comme au toucher et ne grandit qu'avec le texte
            // saisi. Peinte ou non, le lecteur d'ecran la dit toujours, une
            // seule fois.
            final double placeEnvoi = reduite
                ? 0
                : AppTouchTarget.standard + AppSpacing.xs;
            final bool aidePeinte = _aideTient(
              contexte,
              contraintes.maxWidth - placeEnvoi,
            );
            // Material ne peint l'aide que champ vide et au focus, et la
            // retire alors de la semantique : hors de ce cas, le fil la dit.
            final bool aideVisible =
                aidePeinte && noeudChamp.hasFocus && champ.text.isEmpty;
            return Semantics(
              hint: aideVisible ? null : textes.aideChamp,
              child: _zone(aidePeinte: aidePeinte),
            );
          },
        ),
      ),
    );
    return _avecMicro(saisie);
  }

  /// Vrai quand l'aide du champ tient entiere sur une ligne, dans
  /// [largeur] moins les marges interieures du theme (`AppSpacing.lg` de
  /// part et d'autre), au style et a l'echelle de texte de l'aide.
  bool _aideTient(BuildContext context, double largeur) {
    if (!largeur.isFinite) return true;
    final ThemeData theme = Theme.of(context);
    final TextPainter mesure = TextPainter(
      text: TextSpan(
        text: textes.aideChamp,
        style: DefaultTextStyle.of(context).style
            .merge(theme.textTheme.bodyLarge)
            .merge(theme.inputDecorationTheme.hintStyle),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final bool tient =
        !mesure.didExceedMaxLines &&
        mesure.width <= largeur - 2 * AppSpacing.lg;
    mesure.dispose();
    return tient;
  }

  Widget _zone({required bool aidePeinte}) => ZoneSaisie(
    cleChamp: FilDiscussion.champKey,
    pilule: true,
    // PE-D11 : le message s'ecrit dans le sens du texte tape.
    sensDeLaFrappe: true,
    controleur: champ,
    noeud: noeudChamp,
    libelle: textes.libelleChamp,
    // Un champ d'envoi ne montre pas son etiquette : l'invite la dit, le
    // lecteur d'ecran la lit, saisie reduite comprise.
    libelleVisible: false,
    aide: aidePeinte ? textes.aideChamp : null,
    // La raison de l'envoi absent ; la saisie reduite n'a pas d'envoi. Plus
    // aucune phrase d'aide permanente sous le champ, dans aucune conversation.
    // Le texte indicatif du champ (`aideChamp`) reste ; une erreur ou une
    // limite ne s'ecrit qu'au moment ou elle sert, jamais en permanence.
    // `textes.champVide` n'est plus ecrit nulle part.
    explication: null,
    maxLignes: reduite ? 1 : 5,
    envoi: reduite
        ? null
        : EnvoiZoneSaisie(
            cle: FilDiscussion.envoyerKey,
            libelle: textes.envoyer,
            onEnvoyer: onEnvoyer,
          ),
  );

  /// Decision R-28 : le micro, une icone nommee (cible de 48), a cote du
  /// champ ; il ouvre l'enregistrement du composer vocal.
  Widget _avecMicro(Widget saisie) {
    final VoidCallback? onMicro = this.onMicro;
    final void Function([SourceImage source])? onImage = this.onImage;
    if (onMicro == null && onImage == null) return saisie;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: saisie),
        if (onImage != null) ...<Widget>[
          Ecart.hSm,
          if (deuxChoixPhoto)
            MenuActions(
              key: FilDiscussion.cleImage,
              icone: AppIcons.image,
              libelle: t.com.messages.images.joindre,
              actions: <EntreeAction>[
                EntreeAction(
                  libelle: t.com.messages.images.prendrePhoto,
                  icone: AppIcons.camera,
                  onChoix: () => onImage(SourceImage.camera),
                ),
                EntreeAction(
                  libelle: t.com.messages.images.choisirGalerie,
                  icone: AppIcons.image,
                  onChoix: () => onImage(SourceImage.galerie),
                ),
              ],
            )
          else
            BoutonIcone(
              key: FilDiscussion.cleImage,
              icone: AppIcons.image,
              libelle: t.com.messages.images.joindre,
              onPress: onImage,
              suitTexte: true,
            ),
        ],
        if (onMicro != null) ...<Widget>[
          Ecart.hSm,
          BoutonIcone(
            key: FilDiscussion.cleMicro,
            icone: AppIcons.micro,
            libelle: t.com.socle.composants.composer.enregistrerVocal,
            onPress: onMicro,
            // Point 2 : a texte agrandi, le micro grandit avec le texte.
            suitTexte: true,
          ),
        ],
      ],
    );
  }
}
