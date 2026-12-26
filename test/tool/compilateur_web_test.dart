// La version en ligne se trompe sur une forme de code que ni la machine Dart ni
// les essais ne montrent (docs/current/COMPILATEUR-WEB-2026-12-23.md). La garde
// la refuse dans tout `lib/`.

import 'package:flutter_test/flutter_test.dart';

import '../../tool/compilateur_web/garde.dart';

String _geste(
  String avant,
  String apres, {
  String dansLeTry = 'await envoyer();',
  String parametres = '',
}) =>
    '''
Future<void> geste($parametres) async {
  $avant
  try {
    $dansLeTry
  } on Object {
    echec = 'perdu';
  }
  $apres
}
''';

List<String> _refusees(String source) => <String>[
  for (final VariableMalCompilee v in variablesMalCompilees(source)) v.nom,
];

void main() {
  test('aucune variable de lib/ que la version en ligne peut mal relire', () {
    final List<String> trouvees = releverFormesDuCompilateurWeb();
    expect(trouvees, isEmpty, reason: trouvees.join('\n'));
  });

  // Le compilateur se trompe sur ces formes, ou y tombe juste par chance.
  group('refuse', () {
    const String lue = 'if (echec == null) fait(); setState(() => e = echec);';
    for (final MapEntry<String, String>(key: String cas, value: String source)
        in <String, String>{
          'lue, puis reprise par une fermeture': _geste('String? echec;', lue),
          'la fermeture d\'abord, puis la lecture': _geste(
            'String? echec;',
            'setState(() => e = echec); if (echec == null) fait();',
          ),
          'une valeur de depart': _geste("String echec = 'fait';", lue),
          'changee aussi dans le `try`': _geste(
            'String? echec;',
            lue,
            dansLeTry: 'echec = await envoyer();',
          ),
          'reposee nulle dans le `try`': _geste(
            'String? echec;',
            lue,
            dansLeTry: 'await envoyer(); echec = null;',
          ),
          'une liste qui peut etre nulle': _geste('List<int>? echec;', lue),
          'une copie, mais la fermeture lit encore la variable': _geste(
            'String? echec;',
            'final String? dit = echec; '
                'if (dit == null) fait(); setState(() => e = echec);',
          ),
          'une fermeture d\'avant le `try`': _geste(
            'String? echec; void dire() => montrer(echec);',
            'if (echec == null) fait(); dire();',
          ),
          'un parametre': _geste('', lue, parametres: 'String? echec'),
          'une variable nee d\'un motif': _geste(
            'var (String? echec, int n) = lire();',
            lue,
          ),
          'un champ, quand le `try` n\'attend rien': _geste(
            'echec = null;',
            'if (echec == null) fait();',
            dansLeTry: 'n = int.parse(texte);',
          ),
          'un champ que le `try` change aussi': _geste(
            'echec = null;',
            'if (echec == null) fait();',
            dansLeTry: 'await envoyer(); echec = lire();',
          ),
          'un champ relu au tour suivant': '''
Future<void> tours() async {
  while (reste()) {
    if (echec == null) fait();
    try { n = int.parse(texte); } on Object { echec = 'perdu'; }
  }
}
''',
          'le meme champ, par `this`': _geste(
            'this.echec = null;',
            'if (this.echec == null) fait();',
            dansLeTry: 'n = int.parse(texte);',
          ),
        }.entries) {
      test(cas, () => expect(_refusees(source), <String>['echec']));
    }

    test('dans une fermeture qui a son propre `try`', () {
      const String source = '''
void poser() {
  bouton(onPress: () async {
    bool rate = false;
    try { await envoyer(); } catch (e) { rate = true; }
    if (!rate) fait();
    setState(() => _rate = rate);
  });
}
''';
      expect(_refusees(source), <String>['rate']);
    });

    test('dans une fermeture, une variable de la fonction d\'autour', () {
      const String source = '''
void poser() {
  bool rate = false;
  faire(() {
    try { n = int.parse(texte); } catch (e) { rate = true; }
    if (!rate) fait();
  });
}
''';
      expect(_refusees(source), <String>['rate']);
    });
  });

  group('laisse passer', () {
    for (final MapEntry<String, String>(key: String cas, value: String source)
        in <String, String>{
          'une copie, seule lue ensuite': _geste(
            'String? echec;',
            'final String? dit = echec; '
                'if (dit == null) fait(); setState(() => e = dit);',
          ),
          'aucune fermeture ne la reprend': _geste(
            'String? echec;',
            'if (echec == null) fait();',
          ),
          'la fermeture seule la lit': _geste(
            'String? echec;',
            'setState(() => e = echec);',
          ),
          'une enumeration': _geste(
            'Issue echec = Issue.faite;',
            'if (echec == Issue.faite) fait(); setState(() => e = echec);',
          ),
          'la fermeture a son propre nom': _geste(
            'String? echec;',
            'dire(echec); choisir((String echec) => dire(echec));',
          ),
          'un champ, quand le `try` attend et ne le change pas': _geste(
            'echec = null;',
            'if (echec == null) fait();',
          ),
        }.entries) {
      test(cas, () => expect(_refusees(source), isEmpty));
    }
  });
}
