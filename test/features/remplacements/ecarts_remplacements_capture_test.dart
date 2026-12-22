// ECARTS-MAQUETTES, Remplacements de l'enseignant : captures de l'ecran et de
// la feuille « Assurer ce remplacement ? », 390 et 1440, clair et sombre,
// donnees de demonstration. Sautees sans CAPTURE_DIR
// (test/capture/LISEZ-MOI.md). `CAPTURE_PREFIXE` nomme la serie (avant, apres).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/features/remplacements/remplacements_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/demo_enseignant_page.dart';
import '../../support/demo/enseignant_demo.dart';

void main() {
  final String prefixe = Platform.environment['CAPTURE_PREFIXE'] ?? 'apres';
  group('Captures ECARTS-REMPLACEMENTS', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('390', const Size(390, 1500)),
      ('1440', const Size(1440, 1000)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        testWidgets('page_${l}_${mode.name}', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const RemplacementsPage(),
              themeMode: mode,
              surcharges: surchargesCoquilleEnseignantDemo(
                EtatDemoEnseignant.nominal,
              ),
            ),
          );
          await stabiliser(tester);
          await capturer(tester, '$prefixe-page-${l}_${mode.name}');
        });
      }
    }
  });
}
