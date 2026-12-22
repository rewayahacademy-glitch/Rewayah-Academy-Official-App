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

  test('aucune lecture par code hors des familles de la table', () {
    final RegExp lecture = RegExp(
      r"(?:texteParCode|phraseDeCle)\(\s*t,\s*'([a-zA-Z.]+)\.\$",
    );
    final List<String> ecarts = <String>[];
    for (final File f
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((File f) => f.path.endsWith('.dart'))) {
      for (final RegExpMatch m in lecture.allMatches(f.readAsStringSync())) {
        final String famille = m.group(1)!;
        if (!famillesLuesParCode.any(
          (String x) => famille == x || famille.startsWith('$x.'),
        )) {
          ecarts.add('${f.path} : $famille');
        }
      }
    }
    expect(ecarts, isEmpty);
  });
}
