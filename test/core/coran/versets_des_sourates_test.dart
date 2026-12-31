// Le nombre de versets de chaque sourate est celui du corpus : aucun n'est ecrit
// a la main.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/versets_des_sourates.dart';

void main() {
  test('114 sourates, 6236 versets : les nombres du corpus', () {
    final File sommaire = Directory('web/livres')
        .listSync()
        .whereType<File>()
        .singleWhere((File f) => f.path.contains('tanzil-sommaire-'));
    final List<Object?> sourates =
        (jsonDecode(sommaire.readAsStringSync())
                as Map<String, Object?>)['sourates']!
            as List<Object?>;
    expect(versetsDesSourates, <int>[
      for (final Object? s in sourates) (s! as List<Object?>)[4]! as int,
    ]);
    expect(versetsDesSourates, hasLength(114));
    expect(versetsDesSourates.reduce((int a, int b) => a + b), 6236);
  });
}
