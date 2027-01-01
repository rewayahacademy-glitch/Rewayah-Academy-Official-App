import 'dart:async';

import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';

/// Un lecteur qui note ce qu'on lui demande, sans un son.
class FauxLecteurDuJeu implements LecteurDuJeu {
  /// Cree le faux lecteur ; [entend] faux : le son n'arrive jamais.
  FauxLecteurDuJeu({this.entend = true});

  /// Vrai quand le son s'entend.
  bool entend;

  /// Vrai : un son dure, jusqu'a ce qu'on le fasse taire.
  bool dure = false;
  Completer<FinDuSon>? _enCours;

  /// Les sons joues, dans l'ordre.
  final List<String> joues = <String>[];

  /// Combien de fois il s'est tu.
  int silences = 0;

  @override
  void reveiller() {}

  @override
  Future<FinDuSon> jouer(Uri son) async {
    _couper();
    joues.add(son.path.replaceFirst('/supports/voix/', ''));
    if (dure) return (_enCours = Completer<FinDuSon>()).future;
    return entend ? FinDuSon.entendu : FinDuSon.absent;
  }

  @override
  void taire() {
    silences++;
    _couper();
  }

  void _couper() {
    _enCours?.complete(FinDuSon.coupe);
    _enCours = null;
  }

  @override
  void fermer() {}
}
