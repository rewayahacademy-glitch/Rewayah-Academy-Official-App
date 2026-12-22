import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/i18n/textes_par_code.g.dart';

import '../../tool/generer_textes_par_code.dart';

/// Les textes lus par un code du serveur : la table legere suit `assets/i18n`,
/// et chaque lecture par code vise une famille de cette table.
void main() {
  final RegExp entree = RegExp("'([a-z][A-Za-z0-9_.]*)' => ?");

  List<String> cles(String source) => <String>[
    for (final RegExpMatch m in entree.allMatches(source)) m.group(1)!,
  ];

  test('la table est a jour', () {
    expect(
      cles(File(cheminTextesParCode).readAsStringSync()),
      cles(genererTextesParCode(File(cheminTextesFrancais).readAsStringSync())),
      reason: 'relancer : dart run tool/generer_textes_par_code.dart',
    );
  });

  test(
    'un code rend son texte dans la langue ouverte, un inconnu rien',
    () async {
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      for (final AppLocale l in AppLocale.values) {
        await LocaleSettings.setLocale(l);
        expect(texteParCode(t, 'ge.codes.autre'), t.ge.codes.autre);
        expect(texteParCode(t, 'ge.codes.sous_minimum'), isA<Function>());
        expect(texteParCode(t, 'ge.codes.absent'), isNull);
      }
    },
  );

  test('aucune cle composee a la volee hors des familles de la table', () {
    // Une cle ecrite avec un morceau variable (`'ge.codes.$code'`), ou qu'elle
    // passe ensuite : hors de la table, le texte manquerait sans rien dire.
    final Map<String, dynamic> textes = jsonDecode(
      File(cheminTextesFrancais).readAsStringSync(),
    ) as Map<String, dynamic>;
    // Le nom d'un widget (`Key('foyer.finances...')`) n'est pas un texte.
    final RegExp composee = RegExp(
      r"(?<!Key(?:<String>)?\()'([a-z]\w*(?:\.\w+)+)\.\$",
    );
    bool estUneFamille(String chemin) {
      Object? noeud = textes;
      for (final String pas in chemin.split('.')) {
        noeud = noeud is Map<String, dynamic> ? noeud[pas] : null;
      }
      return noeud is Map<String, dynamic>;
    }

    final Set<String> lues = <String>{};
    final List<String> ecarts = <String>[];
    for (final File f
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where(
              (File f) =>
                  f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
            )) {
      for (final RegExpMatch m in composee.allMatches(f.readAsStringSync())) {
        final String famille = m.group(1)!;
        if (!estUneFamille(famille)) continue;
        lues.add(famille);
        if (!famillesLuesParCode.any(
          (String x) => famille == x || famille.startsWith('$x.'),
        )) {
          ecarts.add('${f.path} : $famille');
        }
      }
    }
    expect(ecarts, isEmpty);
    expect(lues.length, greaterThan(12), reason: 'la recherche ne lit rien');
  });
}
