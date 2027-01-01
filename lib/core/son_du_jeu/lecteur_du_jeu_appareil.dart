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
  Future<bool> jouer(Uri son) async {
    final int tour = ++_tour;
    try {
      final AudioPlayer l = _lecteur ??= AudioPlayer();
      await l.stop();
      await l.setUrl('$son');
      if (tour != _tour) return false;
      await l.play();
      return tour == _tour;
    } on Object catch (e) {
      journalDev('son du jeu absent : $e');
      return false;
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
