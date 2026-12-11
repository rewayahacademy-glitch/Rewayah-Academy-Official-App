import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';

AccesSalle _acces(String role, {bool camera = false}) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: camera,
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.utc(2026, 10, 24, 20),
);

void main() {
  // Decision du directeur du 25/10/2026 (audit reseau, lot salle 3
  // section 7), revue le 26/10/2026 apres la mesure LiveKit du test K4
  // (relais TURN des deux cotes), puis VIDEO-SOBRE (directeur, 03/12/2026 :
  // « autour de 500 ») : capture 540p, deux couches basses pour les liens
  // faibles ; adaptiveStream pour tous, dynacast, parole inchangee.
  test('540p, couches 180p et 360p, 600 kbit/s, 24 i/s, parole', () {
    final lk.RoomOptions o = optionsSalle();
    expect(o.adaptiveStream, isTrue, reason: 'pour tous les roles');
    expect(o.dynacast, isTrue);
    final lk.VideoParameters capture = o.defaultCameraCaptureOptions.params;
    expect(capture.dimensions.width, 960);
    expect(capture.dimensions.height, 540);
    expect(capture.encoding?.maxBitrate, 600000);
    expect(capture.encoding?.maxFramerate, 24);
    final lk.VideoPublishOptions v = o.defaultVideoPublishOptions;
    expect(v.simulcast, isTrue);
    expect(v.videoSimulcastLayers, <lk.VideoParameters>[
      lk.VideoParametersPresets.h180_169,
      lk.VideoParametersPresets.h360_169,
    ]);
    expect(v.videoEncoding?.maxBitrate, 600000);
    expect(v.videoEncoding?.maxFramerate, 24);
    expect(
      v.degradationPreference,
      lk.DegradationPreference.maintainResolution,
    );
    final lk.AudioPublishOptions a = o.defaultAudioPublishOptions;
    // Voix, revue le 11/11/2026 (cahier de la salle §5) : 32 kbit/s, la
    // voix avant la video, plus de DTX, redondance reellement active.
    expect(a.encoding?.maxBitrate, 32000);
    expect(a.encoding?.bitratePriority, lk.Priority.high);
    expect(a.dtx, isFalse);
    // livekit_client 2.12.0 inverse ce drapeau : `false` ACTIVE la
    // redondance (voir `redPourLeSdk`, mesure du 11/11/2026).
    expect(a.red, redPourLeSdk);
    expect(redPourLeSdk, isFalse);
  });

  test('lot salle 3 (25/10/2026) : camera fermee a l entree, tous roles', () {
    // Le directeur : la camera d'un compte enfant s'allumait seule (D14,
    // retire). Elle est fermee comme le micro, meme quand le jeton permet
    // l'image ; un appui volontaire l'allume.
    for (final String role in <String>[
      'student',
      'teacher',
      'guardian_observer',
      'controller',
      'admin',
    ]) {
      for (final bool camera in <bool>[true, false]) {
        expect(
          cameraAllumeeALEntree(_acces(role, camera: camera)),
          isFalse,
          reason: '$role, image permise : $camera',
        );
      }
    }
  });

  test('le micro ne s ouvre que par un geste : aucun appel force', () {
    // Le seul appel au micro est celui du geste (`reglerMicro`), qui recoit
    // l'etat voulu ; rien n'ouvre le micro a la connexion. La reprise apres
    // une veille (ECRAN-EVEILLE, 11/11/2026) passe par ce meme `reglerMicro`,
    // et seulement pour un micro que la personne avait ouvert
    // (`mediasARestaurer`, test/core/video/ecran_eveille_test.dart).
    final String source = File('lib/core/video/livekit_session_provider.dart')
        .readAsStringSync();
    expect(source.contains('setMicrophoneEnabled(true)'), isFalse);
    expect(RegExp(r'setMicrophoneEnabled\(').allMatches(source), hasLength(1));
  });
}
