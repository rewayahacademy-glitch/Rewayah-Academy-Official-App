// Captures de « En ce moment ».
// CAPTURE_DIR=docs/current/captures/E2E/CLASSES-EN-CE-MOMENT
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';

import '../support/gestion_eleves/faux_classes.dart';
import '../support/monde_moment.dart';
import 'outil_capture.dart';

void main() {
  group('captures EN CE MOMENT', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (double l, double h) in const <(double, double)>[
      (390, 844),
      (1280, 800),
      (1440, 900),
    ]) {
      testWidgets('cinquante cours $l', (WidgetTester tester) async {
        await monterMoment(
          tester,
          largeur: l,
          hauteur: h,
          cours: <CoursDirect>[
            ...coursABesoin(),
            ...coursTranquilles(47),
            for (int i = 0; i < 6; i++) coursBientot('n$i', 'Al-Badr'),
          ],
        );
        await capturerVue(tester, 'moment_50_${l.toInt()}');
        await demonterMoment(tester);
      });
      for (final int n in const <int>[0, 1, 3]) {
        testWidgets('$n cours $l', (WidgetTester tester) async {
          await monterMoment(
            tester,
            largeur: l,
            hauteur: h,
            cours: switch (n) {
              0 => const <CoursDirect>[],
              1 => coursTranquilles(1),
              _ => coursABesoin(),
            },
            classes: FauxClasses(
              lignes: <LigneClasse>[
                ligneClasse(
                  'c1',
                  'Al-Badr',
                  prochain: DateTime.utc(2027, 1, 4, 18),
                ),
              ],
            ),
          );
          await capturerVue(tester, 'moment_${n}_${l.toInt()}');
          await demonterMoment(tester);
        });
      }
      testWidgets('apercu $l', (WidgetTester tester) async {
        await monterMoment(
          tester,
          largeur: l,
          hauteur: h,
          cours: <CoursDirect>[...coursABesoin(), ...coursTranquilles(47)],
          classes: FauxClasses(
            lignes: <LigneClasse>[ligneClasse('c-fajr', 'Al-Fajr')],
          ),
        );
        await tester.tap(find.text('Al-Fajr'));
        await laisserMoment(tester);
        await capturerVue(tester, 'apercu_${l.toInt()}');
        await demonterMoment(tester);
      });
    }
  });
}
