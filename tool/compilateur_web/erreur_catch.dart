// ignore_for_file: avoid_print
// Défaut du compilateur web (dart2js), signalement dart-lang/sdk 64706 : voir
// docs/current/COMPILATEUR-WEB-2026-12-23.md. Attendu : « ferme » puis « echec ».
class Ecran {
  String? erreur;
  void setState(void Function() f) => f();

  Future<void> envoyer(String texte, int max, bool panne) async {
    if (texte.isEmpty || texte.length > max) return;
    String? lue;
    try {
      await Future<void>.value();
      if (panne) throw StateError('panne');
    } on FormatException {
      lue = 'format';
    } on Object {
      lue = 'echec';
    }
    if (lue == null) {
      print('ferme');
      return;
    }
    setState(() => erreur = lue);
    print('reste ouvert : $erreur');
  }
}

Future<void> main() async {
  await Ecran().envoyer('abc', int.parse('200'), false);
  await Ecran().envoyer('abc', int.parse('200'), true);
}
