import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/livres_classe/voix_du_jeu.g.dart';
import '../../core/son_du_jeu/lecteur_du_jeu.dart';
import 'histoire_points.dart' show QuiPoints;

/// La voix des jeux (directeur, 31/12/2026 : « aucun jeu n'embarque la voix des
/// deux personnages, tout est muet »).
///
/// Bilal et Khadija disent leurs phrases francaises ; une vraie voix humaine dit
/// le nom des lettres. Ce qui n'a pas de voix se lit : une phrase dans une autre
/// langue, une phrase qui nomme une lettre. Jamais deux voix ensemble.
class VoixDuJeu extends ChangeNotifier {
  /// Cree la voix sur [_lecteur].
  VoixDuJeu(this._lecteur);

  final LecteurDuJeu _lecteur;
  bool _ferme = false;

  /// Garde d'un jeu a l'autre, tant que l'application est ouverte.
  static bool _coupe = false;

  /// Vrai : rien ne s'entend.
  bool get coupe => _coupe;

  /// « Couper le son », ou le remettre.
  void basculer() {
    _coupe = !_coupe;
    if (_coupe) _lecteur.taire();
    notifyListeners();
  }

  /// A appeler dans un toucher.
  void reveiller() => _lecteur.reveiller();

  /// [qui] dit [texte]. Se termine quand il a fini ; tout de suite s'il n'a pas
  /// de voix pour cette phrase.
  Future<void> dire(QuiPoints qui, String texte) async {
    final String? son = phrasesDuJeu['${qui.name[0]}|$texte'];
    if (son == null) {
      taire();
      return;
    }
    await _jouer(son);
  }

  /// Le nom de [lettre], dit par Rima Bitar.
  Future<FinDuSon> nommer(String lettre) async {
    final String? son = lettresDites[lettre];
    return son == null ? FinDuSon.absent : await _jouer(son);
  }

  Future<FinDuSon> _jouer(String son) async => _coupe || _ferme
      ? FinDuSon.absent
      : await _lecteur.jouer(adresseDuSon(son));

  /// Personne ne parle plus.
  void taire() => _lecteur.taire();

  @override
  void dispose() {
    _ferme = true;
    _lecteur.fermer();
    super.dispose();
  }

  /// Remet le son (essais).
  @visibleForTesting
  static void oublier() => _coupe = false;
}
