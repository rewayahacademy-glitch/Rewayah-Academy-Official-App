// Captures du lot « Cours en direct » : la carte, la feuille « Remplacer
// l'enseignant » et la salle cote direction, polices reelles, donnees
// inventees.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

import '../features/cours_direct/faux_cours.dart';
import '../features/cours_direct/monde_carte.dart';
import '../features/cours_direct/monde_salle.dart';
import 'outil_capture.dart';

Future<void> _finir(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  for (int i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(masquerRubanDebug);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('captures', skip: sautSansCapture, () {
    for (final (String nom, Size taille, double echelle, AppLocale langue)
        in <(String, Size, double, AppLocale)>[
          ('1440', const Size(1440, 900), 1, AppLocale.fr),
          ('1280', const Size(1280, 800), 1, AppLocale.fr),
          ('1280_ar', const Size(1280, 800), 1, AppLocale.ar),
          ('390', const Size(390, 844), 1, AppLocale.fr),
          ('390_es', const Size(390, 844), 1, AppLocale.es),
          ('390_pt', const Size(390, 844), 1, AppLocale.pt),
          ('320', const Size(320, 640), 1, AppLocale.fr),
          ('320_x2', const Size(320, 640), 2, AppLocale.fr),
        ]) {
      for (final (String situation, CoursDirect cours)
          in <(String, CoursDirect)>[
            ('tenu', coursFictif(directionPresente: true)),
            ('seul', coursSansEnseignant()),
          ]) {
        testWidgets('salle_${situation}_$nom', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await monterSalleDirection(
            tester,
            cours: cours,
            taille: taille,
            echelle: echelle,
            enseignant: situation == 'tenu',
          );
          await capturerVue(tester, 'salle_${situation}_$nom');
          await _finir(tester);
        });
        testWidgets('carte_${situation}_$nom', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await monterCarte(
            tester,
            port: FauxCoursDirect(
              cours: <CoursDirect>[cours],
              present: situation == 'tenu',
            ),
            taille: taille,
            echelle: echelle,
          );
          await capturerVue(tester, 'carte_${situation}_$nom');
          await ouvrirFeuille(tester);
          await capturerVue(tester, 'feuille_${situation}_$nom');
          await _finir(tester);
        });
      }
    }
  });
}
