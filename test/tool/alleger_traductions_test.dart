import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Chaque personne ne telecharge que sa langue (directeur, 02/01/2027).
void main() {
  final String commun = File('lib/core/i18n/strings.g.dart').readAsStringSync();

  test('les cinq langues arrivent a la demande, le francais compris', () {
    for (final String l in <String>['fr', 'ar', 'en', 'es', 'pt']) {
      expect(commun, contains("import 'strings_$l.g.dart' deferred as l_$l;"));
    }
    expect(commun, isNot(contains("part 'strings_")));
  });

  test('la partie commune ne porte pas les textes traduits partout', () {
    // « commun.langue.anglais » est ecrit dans les cinq langues : son nom est
    // la, son texte non.
    expect(commun, contains('\tString get anglais;'));
    expect(commun, contains('abstract class Traductions '));
  });

  test('le programme garde son francais, lu quelle que soit la langue', () {
    expect(commun, contains('\nclass Traductions\$programmeBases\$fr {'));
  });
}
