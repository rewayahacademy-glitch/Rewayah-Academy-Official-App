// C1-FENETRE (directeur, 03/12/2026) : l'essai de la camera et du micro dans
// l'avant-salle, de T-20 a T-5, SANS aucune connexion a LiveKit.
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
// appareils sans les ouvrir ; il reste la seule verification avant le jeton.
// Ce fichier ne le remplace pas : il ajoute ce que le pre-vol ne fait pas
// (voir son image, voir sa voix bouger, choisir un appareil).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../../core/observabilite/journal_dev.dart';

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

  /// Vrai quand le navigateur a refuse la camera alors que le micro est
  /// accorde (revue du 04/12/2026, point 4) : le refus se nomme et se repare
  /// dans les reglages du site, ce n'est pas « aucune camera ».
  bool get cameraRefusee;

  /// Ferme les pistes : la camera s'eteint, le micro se libere.
  Future<void> fermer();
}

/// L'essai de la camera et du micro.
abstract interface class EssaiMateriel {
  /// Les cameras et les micros de l'appareil.
  Future<List<AppareilEssai>> appareils();

  /// Ouvre le micro (exige) et la camera (si possible). Leve
  /// [EssaiImpossible].
  Future<PistesEssai> ouvrir({String? cameraId, String? microId});
}

/// Demarre [piste] ; si [demarrer] echoue, [liberer] l'arrete et la libere
/// avant de relancer l'erreur : une piste creee ne reste jamais ouverte
/// (C1-FENETRE, revue adverse du 03/12/2026, point 6). Un echec de la
/// liberation elle-meme est journalise, l'erreur d'origine est relancee.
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
    try {
      final lk.LocalAudioTrack creee = await lk.LocalAudioTrack.create(
        lk.AudioCaptureOptions(deviceId: microId),
      );
      // Sur Android et iOS (livekit 2.12.0), une piste creee hors salle ne
      // capte qu'apres `start()` (a prouver sur un vrai telephone). Un echec
      // de `start()` arrete et libere la piste : le micro ne reste jamais
      // ouvert (revue adverse, 03/12/2026, point 6).
      audio = await demarrerOuLiberer(
        creee,
        demarrer: creee.start,
        liberer: () async {
          await creee.stop();
          await creee.dispose();
        },
      );
    } catch (e) {
      journalDev('essai : micro impossible : $e');
      throw EssaiImpossible(
        _estUnRefus(e) ? EchecEssai.refus : EchecEssai.aucunMicro,
      );
    }
    lk.LocalVideoTrack? video;
    bool cameraRefusee = false;
    try {
      final lk.LocalVideoTrack creee =
          await lk.LocalVideoTrack.createCameraTrack(
            lk.CameraCaptureOptions(deviceId: cameraId),
          );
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
      cameraId: cameraId,
      microId: microId,
      cameraRefusee: cameraRefusee,
    );
    await pistes.ecouter();
    return pistes;
  }

  static bool _estUnRefus(Object e) {
    final String texte = e.toString().toLowerCase();
    return texte.contains('notallowed') ||
        texte.contains('permission') ||
        texte.contains('denied');
  }
}

class _PistesLiveKit implements PistesEssai {
  _PistesLiveKit(
    this._audio,
    this._video, {
    this.cameraId,
    this.microId,
    this.cameraRefusee = false,
  });

  final lk.LocalAudioTrack _audio;
  final lk.LocalVideoTrack? _video;
  lk.AudioVisualizer? _visualiseur;
  lk.EventsListener<lk.AudioVisualizerEvent>? _ecoute;
  final ValueNotifier<double> _niveau = ValueNotifier<double>(0);

  @override
  final String? cameraId;

  @override
  final String? microId;

  @override
  final bool cameraRefusee;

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
    try {
      await _visualiseur?.stop();
      await _ecoute?.dispose();
      await _visualiseur?.dispose();
    } catch (e) {
      journalDev('essai : fermeture de l analyseur : $e');
    }
    await _audio.stop();
    await _audio.dispose();
    await _video?.stop();
    await _video?.dispose();
    _niveau.dispose();
  }
}

/// L'essai du materiel ; les tests et la demonstration le remplacent.
final Provider<EssaiMateriel> essaiMaterielProvider = Provider<EssaiMateriel>(
  (Ref ref) => const EssaiMaterielLiveKit(),
);
