// ECARTS-MAQUETTES, fiche d'un eleve vue par l'enseignant : captures 390 et
// 1440, clair et sombre, donnees de demonstration. Sautees sans CAPTURE_DIR
// (test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/classe_demo.dart' show EtatDemoClasse;
import '../../support/demo/demo_classe_page.dart' show EcranEnseignantDemo;

void main() {
  group('Captures ECARTS-FICHE-ELEVE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('390', const Size(390, 1500)),
      ('1440', const Size(1440, 1700)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        testWidgets('fiche_${l}_${mode.name}', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const EcranEnseignantDemo(etat: EtatDemoClasse.fenetreOuverte),
              themeMode: mode,
            ),
          );
          await stabiliser(tester);
          final Finder ligne = find.text('Mariam').last;
          await tester.ensureVisible(ligne);
          await stabiliser(tester);
          await tester.tap(ligne);
          await stabiliser(tester);
          await capturer(tester, 'fiche_${l}_${mode.name}');
        });
      }
    }
  });
}
