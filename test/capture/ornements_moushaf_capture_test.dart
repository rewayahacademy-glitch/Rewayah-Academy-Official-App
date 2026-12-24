// L'en-tete de sourate et le numero de verset (24/12/2026) : page imprimee,
// texte continu, lecture agrandie, ordinateur. Saute sans CAPTURE_DIR.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';

import '../support/mushaf_15l.dart';
import 'outil_capture.dart';

void main() {
  group('Capture : ornements du Moushaf', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(masquerRubanDebug);
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      final String s = theme == ThemeMode.dark ? 'sombre' : 'clair';
      for (final (
            String nom,
            int page,
            Size taille,
            ModeRenduCoran mode,
            double zoom,
          )
          in <(String, int, Size, ModeRenduCoran, double)>[
            for (final int p in <int>[1, 604, 603, 580, 49])
              ('p$p', p, const Size(390, 844), ModeRenduCoran.mushaf, 1),
            ('etroit', 603, const Size(320, 700), ModeRenduCoran.mushaf, 1),
            ('grand', 603, const Size(390, 844), ModeRenduCoran.mushaf, 1.6),
            (
              'verset',
              604,
              const Size(390, 844),
              ModeRenduCoran.versetAgrandi,
              1,
            ),
            ('ordi', 603, const Size(1280, 800), ModeRenduCoran.mushaf, 1),
          ]) {
        testWidgets('$nom $s', (WidgetTester tester) async {
          await monterPageMadina15(
            tester,
            page: page,
            taille: taille,
            theme: theme,
            mode: mode,
            zoom: zoom,
            ecranComplet: true,
          );
          tester.view.physicalSize = taille * 2;
          tester.view.devicePixelRatio = 2;
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
          await capturer(tester, 'ornement_${nom}_$s');
        });
      }
    }
  });
}
