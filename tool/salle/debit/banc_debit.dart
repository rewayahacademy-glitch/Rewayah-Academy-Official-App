// ignore_for_file: invalid_use_of_visible_for_testing_member, depend_on_referenced_packages
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:rewayah_academy/core/observabilite/supervision.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';

void dire(String s) => debugPrint('BANC $s');

Future<void> main() async {
  try {
    await banc();
  } catch (e, s) {
    dire('DEMARRAGE $e $s');
  }
}

Future<void> banc() async {
  WidgetsFlutterBinding.ensureInitialized();
  final Map<String, String> q = Uri.base.queryParameters;
  Logger.root.level = Level.FINE;
  Logger.root.onRecord.listen(
    (LogRecord r) => debugPrint('[${r.level.name}] ${r.message}'),
  );
  Supervision.temoin = (String s, String? c, String m, Map<String, Object?> d) {
    dire('$m $d');
  };
  runApp(const MaterialApp(home: Scaffold(body: Text('banc'))));
  final LiveKitSessionProvider v = LiveKitSessionProvider();
  v.etats.listen((EtatSalle e) => dire('etat ${e.name}'));
  v.qualite.listen((QualiteLien l) => dire('qualite ${l.name}'));
  AccesSalle acces() => AccesSalle(
    urlServeur: q['url']!,
    jeton: q['jeton']!,
    nomSalle: 'banc',
    fournisseur: FournisseurVideo.values.last,
    role: q['role']!,
    capacites: const CapacitesSalle(
      peutPublier: true,
      peutPublierVideo: true,
      peutPublierDonnees: true,
      peutRecevoir: true,
      invisible: false,
      peutModerer: false,
    ),
    expireLe: DateTime.now().add(const Duration(hours: 1)),
  );
  Future<void> essai(String quoi, Future<void> Function() f) async {
    final DateTime t = DateTime.now();
    try {
      await f();
      dire('$quoi ok ${DateTime.now().difference(t).inMilliseconds} ms');
    } catch (e) {
      dire('$quoi ECHEC ${DateTime.now().difference(t).inMilliseconds} ms $e');
    }
  }

  globalContext['entrer'] = (() {
    unawaited(essai('entrer', () => v.rejoindre(acces())));
  }).toJS;
  globalContext['quitter'] = (() {
    unawaited(essai('quitter', v.quitter));
  }).toJS;
  globalContext['micro'] = ((JSBoolean b) {
    unawaited(essai('micro', () => v.reglerMicro(actif: b.toDart)));
  }).toJS;
  globalContext['camera'] = ((JSBoolean b) {
    unawaited(essai('camera', () => v.reglerCamera(actif: b.toDart)));
  }).toJS;
  globalContext['pret'] = true.toJS;
}
