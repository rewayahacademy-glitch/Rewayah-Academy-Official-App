// Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/demo/demo_enseignant_page.dart';
import '../support/demo/enseignant_demo.dart';
import 'outil_capture.dart';

void main() {
  group('Captures P6-SEANCE-NUMERO', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('390', const Size(390, 1900)),
      ('1440', const Size(1440, 1000)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        testWidgets('enseignant_${l}_${mode.name}', (
          WidgetTester tester,
        ) async {
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const CoquilleEnseignantDemo(
                ecran: EcranDemoEnseignant.aujourdhui,
              ),
              themeMode: mode,
            ),
          );
          await stabiliser(tester);
          await capturer(tester, 'enseignant_${l}_${mode.name}');
        });

      }
    }
  });
}
