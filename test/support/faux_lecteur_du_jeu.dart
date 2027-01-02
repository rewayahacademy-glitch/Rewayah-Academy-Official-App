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

  /// Les sons charges d'avance.
  final Set<String> prets = <String>{};

  /// Vrai quand ce qui se joue ne s'entend pas.
  bool muet = false;

  @override
  void reveiller() {}

  @override
  Future<void> preparer(Iterable<Uri> sons) async =>
      prets.addAll(sons.map(_court));

  @override
  void assourdir({required bool muet}) => this.muet = muet;

  static String _court(Uri son) => son.path.replaceFirst('/supports/voix/', '');

  /// Le son en cours s'est entendu jusqu'au bout.
  void finir() {
    _enCours?.complete(FinDuSon.entendu);
    _enCours = null;
  }

  @override
  Future<FinDuSon> jouer(Uri son, {bool muet = false}) async {
    _couper();
    this.muet = muet;
    joues.add(_court(son));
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
