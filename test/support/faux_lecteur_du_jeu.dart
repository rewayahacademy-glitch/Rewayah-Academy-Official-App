import 'package:rewayah_academy/core/son_du_jeu/lecteur_du_jeu.dart';

/// Un lecteur qui note ce qu'on lui demande, sans un son.
class FauxLecteurDuJeu implements LecteurDuJeu {
  /// Cree le faux lecteur ; [entend] faux : le son n'arrive jamais.
  FauxLecteurDuJeu({this.entend = true});

  /// Vrai quand le son s'entend.
  bool entend;

  /// Les sons joues, dans l'ordre.
  final List<String> joues = <String>[];

  /// Combien de fois il s'est tu.
  int silences = 0;

  @override
  void reveiller() {}

  @override
  Future<bool> jouer(Uri son) async {
    joues.add(son.path.replaceFirst('/supports/voix/', ''));
    return entend;
  }

  @override
  void taire() => silences++;

  @override
  void fermer() {}
}
