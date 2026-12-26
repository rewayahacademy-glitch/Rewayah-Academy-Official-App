// Le premier verset de chaque page du Mushaf de Medine, tire de la mise en page
// que l'application montre (`web/livres/madina15-*.json`).
//
//   dart run tool/generer_pages_medine.dart
//
// Ecrit `lib/core/coran/pages_medine.g.dart`. A relancer si la mise en page
// change ; `test/core/coran/pages_medine_test.dart` refuse tout ecart.

import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  final List<String> debuts = <String>[];
  for (final RegExpMatch m
      in RegExp(r'livres/madina15-p\d{3}-[0-9a-f]+\.json').allMatches(
        File('lib/core/livres/catalogue_madina15.g.dart').readAsStringSync(),
      )) {
    final Map<String, Object?> tranche = jsonDecode(
      File('web/${m[0]}').readAsStringSync(),
    ) as Map<String, Object?>;
    for (final Object? page in tranche['donnees']! as List<Object?>) {
      // « T;0;3:92:1:texte » : le verset 3:92 commence (drapeau 1) sur la page.
      final RegExpMatch premier = RegExp(r'[;¦](\d+:\d+):[13]:')
          .firstMatch(page! as String)!;
      debuts.add(premier[1]!);
    }
  }
  if (debuts.length != 604) {
    stderr.writeln('604 pages attendues, ${debuts.length} lues');
    exitCode = 1;
    return;
  }
  final File sortie = File('lib/core/coran/pages_medine.g.dart');
  sortie.writeAsStringSync('''
// GENERE par tool/generer_pages_medine.dart : ne pas modifier a la main.

/// Le premier verset de chaque page du Mushaf de Medine, dix pages par ligne,
/// tel que la mise en page que l'application montre les compose.
const List<String> premiersVersetsDesPagesMedine = <String>[
${<String>[for (int i = 0; i < debuts.length; i += 10) "  '${debuts.skip(i).take(10).join(' ')}',"].join('\n')}
];
''');
  await Process.run('dart', <String>['format', sortie.path]);
  stdout.writeln('${debuts.length} pages, ${sortie.path}');
}
