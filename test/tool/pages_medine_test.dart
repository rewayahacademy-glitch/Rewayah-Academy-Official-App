// La liste des pages du Coran que le serveur du cahier emploie est celle que la
// classe voit : les 6 236 versets, dans les deux sens, contre les fichiers de la
// page affichee (`web/livres/madina15-*.json`).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chaque verset est a la page ou il se lit', () {
    final Map<int, int> pageDe = <int, int>{};
    for (final FileSystemEntity f in Directory('web/livres').listSync()) {
      if (!RegExp(r'madina15-p\d+-[^/]+\.json$').hasMatch(f.path)) continue;
      final Map<String, Object?> livre =
          jsonDecode(File(f.path).readAsStringSync()) as Map<String, Object?>;
      final int debut = (livre['pages']! as List<Object?>).first! as int;
      final List<Object?> pages = livre['donnees']! as List<Object?>;
      for (int i = 0; i < pages.length; i++) {
        for (final RegExpMatch m in RegExp(
          r'[;¦](\d+):(\d+):\d:',
        ).allMatches(pages[i]! as String)) {
          final int place = int.parse(m[1]!) * 1000 + int.parse(m[2]!);
          final int? autre = pageDe[place];
          expect(autre ?? debut + i, debut + i, reason: 'verset $place');
          pageDe[place] = debut + i;
        }
      }
    }
    expect(pageDe, hasLength(6236));

    final String sql = File(
      'supabase/migrations/20261226399805_cahier_pages_medine.sql',
    ).readAsStringSync();
    final List<int> debuts = <int>[
      for (final RegExpMatch m in RegExp(r'\d+').allMatches(
        RegExp(r'ARRAY\[([\d,\s]+)\]::integer\[\]').firstMatch(sql)![1]!,
      ))
        int.parse(m[0]!),
    ];
    expect(debuts, hasLength(604));
    final List<int> versets = pageDe.keys.toList()..sort();
    // D'une page a son premier verset.
    for (int p = 1; p <= 604; p++) {
      expect(
        debuts[p - 1],
        versets.firstWhere((int v) => pageDe[v] == p),
        reason: 'page $p',
      );
    }
    // D'un verset a sa page.
    for (final int v in versets) {
      expect(
        debuts.where((int d) => d <= v).length,
        pageDe[v],
        reason: 'verset $v',
      );
    }
  });
}
