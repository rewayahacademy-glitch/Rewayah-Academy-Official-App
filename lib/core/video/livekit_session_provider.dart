import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../observabilite/journal_dev.dart';
import '../son_du_jeu/session_son.dart';
import '../theme/app_delais.dart';
import '../theme/app_gabarit.dart';
import 'diagnostic_transport.dart';
import 'fermeture_salle.dart';
import 'publication_differee.dart';
import 'repli_audio.dart';
import 'service_video.dart';
import 'son_recu_navigateur.dart';
import 'trace_negociation.dart';
import 'video_camarades.dart';
import 'video_session_provider.dart';
import 'video_sobre.dart';

/// Le debit maximal de la video publiee, en bits par seconde : 600 kbit/s pour
/// une capture 540p.
///
/// Avant : 1,2 Mbit/s en 720p. La voix ne change pas.
const int debitMaxVideo = 600000;

/// Le nombre d'images par seconde maximal de la video publiee.
const int imagesParSecondeMax = 24;

/// La capture de la camera : 960 x 540.
///
/// Pourquoi 540 et non 500 tout rond : 888 x 500 n'est pas un format que les
/// cameras savent produire. Sur Android et iOS, la capture se rabat sur le
/// format natif le plus proche (souvent 960 x 540, parfois 800 x 480, qui n'est
/// pas en 16:9), et le navigateur recadre a sa guise. 960 x 540 est le preset
/// standard le plus proche de 500 (`h540_169` du SDK), produit tel quel par les
/// cameras ; ce qui coute, c'est le debit, plafonne a [debitMaxVideo] quelle
/// que soit la taille.
const lk.VideoParameters captureCamera = lk.VideoParameters(
  dimensions: lk.VideoDimensionsPresets.h540_169,
  encoding: lk.VideoEncoding(
    maxBitrate: debitMaxVideo,
    maxFramerate: imagesParSecondeMax,
  ),
);

/// Les deux couches basses de la camera, sous les debits standard du SDK (160
/// et 450 kbit/s) : elles portent les vignettes et les liens faibles, et un
/// petit lien montant les envoie en plus de la grande quand les deux sont
/// regardees.
const List<lk.VideoParameters> couchesBassesCamera = <lk.VideoParameters>[
  lk.VideoParameters(
    dimensions: lk.VideoDimensionsPresets.h180_169,
    encoding: lk.VideoEncoding(maxBitrate: 120000, maxFramerate: 15),
  ),
  lk.VideoParameters(
    dimensions: lk.VideoDimensionsPresets.h360_169,
    encoding: lk.VideoEncoding(maxBitrate: 300000, maxFramerate: 20),
  ),
];

/// La densite demandee au serveur sur un telephone, au plus.
const double densiteVideoTelephone = 1.5;

/// Un ecran de telephone compte trois points physiques par point : une
/// vignette y demande une couche bien plus lourde que ce que l'oeil distingue.
/// L'ordinateur et la tablette gardent leur densite reelle. Un ecran deja sous
/// le plafond aussi : une valeur fixe l'augmenterait.
@visibleForTesting
lk.AdaptiveStreamPixelDensity densiteVideo({
  required TargetPlatform plateforme,
  required double petitCote,
  required double densiteEcran,
}) {
  final bool telephone =
      (plateforme == TargetPlatform.iOS ||
          plateforme == TargetPlatform.android) &&
      petitCote < AppGabarit.seuilTablette;
  return telephone && densiteEcran > densiteVideoTelephone
      ? const lk.AdaptiveStreamPixelDensity.fixed(densiteVideoTelephone)
      : lk.AdaptiveStreamPixelDensity.auto;
}

/// La [densiteVideo] de l'ecran sur lequel l'application s'affiche.
lk.AdaptiveStreamPixelDensity _densiteVideoIci() {
  final vues = WidgetsBinding.instance.platformDispatcher.views;
  if (vues.isEmpty) return lk.AdaptiveStreamPixelDensity.auto;
  final vue = vues.first;
  return densiteVideo(
    plateforme: defaultTargetPlatform,
    petitCote: vue.physicalSize.shortestSide / vue.devicePixelRatio,
    densiteEcran: vue.devicePixelRatio,
  );
}

/// Les reglages de la salle pour les reseaux faibles : capture 540p en
/// simulcast avec deux couches basses (180p et 360p) pour les liens faibles,
/// 600 kbit/s et 24 images par seconde au plus ; quand le reseau ou le
/// processeur faiblit, l'image perd un peu de taille et un peu de cadence, au
/// lieu de garder sa taille et de saccader ; `adaptiveStream` pour TOUS les
/// roles et `dynacast`. Micro et camera restent fermes a l'entree : ces
/// reglages ne publient rien.
///
/// **Les defauts de capture audio sont conserves volontairement.** La
/// specification section 18 met en garde : une configuration « musicale »
/// desactive l'annulation d'echo, la suppression de bruit et le gain
/// automatique. Pour de la recitation, ou l'intelligibilite prime sur la
/// fidelite, ce serait un contresens.
///
///
/// - la redondance audio (RED, RFC 2198) est **reellement** active : chaque
/// paquet porte aussi le son du precedent, donc un paquet perdu isole ne
/// s'entend plus. Elle etait demandee (`red: true`) mais jamais obtenue : voir
/// [redPourLeSdk]. Elle ne repare pas deux paquets perdus de suite : sous des
/// pertes en rafales, des mots tombent encore (defaut V-3) ;
/// - 32 kbit/s au lieu de 24 : la recitation porte des consonnes sifflantes et
/// emphatiques que le codec rabote a bas debit ; avec la redondance, la voix
/// coute environ 70 kbit/s, moins que la plus petite couche video ;
/// - plus de DTX : il coupe l'emission pendant les silences et peut rogner
/// l'attaque du mot qui suit. Une recitation ne se rogne pas.
///
/// La voix passe aussi devant la video pour le debit (`bitratePriority`).
lk.RoomOptions optionsSalle() => const lk.RoomOptions(
  adaptiveStream: true,
  dynacast: true,
  defaultAudioCaptureOptions: lk.AudioCaptureOptions(),
  defaultAudioPublishOptions: lk.AudioPublishOptions(
    encoding: lk.AudioEncoding(
      maxBitrate: debitVoix,
      bitratePriority: lk.Priority.high,
      networkPriority: lk.Priority.high,
    ),
    dtx: false,
    red: redPourLeSdk,
  ),
  defaultCameraCaptureOptions: lk.CameraCaptureOptions(params: captureCamera),
  defaultVideoPublishOptions: lk.VideoPublishOptions(
    simulcast: true,
    videoEncoding: lk.VideoEncoding(
      maxBitrate: debitMaxVideo,
      maxFramerate: imagesParSecondeMax,
    ),
    videoSimulcastLayers: couchesBassesCamera,
    degradationPreference: lk.DegradationPreference.balanced,
  ),
);

/// Les reglages de connexion de [role]. Pour un parent en visite, aucun
/// abonnement automatique : une camera d'eleve n'arrive jamais, meme un
/// instant ; le moteur demande lui-meme le son de tous
/// (`_abonnerSonsDuParent`) et les cameras permises. `null` pour tous les
/// autres roles : les defauts du SDK, comme avant.
lk.ConnectOptions? optionsConnexion(String role) =>
    role == roleParentObservateur
    ? const lk.ConnectOptions(autoSubscribe: false)
    : null;

/// Le debit de la voix, en bit/s (hors redondance).
const int debitVoix = 32000;

/// Le debit demande pour la voix pendant que l'envoi est engorge
/// ([GardeEngorgement]). Change en cours d'appel, ce reglage compte aussi
/// l'enveloppe des paquets : 24 000 donnent une parole encore nette.
const int debitVoixEngorgee = 24000;

/// Le debit demande pour rendre a la voix, en cours d'appel, ce que
/// [debitVoix] lui donnait a l'entree (mesure : 32 000 en rendaient un
/// cinquieme de moins).
const int debitVoixRendu = 38000;

/// Ce qu'il faut passer a `AudioPublishOptions.red` pour que la redondance
/// audio soit **active**.
///
/// `livekit_client` 2.12.0 inverse ce drapeau : il envoie au serveur
/// `disableRed: publishOptions.red ?? true` (`participant/local.dart`, ligne
/// 190). `red: true` y **desactive** donc la redondance, et la valeur par
/// defaut du SDK aussi.
///
/// Le jour ou le SDK corrige l'inversion, cette constante repasse a `true`, et
/// `tool/salle/mesure_voix.mjs` se rejoue : le debit recu le dit.
const bool redPourLeSdk = false;

/// Vrai quand la camera s'allume d'elle-meme a l'entree : **jamais**, pour
/// aucun role (decision du directeur du 25/10/2026, lot salle 3 §1.1, apres
/// le test K4 : la camera d'un compte enfant s'allumait seule). La camera est
/// fermee a l'entree comme le micro ; un appui volontaire l'allume. Remplace
/// l'exception D14 du 24/10/2026 (eleve dont le tuteur autorisait l'image).
/// [acces] reste en parametre : la regle se lit par role dans les tests.
bool cameraAllumeeALEntree(AccesSalle acces) => false;

/// Les attentes entre deux essais de reprise sans geste, apres que le SDK a
/// epuise les siens. Environ 6 minutes au total (un reseau domestique qui tombe
/// revient souvent en quelques minutes) : au-dela, la salle dit « connexion
/// perdue » et propose « Reessayer », comme avant. Une page cachee qui epuise
/// ces essais attend son retour au premier plan et recommence, au lieu
/// d'abandonner.
const List<Duration> delaisRepriseSansGeste = <Duration>[
  Duration.zero,
  Duration(seconds: 2),
  Duration(seconds: 4),
  Duration(seconds: 8),
  Duration(seconds: 16),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
  Duration(seconds: 30),
];

/// Le nombre d'essais de reprise qui reemploient le jeton de l'entree. Apres,
/// la seance a pu changer pendant la coupure (remplacant arrive, eleve sorti,
/// salle fermee) : chaque essai redemande au serveur le droit d'entrer, et son
/// refus arrete tout.
const int essaisRepriseMemeJeton = 5;

/// Le nombre d'essais de la PREMIERE connexion a la salle, aux attentes des
/// [delaisRepriseSansGeste] (immediat, puis 2 s, puis 4 s). Avant ce lot, un
/// seul essai : le moindre accroc menait a « Reessayer ».
const int essaisEntree = 3;

/// Relance le son recu apres TOUTE reprise de l'appel (reprise du SDK, reprise
/// sans geste dans une salle neuve, retour a l'ecran), et non plus seulement au
/// retour visible.
///
/// [demarrer] est `Room.startAudio` : dans `livekit_client` 2.12.0
/// (`lib/src/core/room.dart`, `startAudio`), il relance chaque element audio de
/// la page (`_audio_html.dart`, `startAllAudioElement`, `audio.play()`) et pose
/// `canPlaybackAudio` ; un navigateur qui refuse faute de geste le met a faux.
/// [peutJouer] relit `canPlaybackAudio` apres l'essai, et [poser] le dit au
/// moteur (`sonBloque`) : l'annonce « Activer le son » apparait des que la page
/// est visible. Une erreur de l'essai n'arrete jamais la reprise.
Future<void> relancerSonRecu({
  required Future<void> Function() demarrer,
  required bool Function() peutJouer,
  required void Function(bool bloque) poser,
}) async {
  try {
    await demarrer().timeout(AppDelais.relanceSonMax);
  } catch (e) {
    journalDev('son recu non relance apres reprise : $e');
  }
  poser(!peutJouer());
}

/// La nature d'un echec d'entree, pour decider d'insister et pour la
/// supervision.
enum NatureEchecEntree {
  /// Le serveur refuse (403, motif d'acces) : on n'insiste JAMAIS, ce serait
  /// rentrer contre sa decision.
  refus,

  /// LiveKit ne reconnait plus le jeton (401). Ce n'est pas la decision de
  /// l'academie : LiveKit Cloud perime les jetons d'une personne des que ses
  /// droits changent (l'enseignant arrive, le micro d'un eleve s'ouvre). On
  /// redemande UN jeton a notre serveur, qui decide ; refuse aussi, on arrete.
  jetonPerime,

  /// Le serveur n'a pas repondu a temps : on reessaie.
  delai,

  /// Toute autre coupure du transport (reseau, signalisation, ICE) : on
  /// reessaie.
  transport,

  /// Le meme compte est entre dans la salle depuis un autre appareil ou un
  /// autre onglet (LiveKit : `duplicateIdentity`). On n'insiste JAMAIS :
  /// deux appareils qui reessaient seuls se chasseraient sans fin. Seul le
  /// geste de la personne (« Reessayer ») reprend la salle ici.
  ouverteAilleurs,
}

/// Classe l'erreur d'un essai d'entree ([NatureEchecEntree]). Dans
/// `livekit_client` 2.12.0, un jeton refuse par LiveKit leve une
/// `ConnectException` portant le statut HTTP de la validation (401 ou 403).
NatureEchecEntree natureEchecEntree(Object erreur) => switch (erreur) {
  EntreeOuverteAilleurs() => NatureEchecEntree.ouverteAilleurs,
  lk.ConnectException(statusCode: 401) => NatureEchecEntree.jetonPerime,
  lk.ConnectException(statusCode: 403) => NatureEchecEntree.refus,
  EchecSalle(motif: MotifRefusSalle.reseau, delaiDepasse: true) =>
    NatureEchecEntree.delai,
  EchecSalle(motif: MotifRefusSalle.reseau) => NatureEchecEntree.transport,
  EchecSalle() => NatureEchecEntree.refus,
  lk.ConnectException(reason: lk.ConnectionErrorReason.Timeout) ||
  lk.TimeoutException() ||
  TimeoutException() => NatureEchecEntree.delai,
  _ => NatureEchecEntree.transport,
};

/// Vrai quand l'entree a echoue sur la liaison audio et video elle-meme (ICE,
/// salle tombee pendant l'entree), jeton deja obtenu. Faux pour un refus
/// (401/403), un delai, une signalisation injoignable ou une demande d'acces
/// qui n'a pas abouti : ceux- la gardent leur cause d'avant (« La salle n'a pas
/// pu s'ouvrir »).
bool echecDuLienMedia(Object erreur) => switch (erreur) {
  lk.MediaConnectException() => true,
  EchecSalle() ||
  EntreeOuverteAilleurs() ||
  lk.ConnectException() ||
  lk.TimeoutException() ||
  TimeoutException() => false,
  _ => true,
};

/// L'etape ou l'entree s'est arretee, pour la supervision. Le type de
/// l'erreur ne suffit pas : la version en ligne porte des noms de classe
/// abreges, illisibles.
String etapeEchecEntree(Object erreur) => switch (erreur) {
  EntreeOuverteAilleurs() => 'autre_appareil',
  EchecSalle() => 'jeton',
  lk.MediaConnectException() => 'liaison_media',
  lk.ConnectException(reason: lk.ConnectionErrorReason.Timeout) =>
    'reponse_salle',
  lk.ConnectException() || TimeoutException() => 'signalisation',
  StateError() => 'tombee_apres_connexion',
  _ => 'autre',
};

/// Le statut HTTP porte par l'erreur, s'il y en a un.
int? statutEchecEntree(Object erreur) => switch (erreur) {
  lk.ConnectException(statusCode: final int s) when s != 0 => s,
  _ => null,
};

/// La logique des essais de la premiere entree, isolee pour etre tenue par les
/// tests (et par le moteur de test de la salle).
///
/// [essayer] fait l'essai numero `essai` (0 pour le premier) ; il ferme
/// lui-meme ce qu'il a ouvert s'il echoue. Entre deux essais, [attendre] le
/// delai suivant de [delaisRepriseSansGeste] (le premier essai part tout de
/// suite). Un jeton perime ([NatureEchecEntree.jetonPerime]) n'a droit qu'a un
/// autre essai. Un refus ([NatureEchecEntree.refus]) ou le meme compte ouvert
/// ailleurs ([NatureEchecEntree.ouverteAilleurs]) arrete tout ; apres [essais]
/// echecs, la derniere erreur est relevee. [signaler] est appele a chaque
/// echec, avec le numero de l'essai (a partir de 1) et `definitif` vrai pour le
/// dernier. Des que [interrompue] est vrai (sortie pendant l'attente ou pendant
/// un essai), plus aucun essai : [EntreeInterrompue].
Future<void> essayerEntree({
  required Future<void> Function(int essai) essayer,
  required bool Function() interrompue,
  required Future<void> Function(Duration delai) attendre,
  required void Function(
    int essai,
    NatureEchecEntree nature,
    Object erreur, {
    required bool definitif,
  })
  signaler,
  int essais = essaisEntree,
}) async {
  assert(essais >= 1 && essais <= delaisRepriseSansGeste.length);
  bool dejaPerime = false;
  for (int essai = 0; ; essai++) {
    if (essai > 0) {
      await attendre(delaisRepriseSansGeste[essai]);
    }
    if (interrompue()) {
      throw const EntreeInterrompue();
    }
    try {
      await essayer(essai);
      return;
    } on EntreeInterrompue {
      rethrow;
    } catch (erreur) {
      if (interrompue()) {
        throw const EntreeInterrompue();
      }
      final NatureEchecEntree nature = natureEchecEntree(erreur);
      final bool definitif =
          nature == NatureEchecEntree.refus ||
          nature == NatureEchecEntree.ouverteAilleurs ||
          (nature == NatureEchecEntree.jetonPerime && dejaPerime) ||
          essai + 1 >= essais;
      dejaPerime = dejaPerime || nature == NatureEchecEntree.jetonPerime;
      signaler(essai + 1, nature, erreur, definitif: definitif);
      if (definitif) {
        rethrow;
      }
    }
  }
}

/// Marge sous laquelle un jeton est tenu pour expire : LiveKit le refuserait
/// pendant la connexion.
const Duration margeJetonReprise = Duration(seconds: 30);

/// Vrai quand une deconnexion non voulue peut se reprendre sans geste.
///
/// Seulement les coupures du transport (reseau, signalisation, essais du SDK
/// epuises, serveur qui redemarre). **Jamais** une decision : participant
/// retire par l'enseignant, salle fermee ou supprimee, meme compte ouvert
/// ailleurs, sortie voulue. Reprendre la, ce serait rentrer contre la
/// decision du serveur.
bool repriseSansGestePermise(lk.DisconnectReason? raison) => switch (raison) {
  null ||
  lk.DisconnectReason.unknown ||
  lk.DisconnectReason.disconnected ||
  lk.DisconnectReason.signalingConnectionFailure ||
  lk.DisconnectReason.reconnectAttemptsExceeded ||
  lk.DisconnectReason.signalClose ||
  lk.DisconnectReason.serverShutdown ||
  lk.DisconnectReason.stateMismatch ||
  lk.DisconnectReason.migration ||
  lk.DisconnectReason.joinFailure => true,
  _ => false,
};

/// Vrai quand la deconnexion vient de la fermeture de la salle par le serveur
/// (`DeleteRoom`, que le serveur n'appelle que pour une seance finie). Distinct
/// de `participantRemoved` (l'enseignant a fait sortir quelqu'un, ou une visite
/// a pris fin).
bool salleFermeeParLeServeur(lk.DisconnectReason? raison) =>
    raison == lk.DisconnectReason.roomDeleted;

/// Ce qu'une reprise rouvre : **seulement ce que la personne avait ouvert**,
/// seulement avec le droit du serveur, et seulement si c'est ferme
/// maintenant. Rien n'est jamais ferme ici : ce calcul ne fait que rendre.
///
/// - micro : voulu ouvert, droit de publier (jeton ET permission courante du
///   serveur), et ferme maintenant (piste perdue avec la coupure, ou arretee
///   par le systeme pendant la veille) ;
/// - camera : de meme, sauf en « audio seul » ou pendant un repli du reseau,
///   qui la rendra lui-meme a son heure.
({bool micro, bool camera}) mediasARestaurer({
  required bool microVoulu,
  required bool cameraVoulue,
  required bool peutPublier,
  required bool peutPublierVideo,
  required bool microOuvert,
  required bool cameraOuverte,
  required bool audioSeul,
  required bool repliActif,
}) => (
  micro: microVoulu && peutPublier && !microOuvert,
  camera:
      cameraVoulue &&
      peutPublierVideo &&
      !cameraOuverte &&
      !audioSeul &&
      !repliActif,
);

/// Ce qu'on fait d'un micro qui s'est arrete sans que la personne le ferme.
enum SuiteMicroPerdu {
  /// Rien : ferme par une regle (pause, recitation, droit retire), ou rendu
  /// par la reprise de la connexion ou le retour a l'ecran.
  rien,

  /// Le rouvrir, une fois.
  rouvrir,

  /// Deja rouvert une fois sans tenir : le dire, sans insister.
  dire,
}

/// [SuiteMicroPerdu] d'apres l'etat relu apres
/// [AppDelais.microPerduAvantReprise]. On ne rend que ce que la personne
/// avait ouvert, et seulement avec le droit du serveur.
SuiteMicroPerdu suiteMicroPerdu({
  required bool microVoulu,
  required bool peutPublier,
  required bool microOuvert,
  required bool lienOuvert,
  required bool auPremierPlan,
  required bool dejaRouvert,
}) {
  if (!microVoulu ||
      !peutPublier ||
      microOuvert ||
      !lienOuvert ||
      !auPremierPlan) {
    return SuiteMicroPerdu.rien;
  }
  return dejaRouvert ? SuiteMicroPerdu.dire : SuiteMicroPerdu.rouvrir;
}

/// Vrai quand le navigateur ne trouve plus le micro demande (casque rendu,
/// debranche) : un autre micro peut servir. Un refus ou un micro occupe ne se
/// contournent pas.
bool microChoisiIntrouvable(Object erreur) {
  final String phrase = '$erreur';
  return <String>[
    'Overconstrained',
    'NotFoundError',
    'DevicesNotFound',
  ].any(phrase.contains);
}

/// La seule implementation du contrat, et le seul endroit ou le SDK est
/// **traduit**.
///
/// La regle de l'ADR-001 porte sur le peripherique, pas sur le nombre de
/// fichiers : `livekit_client` ne s'importe que sous `lib/core/video/`, jamais
/// dans `lib/features/`. Deux fichiers l'importent donc, et c'est correct --
/// celui-ci et `pre_vol.dart`, qui enumere le materiel par `lk.Hardware`.
///
/// **Ce commentaire disait « le seul fichier du produit autorise a importer
/// livekit_client », et c'etait faux depuis le lot N2** : `pre_vol.dart:3`
/// l'importait deja. Corrige le 20 septembre 2026 plutot que de deplacer le
/// pre-vol : le SDK y fait exactement ce qu'on lui demande partout ailleurs --
/// enumerer six plateformes a notre place -- et le reecrire serait le seul vrai
/// moyen de trahir l'ADR-001. Ce qui compte se verifie toujours d'un `grep` :
/// aucun `import 'package:livekit_client` hors de `lib/core/video/`.
///
/// Ce que cette classe **ne fait pas**, et c'est l'essentiel (specification
/// sections 2 et 47) : elle ne reimplemente ni WebRTC, ni ICE, ni la
/// reconnexion, ni la gestion des pistes, ni le simulcast. Tout cela existe
/// dans le SDK et y reste. Elle traduit, elle n'invente pas.
class LiveKitSessionProvider
    implements
        VideoSessionProvider,
        MotifEchecSalle,
        RepriseAutomatique,
        DroitsPublicationVivants,
        ReveilPublication,
        FermetureParLeServeur,
        SonRecuBloque,
        RecitantDeLaSalle,
        ChangeurDeCamera,
        VideoSobreDeLaSalle,
        MicroPerduDeLaSalle,
        MicroChoisiDeLaSalle {
  /// Cree le fournisseur. [retablirPublication] est l'appel au serveur du
  /// filet de MICRO-AVANT-ENSEIGNANT ([FiletPublication]) ; sans lui, seul le
  /// webhook du serveur rend ses droits a l'eleve. [verifierSalle] est
  /// l'appel au serveur de FERMETURE-SALLE ([VeilleFermeture]) ; sans lui,
  /// seule la tache planifiee du serveur tient la regle.
  LiveKitSessionProvider({
    Future<void> Function(AccesSalle acces)? retablirPublication,
    Future<int?> Function(AccesSalle acces)? verifierSalle,
    @visibleForTesting lk.Room Function()? creerSalle,
  }) : _creerSalle = creerSalle ?? _salleNeuve,
       _filetPublication = FiletPublication(
         retablirPublication ?? (AccesSalle _) async {},
       ),
       _veilleFermeture = VeilleFermeture(
         verifierSalle ?? (AccesSalle _) async => null,
       ) {
    _veilleFermeture.surFinDefinitive = () => unawaited(fermerLocalement());
  }

  /// `RoomOptions` se pose au constructeur : le passer a `connect()` est
  /// deprecie et sera ignore un jour.
  static lk.Room _salleNeuve() => lk.Room(roomOptions: optionsSalle());

  final lk.Room Function() _creerSalle;

  /// Le serveur a dit que la porte de la seance est fermee pour de bon. Le
  /// moteur quitte la salle lui-meme, comme si le serveur l'avait supprimee :
  /// l'ecran de fin de chaque role s'affiche (le cahier de transmission pour
  /// l'enseignant), sans reprise et sans nouvelle demande pour cette seance.
  @override
  Future<void> fermerLocalement() async {
    if (_acces == null) return;
    // Une reprise en route se tait.
    _generation++;
    _entreeEnCours = false;
    _filetPublication.arreter();
    _veilleFermeture.arreter();
    _abandonnerReprise();
    await _fermerSalleSeule();
    SessionSon.laSeule.laisserMicro(this);
    _salleFermee = true;
    _poser(EtatSalle.echec);
    _publierParticipants();
  }

  /// Voir [_permissionsChangees].
  final FiletPublication _filetPublication;

  @override
  void reveillerPublicationApres(Duration delai) =>
      _filetPublication.reveillerApres(delai);

  /// Demande au serveur de relire la regle quand l'enseignant n'est plus la, et
  /// a la fin du depassement.
  final VeilleFermeture _veilleFermeture;

  bool _salleFermee = false;

  @override
  bool get salleFermee => _salleFermee;

  @override
  set finPorteUtc(DateTime? fin) => _veilleFermeture.finPorteUtc = fin;
  final StreamController<AccesSalle> _accesMisAJour =
      StreamController<AccesSalle>.broadcast();

  @override
  Stream<AccesSalle> get accesMisAJour => _accesMisAJour.stream;

  /// Le serveur change les droits de publication du participant local (il les
  /// rend a l'eleve quand son enseignant entre). Les capacites lues par les
  /// ecrans suivent ce que LiveKit accorde ; rien ne s'ouvre seul : le micro
  /// reste ferme tant que l'eleve ne l'ouvre pas lui-meme.
  void _permissionsChangees(lk.ParticipantPermissionsUpdatedEvent e) {
    if (e.participant is! lk.LocalParticipant) {
      return;
    }
    _accorderAuxPermissions(e.permissions);
  }

  /// Aligne l'acces lu par les ecrans sur ce que LiveKit accorde vraiment au
  /// participant local ([p]) : a chaque changement annonce par le serveur, et
  /// apres une reprise sans geste, ou la salle est rouverte avec le jeton de
  /// l'entree, qui peut etre un jeton differe alors que le droit avait ete
  /// rendu depuis.
  ///
  /// Quand le droit de publier est la, le micro et la camera **voulus** avant
  /// une coupure sont rendus ([_restaurerMedias]) : rien ne s'ouvre que la
  /// personne n'avait ouvert elle-meme dans cette seance.
  void _accorderAuxPermissions(lk.ParticipantPermissions p) {
    final AccesSalle? acces = _acces;
    if (acces == null) {
      return;
    }
    // Le droit se lit source par source (sans liste de sources, LiveKit
    // autorise toutes les sources). Pendant la recitation d'un camarade, le
    // micro est ferme et la camera reste.
    final ({bool micro, bool camera}) droits = _droitsDe(p);
    final AccesSalle? neuf = accesApresPermissions(
      acces,
      peutPublier: p.canPublish,
      micro: droits.micro,
      camera: droits.camera,
    );
    if (neuf != null) {
      // Le serveur ferme mon micro devant l'enseignant (un camarade recite) :
      // le micro que j'avais ouvert n'est plus « voulu ». A la fin de la
      // recitation, le droit revient et le micro reste ferme tant que je ne
      // le rouvre pas moi-meme. Sans cela, [_restaurerMedias] le rouvrirait
      // seul au retour du droit, comme apres une coupure de reseau.
      if (microFermeDevantEnseignant(
        avant: acces,
        apres: neuf,
        enseignantPresent: _enseignantDansLaSalle(),
      )) {
        _microVoulu = false;
      }
      _acces = neuf;
      if (!_accesMisAJour.isClosed) {
        _accesMisAJour.add(neuf);
      }
      _publierParticipants();
    }
    if (p.canPublish) {
      unawaited(_restaurerMedias());
    }
  }

  /// Ce que la permission [p] de LiveKit accorde, source par source
  /// ([droitsAccordes]).
  ({bool micro, bool camera}) _droitsDe(lk.ParticipantPermissions p) =>
      droitsAccordes(
        peutPublier: p.canPublish,
        sources: p.canPublishSources.map((s) => s.name),
      );

  /// Vrai quand celui qui conduit la seance, ou la direction visible, est dans la salle, lu a
  /// l'instant sur les participants de LiveKit (role signe par le serveur).
  bool _enseignantDansLaSalle() =>
      _salle?.remoteParticipants.values.any(
        (lk.RemoteParticipant p) =>
            const <String>{
              roleQuiConduit,
              roleDirectionVisible,
            }.contains(_roleDe(p)),
      ) ??
      false;

  lk.Room? _salle;
  lk.EventsListener<lk.RoomEvent>? _ecouteur;
  AccesSalle? _acces;

  final StreamController<EtatSalle> _etats =
      StreamController<EtatSalle>.broadcast();
  final StreamController<List<ParticipantSalle>> _participants =
      StreamController<List<ParticipantSalle>>.broadcast();
  final StreamController<QualiteLien> _qualite =
      StreamController<QualiteLien>.broadcast();
  final StreamController<ContenuPresente> _contenus =
      StreamController<ContenuPresente>.broadcast();
  final StreamController<PaquetDonnees> _donnees =
      StreamController<PaquetDonnees>.broadcast();

  EtatSalle _etat = EtatSalle.absent;
  bool _audioSeul = false;

  /// Le dernier contenu presente, cote emetteur comme cote recepteur.
  ///
  /// **C'est la totalite de l'etat pedagogique qui survit a une coupure.** Il
  /// vit ici et non dans l'etat d'un ecran parce que ce provider vit aussi
  /// longtemps que l'application, la ou un `State` meurt a chaque demontage :
  /// une rotation d'appareil suffirait a perdre la page ouverte devant la
  /// classe. Il n'est efface que par une sortie volontaire, jamais par une
  /// deconnexion.
  ContenuPresente? _dernierContenu;

  /// La camera etait-elle ouverte avant que le reseau ne la fasse ceder ?
  ///
  /// Sans cette memoire, une degradation couperait l'image **definitivement** :
  /// au retour du reseau, plus rien ne saurait qu'il faut la rouvrir, et
  /// l'usager croirait sa camera cassee.
  bool _cameraAvantDegradation = false;

  /// Le repli audio seul, avec hysteresis.
  final RepliAudio _repli = RepliAudio();

  /// L'envoi engorge ([GardeEngorgement]) et sa lecture reguliere.
  final GardeEngorgement _engorgement = GardeEngorgement();
  Timer? _battementEnvoi;
  bool _lectureEnvoi = false;

  /// La derniere qualite que LiveKit a publiee pour soi.
  QualiteLien _qualiteServeur = QualiteLien.inconnue;

  /// La qualite qui compte : celle de LiveKit, et jamais mieux que mediocre
  /// tant que l'envoi est engorge. Le repli, l'etat, les barres et la page
  /// lisent celle-la, donc ne se contredisent pas.
  QualiteLien get _qualiteLien =>
      _engorgement.engorge && _qualiteServeur != QualiteLien.perdue
      ? QualiteLien.mediocre
      : _qualiteServeur;

  void _armerLectureEnvoi() {
    _battementEnvoi?.cancel();
    _engorgement.nouvelleLiaison();
    _battementEnvoi = Timer.periodic(
      GardeEngorgement.intervalle,
      (Timer _) => unawaited(_lireEnvoi()),
    );
  }

  Future<void> _lireEnvoi() async {
    final lk.Room? salle = _salle;
    if (salle == null || _lectureEnvoi || !_lienOuvert) return;
    _lectureEnvoi = true;
    try {
      final List<RapportStats>? rapports = await rapportsEnvoi(salle);
      if (!identical(salle, _salle)) return;
      final Map<String, Object?> resume = rapports == null
          // Rien n'est publie : rien ne peut s'empiler.
          ? const <String, Object?>{'allerRetour': 0}
          : resumerTransport(rapports);
      _mesurerEnvoi(
        allerRetour: _nombre(resume['allerRetour']),
        reponses: _nombre(resume['reponses']),
      );
    } catch (e) {
      journalDev('envoi illisible : $e');
      _mesurerEnvoi(allerRetour: null, reponses: null);
    } finally {
      _lectureEnvoi = false;
    }
  }

  static num? _nombre(Object? valeur) => valeur is num ? valeur : null;

  /// Une lecture de l'envoi, comme le navigateur la rend (tests).
  @visibleForTesting
  void mesurerEnvoiPourTest({required num? allerRetour, DateTime? a}) =>
      _mesurerEnvoi(allerRetour: allerRetour, reponses: null, a: a);

  void _mesurerEnvoi({
    required num? allerRetour,
    required num? reponses,
    DateTime? a,
  }) {
    final bool avant = _engorgement.engorge;
    final bool apres = _engorgement.mesurer(
      a: a ?? DateTime.now(),
      allerRetour: allerRetour,
      reponses: reponses,
    );
    if (avant == apres) {
      if (apres) {
        unawaited(_recouperCameraEngorgee());
        // Un micro ouvert ou republie entre-temps part lui aussi allege.
        unawaited(_reglerDebitVoix());
      }
      return;
    }
    // L'engorgement fini vaut une qualite quand LiveKit n'a encore rien dit ;
    // sans elle, l'image ne reviendrait jamais.
    if (!apres && _qualiteServeur == QualiteLien.inconnue) {
      _qualiteServeur = QualiteLien.bonne;
    }
    signalerTransport(
      apres ? 'envoi_engorge' : 'envoi_libre',
      <String, Object?>{'salle': _acces?.nomSalle, 'allerRetour': ?allerRetour},
    );
    unawaited(_reglerDebitVoix());
    _suivreQualite();
  }

  /// La camera rallumee par la personne pendant que l'envoi est encore engorge
  /// se coupe de nouveau : la voix passe avant l'image. Elle reviendra seule.
  Future<void> _recouperCameraEngorgee() async {
    final CameraLocale? camera = _cameraLocale();
    if (camera == null || !camera.allumee || _piloteCamera.gesteEnCours) return;
    _cameraAvantDegradation = true;
    await camera.eteindre();
    _publierParticipants();
  }

  /// La voix s'allege tant que l'envoi est engorge : meme seule, elle depasse
  /// ce qu'une liaison tres etroite laisse passer, et arriverait avec des
  /// secondes de retard. Le micro n'est ni ferme ni rouvert.
  Future<void> _reglerDebitVoix() async {
    final emetteur = _salle?.localParticipant
        ?.getTrackPublicationBySource(lk.TrackSource.microphone)
        ?.track
        ?.sender;
    if (emetteur == null) return;
    final int voulu = _engorgement.engorge ? debitVoixEngorgee : debitVoixRendu;
    try {
      final reglages = emetteur.parameters;
      final encodages = reglages.encodings;
      if (encodages == null ||
          encodages.isEmpty ||
          encodages.every((e) => e.maxBitrate == voulu)) {
        return;
      }
      for (final e in encodages) {
        e.maxBitrate = voulu;
      }
      await emetteur.setParameters(reglages);
    } catch (e) {
      journalDev('debit de la voix inchange : $e');
    }
  }

  /// Prend la qualite que LiveKit vient de publier pour soi.
  @visibleForTesting
  void prendreQualite(QualiteLien lien) {
    _qualiteServeur = lien;
    _suivreQualite();
  }

  /// Fait suivre [_qualiteLien] a tout ce qui la lit.
  void _suivreQualite() {
    final QualiteLien lien = _qualiteLien;
    if (!_qualite.isClosed) _qualite.add(lien);
    _direLeLien(lien);
    unawaited(_degrader(lien));
    _publierParticipants();
  }

  /// Le battement du repli : voir [_battreRepli].
  Timer? _battementRepli;

  /// Le micro que la personne a voulu ouvert.
  ///
  /// Pose par [reglerMicro] (son geste), remis a faux quand le serveur coupe ce
  /// micro (geste « couper le micro » de l'enseignant) et a la sortie. C'est ce
  /// qu'une reprise rend, et rien d'autre : un micro ferme par la personne
  /// n'est jamais rouvert. La camera a deja sa memoire,
  /// [_cameraAvantDegradation].
  bool _microVoulu = false;

  /// La source d'un jeton neuf pour une reprise sans geste
  /// ([RepriseAutomatique.sourceJeton]).
  Future<AccesSalle> Function()? _sourceJeton;

  /// LiveKit vient de refuser le jeton courant (401) : l'essai suivant en
  /// demande un neuf, meme si celui-ci n'est pas expire.
  bool _jetonPerime = false;

  /// Change a chaque sortie : une reprise en route se tait si la salle a ete
  /// quittee ou rejointe a nouveau entre-temps.
  int _generation = 0;

  /// La generation de la reprise en route. Une reprise d'avant une sortie
  /// peut finir tard : elle ne retient pas celle de la nouvelle entree.
  int? _generationReprise;

  bool get _repriseEnCours => _generationReprise == _generation;

  /// La salle qu'un essai de reprise connecte. Laissee en vol apres une
  /// sortie, elle entrerait apres la nouvelle entree et la chasserait (meme
  /// compte) : [quitter] la ferme.
  lk.Room? _salleReprise;

  /// Le nombre d'entrees demandees : une sortie lente voit ainsi qu'une
  /// nouvelle entree a commence.
  int _entrees = 0;

  /// L'instant de la derniere sortie, pour la supervision d'une re-entree.
  DateTime? _derniereSortie;

  /// L'annonce differee d'une coupure courte ([AppDelais.repriseAvantAnnonce]).
  Timer? _annonceReprise;

  void _finAnnonceReprise() {
    _annonceReprise?.cancel();
    _annonceReprise = null;
  }

  // ---------------------------------------------------------------------
  // Le micro choisi, et le micro perdu.
  // ---------------------------------------------------------------------

  String? _microChoisi;

  @override
  set microChoisi(String? id) => _microChoisi = id;

  final StreamController<void> _microPerduFlux =
      StreamController<void>.broadcast();

  @override
  Stream<void> get microPerdu => _microPerduFlux.stream;

  /// Vrai apres une reouverture automatique, jusqu'au prochain geste : un
  /// casque qui se debranche sans cesse ne fait pas battre le micro.
  bool _microDejaRouvert = false;

  Timer? _attenteMicroPerdu;

  void _oublierMicroPerdu() {
    _attenteMicroPerdu?.cancel();
    _attenteMicroPerdu = null;
  }

  /// La piste du micro vient d'etre retiree : par le serveur, ou parce que
  /// l'appareil s'est arrete. Le droit relu apres un instant les distingue.
  void _microDepublie() {
    if (!_microVoulu) return;
    final lk.Room? salle = _salle;
    _oublierMicroPerdu();
    _attenteMicroPerdu = Timer(AppDelais.microPerduAvantReprise, () {
      _attenteMicroPerdu = null;
      if (identical(_salle, salle)) unawaited(_traiterMicroPerdu());
    });
  }

  Future<void> _traiterMicroPerdu() async {
    final lk.LocalParticipant? local = _salle?.localParticipant;
    if (local == null) return;
    final SuiteMicroPerdu suite = suiteMicroPerdu(
      microVoulu: _microVoulu,
      peutPublier:
          (_acces?.capacites.peutPublier ?? false) &&
          _droitsDe(local.permissions).micro,
      microOuvert: local.isMicrophoneEnabled(),
      lienOuvert: _lienOuvert,
      auPremierPlan: _auPremierPlan,
      dejaRouvert: _microDejaRouvert,
    );
    signalerTransport('micro_perdu', <String, Object?>{
      'salle': _acces?.nomSalle,
      'suite': suite.name,
    });
    switch (suite) {
      case SuiteMicroPerdu.rien:
        return;
      case SuiteMicroPerdu.rouvrir:
        _microDejaRouvert = true;
        try {
          await _ouvrirOuFermerMicro(actif: true);
        } on Object {
          // Une pause a pu commencer pendant l'essai : elle parle deja du
          // micro.
          if (_acces?.capacites.peutPublier ?? false) _direMicroPerdu();
        }
      case SuiteMicroPerdu.dire:
        _direMicroPerdu();
    }
  }

  /// La personne rouvrira d'un geste : une reprise ne le fait plus pour elle.
  void _direMicroPerdu() {
    _microVoulu = false;
    if (!_microPerduFlux.isClosed) _microPerduFlux.add(null);
  }

  /// Le SDK n'ecoute la fin de l'appareil que sur la premiere piste : apres
  /// une reouverture (chaque retour de sourdine), la piste neuve s'arreterait
  /// sans que personne le sache. On la suit ici, avec la meme suite que lui.
  void _suivreFinDuMicro() {
    final lk.LocalParticipant? local = _salle?.localParticipant;
    lk.LocalTrackPublication<lk.LocalTrack>? publication() =>
        local?.getTrackPublicationBySource(lk.TrackSource.microphone);
    final piste = publication()?.track?.mediaStreamTrack;
    if (local == null || piste == null) return;
    piste.onEnded ??= () {
      // Relue : une reconnexion republie la meme piste sous un autre nom.
      final lk.LocalTrackPublication<lk.LocalTrack>? actuelle = publication();
      if (actuelle == null ||
          !identical(actuelle.track?.mediaStreamTrack, piste)) {
        return;
      }
      unawaited(
        local
            .removePublishedTrack(actuelle.sid)
            .catchError(
              (Object e) => journalDev('micro arrete, piste non retiree : $e'),
            ),
      );
    };
  }

  @override
  void oublierMicroPerdu() {
    _oublierMicroPerdu();
    if (!(_salle?.localParticipant?.isMicrophoneEnabled() ?? false)) {
      _microVoulu = false;
    }
  }

  /// Vrai pendant les essais de la premiere entree. Une deconnexion recue alors
  /// (essai manque) ne lance pas la reprise sans geste : les essais de l'entree
  /// s'en chargent, un seul mecanisme a la fois.
  bool _entreeEnCours = false;

  /// Une deconnexion est arrivee pendant l'essai d'entree en cours, avec sa
  /// raison ([_essaiEntree] et [rejoindre] la traitent).
  bool _tombeePendantEntree = false;
  lk.DisconnectReason? _raisonPendantEntree;

  /// Le navigateur bloque-t-il le son recu ?
  bool _sonBloque = false;

  final StreamController<bool> _sonBloqueFlux =
      StreamController<bool>.broadcast();

  @override
  bool get sonBloque => _sonBloque;

  @override
  Stream<bool> get sonBloqueChange => _sonBloqueFlux.stream;

  /// Le son recu est-il REELLEMENT bloque ? `canPlaybackAudio` reste faux sur
  /// Safari (iPad) alors que le son passe : il ne dit « bloque » que si un
  /// element audio de la salle est aussi en pause dans le navigateur.
  bool _sonReelBloque(lk.Room salle) =>
      !salle.canPlaybackAudio && sonRecuMuetDansLeNavigateur();

  void _poserSonBloque(bool bloque) {
    if (_sonBloque == bloque) {
      return;
    }
    _sonBloque = bloque;
    signalerTransport('son_bloque', <String, Object?>{
      'salle': _acces?.nomSalle,
      'bloque': bloque,
    });
    if (!_sonBloqueFlux.isClosed) {
      _sonBloqueFlux.add(bloque);
    }
  }

  @override
  Future<void> activerSon() async {
    final lk.Room? salle = _salle;
    if (salle == null) {
      return;
    }
    try {
      await salle.startAudio();
    } catch (e) {
      journalDev('son recu non relance : $e');
    }
    _poserSonBloque(_sonReelBloque(salle));
  }

  /// [relancerSonRecu] sur la salle ouverte.
  Future<void> _relancerSon() async {
    final lk.Room? salle = _salle;
    if (salle == null) {
      return;
    }
    await relancerSonRecu(
      demarrer: salle.startAudio,
      peutJouer: () => !_sonReelBloque(salle),
      poser: (bool bloque) {
        // La salle a change entre-temps (sortie, autre reprise) : rien a dire.
        if (identical(_salle, salle)) _poserSonBloque(bloque);
      },
    );
  }

  /// Vrai quand l'application est au premier plan (voir [premierPlan]).
  bool _auPremierPlan = true;

  /// Reveille une reprise qui attend entre deux essais.
  Completer<void>? _reveil;

  /// Le diagnostic du transport de l'entree en cours (lot salle 3).
  DiagnosticTransport? _diagnostic;

  /// La derniere qualite du lien local, pour ne relire le transport qu'aux
  /// changements.
  QualiteLien? _dernierLien;

  @override
  EtatSalle get etatCourant => _etat;

  @override
  Stream<EtatSalle> get etats => _etats.stream;

  /// La derniere liste publiee, rendue a tout nouvel abonne.
  List<ParticipantSalle>? _derniersParticipants;

  @override
  Stream<List<ParticipantSalle>> get participants async* {
    // Meme regle que [contenusPresentes] : la salle rouverte depuis la barre «
    // Seance toujours en direct » doit retrouver qui est la et si son micro est
    // ouvert, sans attendre le prochain evenement.
    final List<ParticipantSalle>? derniers = _derniersParticipants;
    if (derniers != null) {
      yield derniers;
    }
    yield* _participants.stream;
  }

  @override
  Stream<QualiteLien> get qualite => _qualite.stream;

  @override
  Stream<ContenuPresente> get contenusPresentes async* {
    // Le dernier contenu connu d'abord, le flux ensuite : un abonne qui arrive
    // apres le tour de page -- ecran remonte, onglet reveille -- doit retrouver
    // la page ouverte, et pas une salle vide. Un `StreamController.broadcast`
    // ne rejoue rien, c'est donc ici que cela se fait, une fois, plutot que
    // dans chaque ecran.
    final ContenuPresente? dernier = _dernierContenu;
    if (dernier != null) {
      yield dernier;
    }
    yield* _contenus.stream;
  }

  @override
  Stream<PaquetDonnees> get donneesRecues => _donnees.stream;

  @override
  AccesSalle? get accesCourant => _acces;

  bool _ouverteAilleurs = false;

  /// Ce que devient la salle apres une deconnexion non voulue, selon la raison
  /// donnee par LiveKit. Le meme compte a ouvert la salle ailleurs ; l'etat
  /// reste `echec`, le motif le dit a la salle.
  @visibleForTesting
  static ({EtatSalle etat, bool ailleurs}) issueDeconnexion(
    lk.DisconnectReason? raison,
  ) => (
    etat: switch (raison) {
      lk.DisconnectReason.clientInitiated => EtatSalle.absent,
      lk.DisconnectReason.participantRemoved => EtatSalle.retire,
      _ => EtatSalle.echec,
    },
    ailleurs: raison == lk.DisconnectReason.duplicateIdentity,
  );

  @override
  bool get ouverteAilleurs => _ouverteAilleurs;

  void _poser(EtatSalle etat) {
    if (_etat == etat) {
      return;
    }
    _etat = etat;
    _sobre.changement();
    if (!_etats.isClosed) {
      _etats.add(etat);
    }
    // Une application retenue pendant la reconnexion passe des que le lien est
    // rouvert.
    if (_lienOuvert) unawaited(_sobre.lienRouvert());
  }

  @override
  Future<void> rejoindre(AccesSalle acces, {ChoixCamera? camera}) async {
    // Une entree alors qu'une salle est deja ouverte fuirait la precedente :
    // pistes, rendus et ecouteurs resteraient vivants, et l'audio se
    // doublerait. On ferme avant d'ouvrir, toujours.
    _entrees++;
    await quitter();
    // Salle ouverte : aucun jeu ne reprend le son au micro.
    SessionSon.laSeule.prendreMicro(this);

    _choixCamera = camera;
    final int generation = _generation;
    _acces = acces;
    _jetonPerime = false;
    _repriseApresRefus = RepriseApresRefus();
    _ouverteAilleurs = false;
    _salleFermee = false;
    _poser(EtatSalle.connexion);

    // Jusqu'a [essaisEntree] essais, une salle neuve a chaque fois, l'etat
    // restant `connexion` entre deux essais (aucun ecran d'echec). Le jeton de
    // l'entree sert tant qu'il vaut. Un refus du serveur n'est jamais reessaye
    // ; une sortie pendant l'attente arrete tout ([quitter] change la
    // generation et reveille l'attente).
    _entreeEnCours = true;
    final DateTime? sortieDAvant = _derniereSortie;
    final Stopwatch duree = Stopwatch();
    try {
      await essayerEntree(
        essayer: (int essai) async {
          duree
            ..reset()
            ..start();
          final AccesSalle courant = essai == 0
              ? acces
              : await _accesPourEssaiEntree();
          await _essaiEntree(courant, generation);
        },
        interrompue: () => generation != _generation,
        attendre: _attendre,
        signaler:
            (
              int essai,
              NatureEchecEntree nature,
              Object erreur, {
              required bool definitif,
            }) => signalerEntreeImpossible(
              salleOpaque: acces.nomSalle,
              essai: essai,
              nature: nature.name,
              erreur: erreur.runtimeType.toString(),
              etape: etapeEchecEntree(erreur),
              dureeMs: duree.elapsedMilliseconds,
              auPremierPlan: _auPremierPlan,
              secondesDepuisSortie: sortieDAvant == null
                  ? null
                  : DateTime.now().difference(sortieDAvant).inSeconds,
              statut: statutEchecEntree(erreur),
              definitif: definitif,
            ),
      );
    } on EntreeInterrompue {
      // La salle a ete quittee (ou rejointe a nouveau) pendant les essais :
      // [quitter] a deja tout ferme ; rien a poser, rien a fermer de plus.
      rethrow;
    } catch (e) {
      journalDev('connexion a la salle impossible : $e');
      _poser(EtatSalle.echec);
      await quitter();
      rethrow;
    } finally {
      if (generation == _generation) {
        _entreeEnCours = false;
      }
    }
    // Une deconnexion arrivee entre la fin de l'essai et ici (quelques
    // micro-taches) : elle suit le chemin d'une salle ouverte.
    if (_tombeePendantEntree) {
      _tombeePendantEntree = false;
      if (_ouverteAilleurs) {
        signalerEntreeImpossible(
          salleOpaque: acces.nomSalle,
          essai: 0,
          nature: NatureEchecEntree.ouverteAilleurs.name,
          erreur: 'duplicateIdentity',
          etape: etapeEchecEntree(const EntreeOuverteAilleurs()),
          definitif: true,
        );
        _poser(EtatSalle.echec);
        await quitter();
        throw const EntreeOuverteAilleurs();
      }
      _traiterDeconnexion(_raisonPendantEntree);
      return;
    }
    final lk.Room? salle = _salle;
    if (salle == null) {
      // Impossible en pratique : l'essai reussi a pose la salle, et une sortie
      // aurait leve [EntreeInterrompue].
      throw const EntreeInterrompue();
    }
    _poserSonBloque(_sonReelBloque(salle));

    // **Rien ne publie a l'entree, et c'est un invariant, pas une preference.**
    // Le catalogue d'ecrans le porte depuis la refonte et la fiche produit
    // l'ecrit deux fois : « a l'entree en seance, le micro ne publie rien tant
    // que l'eleve n'a pas tape dessus une fois », et « micro et camera de
    // l'enseignant demarrent egalement desactives ». La regle vaut pour les
    // quatre roles.
    //
    // Le lot N2 ouvrait ici le micro -- « la voix d'abord » -- et cette ligne
    // etait fausse : aucun ecran n'existait alors pour l'exercer, donc rien ne
    // l'a signalee. Ouvrir un micro sans geste, dans une maison ou un enfant
    // recite, est exactement ce que la regle empeche.
    //
    // L'exception D14 du 24/10/2026 (l'eleve autorise entrait camera allumee)
    // est retiree le 25/10/2026 par le directeur (lot salle 3 §1.1) : **aucune
    // activation de camera n'est tentee a l'entree**, pour aucun role et sur
    // aucun appareil (l'essai sur un poste sans camera faisait naitre le
    // bandeau « Aucune camera n'est trouvee »). [cameraAllumeeALEntree] le dit.
    _poser(EtatSalle.connecte);
    // Lot salle 3 : le diagnostic du transport, sans identite (nom de salle
    // opaque), rien de visible en salle.
    final DiagnosticTransport diagnostic = DiagnosticTransport(
      salleOpaque: acces.nomSalle,
    );
    _diagnostic = diagnostic;
    unawaited(diagnostic.lireTransports(salle, 'connexion'));
    _battementRepli?.cancel();
    _battementRepli = Timer.periodic(
      RepliAudio.intervalleBattement,
      (Timer _) => unawaited(_battreRepli()),
    );
    _armerLectureEnvoi();
    _abonnerSonsDuParent();
    _publierParticipants();
    // CAMARADES : les cameras deja publiees a l'entree suivent la regle.
    unawaited(_accorderVideos());
  }

  /// Le refus d'une nouvelle liaison par le navigateur laisse une trace
  /// ([TraceNegociation]). Posee avant la connexion : la toute premiere offre
  /// du serveur arrive pendant qu'elle s'ouvre.
  TraceNegociation? _traceNegociation;
  RepriseApresRefus _repriseApresRefus = RepriseApresRefus();

  /// L'appareil n'a pas repondu a une nouvelle liaison : LiveKit le sortirait
  /// dans quinze secondes, pendant lesquelles il n'entend pas ce qui vient de
  /// changer. On rouvre tout de suite, sous la regle de [RepriseApresRefus].
  void _rouvrirApresRefus() {
    final lk.Room? salle = _salle;
    if (salle == null || !_lienOuvert) return;
    if (!_repriseApresRefus.demander()) return;
    signalerTransport('reprise_apres_refus', <String, Object?>{
      'salle': _acces?.nomSalle,
    });
    unawaited(salle.sendSimulateScenario(fullReconnect: true));
  }

  void _suivreNegociation(AccesSalle acces) {
    if (_traceNegociation?.salleOpaque == acces.nomSalle) return;
    _traceNegociation?.arreter();
    _traceNegociation = TraceNegociation(
      salleOpaque: acces.nomSalle,
      sansReponse: _rouvrirApresRefus,
    );
  }

  void _brancher(lk.EventsListener<lk.RoomEvent> ecouteur) {
    // Un seul recalcul par evenement, et une seule liste publiee : la
    // specification section 15 interdit un rebuild global a chaque evenement
    // WebRTC. L'agregation se fait donc ici, une fois, plutot que dans chaque
    // widget.
    ecouteur
      ..on<lk.RoomConnectedEvent>((_) {
        _abonnerSonsDuParent();
        _poser(EtatSalle.connecte);
        _publierParticipants();
        unawaited(_accorderVideos());
      })
      // La reprise courte du SDK garde les liaisons : souvent finie avant
      // qu'on ait pu la lire. Elle ne se dit que si elle dure.
      ..on<lk.RoomResumingEvent>((_) {
        _annonceReprise ??= Timer(AppDelais.repriseAvantAnnonce, () {
          _annonceReprise = null;
          if (_lienOuvert) _poser(EtatSalle.reconnexion);
        });
      })
      ..on<lk.RoomReconnectingEvent>((_) {
        _finAnnonceReprise();
        // Une reconnexion n'est PAS une absence (specification section 27) :
        // l'etat de presence continue, c'est la meme session.
        _poser(EtatSalle.reconnexion);
      })
      ..on<lk.RoomReconnectedEvent>((_) {
        _abonnerSonsDuParent();
        _finAnnonceReprise();
        // `retabli` et non `connecte` : le protocole exige que le retour d'une
        // coupure se distingue d'une premiere connexion, faute de quoi l'ecran
        // ne peut ni le dire ni rien en deduire. La voix d'abord
        // ([CoordinationSobre.voixDAbord]) ; la politique (camera, abonnements
        // video, que le serveur a pu rabonner) n'est relue qu'apres elle.
        unawaited(
          _sobre.voixDAbord(() async {
            _poser(EtatSalle.retabli);
            _publierParticipants();
            // Le son recu est relance apres la reprise, meme page cachee ; un
            // refus du navigateur se dit (« Activer le son »).
            await _relancerSon();
            // Une piste perdue pendant la coupure est rendue.
            await _restaurerMedias();
          }),
        );
        // **La reconnexion sans perte de l'etat pedagogique.** Le serveur n'a
        // garde aucun paquet de donnees : si l'on presentait, il faut le
        // republier, sinon les eleves qui se reconnectent restent sur une salle
        // sans page. Un recepteur, lui, garde simplement ce qu'il avait.
        unawaited(_republierContenu());
      })
      ..on<lk.RoomDisconnectedEvent>((lk.RoomDisconnectedEvent e) {
        // Lot salle 3 : `quitter` cesse d'ecouter avant de fermer ; une
        // deconnexion recue ici n'est donc pas voulue (reseau, serveur, salle
        // fermee). Elle passe en echec avec sa raison : la salle dit « La
        // connexion au cours est perdue » et propose « Reessayer » (nouveau
        // jeton), jamais un ecran « Connexion » fige.
        final lk.DisconnectReason? raison = e.reason;
        signalerTransport('deconnexion', <String, Object?>{
          'salle': _acces?.nomSalle,
          'raison': raison?.name ?? 'inconnue',
        });
        // Pendant les essais de l'entree, ce sont eux qui decident ; la raison
        // est gardee pour eux ([_essaiEntree]). Le meme compte ouvert ailleurs
        // se retient tout de suite : jamais un essai de plus apres lui.
        if (_entreeEnCours) {
          _tombeePendantEntree = true;
          _raisonPendantEntree = raison;
          if (raison == lk.DisconnectReason.duplicateIdentity) {
            _ouverteAilleurs = true;
          }
          return;
        }
        _traiterDeconnexion(raison);
      })
      ..on<lk.ParticipantConnectedEvent>((_) => _publierParticipants())
      ..on<lk.ParticipantDisconnectedEvent>((
        lk.ParticipantDisconnectedEvent e,
      ) {
        _rendus.oublier(e.participant.identity);
        _publierParticipants();
      })
      ..on<lk.TrackPublishedEvent>((lk.TrackPublishedEvent e) {
        // Un micro qui s'ouvre, ou quelqu'un qui arrive : le SDK dit la piste
        // avant de ranger la personne dans la salle, elle se lit donc ici.
        _abonnerSonDuParent(e.publication);
        _publierParticipants();
        unawaited(_accorderVideos());
      })
      ..on<lk.TrackUnpublishedEvent>((lk.TrackUnpublishedEvent e) {
        if (e.publication.kind == lk.TrackType.VIDEO) {
          _rendus.oublier(e.participant.identity);
        }
        _publierParticipants();
      })
      ..on<lk.TrackSubscribedEvent>((lk.TrackSubscribedEvent e) {
        _diagnostic?.suivrePiste(e.track);
        _publierParticipants();
        // CAMARADES : l'abonnement automatique de LiveKit vient d'arriver ;
        // la camera d'un camarade qui ne recite pas est rendue aussitot.
        unawaited(_accorderVideos());
      })
      // CAMARADES : la recitation vit dans les metadonnees de la salle,
      // ecrites par le serveur seul ; un changement de recitant change les
      // cameras recues par un eleve.
      ..on<lk.RoomMetadataChangedEvent>((_) {
        _suivreRecitant();
        _publierParticipants();
        unawaited(_accorderVideos());
      })
      ..on<lk.ParticipantMetadataUpdatedEvent>((_) {
        _publierParticipants();
        unawaited(_accorderVideos());
      })
      ..on<lk.TrackUnsubscribedEvent>((lk.TrackUnsubscribedEvent e) {
        if (e.publication.kind == lk.TrackType.VIDEO) {
          _rendus.oublier(e.participant.identity);
        }
        _publierParticipants();
      })
      ..on<lk.LocalTrackPublishedEvent>((lk.LocalTrackPublishedEvent e) {
        final lk.Track? piste = e.publication.track;
        if (piste != null) _diagnostic?.suivrePiste(piste);
        _publierParticipants();
        // Une camera publiee (reprise, retour du droit) relit LA politique :
        // hors de l'ecran ou pendant un partage, elle se recoupe.
        if (e.publication.source == lk.TrackSource.camera) {
          unawaited(_appliquerCameraSobre());
        }
      })
      ..on<lk.LocalTrackUnpublishedEvent>((lk.LocalTrackUnpublishedEvent e) {
        _publierParticipants();
        if (e.publication.source == lk.TrackSource.microphone) {
          _microDepublie();
        }
      })
      ..on<lk.TrackMutedEvent>((lk.TrackMutedEvent e) {
        _retenirCoupure(e);
        _publierParticipants();
      })
      ..on<lk.TrackUnmutedEvent>((_) => _publierParticipants())
      ..on<lk.ActiveSpeakersChangedEvent>((_) => _publierParticipants())
      // Le navigateur bloque (ou rend) la lecture du son recu ; la salle montre
      // alors « Activer le son ».
      ..on<lk.AudioPlaybackStatusChanged>(
        (lk.AudioPlaybackStatusChanged e) => _poserSonBloque(!e.isPlaying),
      )
      ..on<lk.DataReceivedEvent>(_recevoirDonnees)
      ..on<lk.ParticipantPermissionsUpdatedEvent>(_permissionsChangees)
      ..on<lk.ParticipantConnectionQualityUpdatedEvent>((
        lk.ParticipantConnectionQualityUpdatedEvent e,
      ) {
        if (e.participant.identity == _salle?.localParticipant?.identity) {
          final QualiteLien lien = _traduireQualite(e.connectionQuality);
          // Lot salle 3 : le transport se relit a chaque changement de
          // qualite (paire de candidats, aller-retour, pertes).
          final lk.Room? salle = _salle;
          if (salle != null && lien != _dernierLien) {
            _dernierLien = lien;
            unawaited(
              _diagnostic?.lireTransports(salle, 'qualite:${lien.name}'),
            );
          }
          prendreQualite(lien);
          return;
        }
        _publierParticipants();
      });
  }

  /// Une deconnexion non voulue d'une salle ouverte, selon sa raison.
  void _traiterDeconnexion(lk.DisconnectReason? raison) {
    _finAnnonceReprise();
    final ({EtatSalle etat, bool ailleurs}) issue = issueDeconnexion(raison);
    _ouverteAilleurs = issue.ailleurs;
    // Le serveur a ferme la salle elle-meme (seance finie). Ni une panne, ni
    // une exclusion : la salle le dit.
    _salleFermee = salleFermeeParLeServeur(raison);
    // Le SDK a epuise ses propres essais (une dizaine, environ 45 secondes),
    // souvent parce que l'ecran s'est eteint. Avant de dire « connexion perdue
    // », le moteur reprend lui-meme l'appel, sans geste
    // ([_reprendreSansGeste]). `duplicateIdentity` n'en est jamais
    // ([repriseSansGestePermise]).
    if (issue.etat == EtatSalle.echec &&
        repriseSansGestePermise(raison) &&
        _acces != null) {
      _poser(EtatSalle.reconnexion);
      unawaited(_reprendreSansGeste());
      return;
    }
    _poser(issue.etat);
    _publierParticipants();
  }

  /// Traduit la qualite du lien en etat de salle, quand elle change d'etage.
  ///
  /// La qualite voyage deja par son propre flux ; cet etat-la existe pour une
  /// autre raison : le protocole impose cinq etats de salle, dont « instable »,
  /// et un ecran qui devrait croiser lui-meme un etat et une qualite finirait
  /// par les afficher en contradiction.
  void _direLeLien(QualiteLien lien) {
    final bool mauvais =
        lien == QualiteLien.mediocre || lien == QualiteLien.perdue;
    if (mauvais) {
      // Jamais depuis `reconnexion` ni `echec` : ces deux etats en disent plus,
      // et les ecraser par un avertissement serait une regression d'information.
      if (_etat == EtatSalle.connecte || _etat == EtatSalle.retabli) {
        _poser(EtatSalle.instable);
      }
      return;
    }
    if (_etat == EtatSalle.instable) {
      _poser(EtatSalle.connecte);
    }
  }

  /// Lit un paquet du canal de donnees.
  ///
  /// **Un paquet illisible ne casse rien.** Il vient du reseau, donc d'une
  /// version d'application qu'on ne controle pas : le rattraper ici evite qu'un
  /// client plus recent ne fasse tomber le canal d'un client plus ancien pour
  /// tout le reste de la seance.
  void _recevoirDonnees(lk.DataReceivedEvent evenement) {
    final String sujet = evenement.topic ?? '';
    if (!_donnees.isClosed) {
      _donnees.add(
        paquetDepuisLeReseau(
          sujetRecu: sujet,
          charge: evenement.data,
          emetteurIdentite: evenement.participant?.identity,
        ),
      );
    }
    if (sujet != sujetContenuPresente) {
      return;
    }
    try {
      final Object? decode = jsonDecode(utf8.decode(evenement.data));
      if (decode is! Map<String, dynamic>) {
        return;
      }
      final ContenuPresente contenu = ContenuPresente.depuisJson(decode);
      // Un canal non fiable peut livrer un paquet apres un plus recent : sans
      // ce test, la classe reculerait d'une page sans que personne n'ait rien
      // demande.
      if (_dernierContenu case final ContenuPresente connu
          when contenu.emisLe.isBefore(connu.emisLe)) {
        return;
      }
      _dernierContenu = contenu;
      if (!_contenus.isClosed) {
        _contenus.add(contenu);
      }
    } catch (e) {
      journalDev('contenu presente illisible : $e');
    }
  }

  @override
  Future<void> presenterContenu(ContenuPresente contenu) async {
    final AccesSalle? acces = _acces;
    if (acces == null || !acces.capacites.peutPublierDonnees) {
      // Refus silencieux : un eleve ne presente pas. Lever ici obligerait
      // chaque appelant a rattraper une exception qui ne dit rien de plus que
      // ce que ses capacites disaient deja.
      return;
    }
    _dernierContenu = contenu;
    // Le presentateur lit son propre contenu par le meme flux que la classe :
    // un seul chemin de rendu, donc aucune divergence entre ce qu'il croit
    // montrer et ce qui est montre.
    if (!_contenus.isClosed) {
      _contenus.add(contenu);
    }
    await _envoyerContenu(contenu);
  }

  /// Republie le contenu courant apres une reconnexion, si l'on presente.
  Future<void> _republierContenu() async {
    final ContenuPresente? contenu = _dernierContenu;
    if (contenu == null || !(_acces?.capacites.peutPublierDonnees ?? false)) {
      return;
    }
    await _envoyerContenu(contenu);
  }

  /// Pose le paquet sur le canal de donnees.
  ///
  /// `reliable` parce qu'une page perdue est une classe qui ne suit plus : le
  /// mode non fiable convient a un curseur qui bouge trente fois par seconde,
  /// pas a un tour de page qui arrive une fois par minute.
  Future<void> _envoyerContenu(ContenuPresente contenu) async {
    final lk.LocalParticipant? local = _salle?.localParticipant;
    if (local == null) {
      return;
    }
    try {
      await local.publishData(
        utf8.encode(jsonEncode(contenu.versJson())),
        reliable: true,
        topic: sujetContenuPresente,
      );
    } catch (e) {
      // Un paquet perdu n'interrompt pas un cours : l'enseignant tournera la
      // page a nouveau, et la reconnexion republie de toute facon.
      journalDev('contenu presente non publie : $e');
    }
  }

  @override
  Future<void> publierDonnees({
    required String sujet,
    required List<int> charge,
    required bool fiable,
    List<String> destinataires = const <String>[],
  }) async {
    final AccesSalle? acces = _acces;
    if (acces == null) {
      throw const EchecPublicationDonnees(MotifEchecPublication.horsSalle);
    }
    if (!acces.capacites.peutPublierDonnees) {
      throw const EchecPublicationDonnees(MotifEchecPublication.droitRefuse);
    }
    final lk.LocalParticipant? local = _salle?.localParticipant;
    if (local == null) {
      throw const EchecPublicationDonnees(MotifEchecPublication.horsSalle);
    }
    try {
      await local.publishData(
        charge,
        reliable: fiable,
        topic: sujetSurLeReseau(sujet, fiable: fiable),
        destinationIdentities: destinataires.isEmpty ? null : destinataires,
      );
    } catch (e) {
      throw EchecPublicationDonnees(MotifEchecPublication.transport, '$e');
    }
  }

  /// La degradation controlee de la specification section 17 : **l'audio ne
  /// cede jamais, la video cede la premiere.**
  ///
  /// Ce n'est pas une mesure maison de la bande passante (section 30
  /// l'interdit) : c'est la lecture du signal que LiveKit publie deja.
  ///
  /// Lot salle 3 : repli en deux paliers avec hysteresis ([RepliAudio]). Lien
  /// mediocre : videos recues en couche basse, camera locale coupee. Lien perdu
  /// : videos recues desabonnees (seule la voix circule). Retour apres deux
  /// bonnes mesures consecutives, jamais sur une seule : pas de clignotement.
  /// Un « audio seul » demande par l'usager ([reglerAudioSeul]) prime : on n'y
  /// touche pas.
  Future<void> _degrader(QualiteLien lien) async {
    final NiveauRepli avant = _repli.niveau;
    final NiveauRepli apres = _repli.mesurer(lien);
    await _appliquerRepli(avant, apres);
  }

  /// Le battement du repli : tant que l'image est suspendue, la derniere
  /// qualite connue est rejouee, sinon un lien redevenu bon et stable ne
  /// ramenerait jamais l'image (voir [RepliAudio]).
  Future<void> _battreRepli() async {
    // Un parent en visite demande lui-meme ses pistes : une demande perdue par
    // le reseau, son ou image, est refaite au battement suivant.
    if (_acces?.role == roleParentObservateur) {
      _abonnerSonsDuParent();
      unawaited(_accorderVideos());
    }
    if (!_repli.videoSuspendue) {
      return;
    }
    final NiveauRepli avant = _repli.niveau;
    final NiveauRepli apres = _repli.battre();
    // La page compte les memes mesures : sans cela, elle dirait encore « Image
    // coupée » apres le retour de l'image.
    if (_repli.derniereMesure case final QualiteLien lien
        when !_qualite.isClosed) {
      _qualite.add(lien);
    }
    await _appliquerRepli(avant, apres);
  }

  Future<void> _appliquerRepli(NiveauRepli avant, NiveauRepli apres) async {
    if (avant == apres || _audioSeul) {
      return;
    }
    if (_salle == null && _pistesDeTest == null) {
      return;
    }
    // Les videos recues baissent (couche basse) ou partent (desabonnement) TOUT
    // DE SUITE, avant meme la camera locale : jamais derriere une reprise de
    // camera qui attend une invite.
    unawaited(_sobre.toutDeSuite(_accorderVideosMaintenant));
    final CameraLocale? camera = _cameraLocale();
    final bool peutMontrer = _acces?.capacites.peutPublierVideo ?? false;

    // La camera locale : eteinte des le premier palier (capture arretee,
    // voyant eteint), rouverte au retour seulement si elle etait ouverte
    // (une camera fermee par l'usager le reste).
    if (camera != null && peutMontrer && !_piloteCamera.gesteEnCours) {
      if (avant == NiveauRepli.aucun) {
        _cameraAvantDegradation = camera.allumee;
        if (_cameraAvantDegradation) {
          await camera.eteindre();
        }
      } else if (apres == NiveauRepli.aucun && _cameraAvantDegradation) {
        // Revue adverse du 04/12 (point 2) : par la reprise sobre, dans la
        // file de la camera : une capture qui tourne encore n'est que
        // sortie de sourdine, sans getUserMedia, sans retenir le micro.
        _demanderRendu();
      }
    }

    // Les videos recues (plus haut) : couche basse, puis plus rien, puis le
    // retour, par LA politique ([qualiteVideoRecue], plafonnee par le
    // repli) : le retour ne rabonne jamais une camera que personne ne doit
    // recevoir.
    journalDev('salle : repli ${avant.name} -> ${apres.name}');
    _publierParticipants();
  }

  QualiteLien _traduireQualite(lk.ConnectionQuality q) => switch (q) {
    lk.ConnectionQuality.excellent => QualiteLien.excellente,
    lk.ConnectionQuality.good => QualiteLien.bonne,
    lk.ConnectionQuality.poor => QualiteLien.mediocre,
    lk.ConnectionQuality.lost => QualiteLien.perdue,
    lk.ConnectionQuality.unknown => QualiteLien.inconnue,
  };

  /// Lit le role depuis les metadonnees du jeton.
  ///
  /// Elles sont signees par le backend : un participant ne peut pas s'attribuer
  /// le role d'enseignant en les modifiant, LiveKit refuserait le jeton.
  String _roleDe(lk.Participant p) =>
      _metadonnees(p)?['role'] as String? ?? '';

  Map<String, dynamic>? _metadonnees(lk.Participant p) {
    final String? brut = p.metadata;
    if (brut == null || brut.isEmpty) return null;
    try {
      final Object? decode = jsonDecode(brut);
      return decode is Map<String, dynamic> ? decode : null;
    } on FormatException {
      // Une metadonnee illisible n'est pas un incident : le role sert au
      // placement visuel, pas a une decision de securite.
      return null;
    }
  }

  ParticipantSalle _traduire(lk.Participant p, {required bool local}) =>
      ParticipantSalle(
        identite: p.identity,
        // Directeur, 26/10/2026 : le jeton ne porte aucun nom ; l'identite
        // (le profil) n'est jamais un nom a afficher. L'annuaire de la
        // seance nomme la personne.
        nom: p.name,
        role: _roleDe(p),
        direction: _metadonnees(p)?['direction'] == true,
        estLocal: local,
        micro: p.isMicrophoneEnabled(),
        camera: p.isCameraEnabled(),
        parle: p.isSpeaking,
        qualite: local && _engorgement.engorge
            ? _qualiteLien
            : _traduireQualite(p.connectionQuality),
      );

  void _publierParticipants() {
    final lk.Room? salle = _salle;
    if (salle == null || _participants.isClosed) {
      return;
    }
    // La salle rejointe (ou rouverte) porte deja ses metadonnees ; le recitant
    // se relit avec la liste.
    _suivreRecitant();
    final List<ParticipantSalle> liste = <ParticipantSalle>[
      if (salle.localParticipant case final lk.LocalParticipant moi)
        _traduire(moi, local: true),
      // Une liaison qui se rouvre vide d'abord la liste du SDK, puis la
      // remplit : ce n'est le depart de personne. Sans cela, l'eleve lisait
      // « Votre enseignant n'est plus dans la salle », l'enseignant present.
      if (_etat == EtatSalle.reconnexion)
        ...?_derniersParticipants?.where((ParticipantSalle p) => !p.estLocal)
      else
        for (final lk.RemoteParticipant autre
            in salle.remoteParticipants.values)
          _traduire(autre, local: false),
    ];
    _derniersParticipants = liste;
    _participants.add(liste);
    // L'enseignant est la et mon droit est encore ferme ? Le filet le redemande
    // au serveur.
    final bool enseignantPresent = enseignantDansLaSalle(liste);
    _filetPublication.observer(
      acces: _acces,
      enseignantPresent: enseignantPresent,
    );
    // L'enseignant n'est plus la et mon micro est permis ? La veille demande au
    // serveur de relire la regle, a l'echeance.
    _veilleFermeture.observer(
      acces: _acces,
      enseignantPresent: enseignantPresent,
    );
  }

  @override
  Future<void> reglerMicro({required bool actif}) async {
    // Un geste : le micro pourra de nouveau se rouvrir seul une fois.
    _microDejaRouvert = false;
    _oublierMicroPerdu();
    await _ouvrirOuFermerMicro(actif: actif);
  }

  /// Le micro par le SDK, avec le micro choisi ; s'il n'existe plus, avec
  /// celui du navigateur.
  Future<void> _reglerMicroDuSdk(
    lk.LocalParticipant local, {
    required bool actif,
  }) async {
    if (actif) SessionSon.laSeule.rendre();
    Future<void> regler() => local.setMicrophoneEnabled(
      actif,
      audioCaptureOptions: _microChoisi == null
          ? null
          : lk.AudioCaptureOptions(deviceId: _microChoisi),
    );
    try {
      await regler();
    } on Object catch (e) {
      if (!actif || _microChoisi == null || !microChoisiIntrouvable(e)) {
        rethrow;
      }
      _microChoisi = null;
      // Une piste deja publiee se rouvre avec les options de sa creation : le
      // micro disparu y est encore nomme.
      final lk.Track? piste = local
          .getTrackPublicationBySource(lk.TrackSource.microphone)
          ?.track;
      if (piste is lk.LocalAudioTrack) {
        piste.currentOptions = optionsSalle().defaultAudioCaptureOptions;
      }
      await regler();
    }
  }

  Future<void> _ouvrirOuFermerMicro({required bool actif}) async {
    final lk.LocalParticipant? local = _salle?.localParticipant;
    if (local == null || !(_acces?.capacites.peutPublier ?? false)) {
      return;
    }
    try {
      await _reglerMicroDuSdk(local, actif: actif);
    } catch (e) {
      // Le navigateur refuse le micro (permission, micro pris, aucun micro).
      // Rien n'est ouvert : la reprise ne doit pas le retenter seule, et
      // l'ecran nomme la cause.
      if (actif) {
        _microVoulu = false;
        signalerMediaImpossible(
          salleOpaque: _acces?.nomSalle,
          source: 'micro',
          phrase: '$e',
        );
      }
      _publierParticipants();
      rethrow;
    }
    // Le geste fait foi pour toute reprise a venir.
    _microVoulu = actif;
    if (actif) _suivreFinDuMicro();
    _publierParticipants();
  }

  /// La camera voulue, du choix de l'avant-salle puis de chaque bascule ;
  /// reprise a chaque ouverture de la capture.
  ChoixCamera? _choixCamera;

  String? _erreurCameraEntree;

  @override
  String? get erreurCameraEntree => _erreurCameraEntree;

  /// Pose un refus de camera sans navigateur (tests).
  @visibleForTesting
  set erreurCameraEntreePourTest(String? erreur) =>
      _erreurCameraEntree = erreur;

  @override
  Future<void> reglerCamera({required bool actif}) async {
    final CameraLocale? camera = _cameraLocale();
    // Le jeton fait foi. Tenter quand meme ne servirait qu'a produire une
    // erreur serveur : le refus est deja inscrit dans les capacites signees.
    if (camera == null || !(_acces?.capacites.peutPublierVideo ?? false)) {
      return;
    }
    if (actif && _audioSeul) {
      return;
    }
    // VIDEO-SOBRE : le geste fait foi, et il est retenu AVANT d'allumer :
    // la publication de la piste relit la politique, qui ne doit pas
    // recouper une camera que l'enseignant vient de rallumer pendant un
    // partage.
    //
    // Revue adverse du 04/12 (point 1) : le geste est EN COURS tant que le
    // SDK ne l'a pas fait (sa file peut attendre le micro) ; aucune coupure
    // ni reprise automatique ne le croise, et la politique est relue a sa
    // fin, sur l'etat voulu par la personne.
    final bool coupureLevee = _piloteCamera.raison != null;
    _piloteCamera.commencerGeste(allumee: actif, partage: _scene.partage);
    _annulerMinuteurCoupure();
    if (coupureLevee) _direCoupureCamera();
    try {
      // Revue du pilote du 04/12 (point 4) : eteinte par la personne, la
      // capture s'arrete (voyant eteint), meme si une coupure automatique
      // l'avait gardee en sourdine, et sur Firefox ; rallumee, une capture
      // qui tourne encore n'est que sortie de sourdine.
      await (actif ? camera.reprendre() : camera.eteindre());
    } catch (e) {
      // La phrase du navigateur part a la supervision, plus a l'ecran (un eleve
      // ne lit jamais « NotReadableError »).
      if (actif) {
        signalerMediaImpossible(
          salleOpaque: _acces?.nomSalle,
          source: 'camera',
          phrase: '$e',
        );
      }
      rethrow;
    } finally {
      _piloteCamera.finirGeste();
      unawaited(_appliquerCameraSobre());
    }
    _erreurCameraEntree = null;
    // Un geste explicite de l'usager redefinit ce que la degradation devra
    // restaurer : sans cela, un retour de reseau rouvrirait une camera qu'il
    // venait de fermer.
    _cameraAvantDegradation = actif;
    _publierParticipants();
  }

  /// Un changement de camera est en cours.
  bool _changementCameraEnCours = false;

  @override
  Future<void> changerCamera() async {
    if (_changementCameraEnCours) return;
    final lk.LocalTrackPublication<lk.LocalTrack>? publication = _salle
        ?.localParticipant
        ?.getTrackPublicationBySource(lk.TrackSource.camera);
    final lk.LocalTrack? piste = publication?.track;
    if (piste is! lk.LocalVideoTrack || (publication?.muted ?? true)) {
      throw const EchecChangerCamera();
    }
    _changementCameraEnCours = true;
    try {
      final bool arriere = await basculerCamera(
        arriereActuel: _choixCamera?.arriere ?? false,
        poser: (bool arriere) => piste.setCameraPosition(
          arriere ? lk.CameraPosition.back : lk.CameraPosition.front,
        ),
      );
      // Une reouverture ulterieure (geste, reprise) garde ce cote.
      _choixCamera = ChoixCamera(arriere: arriere);
      _publierParticipants();
    } finally {
      _changementCameraEnCours = false;
    }
  }

  @override
  Future<void> reglerAudioSeul({required bool actif}) async {
    _audioSeul = actif;
    final lk.Room? salle = _salle;
    if (salle == null && _pistesDeTest == null) {
      return;
    }
    // Une salle de six coute autant en reception qu'en emission, et c'est la
    // reception qui vide un forfait mobile. Tout de suite, hors de toute file :
    // jamais derriere une camera. La fin de l'« audio seul » ne rabonne que ce
    // que LA politique permet.
    unawaited(_sobre.toutDeSuite(_accorderVideosMaintenant));
    final CameraLocale? camera = _cameraLocale();
    if (camera == null) {
      return;
    }

    if (actif) {
      // Le choix de la personne : la capture s'arrete pour de bon, meme
      // si une coupure automatique l'avait gardee en sourdine, et sur
      // Firefox.
      await camera.eteindre();
    } else if (_cameraAvantDegradation) {
      // Une coupure (partage, hors de l'ecran) garde la camera fermee ; elle
      // sera rendue a la fin de cette coupure.
      _demanderRendu();
    }
  }

  /// Revue finale du 04/12 (point 5) : une camera a rendre (fin du repli,
  /// fin de l'« audio seul ») est retenue ici, et la tache relit TOUT quand
  /// son tour vient ; une tache abandonnee (lien ferme, voix en reprise)
  /// est rejouee par la politique ([_appliquerCameraMaintenant]).
  bool _renduAttendu = false;

  void _demanderRendu() {
    _renduAttendu = true;
    unawaited(_sobre.faire(_rendreCameraMaintenant));
  }

  /// Rend la camera a la fin du repli ou de l'« audio seul », si TOUT le
  /// permet encore au moment ou la tache passe : la camera de la salle
  /// courante, voulue par la personne, ni repli ni « audio seul », aucune
  /// coupure qui tient, aucun geste en cours. Sourdine levee sans
  /// getUserMedia si la capture tourne et n'est pas figee ; une capture
  /// arretee au bout de 2 minutes ne repart que d'un geste ; un echec n'est
  /// pas retente ([_repriseManquee]).
  Future<void> _rendreCameraMaintenant() async {
    if (!_renduAttendu) return;
    _renduAttendu = false;
    final CameraLocale? camera = _cameraLocale();
    if (camera == null ||
        camera.allumee ||
        !(_acces?.capacites.peutPublierVideo ?? false) ||
        _audioSeul ||
        _repli.niveau != NiveauRepli.aucun ||
        !_cameraAvantDegradation ||
        _piloteCamera.gesteEnCours ||
        _piloteCamera.voulue == false) {
      return;
    }
    if (!_rouvertureCameraVoulue()) {
      _direCoupureCamera();
      return;
    }
    if (_piloteCamera.captureArretee) {
      _piloteCamera.attendreGeste();
      _cameraAvantDegradation = false;
      _annulerMinuteurCoupure();
      _direCoupureCamera();
      _publierParticipants();
      return;
    }
    try {
      await camera.reprendre();
      _annulerMinuteurCoupure();
      _erreurCameraEntree = null;
    } catch (e) {
      _repriseManquee(e);
    }
    _publierParticipants();
  }

  // ---------------------------------------------------------------------
  // CAMARADES : chez un eleve, la video d'un camarade n'est recue que pendant
  // qu'il recite.
  // ---------------------------------------------------------------------

  /// L'eleve qui recite, lu dans les metadonnees de la salle (ecrites par le
  /// serveur seul), ou `null`.
  String? get _recitant => recitantDesMetadonnees(_salle?.metadata);

  /// Le recitant dit a l'ecran, le meme que celui qui decide des abonnements
  /// ([_recitant]).
  String? _recitantVu;
  final StreamController<String?> _recitantFlux =
      StreamController<String?>.broadcast();

  @override
  String? get recitantCourant => _recitantVu;

  @override
  Stream<String?> get recitantChange => _recitantFlux.stream;

  /// Relit le recitant ; ne dit qu'un changement.
  void _suivreRecitant() {
    final String? recitant = _recitant;
    if (recitant == _recitantVu) return;
    _recitantVu = recitant;
    if (!_recitantFlux.isClosed) _recitantFlux.add(recitant);
  }

  /// L'etat de la salle dit par l'ecran ([reglerSceneVideo]).
  SceneVideo _scene = SceneVideo.ordinaire;

  /// La camera locale coupee d'elle-meme, et rendue.
  final PiloteCameraSobre _piloteCamera = PiloteCameraSobre();

  RaisonCoupureCamera? _coupureDite;
  final StreamController<RaisonCoupureCamera?> _coupureFlux =
      StreamController<RaisonCoupureCamera?>.broadcast();

  @override
  RaisonCoupureCamera? get raisonCoupureCamera => _piloteCamera.raison;

  @override
  Stream<RaisonCoupureCamera?> get coupureCameraChange => _coupureFlux.stream;

  @override
  SceneVideo get sceneVideo => _scene;

  /// La file des applications, retenues pendant une reconnexion.
  late final CoordinationSobre _sobre = CoordinationSobre(
    lienOuvert: () => _lienOuvert,
    appliquerTout: _appliquerCameraMaintenant,
    appliquerVideos: _accorderVideosMaintenant,
    journal: journalDev,
  );

  /// Vrai quand la salle est connectee ou retablie (« instable » compris :
  /// la salle est connectee, seul le lien est mauvais, et c'est la que le
  /// repli du reseau baisse les videos) : pendant une reconnexion, une
  /// reprise ou un echec, ni la camera ni les abonnements ne sont touches.
  bool get _lienOuvert =>
      _etat == EtatSalle.connecte ||
      _etat == EtatSalle.retabli ||
      _etat == EtatSalle.instable;

  @override
  void reglerSceneVideo(SceneVideo scene) {
    if (scene == _scene) return;
    _scene = scene;
    _sobre.changement();
    unawaited(_appliquerSobre());
  }

  /// Hors de l'ecran : application en arriere-plan, ou page de la salle
  /// fermee pendant que l'appel continue.
  bool get _horsEcran => !_auPremierPlan || !_scene.salleAffichee;

  /// Le plafond du repli et de l'« audio seul » sur les videos recues.
  QualiteVideoRecue get _plafond {
    if (_audioSeul || _repli.niveau == NiveauRepli.audioSeul) {
      return QualiteVideoRecue.aucune;
    }
    if (_repli.niveau == NiveauRepli.videoBasse) {
      return QualiteVideoRecue.basse;
    }
    return QualiteVideoRecue.haute;
  }

  /// LA politique ([qualiteVideoRecue]) pour la camera de [identite].
  QualiteVideoRecue _qualiteVoulue(String identite, String role) =>
      qualiteVideoRecue(
        roleLocal: _acces?.role ?? '',
        roleDistant: role,
        identite: identite,
        parole: aLaParole(
          recitant: _recitant,
          paroleDonnee: _scene.paroleDonnee,
        ),
        enfantObserve: _scene.enfantObserve,
        vignettesSeulement: _scene.vignettesSeulement,
        horsEcran: _horsEcran,
        plafond: _plafond,
      );

  /// Vrai quand rien ne garde la camera fermee ; sinon le pilote retient
  /// qu'il devra la rendre ([PiloteCameraSobre.rouvertureVoulue]).
  bool _rouvertureCameraVoulue() => _piloteCamera.rouvertureVoulue(
    roleLocal: _acces?.role ?? '',
    partage: _scene.partage,
    horsEcran: _horsEcran,
  );

  /// Applique LA politique : la camera locale dans sa file, les videos recues
  /// dans la leur ([CoordinationSobre]) ; les videos n'attendent jamais la
  /// camera.
  Future<void> _appliquerSobre() => Future.wait(<Future<void>>[
    _sobre.faire(_appliquerCameraMaintenant),
    _sobre.faireVideos(_accorderVideosMaintenant),
  ]);

  /// Coupe ou rend la camera locale ([PiloteCameraSobre]), dans la file.
  Future<void> _appliquerCameraSobre() =>
      _sobre.faire(_appliquerCameraMaintenant);

  /// LA camera locale ([CameraSobreSdk]), ou celle du banc d'essai.
  CameraLocale? _cameraLocale() {
    final CameraLocale? deTest = _cameraDeTest;
    if (deTest != null) return deTest;
    final lk.LocalParticipant? local = _salle?.localParticipant;
    return local == null
        ? null
        : CameraSobreSdk(_PorteLiveKit(local, _choixCamera));
  }

  /// Une reprise de camera manquee (fin d'une coupure, du repli, de l'« audio
  /// seul ») : jamais retentee seule ; l'ecran dit la cause et la personne
  /// rallume d'un geste.
  void _repriseManquee(Object erreur) {
    _cameraAvantDegradation = false;
    _erreurCameraEntree = '$erreur';
    signalerMediaImpossible(
      salleOpaque: _acces?.nomSalle,
      source: 'camera',
      phrase: '$erreur',
    );
  }

  Future<void> _appliquerCameraMaintenant() async {
    final AccesSalle? acces = _acces;
    if (acces == null) return;
    final bool peutMontrer = acces.capacites.peutPublierVideo;
    try {
      final IssueCameraSobre issue = await _piloteCamera.appliquer(
        roleLocal: acces.role,
        partage: _scene.partage,
        horsEcran: _horsEcran,
        // Sans salle (reprise en cours) : une coupure finie est levee, et la
        // reprise rendra la camera.
        camera: _cameraLocale(),
        reouverturePermise:
            peutMontrer && !_audioSeul && _repli.niveau == NiveauRepli.aucun,
      );
      // Le minuteur des 2 minutes tient tant qu'aucune image ne part :
      // une coupure levee sans reprise (repli, « audio seul ») le garde.
      if (issue == IssueCameraSobre.coupee) {
        _armerMinuteurCoupure();
      } else if (issue == IssueCameraSobre.rendue ||
          issue == IssueCameraSobre.echouee ||
          issue == IssueCameraSobre.aRallumerParGeste) {
        _annulerMinuteurCoupure();
      }
      if (issue == IssueCameraSobre.aRallumerParGeste) {
        // Revue finale du 04/12 (point 1) : la capture arretee au bout de
        // 2 minutes ne repart que d'un geste ; ni le repli ni une reprise
        // de la salle ne la rouvrent.
        _cameraAvantDegradation = false;
      }
      if (issue == IssueCameraSobre.renduePlusTard) {
        // Le repli ou la fin de l'« audio seul » la rendra a son heure.
        _cameraAvantDegradation = true;
      }
      if (issue == IssueCameraSobre.echouee) {
        // Revue du pilote du 04/12 (point 4) : une reprise manquee n'est
        // jamais retentee seule (ni au changement de scene, ni par le
        // repli, ni par une reprise de la salle). La personne voit sa
        // camera eteinte, avec la phrase de l'echec (la pilule de la
        // salle, `causeEchecCamera`), et la rallume d'un geste.
        _repriseManquee(_piloteCamera.erreurReprise ?? issue);
      }
      if (issue != IssueCameraSobre.rien) {
        journalDev('salle : camera sobre ${issue.name}');
      }
    } catch (e) {
      // Une camera que le navigateur refuse de rouvrir sans geste : le
      // bouton de la salle le dit (camera eteinte), un appui la rallume.
      journalDev('salle : camera sobre non appliquee : $e');
    }
    if (_arretDu) await _arreterCaptureMaintenant();
    if (_renduAttendu) await _rendreCameraMaintenant();
    _direCoupureCamera();
    _publierParticipants();
  }

  /// Arbitrage du pilote du 04/12/2026 (« le voyant doit dire la
  /// verite ») : une coupure automatique garde la capture au plus
  /// [AppDelais.coupureSansArretMax] ; au-dela, la capture s'arrete et le
  /// voyant s'eteint. Le micro n'est jamais touche.
  Timer? _minuteurCoupure;

  bool _arretDu = false;

  void _armerMinuteurCoupure() {
    _annulerMinuteurCoupure();
    _minuteurCoupure = Timer(AppDelais.coupureSansArretMax, () {
      _arretDu = true;
      unawaited(_sobre.faire(_arreterCaptureMaintenant));
    });
  }

  void _annulerMinuteurCoupure() {
    _minuteurCoupure?.cancel();
    _minuteurCoupure = null;
    _arretDu = false;
  }

  Future<void> _arreterCaptureMaintenant() async {
    if (!_arretDu) return;
    _arretDu = false;
    try {
      final bool arretee = await _piloteCamera.arreterCaptureLongue(
        _cameraLocale(),
      );
      if (arretee) journalDev('salle : camera sobre capture arretee');
    } catch (e) {
      journalDev('salle : capture non arretee : $e');
    }
  }

  /// Dit a l'ecran un changement de raison de coupure.
  void _direCoupureCamera() {
    final RaisonCoupureCamera? raison = _piloteCamera.raison;
    if (raison == _coupureDite) return;
    _coupureDite = raison;
    if (!_coupureFlux.isClosed) _coupureFlux.add(raison);
  }

  /// Le son de tous pour un parent en visite, dont la salle n'abonne rien
  /// d'elle-meme ([optionsConnexion]). Hors de la file des videos, qui ne doit
  /// jamais retarder la voix. Sans effet pour tout autre role.
  void _abonnerSonsDuParent() {
    if (_acces?.role != roleParentObservateur) return;
    for (final lk.RemoteParticipant distant
        in _salle?.remoteParticipants.values.toList() ??
            const <lk.RemoteParticipant>[]) {
      distant.trackPublications.values.toList().forEach(_abonnerSonDuParent);
    }
  }

  void _abonnerSonDuParent(lk.TrackPublication<lk.Track> piste) {
    if (_acces?.role != roleParentObservateur ||
        piste is! lk.RemoteTrackPublication ||
        piste.kind != lk.TrackType.AUDIO ||
        piste.subscribed) {
      return;
    }
    unawaited(
      piste.subscribe().catchError((Object e) {
        journalDev('visite : son non demande : $e');
      }),
    );
  }

  /// Aligne les abonnements video sur LA politique ([accorderAbonnementsVideo],
  /// [qualiteVideoRecue]), pour tous les roles. Le son n'est jamais touche.
  ///
  /// **Pourquoi pas les permissions d'abonnement de la piste publiee**
  /// (`LocalParticipant.setTrackSubscriptionPermissions`, presente dans
  /// livekit_client 2.12.0, `participant/local.dart` l. 908) : pour fermer sa
  /// camera aux camarades, il faudrait `allParticipantsAllowed: false` et la
  /// liste nominative de ceux qui gardent le droit. Or le controleur invisible
  /// et l'administration incognito n'apparaissent pas dans la salle d'un eleve
  /// : absents de la liste, ils perdraient le son ET l'image de l'eleve ; et un
  /// participant qui arrive n'entendrait plus l'eleve tant que la liste n'est
  /// pas renvoyee. La regle tient donc par l'abonnement de qui regarde, pas par
  /// la publication.
  Future<void> _accorderVideos() =>
      _sobre.faireVideos(_accorderVideosMaintenant);

  Future<void> _accorderVideosMaintenant() async {
    final lk.Room? salle = _salle;
    final AccesSalle? acces = _acces;
    final List<PisteDistante> Function()? deTest = _pistesDeTest;
    if ((salle == null && deTest == null) || acces == null) {
      return;
    }
    try {
      await accorderAbonnementsVideo(
        qualite: (PisteDistante p) {
          final QualiteVideoRecue q = _qualiteVoulue(p.identite, p.role);
          if (q == QualiteVideoRecue.aucune) _rendus.oublier(p.identite);
          return q;
        },
        pistes:
            deTest?.call() ??
            <PisteDistante>[
              for (final lk.RemoteParticipant distant
                  in salle!.remoteParticipants.values)
                for (final lk.RemoteTrackPublication<lk.RemoteVideoTrack> piste
                    in distant.videoTrackPublications)
                  _PisteLiveKit(
                    identite: distant.identity,
                    role: _roleDe(distant),
                    publication: piste,
                  ),
            ],
      );
    } catch (e) {
      journalDev('salle : abonnements video non alignes : $e');
    }
    _publierParticipants();
  }

  @override
  Widget? renduVideo(String identite) {
    final lk.Room? salle = _salle;
    if (salle == null) {
      return null;
    }

    final lk.Participant? qui = _participant(salle, identite);
    if (qui == null) {
      return null;
    }
    // CAMARADES (12/11/2026), VIDEO-SOBRE (03/12/2026) : une camera que LA
    // politique ne fait pas recevoir n'est jamais rendue, meme si une piste
    // est encore la le temps du desabonnement : le cadre montre l'avatar et
    // le halo de la parole.
    if (qui is lk.RemoteParticipant &&
        _qualiteVoulue(qui.identity, _roleDe(qui)) ==
            QualiteVideoRecue.aucune) {
      _rendus.oublier(identite);
      return null;
    }

    // Une publication coupee garde sa piste : sans le test de `muted`, une
    // camera fermee afficherait sa derniere image figee, ce qui est pire
    // qu'un fond vide -- l'usager croirait etre vu.
    for (final lk.TrackPublication<lk.Track> publication
        in qui.videoTrackPublications) {
      final lk.Track? piste = publication.track;
      if (piste is lk.VideoTrack && !publication.muted) {
        // `cover` et non `contain` : une vignette de visage doit remplir son
        // cadre. Le miroir reste sur `auto`, qui retourne la seule image
        // locale -- se voir a l'envers de son miroir est desorientant.
        //
        // Revue de la PR 806 (03/12/2026) : le meme rendu tant que la piste
        // (le meme objet) ne change pas ; un rendu neuf a chaque dessin
        // relancerait l'initialisation du lecteur natif (source et ecouteur
        // reposes), une douzaine de fois pendant un changement de theme. La
        // cle `sid` ne distingue PAS un reabonnement (meme sid, piste
        // neuve) : c'est le `didUpdateWidget` du lecteur du SDK qui y
        // rattache la nouvelle piste.
        return _rendus.rendu(
          identite,
          piste,
          () => lk.VideoTrackRenderer(
            piste,
            key: ValueKey<String?>(piste.sid),
            fit: lk.VideoViewFit.cover,
            adaptiveStreamPixelDensity: _densiteVideoIci(),
          ),
        );
      }
    }
    _rendus.oublier(identite);
    return null;
  }

  /// Le rendu video garde par identite ([CacheRendus]).
  final CacheRendus<Object> _rendus = CacheRendus<Object>();

  /// Banc d'essai sans SDK : la camera locale et les videos recues remplacees
  /// par des faux.
  CameraLocale? _cameraDeTest;
  List<PisteDistante> Function()? _pistesDeTest;

  /// Pose un acces, une salle connectee, une fausse camera et de fausses
  /// pistes recues (tests).
  @visibleForTesting
  void brancherPourTest({
    required AccesSalle acces,
    required CameraLocale camera,
    required List<PisteDistante> Function() pistes,
  }) {
    _acces = acces;
    _cameraDeTest = camera;
    _pistesDeTest = pistes;
    _etat = EtatSalle.connecte;
  }

  /// Le jeton de l'essai suivant, apres un jeton que LiveKit ne reconnait plus
  /// (tests).
  @visibleForTesting
  Future<AccesSalle?> jetonApresRefusPourTest({bool perime = false}) async {
    _jetonPerime = _jetonPerime || perime;
    return (await _jetonPourReprise()).acces;
  }

  /// Pose l'etat du lien, comme le SDK le publie (tests).
  @visibleForTesting
  void poserEtatPourTest(EtatSalle etat) => _poser(etat);

  /// Passe une tache dans la file de la camera (tests).
  @visibleForTesting
  Future<void> fileCameraPourTest(Future<void> Function() tache) =>
      _sobre.faire(tache);

  /// Une mesure du lien, comme le SDK la publie (tests).
  @visibleForTesting
  Future<void> mesurerLienPourTest(QualiteLien lien) => _degrader(lien);

  /// Le nombre de rendus gardes (tests).
  @visibleForTesting
  CacheRendus<Object> get rendusGardes => _rendus;

  /// Retrouve un participant par son identite, soi-meme comprise.
  lk.Participant? _participant(lk.Room salle, String identite) {
    final lk.LocalParticipant? moi = salle.localParticipant;
    if (moi != null && moi.identity == identite) {
      return moi;
    }
    for (final lk.RemoteParticipant autre in salle.remoteParticipants.values) {
      if (autre.identity == identite) {
        return autre;
      }
    }
    return null;
  }

  @override
  set sourceJeton(Future<AccesSalle> Function()? source) =>
      _sourceJeton = source;

  @override
  void premierPlan({required bool visible}) {
    _auPremierPlan = visible;
    _sobre.changement();
    if (!visible) {
      // Le moteur ne coupe rien de la voix en arriere-plan : ni micro, ni son
      // recu, ni connexion. La camera s'arrete et plus aucune video n'est recue
      // ([_appliquerSobre]) ; tout revient au retour. La regle de l'eleve hors
      // de l'application est tenue au-dessus, par le controleur de session
      // (`GardeHorsApplication`), jamais ici.
      unawaited(_appliquerSobre());
      return;
    }
    _reveiller();
    // La voix d'abord, tout de suite ; la video ensuite, et seulement salle
    // connectee ou retablie ([CoordinationSobre.auRetour]). La camera coupee
    // hors de l'ecran est rendue par son pilote : la reprise ne la rouvre
    // pas ([_restaurerMedias]).
    unawaited(_sobre.auRetour(_reprendreAuRetour));
  }

  void _reveiller() {
    final Completer<void>? reveil = _reveil;
    _reveil = null;
    if (reveil != null && !reveil.isCompleted) {
      reveil.complete();
    }
  }

  /// Attend [delai], ou le retour au premier plan s'il vient avant ; sans
  /// delai, attend seulement ce retour.
  Future<void> _attendre(Duration? delai) async {
    final Completer<void> reveil = Completer<void>();
    _reveil = reveil;
    final Timer? minuterie = delai == null
        ? null
        : Timer(delai, () {
            if (!reveil.isCompleted) reveil.complete();
          });
    await reveil.future;
    minuterie?.cancel();
    if (identical(_reveil, reveil)) _reveil = null;
  }

  /// Le serveur a coupe un micro ou une camera (geste de l'enseignant) :
  /// la reprise ne doit pas le rouvrir.
  ///
  /// Le SDK n'emet `TrackMutedEvent` pour une piste locale que sur une
  /// coupure demandee (par nous ou par le serveur), jamais quand le systeme
  /// arrete la piste pendant la veille (celle-la est depubliee). Nos propres
  /// coupures de camera pour le repli ou l'audio seul se reconnaissent a
  /// leur etat : elles ne touchent pas a la memoire.
  void _retenirCoupure(lk.TrackMutedEvent e) {
    if (e.participant is! lk.LocalParticipant) {
      return;
    }
    switch (e.publication.source) {
      case lk.TrackSource.microphone:
        _microVoulu = false;
      case lk.TrackSource.camera:
        if (_repli.niveau == NiveauRepli.aucun &&
            !_audioSeul &&
            !_piloteCamera.coupeeAuto) {
          _cameraAvantDegradation = false;
        }
      default:
        break;
    }
  }

  /// Rend au micro et a la camera l'etat voulu ([mediasARestaurer]).
  Future<void> _restaurerMedias() async {
    final lk.LocalParticipant? local = _salle?.localParticipant;
    final AccesSalle? acces = _acces;
    if (local == null || acces == null) {
      return;
    }
    // Le droit du serveur se lit source par source ; un micro que le serveur
    // garde ferme n'est jamais tente, meme si la camera, elle, est permise.
    final ({bool micro, bool camera}) serveurPermet = _droitsDe(
      local.permissions,
    );
    final ({bool micro, bool camera}) aRouvrir = mediasARestaurer(
      microVoulu: _microVoulu,
      cameraVoulue:
          _cameraAvantDegradation &&
          !_piloteCamera.coupeeAuto &&
          !_piloteCamera.captureArretee &&
          _rouvertureCameraVoulue(),
      peutPublier: acces.capacites.peutPublier && serveurPermet.micro,
      peutPublierVideo:
          acces.capacites.peutPublierVideo && serveurPermet.camera,
      microOuvert: local.isMicrophoneEnabled(),
      cameraOuverte: local.isCameraEnabled(),
      audioSeul: _audioSeul,
      repliActif: _repli.niveau != NiveauRepli.aucun,
    );
    // Par les memes chemins que le geste ([_ouvrirOuFermerMicro],
    // [reglerCamera]) : un seul endroit ouvre le micro, et il relit le droit
    // du jeton.
    try {
      if (aRouvrir.micro) {
        await _ouvrirOuFermerMicro(actif: aRouvrir.micro);
      }
      if (aRouvrir.camera) {
        await reglerCamera(actif: aRouvrir.camera);
      }
    } catch (e) {
      // Un micro que le navigateur refuse de rouvrir sans geste : le bouton
      // de la salle le dit (micro coupe), la personne le rouvre d'un appui.
      journalDev('reprise : micro ou camera non rouverts ($e)');
    }
    if (aRouvrir.micro || aRouvrir.camera) {
      journalDev(
        'reprise : micro ${aRouvrir.micro}, camera ${aRouvrir.camera} rendus',
      );
      _publierParticipants();
    }
  }

  /// Au retour au premier plan, l'appel encore ouvert : le son recu reprend,
  /// micro et camera retrouvent leur etat voulu, et une piste que le systeme
  /// a rendue muette pendant la veille (iPhone) est relancee.
  Future<void> _reprendreAuRetour() async {
    final lk.Room? salle = _salle;
    if (salle == null || _repriseEnCours) {
      return;
    }
    if (_etat != EtatSalle.connecte &&
        _etat != EtatSalle.retabli &&
        _etat != EtatSalle.instable) {
      // `reconnexion` : le SDK reprend deja ; la restauration suivra
      // `retabli` (voir le gestionnaire de `RoomReconnectedEvent`).
      return;
    }
    await _relancerSon();
    await _restaurerMedias();
    await _relancerPistesMuettes();
  }

  /// Relance une piste locale encore publiee mais que le systeme a rendue
  /// muette (`MediaStreamTrack.muted`) pendant la veille.
  Future<void> _relancerPistesMuettes() async {
    final lk.LocalParticipant? local = _salle?.localParticipant;
    if (local == null) {
      return;
    }
    for (final lk.LocalTrackPublication<lk.LocalTrack> pub
        in local.trackPublications.values) {
      final lk.LocalTrack? piste = pub.track;
      if (piste == null || pub.muted) {
        continue;
      }
      final bool voulue = switch (pub.source) {
        lk.TrackSource.microphone => _microVoulu,
        lk.TrackSource.camera => _cameraAvantDegradation,
        _ => false,
      };
      if (!voulue || piste.mediaStreamTrack.muted != true) {
        continue;
      }
      try {
        SessionSon.laSeule.rendre();
        await piste.restartTrack();
        if (pub.source == lk.TrackSource.microphone) _suivreFinDuMicro();
        journalDev('reprise : piste ${pub.source.name} relancee');
      } catch (e) {
        journalDev('reprise : piste ${pub.source.name} non relancee ($e)');
      }
    }
  }

  /// Le SDK a abandonne : le moteur rouvre lui-meme une salle, avec le meme
  /// jeton tant qu'il vaut, sinon un jeton neuf ([sourceJeton]). Le contenu
  /// presente, la memoire du micro et de la camera sont gardes. Apres
  /// [delaisRepriseSansGeste], et seulement alors, l'etat passe a `echec`
  /// et la salle propose « Reessayer ».
  Future<void> _reprendreSansGeste() async {
    if (_repriseEnCours) {
      return;
    }
    final int generation = _generation;
    _generationReprise = generation;
    try {
      await _fermerSalleSeule();
      int essai = 0;
      // Sans retour a zero, lui : le jeton de l'entree ne redevient pas bon
      // parce que la page a ete cachee entre-temps.
      int faits = 0;
      while (generation == _generation) {
        if (essai >= delaisRepriseSansGeste.length) {
          if (_auPremierPlan) {
            break;
          }
          // Page cachee : on attend son retour, puis on recommence.
          await _attendre(null);
          essai = 0;
          continue;
        }
        await _attendre(delaisRepriseSansGeste[essai]);
        essai++;
        faits++;
        if (generation != _generation) {
          return;
        }
        final ({AccesSalle? acces, bool definitif}) jeton =
            await _jetonPourReprise(neuf: faits > essaisRepriseMemeJeton);
        if (generation != _generation) {
          return;
        }
        if (jeton.definitif) {
          break;
        }
        final AccesSalle? acces = jeton.acces;
        if (acces != null && await _connecterSansGeste(acces, generation)) {
          return;
        }
      }
      if (generation == _generation) {
        journalDev('reprise sans geste abandonnee');
        _poser(EtatSalle.echec);
      }
    } finally {
      if (_generationReprise == generation) _generationReprise = null;
    }
  }

  /// Le jeton d'un essai : celui de l'entree s'il vaut encore ; sinon, ou
  /// quand [neuf] le demande, un neuf ([essaisRepriseMemeJeton]).
  /// `definitif` quand le serveur refuse pour une autre raison que le reseau
  /// (seance close, acces retire) : on n'insiste pas.
  Future<({AccesSalle? acces, bool definitif})> _jetonPourReprise({
    bool neuf = false,
  }) async {
    final AccesSalle? courant = _acces;
    if (courant == null) {
      return (acces: null, definitif: true);
    }
    final int generation = _generation;
    final Future<AccesSalle> Function()? source = _sourceJeton;
    if (!((neuf || _jetonPerime) && source != null) &&
        courant.expireLe.isAfter(DateTime.now().add(margeJetonReprise))) {
      return (acces: courant, definitif: false);
    }
    if (source == null) {
      return (acces: null, definitif: true);
    }
    try {
      final AccesSalle neufAcces = await source();
      // Retenu des qu'il est recu : si la connexion echoue ensuite (reseau),
      // l'essai suivant repart de lui, jamais du jeton refuse.
      if (generation == _generation) {
        _acces = neufAcces;
        _jetonPerime = false;
      }
      return (acces: neufAcces, definitif: false);
    } on EchecSalle catch (echec) {
      return (acces: null, definitif: echec.motif != MotifRefusSalle.reseau);
    } catch (e) {
      journalDev('reprise : jeton neuf impossible ($e)');
      return (acces: null, definitif: false);
    }
  }

  /// Le jeton d'un nouvel essai d'entree, par le meme chemin que la reprise
  /// ([_jetonPourReprise]) : celui de l'entree tant qu'il vaut. Un refus du
  /// serveur devient un refus d'entree (jamais reessaye) ; un jeton neuf
  /// impossible pour cause de reseau, une coupure (reessayee).
  Future<AccesSalle> _accesPourEssaiEntree() async {
    final ({AccesSalle? acces, bool definitif}) jeton =
        await _jetonPourReprise();
    if (jeton.definitif) {
      throw const EchecSalle(MotifRefusSalle.acces);
    }
    final AccesSalle? acces = jeton.acces;
    if (acces == null) {
      throw const EchecSalle(MotifRefusSalle.reseau);
    }
    return acces;
  }

  /// Un essai d'entree, dans une salle NEUVE. En cas d'echec, cette salle est
  /// fermee avant de relever l'erreur ; si la salle a ete quittee pendant
  /// l'essai ([generation] changee), [quitter] l'a deja fermee :
  /// [EntreeInterrompue].
  Future<void> _essaiEntree(AccesSalle acces, int generation) async {
    _tombeePendantEntree = false;
    _raisonPendantEntree = null;
    final lk.Room salle = _creerSalle();
    _salle = salle;
    _acces = acces;
    final lk.EventsListener<lk.RoomEvent> ecouteur = salle.createListener();
    _ecouteur = ecouteur;
    _brancher(ecouteur);
    _suivreNegociation(acces);
    try {
      await salle.connect(
        acces.urlServeur,
        acces.jeton,
        connectOptions: optionsConnexion(acces.role),
      );
    } catch (e) {
      if (generation != _generation) {
        throw const EntreeInterrompue();
      }
      _jetonPerime = natureEchecEntree(e) == NatureEchecEntree.jetonPerime;
      await _fermerSalleSeule();
      // Le meme compte est entre ailleurs pendant cette connexion : ni
      // « reseau », ni un essai de plus.
      if (_ouverteAilleurs) {
        throw const EntreeOuverteAilleurs();
      }
      rethrow;
    }
    if (generation != _generation) {
      throw const EntreeInterrompue();
    }
    // Connectee puis aussitot tombee, pendant l'essai : un essai manque, ou
    // le meme compte ouvert ailleurs (jamais reessaye).
    if (_tombeePendantEntree) {
      final lk.DisconnectReason? raison = _raisonPendantEntree;
      await _fermerSalleSeule();
      if (_ouverteAilleurs) {
        throw const EntreeOuverteAilleurs();
      }
      throw StateError('salle tombee pendant l entree (${raison?.name})');
    }
  }

  /// Ferme la salle tombee sans rien oublier de la seance (contenu, acces,
  /// memoire du micro) : ce n'est pas une sortie.
  /// [_fermerSalleSeule] pour les tests.
  @visibleForTesting
  Future<void> fermerSalleSeule() => _fermerSalleSeule();

  Future<void> _fermerSalleSeule() {
    _rendus.vider();
    return _detacherEtFermer();
  }

  /// Detache TOUT de suite la salle du moteur, puis la ferme. Apres une
  /// attente, `_salle` pourrait deja etre celle d'une nouvelle entree : la
  /// fermeture (jusqu'a 10 secondes quand la liaison est morte) ne travaille
  /// que sur ce qu'elle a pris au depart.
  Future<void> _detacherEtFermer() async {
    _finAnnonceReprise();
    _oublierMicroPerdu();
    _battementRepli?.cancel();
    _battementRepli = null;
    _battementEnvoi?.cancel();
    _battementEnvoi = null;
    final lk.EventsListener<lk.RoomEvent>? ecouteur = _ecouteur;
    _ecouteur = null;
    final DiagnosticTransport? diagnostic = _diagnostic;
    _diagnostic = null;
    _dernierLien = null;
    final lk.Room? salle = _salle;
    _salle = null;
    // L'ordre compte : on cesse d'ecouter AVANT de fermer, sinon la fermeture
    // republie des etats dans des controleurs qu'on s'apprete a vider.
    await ecouteur?.dispose();
    await diagnostic?.arreter();
    if (salle != null) await _fermer(salle);
  }

  void _abandonnerReprise() {
    final lk.Room? reprise = _salleReprise;
    _salleReprise = null;
    if (reprise != null) unawaited(_fermer(reprise));
  }

  static Future<void> _fermer(lk.Room salle) async {
    try {
      await salle.disconnect();
    } catch (e) {
      journalDev('deconnexion imparfaite : $e');
    }
    await salle.dispose();
  }

  /// Un essai de reprise. Vrai quand l'appel est repris (ou que la salle a
  /// ete quittee entre-temps : il n'y a plus rien a reprendre).
  Future<bool> _connecterSansGeste(AccesSalle acces, int generation) async {
    final lk.Room salle = _creerSalle();
    _salleReprise = salle;
    _suivreNegociation(acces);
    try {
      await salle.connect(
        acces.urlServeur,
        acces.jeton,
        connectOptions: optionsConnexion(acces.role),
      );
    } catch (e) {
      journalDev('reprise : essai manque ($e)');
      if (generation == _generation &&
          natureEchecEntree(e) == NatureEchecEntree.jetonPerime) {
        _jetonPerime = true;
      }
      if (identical(_salleReprise, salle)) _salleReprise = null;
      await salle.dispose();
      return false;
    }
    if (identical(_salleReprise, salle)) _salleReprise = null;
    if (generation != _generation) {
      try {
        await salle.disconnect();
      } catch (_) {
        // Deja fermee : rien a faire.
      }
      await salle.dispose();
      return true;
    }
    _salle = salle;
    _acces = acces;
    final lk.EventsListener<lk.RoomEvent> ecouteur = salle.createListener();
    _ecouteur = ecouteur;
    _brancher(ecouteur);
    // Branche apres la connexion : la salle neuve ne redit pas ses pistes.
    _abonnerSonsDuParent();
    _poserSonBloque(_sonReelBloque(salle));
    // La salle rouverte dit ce que le serveur accorde maintenant (le jeton de
    // l'entree peut etre un jeton differe) ; les ecrans le lisent, et le filet
    // redemande le droit si l'enseignant est la.
    if (salle.localParticipant case final lk.LocalParticipant moi) {
      _accorderAuxPermissions(moi.permissions);
    }
    // Une salle rouverte parce que l'envoi etait engorge ne rallume pas tout de
    // suite l'image qui l'engorgeait : la liaison fait d'abord ses preuves.
    _qualiteServeur = QualiteLien.inconnue;
    if (!_engorgement.engorge) _repli.remettre();
    final DiagnosticTransport diagnostic = DiagnosticTransport(
      salleOpaque: acces.nomSalle,
    );
    _diagnostic = diagnostic;
    unawaited(diagnostic.lireTransports(salle, 'reprise'));
    _battementRepli = Timer.periodic(
      RepliAudio.intervalleBattement,
      (Timer _) => unawaited(_battreRepli()),
    );
    _armerLectureEnvoi();
    // La voix d'abord ([CoordinationSobre.voixDAbord]) : tant que le son et le
    // micro ne sont pas rendus, aucune application ne touche la camera (le SDK
    // publie une piste a la fois). Ensuite la salle neuve relit LA politique ;
    // une coupure finie pendant la reprise rend la camera
    // ([PiloteCameraSobre.appliquer]).
    unawaited(
      _sobre.voixDAbord(() async {
        // `retabli`, comme apres une reprise du SDK : la salle et la barre
        // « Seance toujours en direct » le lisent deja.
        _poser(EtatSalle.retabli);
        _publierParticipants();
        // La salle neuve relance le son recu tout de suite, sans attendre le
        // retour a l'ecran.
        await _relancerSon();
        await _restaurerMedias();
      }),
    );
    unawaited(_republierContenu());
    return true;
  }

  @override
  Future<void> quitter() async {
    // Une reprise en route se tait, et la memoire du micro ne survit pas a la
    // seance.
    _generation++;
    final int entrees = _entrees;
    _entreeEnCours = false;
    _tombeePendantEntree = false;
    _microVoulu = false;
    _microDejaRouvert = false;
    _reveiller();
    _traceNegociation?.arreter();
    _traceNegociation = null;
    _filetPublication.arreter();
    _veilleFermeture.arreter();
    if (_salle != null) _derniereSortie = DateTime.now();
    _abandonnerReprise();
    await _detacherEtFermer();
    // Une nouvelle entree a commence pendant la fermeture : l'etat est le
    // sien, l'effacer la rendrait muette.
    if (entrees != _entrees) return;
    SessionSon.laSeule.laisserMicro(this);

    _acces = null;
    _derniersParticipants = null;
    // Plus de salle, plus de recitant.
    _suivreRecitant();
    _repli.remettre();
    _engorgement.remettre();
    _qualiteServeur = QualiteLien.inconnue;
    _cameraAvantDegradation = false;
    // Ni la coupure automatique ni la scene ne survivent a la seance ; l'ecran
    // repose la sienne a la prochaine entree.
    _piloteCamera.remettre();
    _annulerMinuteurCoupure();
    _renduAttendu = false;
    _rendus.vider();
    _scene = SceneVideo.ordinaire;
    _sobre.remettre();
    _direCoupureCamera();
    // Le refus de camera ne vaut que pour la seance ou il a eu lieu : le moteur
    // vit toute l'application, et `rejoindre` passe par ici avant chaque
    // entree.
    _erreurCameraEntree = null;
    // **Ici, et seulement ici.** Quitter est un acte volontaire : la seance est
    // finie pour soi. Une deconnexion, elle, laisse le contenu en place --
    // c'est toute la difference entre « la seance est terminee » et « le
    // reseau a lache ».
    _dernierContenu = null;
    _poserSonBloque(false);
    _poser(EtatSalle.absent);
  }

  @override
  Future<void> liberer() async {
    await quitter();
    await _etats.close();
    await _participants.close();
    await _qualite.close();
    await _contenus.close();
    await _donnees.close();
    await _accesMisAJour.close();
    await _sonBloqueFlux.close();
    await _recitantFlux.close();
    await _coupureFlux.close();
    await _microPerduFlux.close();
  }
}

/// Le moteur temps reel de l'application.
///
/// **Un seul pour tout le produit, et c'est delibere** : une seance a lieu dans
/// une salle a la fois (ADR-010 refuse deja un profil present dans deux
/// seances). Deux moteurs vivants doubleraient l'audio sans qu'aucune erreur ne
/// s'affiche, le pire des defauts possibles ici.
///
/// Il vit aussi longtemps que l'application, et c'est sans danger : hors salle
/// il ne detient ni piste, ni rendu, ni ecouteur -- `quitter()` les libere
/// tous. Les ecrans, eux, s'abonnent et se desabonnent.
///
/// Ce provider vit dans ce fichier parce que le construire ailleurs
/// demanderait d'importer `LiveKitSessionProvider` depuis un second endroit, et
/// c'est precisement le nombre d'endroits qui compte : un seul, verifiable d'un
/// `grep`.
final Provider<VideoSessionProvider> moteurSalleProvider =
    Provider<VideoSessionProvider>((Ref ref) {
      final LiveKitSessionProvider moteur = LiveKitSessionProvider(
        // Le filet passe par le service video, lu au moment de l'appel (un test
        // peut le remplacer).
        retablirPublication: (AccesSalle acces) async {
          final ServiceVideo service = ref.read(serviceVideoProvider);
          if (service case final RetablissementPublication filet) {
            await filet.retablirPublication(acces);
          }
        },
        // La verification passe par le meme service.
        verifierSalle: (AccesSalle acces) async {
          final ServiceVideo service = ref.read(serviceVideoProvider);
          if (service case final VerificationSalle verification) {
            return verification.verifierSalle(acces);
          }
          return null;
        },
      );
      ref.onDispose(() => unawaited(moteur.liberer()));
      return moteur;
    });

/// CAMARADES : une camera distante de LiveKit, vue par la regle
/// ([PisteDistante]).
class _PisteLiveKit implements PisteDistante {
  _PisteLiveKit({
    required this.identite,
    required this.role,
    required this.publication,
  });

  @override
  final String identite;

  @override
  final String role;

  final lk.RemoteTrackPublication<lk.RemoteVideoTrack> publication;

  @override
  bool get estVideo => true;

  @override
  bool get abonnee => publication.subscribed;

  @override
  Future<void> abonner() => publication.subscribe();

  @override
  Future<void> desabonner() => publication.unsubscribe();

  @override
  QualiteVideoRecue get qualite => qualiteDuSdk(publication.videoQuality);

  @override
  Future<void> reglerQualite(QualiteVideoRecue qualite) =>
      publication.setVideoQuality(qualiteSdk(qualite));
}

/// Passe de l'autre cote ([poser] recoit `true` pour l'arriere). Le SDK arrete
/// l'ancienne capture avant d'ouvrir la nouvelle : si l'ouverture echoue, la
/// camera d'avant est rouverte, pour ne laisser ni image figee ni ecran noir.
/// Rend le cote enfin ouvert ; leve [EchecChangerCamera] (`cameraPerdue` si
/// l'ancienne ne revient pas non plus).
Future<bool> basculerCamera({
  required bool arriereActuel,
  required Future<void> Function(bool arriere) poser,
}) async {
  try {
    await poser(!arriereActuel);
    return !arriereActuel;
  } on Object {
    try {
      await poser(arriereActuel);
    } on Object {
      throw const EchecChangerCamera(cameraPerdue: true);
    }
    throw const EchecChangerCamera();
  }
}

/// La couche demandee au SDK pour une qualite recue ; basse, la couche du bas
/// de la diffusion (`LOW`, 320 x 180).
lk.VideoQuality qualiteSdk(QualiteVideoRecue qualite) =>
    qualite == QualiteVideoRecue.basse
    ? lk.VideoQuality.LOW
    : lk.VideoQuality.HIGH;

/// La qualite recue lue sur la couche du SDK (`HIGH` par defaut).
QualiteVideoRecue qualiteDuSdk(lk.VideoQuality couche) =>
    couche == lk.VideoQuality.LOW
    ? QualiteVideoRecue.basse
    : QualiteVideoRecue.haute;

/// La camera locale de LiveKit au plus pres ([PorteCameraSdk]) ; les regles
/// vivent dans [CameraSobreSdk].
///
/// - `garderCapture` : `stopCameraCaptureOnMute` faux, la piste est muette, la
/// capture continue (livekit_client 2.12.0,
/// `LocalTrack.mute(stopOnMute: false)`) ; levee de la sourdine sans
/// `restartTrack`, donc sans `getUserMedia` ;
/// - [retirer] : `removePublishedTrack`, qui arrete la capture
/// (`stopLocalTrackOnUnpublish`).
class _PorteLiveKit implements PorteCameraSdk {
  _PorteLiveKit(this._local, this.choix);

  final lk.LocalParticipant _local;

  /// La camera voulue a l'ouverture (voir [ChoixCamera]).
  final ChoixCamera? choix;

  /// Lu par le SDK seulement quand la piste existe deja (sourdine posee ou
  /// levee) : seul `stopCameraCaptureOnMute` y sert, la piste garde ses
  /// propres reglages de capture.
  static const lk.CameraCaptureOptions _sansArret = lk.CameraCaptureOptions(
    stopCameraCaptureOnMute: false,
  );

  lk.LocalTrackPublication<lk.LocalTrack>? get _publication =>
      _local.getTrackPublicationBySource(lk.TrackSource.camera);

  @override
  bool get publiee => _publication != null;

  @override
  bool get muette => _publication?.muted ?? true;

  @override
  bool get captureActive => _publication?.track?.isActive ?? false;

  @override
  bool get captureFigee => _publication?.track?.mediaStreamTrack.muted ?? false;

  @override
  Future<void> regler({required bool allumee, required bool garderCapture}) =>
      garderCapture
      ? _local.setCameraEnabled(allumee, cameraCaptureOptions: _sansArret)
      : _local.setCameraEnabled(allumee, cameraCaptureOptions: _voulue);

  /// Les options d'ouverture avec le choix de la personne ; `null` sans
  /// choix (les options de la salle s'appliquent, comme avant).
  lk.CameraCaptureOptions? get _voulue {
    final ChoixCamera? c = choix;
    if (c == null || (c.id == null && c.arriere == null)) return null;
    return lk.CameraCaptureOptions(
      params: captureCamera,
      deviceId: c.id,
      cameraPosition: (c.arriere ?? false)
          ? lk.CameraPosition.back
          : lk.CameraPosition.front,
    );
  }

  @override
  Future<void> retirer() async {
    final lk.LocalTrackPublication<lk.LocalTrack>? publication = _publication;
    if (publication != null) {
      await _local.removePublishedTrack(publication.sid);
    }
  }
}
