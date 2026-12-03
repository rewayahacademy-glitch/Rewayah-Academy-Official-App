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
// (la capture s'arrete, plus rien ne part). L'ecran (`videoMontree`) la lit
// pour montrer l'avatar et le halo de la parole a la place de l'image.
// Cacher une video ne suffit pas : une piste recue est payee, vue ou non.
//
// Le son n'est jamais concerne : aucune fonction de ce fichier ne touche une
// piste de son ni le micro.

import 'dart:async';

import 'package:flutter/widgets.dart' show Widget;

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

  @override
  bool operator ==(Object other) =>
      other is SceneVideo &&
      other.partage == partage &&
      other.vignettesSeulement == vignettesSeulement &&
      other.paroleDonnee == paroleDonnee &&
      other.salleAffichee == salleAffichee;

  @override
  int get hashCode =>
      Object.hash(partage, vignettesSeulement, paroleDonnee, salleAffichee);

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

/// LA regle de reception : a quelle qualite la personne qui regarde (role
/// [roleLocal]) recoit-elle la video de [identite] (role [roleDistant]) ?
///
/// Dans l'ordre :
/// 1. [horsEcran] (application en arriere-plan, autre ecran) : aucune ;
/// 2. l'enseignant qui conduit : haute (sa camera, coupee pendant un
///    partage, ne publie que s'il l'a rallumee lui-meme) ;
/// 3. l'eleve qui a la parole ([parole] : recite ou main levee acceptee) :
///    haute, chez tous, support partage ou non (arbitrage du pilote du
///    03/12 : c'est la seule video d'eleve qui sert pendant ce temps) ;
/// 4. chez un eleve, un camarade : aucune (CAMARADES, 12/11/2026) ;
/// 5. support ou tableau a l'ecran ([vignettesSeulement]) : aucune ;
/// 6. quelqu'un d'autre a la parole : aucune (« seule la video de l'eleve
///    qui a la parole est recue ») ;
/// 7. sinon (l'enseignant, le tuteur, le controleur regardent la classe) :
///    basse.
///
/// [plafond] borne le resultat : « audio seul » ou lien perdu (aucune),
/// lien mediocre (basse).
QualiteVideoRecue qualiteVideoRecue({
  required String roleLocal,
  required String roleDistant,
  required String identite,
  required String? parole,
  bool vignettesSeulement = false,
  bool horsEcran = false,
  QualiteVideoRecue plafond = QualiteVideoRecue.haute,
}) {
  final QualiteVideoRecue decision;
  if (horsEcran) {
    decision = QualiteVideoRecue.aucune;
  } else if (roleDistant == roleQuiConduit) {
    decision = QualiteVideoRecue.haute;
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
}

/// LA regle de la camera locale : faut-il la couper maintenant, et pourquoi
/// (`null` : rien ne la coupe) ?
///
/// - hors de l'ecran : pour tous les roles ;
/// - un partage en cours : pour l'enseignant qui conduit, sauf s'il a
///   rallume sa camera lui-meme pendant ce partage ([rallumeeParGeste]).
///
/// L'eleve qui ne parle pas garde sa camera (arbitrage du 03/12) : ses
/// camarades ne la recoivent pas, et `dynacast` suspend les couches que
/// personne ne demande ; elle ne coute donc presque rien en envoi.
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
abstract interface class CameraLocale {
  /// Vrai quand la camera publie.
  bool get allumee;

  /// Allume ou coupe la camera (coupee : la capture s'arrete).
  Future<void> regler({required bool allumee});
}

/// Ce que [PiloteCameraSobre.appliquer] a fait.
enum IssueCameraSobre {
  /// Rien a faire.
  rien,

  /// La camera vient d'etre coupee d'elle-meme.
  coupee,

  /// La camera coupee d'elle-meme vient d'etre rendue.
  rendue,

  /// La coupure est finie, mais la camera ne peut pas etre rendue tout de
  /// suite (« audio seul », repli du reseau, droit retire) : le moteur la
  /// rendra a son heure. Aussi quand la coupure finit sans camera (salle
  /// en train de se rouvrir) : la reprise la rend.
  renduePlusTard,
}

/// Les applications de LA politique, une a une, et jamais pendant une
/// reconnexion (reprise du pilote, PR 804, 03/12/2026).
///
/// - [faire] met une tache dans la file : deux applications ne se croisent
///   jamais (camera coupee par l'une, rendue par l'autre) ;
/// - lien ferme ([lienOuvert] faux : reconnexion, salle en train de se
///   rouvrir), la tache ne touche ni la camera ni les abonnements : elle est
///   retenue, et [lienRouvert] applique tout ([appliquerTout]) au retour ;
/// - [auRetour] : au retour au premier plan, la voix d'abord, ensuite
///   seulement la video.
class CoordinationSobre {
  CoordinationSobre({
    required this.lienOuvert,
    required this.appliquerTout,
    this.journal,
  });

  /// Le journal de developpement (le type de l'erreur seul, jamais son
  /// texte).
  final void Function(String ligne)? journal;

  /// Vrai quand la salle est connectee ou retablie.
  final bool Function() lienOuvert;

  /// Toute la politique : la camera locale, puis les videos recues.
  final Future<void> Function() appliquerTout;

  /// Le temps maximal d'une application : une camera qui ne repond pas
  /// (permission redemandee, materiel bloque) ne fige jamais la file.
  static const Duration delaiMaxTache = Duration(seconds: 8);

  /// Le temps qu'une tache trop longue garde encore la file : une demande
  /// de permission (camera) peut attendre la personne. Au-dela, la file
  /// reprend, et l'etat voulu est relu a la fin reelle de la tache.
  static const Duration delaiPermission = Duration(seconds: 30);

  Future<void> _fin = Future<void>.value();
  bool _enAttente = false;

  /// Le numero de l'etat voulu : il change a chaque changement de scene ou
  /// d'etat du lien ([changement]).
  int _generation = 0;

  /// Les taches posees dans la file et pas encore commencees.
  int _enFile = 0;

  /// La scene ou l'etat du lien a change : l'etat voulu n'est plus le meme.
  void changement() => _generation++;

  /// Le nombre de reprises de la voix en cours (deux reconnexions peuvent
  /// se chevaucher) : seule la derniere qui finit applique.
  int _voixEnCours = 0;

  /// Vrai quand une application attend la reouverture du lien.
  bool get enAttente => _enAttente;

  /// Passe [tache] dans la file, ou la retient si le lien est ferme (ou la
  /// voix en train de reprendre) quand vient son tour. Une tache en echec
  /// ou trop longue ([delaiMaxTache]) est abandonnee ; la file continue.
  Future<void> faire(Future<void> Function() tache) {
    _enFile++;
    final Future<void> suite = _fin.then((_) async {
      _enFile--;
      final int generation = _generation;
      if (!lienOuvert() || _voixEnCours > 0) {
        _enAttente = true;
        return;
      }
      final Future<void> f = Future<void>.sync(tache);
      try {
        await f.timeout(delaiMaxTache);
      } on TimeoutException {
        // Le delai n'annule pas la tache (un getUserMedia continue) : la
        // file attend sa fin reelle, [delaiPermission] au plus, pour que
        // deux applications ne se croisent jamais. A sa fin reelle, l'etat
        // voulu n'est relu que s'il a change depuis son lancement et
        // qu'aucune tache n'attend deja de le faire : une camera qui echoue
        // toujours lentement (prise par une autre application) n'est pas
        // retentee en boucle.
        journal?.call('video sobre : tache longue');
        final Future<void> finReelle = f.catchError((Object _) {});
        unawaited(
          finReelle.whenComplete(() {
            if (_generation != generation && _enFile == 0) {
              unawaited(faire(appliquerTout));
            }
          }),
        );
        try {
          await finReelle.timeout(delaiPermission - delaiMaxTache);
        } on TimeoutException {
          journal?.call('video sobre : tache abandonnee');
        }
      } catch (e) {
        // Camera refusee, abonnement manque : la prochaine application
        // reessaie ; la voix n'en depend jamais.
        journal?.call('video sobre : echec ${e.runtimeType}');
      }
    });
    _fin = suite;
    return suite;
  }

  /// Le lien vient de s'ouvrir (connecte, retabli) : ce qui attendait est
  /// applique, en entier ; pendant la reprise de la voix, c'est elle qui
  /// l'appliquera a sa fin ([voixDAbord]).
  Future<void> lienRouvert() {
    if (!_enAttente || _voixEnCours > 0) return Future<void>.value();
    _enAttente = false;
    return faire(appliquerTout);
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
    await faire(appliquerTout);
  }

  /// Retour au premier plan : la voix d'abord ([voixDAbord]).
  Future<void> auRetour(Future<void> Function() reprendreVoix) =>
      voixDAbord(reprendreVoix);

  /// Sortie de la salle : rien n'attend plus.
  void remettre() => _enAttente = false;
}

/// Le pilote de la camera locale : il la coupe d'elle-meme quand
/// [coupureCamera] le demande, et la rend quand la raison disparait, mais
/// **seulement** si c'est lui qui l'avait coupee. Une camera fermee par la
/// personne reste fermee ; une camera rallumee par l'enseignant pendant un
/// partage reste allumee jusqu'a la fin de ce partage.
class PiloteCameraSobre {
  bool _coupeeAuto = false;
  bool _rallumeePendantPartage = false;
  RaisonCoupureCamera? _raison;

  /// Vrai quand la camera est fermee par ce pilote (et non par la
  /// personne) : c'est lui qui la rendra.
  bool get coupeeAuto => _coupeeAuto;

  /// Vrai quand l'enseignant a rallume sa camera pendant le partage en
  /// cours.
  bool get rallumeePendantPartage => _rallumeePendantPartage;

  /// La raison de la coupure en cours, a dire a l'ecran, ou `null`.
  RaisonCoupureCamera? get raison => _coupeeAuto ? _raison : null;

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
    final RaisonCoupureCamera? raison = coupureCamera(
      roleLocal: roleLocal,
      partage: partage,
      horsEcran: horsEcran,
      rallumeeParGeste: _rallumeePendantPartage,
    );
    if (raison != null) {
      if (camera != null && camera.allumee) {
        // Poser l'etat AVANT de couper : le moteur reconnait sa propre
        // coupure quand le SDK la lui annonce.
        _coupeeAuto = true;
        _raison = raison;
        await camera.regler(allumee: false);
        return IssueCameraSobre.coupee;
      }
      if (_coupeeAuto) _raison = raison;
      return IssueCameraSobre.rien;
    }
    if (!_coupeeAuto) return IssueCameraSobre.rien;
    // Sans camera (salle en train de se rouvrir) : la coupure est levee ici,
    // et la reprise rend la camera ([IssueCameraSobre.renduePlusTard]).
    if (camera == null || !reouverturePermise) {
      _coupeeAuto = false;
      _raison = null;
      return IssueCameraSobre.renduePlusTard;
    }
    // La coupure n'est levee qu'une fois la camera rouverte : un refus la
    // garde, et la prochaine application reessaie.
    await camera.regler(allumee: true);
    _coupeeAuto = false;
    _raison = null;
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

  /// Le geste de la personne sur sa camera : il fait foi. Allumer pendant
  /// un partage la garde allumee jusqu'a la fin de ce partage.
  void geste({required bool allumee, required bool partage}) {
    _coupeeAuto = false;
    _raison = null;
    _rallumeePendantPartage = allumee && partage;
  }

  /// Oublie tout (sortie de la salle).
  void remettre() {
    _coupeeAuto = false;
    _rallumeePendantPartage = false;
    _raison = null;
  }
}

/// Le rendu video de chaque identite, garde tant que sa piste ne change pas
/// (revue de la PR 806, 03/12/2026) : un rendu recree a chaque dessin
/// relance l'initialisation du lecteur natif (source et ecouteur reposes) ;
/// pendant un changement de theme, une douzaine de fois de suite.
///
/// [rendu] rend LE MEME widget pour la meme piste (comparee par identite),
/// et un neuf ([creer]) quand la piste change.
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
