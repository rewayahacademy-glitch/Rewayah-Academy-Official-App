// Dans Safari, un jeu qui garde « playback » fait refuser le micro de la salle
// (WebKit, `MediaDevices::getUserMedia`). Ici une session simulee : elle doit
// etre « auto » AVANT chaque demande de micro, et le rester tant qu'il sert.
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/son_du_jeu/session_son.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../../support/fausse_salle_livekit.dart';

class _Safari implements SessionDeLAppareil {
  @override
  String type = 'auto';

  @override
  bool microPris = false;
}

void main() {
  late _Safari safari;
  late SessionSon avant;

  setUp(() {
    avant = SessionSon.laSeule;
    SessionSon.laSeule = SessionSon(safari = _Safari());
  });
  tearDown(() => SessionSon.laSeule = avant);

  test('un jeu prend la session, sa sortie la rend', () {
    SessionSon.laSeule.jouer();
    expect(safari.type, 'playback');
    SessionSon.laSeule.rendre();
    expect(safari.type, 'auto');
  });

  test('deux qui ont besoin du micro : il sert jusqu au dernier', () {
    final Object salle = Object();
    final Object essai = Object();
    SessionSon.laSeule
      ..prendreMicro(essai)
      ..prendreMicro(salle)
      ..laisserMicro(essai)
      ..jouer();
    expect(safari.type, 'auto');
    expect(safari.microPris, isTrue);
    SessionSon.laSeule
      ..laisserMicro(salle)
      ..jouer();
    expect(safari.type, 'playback');
    expect(safari.microPris, isFalse);
  });

  testWidgets('l essai du materiel apres un jeu : « auto » avant '
      'getUserMedia, et rendu quand le micro manque', (
    WidgetTester tester,
  ) async {
    const MethodChannel webrtc = MethodChannel('FlutterWebRTC.Method');
    final List<String> types = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(webrtc, (
      MethodCall appel,
    ) async {
      if (appel.method == 'getUserMedia') {
        types.add(safari.type);
        // Pendant la demande, un toucher sur un jeu ne reprend pas le son.
        SessionSon.laSeule.jouer();
        types.add(safari.type);
        throw PlatformException(code: 'NotFoundError');
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        webrtc,
        null,
      ),
    );
    SessionSon.laSeule.jouer();
    await tester.runAsync(
      () => expectLater(
        const EssaiMaterielLiveKit().ouvrir(),
        throwsA(isA<EssaiImpossible>()),
      ),
    );
    expect(types, <String>['auto', 'auto']);
    expect(safari.microPris, isFalse);
  });

  testWidgets('la salle apres un jeu : « auto » avant la demande du micro, '
      'jusqu a la sortie', (WidgetTester tester) async {
    final BancMoteur banc = BancMoteur();
    SessionSon.laSeule.jouer();
    unawaited(banc.moteur.rejoindre(accesBanc()));
    await laisserFaire(tester);
    expect(banc.moteur.etatCourant, EtatSalle.connecte);
    expect(safari.microPris, isTrue);
    final List<String> types = <String>[];
    banc.salle.moi.surDemandeDeMicro = () => types.add(safari.type);
    SessionSon.laSeule.jouer();
    unawaited(banc.moteur.reglerMicro(actif: true));
    await laisserFaire(tester);
    expect(types, <String>['auto']);
    unawaited(banc.moteur.liberer());
    await laisserFaire(tester);
    for (final FausseSalle salle in banc.salles) {
      unawaited(salle.dispose());
    }
    await laisserFaire(tester);
    expect(safari.microPris, isFalse);
  });

  test('les pages servies lisent si le micro est pris', () {
    for (final String page in <String>[
      'coran',
      'ablutions',
      'priere',
      'lettres',
    ]) {
      final String html = File('web/supports/$page.html').readAsStringSync();
      expect(html, contains('rewayahMicroPris'), reason: page);
    }
  });
}
