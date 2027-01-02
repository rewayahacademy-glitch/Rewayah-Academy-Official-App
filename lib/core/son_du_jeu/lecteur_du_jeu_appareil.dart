import 'dart:async';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

import '../observabilite/journal_dev.dart';
import 'lecteur_du_jeu.dart';

/// Sur un telephone : `just_audio`, comme les messages vocaux.
LecteurDuJeu lecteurDeLAppareil() => _LecteurAppareil();

class _LecteurAppareil implements LecteurDuJeu {
  AudioPlayer? _lecteur;
  int _tour = 0;

  @override
  void reveiller() {}

  @override
  Future<void> preparer(Iterable<Uri> sons) => SonsCharges.preparer(sons);

  @override
  void assourdir({required bool muet}) {
    if (_lecteur case final AudioPlayer l) {
      unawaited(_sansBruit(l.setVolume(muet ? 0 : 1)));
    }
  }

  @override
  Future<FinDuSon> jouer(Uri son, {bool muet = false}) async {
    final int tour = ++_tour;
    try {
      final AudioPlayer l = _lecteur ??= AudioPlayer();
      await l.stop();
      await l.setVolume(muet ? 0 : 1);
      final Uint8List octets = await SonsCharges.lire(son);
      if (tour != _tour) return FinDuSon.coupe;
      try {
        await l
            .setAudioSource(_SourceChargee(octets))
            .timeout(const Duration(seconds: 3));
      } on Object {
        // Un appareil qui ne lit pas ce qui est en memoire le redemande.
        if (tour != _tour) return FinDuSon.coupe;
        await l.setUrl('$son').timeout(const Duration(seconds: 6));
      }
      if (tour != _tour) return FinDuSon.coupe;
      await l.play();
      return tour == _tour ? FinDuSon.entendu : FinDuSon.coupe;
    } on Object catch (e) {
      journalDev('son du jeu absent : $e');
      return tour == _tour ? FinDuSon.absent : FinDuSon.coupe;
    }
  }

  @override
  void taire() {
    _tour++;
    if (_lecteur case final AudioPlayer l) unawaited(_sansBruit(l.stop()));
  }

  @override
  void fermer() {
    _tour++;
    if (_lecteur case final AudioPlayer l) unawaited(_sansBruit(l.dispose()));
    _lecteur = null;
  }

  static Future<void> _sansBruit(Future<void> f) async {
    try {
      await f;
    } on Object catch (e) {
      journalDev('son du jeu : $e');
    }
  }
}

/// Un son deja telecharge ([SonsCharges]).
// ignore: experimental_member_use
class _SourceChargee extends StreamAudioSource {
  _SourceChargee(this._octets);

  final Uint8List _octets;

  @override
  // ignore: experimental_member_use
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final int de = start ?? 0;
    final int a = end ?? _octets.length;
    // ignore: experimental_member_use
    return StreamAudioResponse(
      sourceLength: _octets.length,
      contentLength: a - de,
      offset: de,
      stream: Stream<List<int>>.value(Uint8List.sublistView(_octets, de, a)),
      contentType: 'audio/mp4',
    );
  }
}
