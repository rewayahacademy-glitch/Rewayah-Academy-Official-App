// VIDEO-SOBRE (directeur, 30/11 et 03/12/2026,
// `docs/current/DECISION-VIDEO-SOBRE-2026-11-30.md`) : « partout ou on peut
// economiser de la bande passante, on le fait. La voix n'est pas
// negociable. »
//
// LA politique video de la salle, a UN seul endroit, pure et sans SDK :
//
// - qui recoit quelle video, et a quelle qualite ([qualiteVideoRecue]) ;
// - quand la camera locale est coupee d'elle-meme ([coupureCamera]) et
//   quand elle est rendue ([PiloteCameraSobre]).
//
// Le moteur (`LiveKitSessionProvider`) l'applique pour de vrai : il se
// DESABONNE des pistes que personne ne doit recevoir et COUPE la camera
// (piste en sourdine : plus rien ne part ; la capture continue, pour que la
// reprise ne redemande jamais la camera, revue du pilote du 04/12). L'ecran (`videoMontree`) la lit
// pour montrer l'avatar et le halo de la parole a la place de l'image.
// Cacher une video ne suffit pas : une piste recue est payee, vue ou non.
//
// Le son n'est jamais concerne : aucune fonction de ce fichier ne touche une
// piste de son ni le micro.

import 'dart:async';

import 'package:flutter/widgets.dart' show Widget;

import '../theme/app_delais.dart';

import 'publication_differee.dart' show roleQuiConduit;
import 'video_session_provider.dart' show AccesSalle;

/// La qualite a laquelle une video distante est recue.
///
/// L'ordre compte : [aucune] < [basse] < [haute] ([plusBasse]).
enum QualiteVideoRecue {
  /// Pas recue du tout : desabonnement reel, aucun octet ne descend.
  aucune,

  /// La couche basse du simulcast (180p).
  basse,

  /// La meilleure couche que l'affichage demande (`adaptiveStream`
  /// choisit la couche d'apres la taille du cadre, au plus 540p).
  haute,
}

/// La plus basse de deux qualites (un plafond applique a une decision).
QualiteVideoRecue plusBasse(QualiteVideoRecue a, QualiteVideoRecue b) =>
    a.index <= b.index ? a : b;

/// Ce que l'ecran de la salle dit au moteur : l'etat de la salle utile a la
/// politique, et rien d'autre.
class SceneVideo {
  /// Cree la scene.
  const SceneVideo({
    this.partage = false,
    this.vignettesSeulement = false,
    this.paroleDonnee,
    this.salleAffichee = true,
    this.enfantObserve,
  });

  /// La scene ordinaire : rien de partage, la salle a l'ecran.
  static const SceneVideo ordinaire = SceneVideo();

  /// Un support (page du Coran, document) est presente a la classe, ou le
  /// tableau blanc est ouvert pour elle. La camera de l'enseignant se coupe
  /// d'elle-meme ([coupureCamera]).
  final bool partage;

  /// Le support ou le tableau occupe la scene chez qui regarde (et non la
  /// grille des visages) : les vignettes montrent l'avatar et le halo, la
  /// video des eleves n'est pas recue ([qualiteVideoRecue]).
  final bool vignettesSeulement;

  /// L'eleve a qui l'enseignant a donne la parole (main levee acceptee),
  /// ou `null`. La recitation, elle, est lue dans les metadonnees de la
  /// salle, ecrites par le serveur.
  final String? paroleDonnee;

  /// La page de la salle est ouverte. Faux quand l'appel continue sur un
  /// autre ecran de l'application (barre « Seance toujours en direct ») :
  /// la camera s'arrete, aucune video n'est recue, la voix continue.
  final bool salleAffichee;

  /// Pendant la visite d'un parent : l'enfant que le serveur a inscrit dans la
  /// visite, le seul eleve dont ce parent recoit la camera. `null` : aucune
  /// camera d'eleve.
  final String? enfantObserve;

  @override
  bool operator ==(Object other) =>
      other is SceneVideo &&
      other.partage == partage &&
      other.vignettesSeulement == vignettesSeulement &&
      other.paroleDonnee == paroleDonnee &&
      other.salleAffichee == salleAffichee &&
      other.enfantObserve == enfantObserve;

  @override
  int get hashCode => Object.hash(
    partage,
    vignettesSeulement,
    paroleDonnee,
    salleAffichee,
    enfantObserve,
  );

  @override
  String toString() =>
      'SceneVideo(partage: $partage, vignettes: $vignettesSeulement, '
      'parole: $paroleDonnee, affichee: $salleAffichee)';
}

/// L'eleve qui a la parole : celui qui recite (serveur), sinon celui a qui
/// l'enseignant a donne la parole ; `null` si personne. Une identite vide
/// ne compte pas.
String? aLaParole({String? recitant, String? paroleDonnee}) {
  final String? r = recitant?.trim();
  if (r != null && r.isNotEmpty) return r;
  final String? p = paroleDonnee?.trim();
  if (p != null && p.isNotEmpty) return p;
  return null;
}

/// Le role signe d'un parent en visite (`participant_role`, cote serveur).
const String roleParentObservateur = 'guardian_observer';

/// LA regle de reception : a quelle qualite la personne qui regarde (role
/// [roleLocal]) recoit-elle la video de [identite] (role [roleDistant]) ?
///
/// Dans l'ordre :
/// 1. [horsEcran] (application en arriere-plan, autre ecran) : aucune ;
/// 1 bis. un entretien (qui regarde est candidat ou intervieweur,
///    [AccesSalle.rolesEntretien]) : haute, des deux cotes (revue du pilote
///    du 04/12 : un entretien juge un visage, jamais en 320x180) ; seul le
///    [plafond] (repli du reseau, « audio seul ») la baisse. Le role de qui
///    regarde suffit : il vient du jeton signe, quand celui de l'autre est
///    lu dans des metadonnees qui peuvent manquer ;
/// 1 ter. L16 (directeur, 30/11/2026, regle 7 : « la vignette doit afficher
///    l'avatar ou la photo avec le halo actuel pour dire qu'il parle mais pas
///    la video elle-meme » ; ordre du pilote du 11/12/2026 : « quand un
///    document est a l'ecran, l'eleve ne recoit jamais la video d'un
///    autre ») : un eleve qui a le support ou le tableau a l'ecran
///    ([vignettesSeulement]) ne recoit aucune video, ni de l'enseignant ni du
///    camarade qui a la parole. L'ecart D-VS-1 (le recitant garde sa video)
///    ne vaut plus que pour l'enseignant et le controleur ;
/// 1 quater. un parent en visite ([roleParentObservateur]) : l'enseignant, et
///    SON enfant ([enfantObserve]) : haute quand il a la parole, basse sinon.
///    Aucune camera d'un autre eleve, qu'il recite ou non ; enfant inconnu,
///    aucune camera d'eleve (MANDAT-OBS, 14/10/2026) ;
/// 2. l'enseignant qui conduit : haute (sa camera, coupee pendant un
///    partage, ne publie que s'il l'a rallumee lui-meme) ;
/// 3. l'eleve qui a la parole ([parole] : recite ou main levee acceptee) :
///    haute, chez tous, support partage ou non (arbitrage du pilote du
///    03/12 : c'est la seule video d'eleve qui sert pendant ce temps) ;
/// 4. chez un eleve, un camarade : aucune (CAMARADES, 12/11/2026) ;
/// 5. support ou tableau a l'ecran ([vignettesSeulement]) : aucune ;
/// 6. quelqu'un d'autre a la parole : aucune (« seule la video de l'eleve
///    qui a la parole est recue ») ;
/// 7. sinon (l'enseignant, le controleur regardent la classe) :
///    basse.
///
/// [plafond] borne le resultat : « audio seul » ou lien perdu (aucune),
/// lien mediocre (basse).
QualiteVideoRecue qualiteVideoRecue({
  required String roleLocal,
  required String roleDistant,
  required String identite,
  required String? parole,
  String? enfantObserve,
  bool vignettesSeulement = false,
  bool horsEcran = false,
  QualiteVideoRecue plafond = QualiteVideoRecue.haute,
}) {
  final QualiteVideoRecue decision;
  if (horsEcran) {
    decision = QualiteVideoRecue.aucune;
  } else if (AccesSalle.rolesEntretien.contains(roleLocal)) {
    decision = QualiteVideoRecue.haute;
  } else if (roleLocal == AccesSalle.roleEleve && vignettesSeulement) {
    decision = QualiteVideoRecue.aucune;
  } else if (roleDistant == roleQuiConduit) {
    decision = QualiteVideoRecue.haute;
  } else if (roleLocal == roleParentObservateur) {
    final bool sonEnfant =
        identite.isNotEmpty &&
        identite == enfantObserve &&
        roleDistant == AccesSalle.roleEleve;
    decision = !sonEnfant
        ? QualiteVideoRecue.aucune
        : identite == parole
        ? QualiteVideoRecue.haute
        : QualiteVideoRecue.basse;
  } else if (parole != null && parole.isNotEmpty && identite == parole) {
    decision = QualiteVideoRecue.haute;
  } else if (roleLocal == AccesSalle.roleEleve) {
    decision = QualiteVideoRecue.aucune;
  } else if (vignettesSeulement) {
    decision = QualiteVideoRecue.aucune;
  } else if (parole != null && parole.isNotEmpty) {
    decision = QualiteVideoRecue.aucune;
  } else {
    decision = QualiteVideoRecue.basse;
  }
  return plusBasse(decision, plafond);
}

/// Pourquoi la camera locale a ete coupee d'elle-meme.
enum RaisonCoupureCamera {
  /// Un support ou le tableau est partage : la camera de l'enseignant
  /// s'eteint, il peut la rallumer.
  partage,

  /// L'application est en arriere-plan, ou la salle n'est plus a l'ecran :
  /// la camera s'arrete, le micro continue.
  horsEcran,

  /// Elle ne repart jamais sans geste : l'ecran dit de toucher Camera pour
  /// envoyer de nouveau son image.
  aRallumer,
}

/// LA regle de la camera locale : faut-il la couper maintenant, et pourquoi
/// (`null` : rien ne la coupe) ?
///
/// - hors de l'ecran : pour tous les roles ;
/// - un partage en cours : pour l'enseignant qui conduit, sauf s'il a rallume
/// sa camera lui-meme pendant ce partage ([rallumeeParGeste]).
///
/// L'eleve qui ne parle pas garde sa camera : ses camarades ne la recoivent
/// pas, et `dynacast` suspend les couches que personne ne demande ; elle ne
/// coute donc presque rien en envoi.
RaisonCoupureCamera? coupureCamera({
  required String roleLocal,
  required bool partage,
  required bool horsEcran,
  bool rallumeeParGeste = false,
}) {
  if (horsEcran) return RaisonCoupureCamera.horsEcran;
  if (roleLocal == roleQuiConduit && partage && !rallumeeParGeste) {
    return RaisonCoupureCamera.partage;
  }
  return null;
}

/// Ce que le moteur de la salle offre en plus pour la video sobre, lu par
/// l'ecran quand il est la (`if (moteur case final VideoSobreDeLaSalle v)`),
/// comme `RecitantDeLaSalle` : un faux moteur de test n'a rien a ajouter.
abstract interface class VideoSobreDeLaSalle {
  /// L'ecran dit l'etat de la salle utile a la politique ; le moteur coupe
  /// la camera et aligne les abonnements en consequence.
  void reglerSceneVideo(SceneVideo scene);

  /// La scene tenue par le moteur ([SceneVideo.ordinaire] apres la sortie de
  /// la salle) : l'ecran ne repose que ce qui change.
  SceneVideo get sceneVideo;

  /// La raison de la coupure automatique de la camera locale en cours, ou
  /// `null` (camera allumee, ou fermee par la personne).
  RaisonCoupureCamera? get raisonCoupureCamera;

  /// Chaque changement de [raisonCoupureCamera].
  Stream<RaisonCoupureCamera?> get coupureCameraChange;
}

/// La camera locale vue par le pilote, sans SDK.
///
/// Revue du pilote du 04/12 (point 4) : une coupure AUTOMATIQUE ne coupe
/// pas la capture. Arreter la capture obligeait la reprise a refaire un
/// `getUserMedia` sans geste : sur Firefox (autorisation « une seule fois »)
/// et sur la PWA iOS, une invite pouvait se rouvrir, et le micro attendait
/// derriere elle dans la file de publication du SDK. Une piste en sourdine
/// n'envoie aucune image : l'economie est la meme.
abstract interface class CameraLocale {
  /// Vrai quand la camera publie.
  bool get allumee;

  /// La coupure automatique : la piste passe en sourdine, plus aucune image
  /// ne part, mais la capture continue (aucune invite a la reprise).
  Future<void> mettreEnSourdine();

  /// Une coupure automatique qui dure ([AppDelais.coupureSansArretMax]) :
  /// la capture s'arrete, le voyant s'eteint ; l'image reste non envoyee.
  /// La reprise suivante rouvre la camera (`getUserMedia`).
  Future<void> arreterCapture();

  /// La reprise apres [mettreEnSourdine] : la sourdine est levee, sans
  /// `getUserMedia` tant que la capture tourne encore. Une capture arretee
  /// entre-temps (le systeme l'a reprise) est rouverte : c'est le seul cas
  /// ou une invite peut revenir, et un echec n'est jamais retente
  /// ([PiloteCameraSobre.appliquer]).
  Future<void> reprendre();

  /// Le geste de la personne (bouton Camera, « audio seul »), ou le repli
  /// du reseau : la capture s'arrete pour de bon, voyant eteint, sur tous
  /// les navigateurs (Firefox compris).
  Future<void> eteindre();
}

/// Ce que la reprise de la camera locale demande au SDK.
enum RepriseCameraSdk {
  /// Rien : la camera publie deja.
  rien,

  /// Lever la sourdine, la capture tourne encore : aucun `getUserMedia`,
  /// aucune invite.
  leverSourdine,

  /// Ouvrir la capture (`getUserMedia`) : pas de piste, une capture
  /// arretee (geste de la personne, systeme), ou figee par le systeme
  /// pendant la veille (iOS).
  ouvrirCapture,
}

/// Comment reprendre la camera locale, d'apres sa piste publiee ([publiee]), sa
/// sourdine ([muette]), sa capture ([captureActive], `Track.isActive` du SDK)
/// et une capture figee par le systeme ([captureFigee],
/// `MediaStreamTrack.muted` : iOS au retour de veille ; `isActive` ne la voit
/// pas).
RepriseCameraSdk repriseCamera({
  required bool publiee,
  required bool muette,
  required bool captureActive,
  bool captureFigee = false,
}) {
  if (!publiee) return RepriseCameraSdk.ouvrirCapture;
  if (!muette) return RepriseCameraSdk.rien;
  return captureActive && !captureFigee
      ? RepriseCameraSdk.leverSourdine
      : RepriseCameraSdk.ouvrirCapture;
}

/// La camera du SDK, au plus pres : ce que [CameraSobreSdk] lit et demande.
abstract interface class PorteCameraSdk {
  /// Une piste camera est publiee.
  bool get publiee;

  /// Cette piste est en sourdine (aucune image ne part).
  bool get muette;

  /// Sa capture tourne (`Track.isActive`).
  bool get captureActive;

  /// Sa capture est figee par le systeme (`MediaStreamTrack.muted`).
  bool get captureFigee;

  /// `setCameraEnabled(allumee)`, avec `stopCameraCaptureOnMute` egal a
  /// `!garderCapture`.
  Future<void> regler({required bool allumee, required bool garderCapture});

  /// Retire la piste publiee : sa capture s'arrete
  /// (`stopLocalTrackOnUnpublish`), et la prochaine ouverture la recree.
  Future<void> retirer();
}

/// LA camera locale de la salle ([CameraLocale]), sur le SDK
/// ([PorteCameraSdk]).
///
/// - [mettreEnSourdine] (coupure automatique) : la capture continue ;
/// - [arreterCapture] (coupure automatique de plus de
///   [AppDelais.coupureSansArretMax]) : la piste est retiree, voyant eteint ;
/// - [reprendre] : sourdine levee sans `getUserMedia` si la capture tourne
///   et n'est pas figee ([repriseCamera]) ;
/// - [eteindre] : la capture s'arrete, voyant eteint ; sur Firefox, le SDK
///   n'arrete jamais une capture mise en sourdine (`skipStopForTrackMute`) :
///   une capture encore active apres la sourdine est retiree.
///   Pas un simple `stop()` : sur Firefox, le SDK ne relance jamais une
///   piste arretee a la levee de la sourdine.
class CameraSobreSdk implements CameraLocale {
  /// Cree la camera sur [porte].
  CameraSobreSdk(this.porte);

  /// Le SDK.
  final PorteCameraSdk porte;

  @override
  bool get allumee => porte.publiee && !porte.muette;

  @override
  Future<void> mettreEnSourdine() =>
      porte.regler(allumee: false, garderCapture: true);

  @override
  Future<void> arreterCapture() async {
    if (porte.publiee && porte.muette && porte.captureActive) {
      await porte.retirer();
    }
  }

  @override
  Future<void> reprendre() async {
    switch (repriseCamera(
      publiee: porte.publiee,
      muette: porte.muette,
      captureActive: porte.captureActive,
      captureFigee: porte.captureFigee,
    )) {
      case RepriseCameraSdk.rien:
        return;
      case RepriseCameraSdk.leverSourdine:
        await porte.regler(allumee: true, garderCapture: true);
      case RepriseCameraSdk.ouvrirCapture:
        await porte.regler(allumee: true, garderCapture: false);
    }
  }

  @override
  Future<void> eteindre() async {
    await porte.regler(allumee: false, garderCapture: false);
    if (porte.publiee && porte.captureActive) await porte.retirer();
  }
}

/// Ce que [PiloteCameraSobre.appliquer] a fait.
enum IssueCameraSobre {
  /// Rien a faire.
  rien,

  /// La camera vient d'etre coupee d'elle-meme.
  coupee,

  /// La camera coupee d'elle-meme vient d'etre rendue.
  rendue,

  /// La reprise a echoue (camera refusee, prise par une autre application) :
  /// la coupure est levee et rien ne sera retente de soi-meme. La personne
  /// voit sa camera eteinte, avec la phrase de l'echec, et la rallume d'un
  /// geste avec le bouton Camera.
  echouee,

  /// La coupure est finie, mais la camera ne peut pas etre rendue tout de
  /// suite (« audio seul », repli du reseau, droit retire) : le moteur la
  /// rendra a son heure. Aussi quand la coupure finit sans camera (salle
  /// en train de se rouvrir) : la reprise la rend.
  renduePlusTard,

  /// La coupure est finie, mais la capture a ete arretee au bout de
  /// [AppDelais.coupureSansArretMax] : rien n'est rouvert sans geste
  /// ([RaisonCoupureCamera.aRallumer]).
  aRallumerParGeste,
}

/// Les applications de LA politique, une a une, et jamais pendant une
/// reconnexion.
///
///
/// - [faire] : la file de la camera locale. Une reprise de camera peut attendre
/// une invite (30 s au plus) : rien d'autre ne l'attend ;
/// - [faireVideos] : la file des abonnements et de la qualite des videos
/// recues. Elle ne depend jamais de la camera : un desabonnement part pendant
/// qu'une invite camera est ouverte ;
/// - [toutDeSuite] : hors de toute file, pour ce qui protege la voix (le repli
/// du reseau, l'« audio seul » choisi par la personne) : le desabonnement et la
/// couche basse partent sans attendre, comme avant le lot ;
/// - dans chaque file, deux applications ne se croisent jamais ;
/// - lien ferme ([lienOuvert] faux : reconnexion, salle en train de se
/// rouvrir), une tache ne touche ni la camera ni les abonnements : elle est
/// retenue, et [lienRouvert] applique tout au retour ;
/// - [auRetour] : au retour au premier plan, la voix d'abord, ensuite seulement
/// la camera.
class CoordinationSobre {
  CoordinationSobre({
    required this.lienOuvert,
    required this.appliquerTout,
    Future<void> Function()? appliquerVideos,
    this.journal,
  }) : appliquerVideos = appliquerVideos ?? _rien {
    _camera = _FileSobre(this, attendVoix: true, reprise: () => appliquerTout);
    _videos = _FileSobre(
      this,
      attendVoix: false,
      reprise: () => this.appliquerVideos,
    );
  }

  static Future<void> _rien() async {}

  /// Le journal de developpement (le type de l'erreur seul, jamais son
  /// texte).
  final void Function(String ligne)? journal;

  /// Vrai quand la salle est connectee ou retablie.
  final bool Function() lienOuvert;

  /// La politique de la camera locale (file [faire]).
  final Future<void> Function() appliquerTout;

  /// La politique des videos recues (file [faireVideos]).
  final Future<void> Function() appliquerVideos;

  /// Le temps maximal d'une application : une camera qui ne repond pas
  /// (permission redemandee, materiel bloque) ne fige jamais la file.
  static const Duration delaiMaxTache = Duration(seconds: 8);

  /// Le temps qu'une tache trop longue garde encore la file : une demande
  /// de permission (camera) peut attendre la personne. Au-dela, la file
  /// reprend, et l'etat voulu est relu a la fin reelle de la tache.
  static const Duration delaiPermission = Duration(seconds: 30);

  late final _FileSobre _camera;
  late final _FileSobre _videos;

  bool _enAttente = false;

  /// Le numero de l'etat voulu : il change a chaque changement de scene ou
  /// d'etat du lien ([changement]).
  int _generation = 0;

  /// La scene ou l'etat du lien a change : l'etat voulu n'est plus le meme.
  void changement() => _generation++;

  /// Le nombre de reprises de la voix en cours (deux reconnexions peuvent
  /// se chevaucher) : seule la derniere qui finit applique.
  int _voixEnCours = 0;

  /// Vrai quand une application attend la reouverture du lien.
  bool get enAttente => _enAttente;

  /// Passe [tache] dans la file de la camera, ou la retient si le lien est
  /// ferme (ou la voix en train de reprendre) quand vient son tour. Une
  /// tache en echec ou trop longue ([delaiMaxTache]) est abandonnee ; la
  /// file continue.
  Future<void> faire(Future<void> Function() tache) => _camera.faire(tache);

  /// Passe [tache] dans la file des videos recues, qui n'attend jamais la
  /// camera ; retenue seulement si le lien est ferme.
  Future<void> faireVideos(Future<void> Function() tache) =>
      _videos.faire(tache);

  /// Applique [tache] tout de suite, hors de toute file (repli du reseau,
  /// « audio seul ») ; rien si le lien est ferme (la reprise appliquera
  /// tout). Une erreur est captee : la voix n'en depend jamais.
  Future<void> toutDeSuite(Future<void> Function() tache) async {
    if (!lienOuvert()) {
      _enAttente = true;
      return;
    }
    try {
      await Future<void>.sync(tache);
    } catch (e) {
      journal?.call('video sobre : echec ${e.runtimeType}');
    }
  }

  Future<void> _toutAppliquer() => Future.wait(<Future<void>>[
    faire(appliquerTout),
    faireVideos(appliquerVideos),
  ]);

  /// Le lien vient de s'ouvrir (connecte, retabli) : ce qui attendait est
  /// applique, en entier ; pendant la reprise de la voix, c'est elle qui
  /// l'appliquera a sa fin ([voixDAbord]), et seules les videos recues
  /// passent tout de suite.
  Future<void> lienRouvert() {
    if (!_enAttente) return Future<void>.value();
    if (_voixEnCours > 0) return faireVideos(appliquerVideos);
    _enAttente = false;
    return _toutAppliquer();
  }

  /// La voix d'abord : [reprendreVoix] part tout de suite ; tant qu'elle
  /// n'a pas fini, aucune application ne touche la camera (le SDK publie
  /// une piste a la fois : une camera ouverte avant ferait attendre le
  /// micro) ; ensuite seulement, toute la politique est appliquee.
  ///
  /// Une voix qui leve (permission refusee) ou qui ne finit pas
  /// ([delaiMaxTache]) ne fige jamais la video : la politique est appliquee
  /// quand meme. Deux reprises qui se chevauchent : seule la derniere qui
  /// finit applique.
  Future<void> voixDAbord(Future<void> Function() reprendreVoix) async {
    _voixEnCours++;
    try {
      await Future<void>.sync(reprendreVoix).timeout(delaiMaxTache);
    } catch (e) {
      journal?.call('video sobre : voix ${e.runtimeType}');
    } finally {
      _voixEnCours--;
    }
    if (_voixEnCours > 0) return;
    _enAttente = false;
    await _toutAppliquer();
  }

  /// Retour au premier plan : la voix d'abord ([voixDAbord]).
  Future<void> auRetour(Future<void> Function() reprendreVoix) =>
      voixDAbord(reprendreVoix);

  /// Sortie de la salle : rien n'attend plus.
  void remettre() => _enAttente = false;
}

/// Une file de [CoordinationSobre] : ses taches passent une a une.
class _FileSobre {
  _FileSobre(this._c, {required this.attendVoix, required this.reprise});

  final CoordinationSobre _c;

  /// Vrai pour la camera : elle attend la fin de la reprise de la voix (le
  /// SDK publie une piste a la fois).
  final bool attendVoix;

  /// L'application entiere de cette file, relue apres une tache longue.
  final Future<void> Function() Function() reprise;

  Future<void> _fin = Future<void>.value();

  /// Les taches posees dans la file et pas encore commencees.
  int _enFile = 0;

  Future<void> faire(Future<void> Function() tache) {
    _enFile++;
    final Future<void> suite = _fin.then((_) async {
      _enFile--;
      final int generation = _c._generation;
      if (!_c.lienOuvert() || (attendVoix && _c._voixEnCours > 0)) {
        _c._enAttente = true;
        return;
      }
      final Future<void> f = Future<void>.sync(tache);
      try {
        await f.timeout(CoordinationSobre.delaiMaxTache);
      } on TimeoutException {
        // Le delai n'annule pas la tache (un getUserMedia continue) : la
        // file attend sa fin reelle, [CoordinationSobre.delaiPermission] au
        // plus, pour que deux applications ne se croisent jamais. A sa fin
        // reelle, l'etat voulu n'est relu que s'il a change depuis son
        // lancement et qu'aucune tache n'attend deja de le faire : une
        // camera qui echoue toujours lentement (prise par une autre
        // application) n'est pas retentee en boucle.
        _c.journal?.call('video sobre : tache longue');
        final Future<void> finReelle = f.catchError((Object _) {});
        unawaited(
          finReelle.whenComplete(() {
            if (_c._generation != generation && _enFile == 0) {
              unawaited(faire(reprise()));
            }
          }),
        );
        try {
          await finReelle.timeout(
            CoordinationSobre.delaiPermission - CoordinationSobre.delaiMaxTache,
          );
        } on TimeoutException {
          _c.journal?.call('video sobre : tache abandonnee');
        }
      } catch (e) {
        // Camera refusee, abonnement manque : la prochaine application
        // reessaie ; la voix n'en depend jamais.
        _c.journal?.call('video sobre : echec ${e.runtimeType}');
      }
    });
    _fin = suite;
    return suite;
  }
}

/// Une camera fermee par la personne reste fermee ; une camera rallumee par
/// l'enseignant pendant un partage reste allumee jusqu'a la fin de ce partage.
class PiloteCameraSobre {
  bool _coupeeAuto = false;
  bool _rallumeePendantPartage = false;
  RaisonCoupureCamera? _raison;
  Object? _erreurReprise;

  /// Revue adverse du 04/12 (point 1, le plus grave) : l'etat VOULU par la
  /// personne, pas `isCameraEnabled` (le SDK ne pose la sourdine qu'a la fin
  /// de sa file) ; `null` tant qu'aucun geste n'a eu lieu.
  bool? _voulue;

  /// Le numero du dernier geste, relu apres chaque attente.
  int _gestes = 0;

  /// Les gestes en cours (leur appel au SDK n'est pas fini).
  int _gestesEnCours = 0;

  /// Revue finale du 04/12 (point 1) : la capture a ete arretee au bout de
  /// [AppDelais.coupureSansArretMax] ; seul un geste la rouvre.
  bool _captureArretee = false;

  /// La coupure est finie, la capture arretee : l'ecran dit de toucher
  /// Camera ([RaisonCoupureCamera.aRallumer]).
  bool _aRallumer = false;

  /// Vrai quand la capture a ete arretee par [arreterCaptureLongue] et
  /// qu'aucun geste ne l'a rouverte : aucune reprise automatique.
  bool get captureArretee => _captureArretee;

  /// Une reprise automatique (fin du repli, de l'« audio seul ») trouve la
  /// capture arretee : rien n'est rouvert, l'ecran dit de toucher Camera.
  void attendreGeste() {
    _coupeeAuto = false;
    _raison = null;
    _aRallumer = true;
  }

  /// Vrai quand un geste de la personne est en cours : aucune coupure ni
  /// reprise automatique ne passe ; le moteur relit la politique a sa fin.
  bool get gesteEnCours => _gestesEnCours > 0;

  /// L'erreur de la derniere reprise manquee ([IssueCameraSobre.echouee]),
  /// pour la phrase de l'ecran ; `null` apres une reprise reussie.
  Object? get erreurReprise => _erreurReprise;

  bool get coupeeAuto => _coupeeAuto;

  /// Vrai quand l'enseignant a rallume sa camera pendant le partage en
  /// cours.
  bool get rallumeePendantPartage => _rallumeePendantPartage;

  /// La raison de la coupure en cours, a dire a l'ecran, ou `null`.
  RaisonCoupureCamera? get raison => _coupeeAuto
      ? _raison
      : (_aRallumer ? RaisonCoupureCamera.aRallumer : null);

  /// Aligne la camera sur la regle ([coupureCamera]).
  ///
  /// [reouverturePermise] : faux en « audio seul », pendant un repli du
  /// reseau ou sans droit de publier l'image ; la camera n'est alors pas
  /// rouverte ici ([IssueCameraSobre.renduePlusTard]).
  Future<IssueCameraSobre> appliquer({
    required String roleLocal,
    required bool partage,
    required bool horsEcran,
    required CameraLocale? camera,
    bool reouverturePermise = true,
  }) async {
    if (!partage) _rallumeePendantPartage = false;
    // Un geste en cours fait foi : rien ne le croise (le moteur relit la
    // politique a sa fin).
    if (gesteEnCours) return IssueCameraSobre.rien;
    final int geste = _gestes;
    final RaisonCoupureCamera? raison = coupureCamera(
      roleLocal: roleLocal,
      partage: partage,
      horsEcran: horsEcran,
      rallumeeParGeste: _rallumeePendantPartage,
    );
    if (raison != null) {
      // Une camera que la personne a eteinte n'est jamais prise en charge
      // par une coupure automatique : c'est elle qui la rallumera.
      if (camera != null && camera.allumee && _voulue != false) {
        // Poser l'etat AVANT de couper : le moteur reconnait sa propre
        // coupure quand le SDK la lui annonce.
        _coupeeAuto = true;
        _raison = raison;
        await camera.mettreEnSourdine();
        if (geste != _gestes) {
          // La personne a agi pendant la coupure : son geste fait foi, la
          // coupure n'est pas a nous.
          _coupeeAuto = false;
          _raison = null;
          return IssueCameraSobre.rien;
        }
        return IssueCameraSobre.coupee;
      }
      if (_coupeeAuto) _raison = raison;
      return IssueCameraSobre.rien;
    }
    if (!_coupeeAuto) return IssueCameraSobre.rien;
    if (_voulue == false) {
      // Jamais rallumee sans geste : la personne l'a eteinte.
      _coupeeAuto = false;
      _raison = null;
      return IssueCameraSobre.rien;
    }
    if (_captureArretee) {
      // Jamais de getUserMedia sans geste (invite sur Firefox et la PWA
      // iOS, micro retenu dans la file du SDK) : la personne la rallume.
      attendreGeste();
      return IssueCameraSobre.aRallumerParGeste;
    }
    // Sans camera (salle en train de se rouvrir) : la coupure est levee ici,
    // et la reprise rend la camera ([IssueCameraSobre.renduePlusTard]).
    if (camera == null || !reouverturePermise) {
      _coupeeAuto = false;
      _raison = null;
      return IssueCameraSobre.renduePlusTard;
    }
    // La coupure est levee AVANT la reprise, et pour de bon : une reprise qui
    // echoue n'est jamais retentee au changement de scene suivant ; la personne
    // rallume d'un geste.
    _coupeeAuto = false;
    _raison = null;
    _erreurReprise = null;
    try {
      await camera.reprendre();
    } catch (e) {
      _erreurReprise = e;
      return IssueCameraSobre.echouee;
    }
    return IssueCameraSobre.rendue;
  }

  /// Une camera que le moteur allait rouvrir (fin d'un repli, fin de
  /// l'« audio seul ») alors qu'une coupure tient : elle reste fermee, et ce
  /// pilote la rendra quand la coupure finira. Rend vrai si la camera peut
  /// etre rouverte maintenant.
  bool rouvertureVoulue({
    required String roleLocal,
    required bool partage,
    required bool horsEcran,
  }) {
    final RaisonCoupureCamera? raison = coupureCamera(
      roleLocal: roleLocal,
      partage: partage,
      horsEcran: horsEcran,
      rallumeeParGeste: _rallumeePendantPartage,
    );
    if (raison == null) return true;
    _coupeeAuto = true;
    _raison = raison;
    return false;
  }

  /// La coupure automatique dure depuis [AppDelais.coupureSansArretMax] :
  /// la capture s'arrete (voyant eteint), l'image reste non envoyee. Rend
  /// vrai si la capture a ete arretee ; rien sans coupure automatique en
  /// cours (la personne a rallume, ou la coupure a pris fin).
  ///
  /// Aussi apres une coupure levee sans reprise
  /// ([IssueCameraSobre.renduePlusTard], repli du reseau) : une image non
  /// envoyee depuis 2 minutes n'a plus de capture ouverte.
  Future<bool> arreterCaptureLongue(CameraLocale? camera) async {
    if (camera == null || camera.allumee || gesteEnCours) return false;
    await camera.arreterCapture();
    if (camera.allumee || gesteEnCours) return false;
    _captureArretee = true;
    return true;
  }

  /// Le geste de la personne sur sa camera : il fait foi. Allumer pendant
  /// un partage la garde allumee jusqu'a la fin de ce partage.
  void geste({required bool allumee, required bool partage}) {
    _gestes++;
    _voulue = allumee;
    _coupeeAuto = false;
    _raison = null;
    _captureArretee = false;
    _aRallumer = false;
    _rallumeePendantPartage = allumee && partage;
  }

  /// Le debut d'un geste dont l'appel au SDK peut attendre ([geste], puis
  /// [finirGeste] dans un `finally`).
  void commencerGeste({required bool allumee, required bool partage}) {
    geste(allumee: allumee, partage: partage);
    _gestesEnCours++;
  }

  /// La fin d'un geste commence par [commencerGeste].
  void finirGeste() {
    if (_gestesEnCours > 0) _gestesEnCours--;
  }

  /// Oublie tout (sortie de la salle).
  void remettre() {
    _coupeeAuto = false;
    _rallumeePendantPartage = false;
    _raison = null;
    _voulue = null;
    _gestesEnCours = 0;
    _captureArretee = false;
    _aRallumer = false;
  }

  /// L'etat voulu par la personne : `false` si elle a eteint sa camera.
  bool? get voulue => _voulue;
}

/// Le rendu video de chaque identite, garde tant que sa piste ne change pas :
/// un rendu recree a chaque dessin relance l'initialisation du lecteur natif
/// (source et ecouteur reposes) ; pendant un changement de theme, une douzaine
/// de fois de suite.
///
/// [rendu] rend LE MEME widget pour la meme piste (comparee par identite), et
/// un neuf ([creer]) quand la piste change.
class CacheRendus<P extends Object> {
  final Map<String, ({P piste, Widget rendu})> _rendus =
      <String, ({P piste, Widget rendu})>{};

  /// Le rendu de [piste] pour [identite].
  Widget rendu(String identite, P piste, Widget Function() creer) {
    final ({P piste, Widget rendu})? garde = _rendus[identite];
    if (garde != null && identical(garde.piste, piste)) return garde.rendu;
    final Widget neuf = creer();
    _rendus[identite] = (piste: piste, rendu: neuf);
    return neuf;
  }

  /// Oublie le rendu de [identite] (participant parti, plus de piste).
  void oublier(String identite) => _rendus.remove(identite);

  /// Oublie tout (sortie de la salle).
  void vider() => _rendus.clear();

  /// Le nombre de rendus gardes.
  int get taille => _rendus.length;
}
