// Essai des ornements du Moushaf (24/12/2026). Saute sans CAPTURE_DIR.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/features/tc_mushaf/essai_ornements.dart';

import '../support/mushaf_15l.dart';
import 'outil_capture.dart';

void main() {
  group('Capture : essais', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(masquerRubanDebug);
    tearDown(() => essaiOrnement = 0);
    for (final int e in <int>[0, 1, 2, 3]) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final int page in <int>[1, 604, 49, 176]) {
          final String s = theme == ThemeMode.dark ? 'sombre' : 'clair';
          testWidgets('essai $e $page $s', (WidgetTester tester) async {
            essaiOrnement = e;
            await monterPageMadina15(
              tester,
              page: page,
              taille: const Size(390, 844),
              theme: theme,
              ecranComplet: true,
            );
            tester.view.physicalSize = const Size(780, 1688);
            tester.view.devicePixelRatio = 2;
            await tester.pump(const Duration(seconds: 1));
            await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull);
            await capturer(tester, 'essai${e}_p${page}_$s');
          });
        }
      }
    }
  });
}
