import 'dart:async';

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
  Future<FinDuSon> jouer(Uri son) async {
    final int tour = ++_tour;
    try {
      final AudioPlayer l = _lecteur ??= AudioPlayer();
      await l.stop();
      await l.setUrl('$son').timeout(const Duration(seconds: 6));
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
