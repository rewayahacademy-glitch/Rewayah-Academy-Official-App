// L'essai de la camera et du micro dans l'avant-salle, de T-20 a T-5, SANS
// aucune connexion a LiveKit.
//
// « Les 20 minutes avant, on ne permet pas de rentrer dans la classe, mais tu
// dois permettre aux utilisateurs de tester leur camera et leur micro. »
//
// Tout se passe sur l'appareil : les pistes sont ouvertes par le SDK
// (`LocalVideoTrack.createCameraTrack`, `LocalAudioTrack.create`), jamais
// publiees, et aucune salle n'est jointe. Le niveau du micro vient de
// l'analyseur local du SDK (`createVisualizer`). Rien ne part sur le reseau,
// donc rien n'est facture.
//
// Le pre-vol existant (`lib/core/video/pre_vol.dart`) ne fait qu'enumerer les
// appareils sans les ouvrir ; il reste la seule verification avant le jeton. Ce
// fichier ne le remplace pas : il ajoute ce que le pre-vol ne fait pas (voir
// son image, voir sa voix bouger, choisir un appareil).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../core/observabilite/journal_dev.dart';
import '../../core/son_du_jeu/session_son.dart';

/// Un appareil que l'on peut choisir.
@immutable
class AppareilEssai {
  /// Cree un appareil.
  const AppareilEssai({
    required this.id,
    required this.libelle,
    required this.camera,
  });

  /// L'identifiant de l'appareil chez le navigateur ou le systeme.
  final String id;

  /// Son nom, tel que le systeme le donne (peut etre vide avant l'accord).
  final String libelle;

  /// Vrai pour une camera, faux pour un micro.
  final bool camera;
}

/// Pourquoi l'essai n'a pas pu s'ouvrir.
enum EchecEssai {
  /// Le navigateur ou le systeme refuse l'acces (la cause la plus frequente,
  /// et la seule qui se repare ici).
  refus,

  /// Aucun micro n'a pu s'ouvrir.
  aucunMicro,
}

/// L'essai n'a pas pu s'ouvrir, et pourquoi.
class EssaiImpossible implements Exception {
  /// Cree l'echec.
  const EssaiImpossible(this.cause);

  /// La cause.
  final EchecEssai cause;

  @override
  String toString() => 'EssaiImpossible($cause)';
}

/// L'essai ouvert : l'image de la camera, et le niveau du micro.
abstract interface class PistesEssai {
  /// L'apercu de la camera, ou `null` si aucune camera n'a pu s'ouvrir (la
  /// camera n'est jamais exigee : un cours de Coran se suit a la voix).
  Widget? apercu();

  /// Le niveau du micro, de 0 a 1, plusieurs fois par seconde.
  ValueListenable<double> get niveau;

  /// La camera ouverte, ou `null`.
  String? get cameraId;

  /// Le micro ouvert, ou `null`.
  String? get microId;

  /// Vrai quand le navigateur a refuse la camera alors que le micro est accorde
  /// : le refus se nomme et se repare dans les reglages du site, ce n'est pas «
  /// aucune camera ».
  bool get cameraRefusee;

  /// Ferme les pistes : la camera s'eteint, le micro se libere.
  Future<void> fermer();
}

/// Les deux interrupteurs de l'essai.
///
/// Des pistes qui les offrent implementent aussi cette interface : l'ecran ne
/// propose les interrupteurs qu'a elles. Fermer la camera l'ETEINT (le voyant
/// de l'appareil s'eteint) ; couper le micro le rend muet, la barre retombe a
/// 0.
abstract interface class PistesReglables {
  /// Vrai quand la personne a ferme sa camera ici.
  bool get cameraCoupee;

  /// Vrai quand la personne a coupe son micro ici.
  bool get microCoupe;

  /// Ferme ([actif] faux) ou rouvre la camera. La camera n'est jamais exigee :
  /// un echec a la reouverture laisse la camera fermee.
  Future<void> reglerCamera({required bool actif});

  /// Coupe ou rend le micro.
  Future<void> reglerMicro({required bool actif});
}

/// Le son d'essai du haut-parleur (« Ecouter un son »).
///
/// Un bip court et doux, joue par l'appareil sur sa sortie par defaut : rien ne
/// part sur le reseau. La sortie ne se CHOISIT pas ici.
abstract interface class SonDeTest {
  /// Joue le son. Leve si l'appareil ne peut pas le jouer.
  Future<void> jouer();
}

/// Le son d'essai reel : une note de 440 Hz de 0,6 s, ecrite en memoire
/// (aucun fichier a livrer), jouee par `just_audio`.
class SonDeTestReel implements SonDeTest {
  /// Cree le son.
  SonDeTestReel();

  ja.AudioPlayer? _lecteur;

  /// Les octets d'un fichier WAV mono 16 bits, 22 050 Hz, [secondes] de sinus
  /// a [frequence], enveloppe douce (jamais un claquement).
  static Uint8List note({double frequence = 440, double secondes = 0.6}) {
    const int cadence = 22050;
    final int n = (cadence * secondes).round();
    final ByteData d = ByteData(44 + n * 2);
    void texte(int o, String s) {
      for (int i = 0; i < s.length; i++) {
        d.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    texte(0, 'RIFF');
    d.setUint32(4, 36 + n * 2, Endian.little);
    texte(8, 'WAVE');
    texte(12, 'fmt ');
    d.setUint32(16, 16, Endian.little);
    d.setUint16(20, 1, Endian.little);
    d.setUint16(22, 1, Endian.little);
    d.setUint32(24, cadence, Endian.little);
    d.setUint32(28, cadence * 2, Endian.little);
    d.setUint16(32, 2, Endian.little);
    d.setUint16(34, 16, Endian.little);
    texte(36, 'data');
    d.setUint32(40, n * 2, Endian.little);
    for (int i = 0; i < n; i++) {
      // Montee et descente en sinus : aucun claquement au debut ni a la fin.
      final double enveloppe = math.sin(math.pi * i / n);
      final double v =
          math.sin(2 * math.pi * frequence * i / cadence) * enveloppe * 0.35;
      d.setInt16(44 + i * 2, (v * 32767).round(), Endian.little);
    }
    return d.buffer.asUint8List();
  }

  @override
  Future<void> jouer() async {
    final ja.AudioPlayer lecteur = _lecteur ??= ja.AudioPlayer();
    await lecteur.setAudioSource(_SourceNote(note()));
    await lecteur.seek(Duration.zero);
    unawaited(lecteur.play());
  }

  /// Rend le lecteur quand l'ecran s'en va.
  Future<void> liberer() async {
    final ja.AudioPlayer? lecteur = _lecteur;
    _lecteur = null;
    await lecteur?.dispose();
  }
}

// ignore: experimental_member_use
class _SourceNote extends ja.StreamAudioSource {
  _SourceNote(this._octets);

  final Uint8List _octets;

  @override
  // ignore: experimental_member_use
  Future<ja.StreamAudioResponse> request([int? start, int? end]) async {
    final int debut = start ?? 0;
    final int fin = end ?? _octets.length;
    // ignore: experimental_member_use
    return ja.StreamAudioResponse(
      sourceLength: _octets.length,
      contentLength: fin - debut,
      offset: debut,
      stream: Stream<List<int>>.value(_octets.sublist(debut, fin)),
      contentType: 'audio/wav',
    );
  }
}

/// Le son d'essai ; les tests et la demonstration le remplacent.
final Provider<SonDeTest> sonDeTestProvider = Provider<SonDeTest>((Ref ref) {
  final SonDeTestReel son = SonDeTestReel();
  ref.onDispose(() => unawaited(son.liberer()));
  return son;
});

/// L'essai de la camera et du micro.
abstract interface class EssaiMateriel {
  /// Les cameras et les micros de l'appareil.
  Future<List<AppareilEssai>> appareils();

  /// Ouvre le micro (exige) et la camera (si possible). Leve
  /// [EssaiImpossible].
  Future<PistesEssai> ouvrir({String? cameraId, String? microId});
}

/// Demarre [piste] ; si [demarrer] echoue, [liberer] l'arrete et la libere
/// avant de relancer l'erreur : une piste creee ne reste jamais ouverte. Un
/// echec de la liberation elle-meme est journalise, l'erreur d'origine est
/// relancee.
Future<T> demarrerOuLiberer<T>(
  T piste, {
  required Future<void> Function() demarrer,
  required Future<void> Function() liberer,
}) async {
  try {
    await demarrer();
    return piste;
  } catch (_) {
    try {
      await liberer();
    } catch (e) {
      journalDev('essai : liberation de la piste : $e');
    }
    rethrow;
  }
}

/// Sur un telephone ou une tablette, le navigateur n'enumere souvent qu'une
/// camera (Safari iOS) ; le cote est alors un identifiant virtuel, accepte
/// partout ou un `cameraId` l'est.
const String cameraAvantId = 'position:avant';

/// Voir [cameraAvantId].
const String cameraArriereId = 'position:arriere';

/// Les options de capture pour un identifiant d'appareil ou de cote.
lk.CameraCaptureOptions optionsCameraEssai(String? id) => switch (id) {
  cameraAvantId => const lk.CameraCaptureOptions(
    cameraPosition: lk.CameraPosition.front,
  ),
  cameraArriereId => const lk.CameraCaptureOptions(
    cameraPosition: lk.CameraPosition.back,
  ),
  _ => lk.CameraCaptureOptions(deviceId: id),
};

/// L'essai reel, par le SDK, sans salle.
class EssaiMaterielLiveKit implements EssaiMateriel {
  /// Cree l'essai.
  const EssaiMaterielLiveKit();

  @override
  Future<List<AppareilEssai>> appareils() async {
    final List<lk.MediaDevice> liste = await lk.Hardware.instance
        .enumerateDevices();
    return <AppareilEssai>[
      for (final lk.MediaDevice d in liste)
        if (d.kind == 'videoinput' || d.kind == 'audioinput')
          AppareilEssai(
            id: d.deviceId,
            libelle: d.label,
            camera: d.kind == 'videoinput',
          ),
    ];
  }

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async {
    final lk.LocalAudioTrack audio;
    final Object micro = Object();
    SessionSon.laSeule.prendreMicro(micro);
    try {
      final lk.LocalAudioTrack creee = await lk.LocalAudioTrack.create(
        lk.AudioCaptureOptions(deviceId: microId),
      );
      // Sur Android et iOS (livekit 2.12.0), une piste creee hors salle ne
      // capte qu'apres `start()` (a prouver sur un vrai telephone). Un echec de
      // `start()` arrete et libere la piste : le micro ne reste jamais ouvert.
      audio = await demarrerOuLiberer(
        creee,
        demarrer: creee.start,
        liberer: () async {
          await creee.stop();
          await creee.dispose();
        },
      );
    } catch (e) {
      SessionSon.laSeule.laisserMicro(micro);
      journalDev('essai : micro impossible : $e');
      throw EssaiImpossible(
        _estUnRefus(e) ? EchecEssai.refus : EchecEssai.aucunMicro,
      );
    }
    lk.LocalVideoTrack? video;
    bool cameraRefusee = false;
    try {
      final lk.LocalVideoTrack creee = await lk
          .LocalVideoTrack.createCameraTrack(optionsCameraEssai(cameraId));
      video = await demarrerOuLiberer(
        creee,
        demarrer: creee.start,
        liberer: () async {
          await creee.stop();
          await creee.dispose();
        },
      );
    } catch (e) {
      // La camera n'est jamais exigee : l'essai continue a la voix.
      journalDev('essai : camera impossible : $e');
      cameraRefusee = _estUnRefus(e);
    }
    final _PistesLiveKit pistes = _PistesLiveKit(
      audio,
      video,
      micro: micro,
      // L'appareil reellement ouvert : celui demande, sinon celui que le
      // navigateur a choisi (pour dire son nom a la personne).
      cameraId: cameraId ?? _idDe(video),
      microId: microId ?? _idDe(audio),
      cameraRefusee: cameraRefusee,
    );
    await pistes.ecouter();
    return pistes;
  }

  /// L'identifiant de l'appareil que la piste a ouvert, ou `null` (jamais une
  /// erreur : le nom de l'appareil est un confort, pas une exigence).
  static String? _idDe(lk.LocalTrack? piste) {
    try {
      final Object? id = piste?.mediaStreamTrack.getSettings()['deviceId'];
      return id is String && id.isNotEmpty ? id : null;
    } catch (_) {
      return null;
    }
  }

  static bool _estUnRefus(Object e) {
    final String texte = e.toString().toLowerCase();
    return texte.contains('notallowed') ||
        texte.contains('permission') ||
        texte.contains('denied');
  }
}

class _PistesLiveKit implements PistesEssai, PistesReglables {
  _PistesLiveKit(
    this._audio,
    this._video, {
    required this.micro,
    this.cameraId,
    this.microId,
    this.cameraRefusee = false,
  });

  /// Ce qui tient la session du son, jusqu'a [fermer].
  final Object micro;

  final lk.LocalAudioTrack _audio;
  lk.LocalVideoTrack? _video;
  bool _cameraCoupee = false;
  bool _microCoupe = false;
  lk.AudioVisualizer? _visualiseur;
  lk.EventsListener<lk.AudioVisualizerEvent>? _ecoute;
  final ValueNotifier<double> _niveau = ValueNotifier<double>(0);

  @override
  final String? cameraId;

  @override
  final String? microId;

  @override
  bool cameraRefusee;

  @override
  bool get cameraCoupee => _cameraCoupee;

  @override
  bool get microCoupe => _microCoupe;

  @override
  Future<void> reglerCamera({required bool actif}) async {
    if (!actif) {
      if (_cameraCoupee) return;
      final lk.LocalVideoTrack? v = _video;
      _video = null;
      _cameraCoupee = true;
      await v?.stop();
      await v?.dispose();
      return;
    }
    if (!_cameraCoupee) return;
    try {
      final lk.LocalVideoTrack creee = await lk
          .LocalVideoTrack.createCameraTrack(optionsCameraEssai(cameraId));
      _video = await demarrerOuLiberer(
        creee,
        demarrer: creee.start,
        liberer: () async {
          await creee.stop();
          await creee.dispose();
        },
      );
      _cameraCoupee = false;
      cameraRefusee = false;
    } catch (e) {
      // La camera ne se rouvre pas : elle reste fermee, et la phrase le dit.
      journalDev('essai : camera non rouverte : $e');
      cameraRefusee = EssaiMaterielLiveKit._estUnRefus(e);
    }
  }

  @override
  Future<void> reglerMicro({required bool actif}) async {
    _microCoupe = !actif;
    // `stopOnMute: false` : la piste reste ouverte (aucune nouvelle demande
    // d'acces), seule la capture est suspendue.
    if (actif) {
      await _audio.unmute(stopOnMute: false);
    } else {
      await _audio.mute(stopOnMute: false);
      _niveau.value = 0;
    }
  }

  Future<void> ecouter() async {
    try {
      final lk.AudioVisualizer v = lk.createVisualizer(
        _audio,
        options: const lk.AudioVisualizerOptions(
          centeredBands: false,
          barCount: 5,
        ),
      );
      _visualiseur = v;
      _ecoute = v.createListener()
        ..on<lk.AudioVisualizerEvent>((lk.AudioVisualizerEvent e) {
          double haut = 0;
          for (final Object? b in e.event) {
            if (b is num) haut = math.max(haut, b.toDouble());
          }
          _niveau.value = haut.clamp(0, 1);
        });
      await v.start();
    } catch (e) {
      // Sans analyseur (plateforme qui ne le permet pas), l'apercu reste ;
      // la barre ne bouge pas, et la phrase sous la barre le dit.
      journalDev('essai : niveau du micro illisible : $e');
    }
  }

  @override
  Widget? apercu() {
    final lk.LocalVideoTrack? video = _video;
    if (video == null) return null;
    return lk.VideoTrackRenderer(
      video,
      fit: lk.VideoViewFit.cover,
      mirrorMode: lk.VideoViewMirrorMode.mirror,
    );
  }

  @override
  ValueListenable<double> get niveau => _niveau;

  @override
  Future<void> fermer() async {
    // La camera et le micro d'abord : la fermeture de l'analyseur peut rester
    // sans reponse sur iPhone, et ils resteraient pris pendant l'entree.
    try {
      await _audio.stop();
    } finally {
      SessionSon.laSeule.laisserMicro(micro);
    }
    await _video?.stop();
    try {
      await _visualiseur?.stop();
      await _ecoute?.dispose();
      await _visualiseur?.dispose();
    } catch (e) {
      journalDev('essai : fermeture de l analyseur : $e');
    }
    await _audio.dispose();
    await _video?.dispose();
    _niveau.dispose();
  }
}

/// L'essai du materiel ; les tests et la demonstration le remplacent.
final Provider<EssaiMateriel> essaiMaterielProvider = Provider<EssaiMateriel>(
  (Ref ref) => const EssaiMaterielLiveKit(),
);
