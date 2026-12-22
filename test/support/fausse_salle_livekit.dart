import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
// Le type des pistes du navigateur n'est pas reexporte par livekit_client.
// ignore: depend_on_referenced_packages
import 'package:webrtc_interface/webrtc_interface.dart' as rtc;

/// Un acces d'eleve, valable une heure.
AccesSalle accesBanc({String jeton = 'jeton.entree'}) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: jeton,
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: 'student',
  capacites: const CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: false,
    peutPublierDonnees: false,
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(hours: 1)),
);

/// Laisse le moteur aller au bout de ses attentes (quelques millisecondes).
/// Les desabonnements du SDK se terminent hors du temps simule : sans un vrai
/// tour de boucle, la fermeture d'une salle ne finit jamais dans un test.
Future<void> laisserFaire(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 1));
  }
}

/// Le vrai moteur sur de fausses salles : aucun reseau, aucun navigateur.
class BancMoteur {
  late final LiveKitSessionProvider moteur = LiveKitSessionProvider(
    creerSalle: () {
      // Le SDK arme ses propres minuteries a la construction : dans la zone
      // du test, elles passeraient pour des oublis du moteur.
      final FausseSalle neuve = Zone.root.run(() => FausseSalle(this));
      salles.add(neuve);
      return neuve;
    },
  );

  /// Les salles creees, dans l'ordre.
  final List<FausseSalle> salles = <FausseSalle>[];

  /// La derniere salle creee.
  FausseSalle get salle => salles.last;

  /// Les jetons presentes, dans l'ordre.
  final List<String> jetons = <String>[];

  /// Vrai : chaque connexion echoue, avec [erreurConnexion].
  bool connexionImpossible = false;

  /// L'erreur d'une connexion impossible.
  Object erreurConnexion = lk.ConnectException(
    'reseau',
    reason: lk.ConnectionErrorReason.InternalError,
  );

  /// Non nul : la connexion attend.
  Completer<void>? connexionEnAttente;
}

/// Une salle LiveKit sans serveur.
class FausseSalle extends lk.Room {
  FausseSalle(this._banc);

  final BancMoteur _banc;

  /// Le participant local.
  late final FauxMoi moi = FauxMoi(this);

  /// Non nul : la fermeture attend.
  Completer<void>? fermeture;

  int connexions = 0;

  /// Vrai des que la fermeture est demandee.
  bool fermee = false;

  @override
  lk.LocalParticipant? get localParticipant => moi;

  @override
  Future<void> connect(
    String url,
    String token, {
    lk.ConnectOptions? connectOptions,
    lk.RoomOptions? roomOptions,
    lk.FastConnectOptions? fastConnectOptions,
  }) async {
    connexions++;
    _banc.jetons.add(token);
    await _banc.connexionEnAttente?.future;
    if (_banc.connexionImpossible) {
      // ignore: only_throw_errors
      throw _banc.erreurConnexion;
    }
  }

  @override
  Future<void> disconnect() async {
    fermee = true;
    await fermeture?.future;
  }

  /// Publie un evenement comme le SDK : il n'offre pas d'autre porte.
  void emettre(lk.RoomEvent evenement) {
    // ignore: invalid_use_of_internal_member
    events.emit(evenement);
  }

  /// Le SDK abandonne la connexion.
  void tomber(lk.DisconnectReason raison) =>
      emettre(lk.RoomDisconnectedEvent(reason: raison));

  /// La piste du micro disparait, comme le SDK le publie.
  void perdreLeMicro() => unawaited(moi.removePublishedTrack('micro'));

  /// Le serveur change le droit de publier.
  void poserDroitDePublier(bool permis) {
    final lk.ParticipantPermissions avant = moi.permissions;
    moi.permissions = lk.ParticipantPermissions(
      canSubscribe: true,
      canPublish: permis,
    );
    emettre(
      lk.ParticipantPermissionsUpdatedEvent(
        participant: moi,
        permissions: moi.permissions,
        oldPermissions: avant,
      ),
    );
  }
}

/// Le participant local, reduit a ce que le moteur en lit.
class FauxMoi implements lk.LocalParticipant {
  FauxMoi(this._salle);

  final FausseSalle _salle;
  FaussePublication? _publication;

  /// Le nombre d'ouvertures reussies du micro.
  int ouvertures = 0;

  /// Les identifiants de micro demandes a chaque ouverture.
  final List<String?> microsDemandes = <String?>[];

  /// Non nul : l'ouverture du micro echoue avec cette phrase.
  Object? erreurMicro;

  /// Le micro absent : seule son ouverture echoue.
  String? microAbsent;

  /// Vrai quand le micro publie du son.
  bool get ouvert => isMicrophoneEnabled();

  /// La piste du navigateur en cours.
  FaussePisteNavigateur? get pisteNavigateur =>
      _publication?.track.mediaStreamTrack;

  @override
  lk.ParticipantPermissions permissions = const lk.ParticipantPermissions(
    canSubscribe: true,
    canPublish: true,
  );

  @override
  String get identity => 'moi';

  @override
  String get name => '';

  @override
  String? get metadata => '{"role":"student"}';

  @override
  bool get isSpeaking => false;

  @override
  lk.ConnectionQuality get connectionQuality => lk.ConnectionQuality.good;

  @override
  Map<String, lk.LocalTrackPublication<lk.LocalTrack>> get trackPublications =>
      <String, lk.LocalTrackPublication<lk.LocalTrack>>{
        if (_publication case final FaussePublication p) p.sid: p,
      };

  @override
  bool isMicrophoneEnabled() => !(_publication?.muted ?? true);

  @override
  bool isCameraEnabled() => false;

  @override
  lk.LocalTrackPublication<lk.LocalTrack>? getTrackPublicationBySource(
    lk.TrackSource source,
  ) => source == lk.TrackSource.microphone ? _publication : null;

  @override
  Future<lk.LocalTrackPublication<lk.LocalTrack>?> setMicrophoneEnabled(
    bool enabled, {
    lk.AudioCaptureOptions? audioCaptureOptions,
  }) async {
    final FaussePublication? deja = _publication;
    if (!enabled) {
      deja?.muted = true;
      return deja;
    }
    if (deja != null && !deja.muted) return deja;
    // Comme le SDK : une piste deja publiee se rouvre avec SES options.
    final lk.AudioCaptureOptions options = deja != null
        ? deja.track.currentOptions
        : audioCaptureOptions ?? const lk.AudioCaptureOptions();
    microsDemandes.add(options.deviceId);
    final Object? erreur = erreurMicro;
    if (erreur != null) {
      // ignore: only_throw_errors
      throw erreur;
    }
    if (microAbsent != null && options.deviceId == microAbsent) {
      // ignore: only_throw_errors
      throw 'Unable to getUserMedia: OverconstrainedError';
    }
    ouvertures++;
    if (deja != null) {
      // Une reouverture rend une piste neuve, sans suivi de sa fin.
      deja.track.mediaStreamTrack = FaussePisteNavigateur();
      deja.muted = false;
      return deja;
    }
    final FaussePisteNavigateur navigateur = FaussePisteNavigateur()
      ..onEnded = () => unawaited(removePublishedTrack('micro'));
    return _publication = FaussePublication(FaussePiste(navigateur, options));
  }

  @override
  Future<void> removePublishedTrack(
    String trackSid, {
    bool notify = true,
  }) async {
    final FaussePublication? retiree = _publication;
    if (retiree == null) return;
    _publication = null;
    _salle.emettre(
      lk.LocalTrackUnpublishedEvent(participant: this, publication: retiree),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// La publication du micro.
class FaussePublication
    implements lk.LocalTrackPublication<lk.LocalAudioTrack> {
  FaussePublication(this.track);

  @override
  final FaussePiste track;

  @override
  bool muted = false;

  @override
  String get sid => 'micro';

  @override
  lk.TrackSource get source => lk.TrackSource.microphone;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// La piste du micro.
class FaussePiste implements lk.LocalAudioTrack {
  FaussePiste(this.mediaStreamTrack, this.currentOptions);

  @override
  FaussePisteNavigateur mediaStreamTrack;

  @override
  lk.AudioCaptureOptions currentOptions;

  @override
  rtc.RTCRtpSender? get sender => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// La piste du navigateur.
class FaussePisteNavigateur implements rtc.MediaStreamTrack {
  @override
  void Function()? onEnded;

  @override
  bool? get muted => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
