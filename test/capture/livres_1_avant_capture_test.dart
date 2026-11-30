// LIVRES-1, captures « avant » : la page du Mushaf telle qu'elle s'affichait
// avant le moteur des livres (police UthmanicHafs chargee par le harnais, la
// police dite disponible, comme quand le manifeste la declare). Page 544
// (Al-Mujadila, la page de l'image du directeur), 390 et 1440, clair.
//
// Saute sans CAPTURE_DIR. Sortie : docs/current/captures/E2E/LIVRES-1/.
// Les captures « apres » sont dans un autre fichier, donc un autre processus :
// une police enregistree l'est pour tout le processus.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';

import '../support/mushaf_15l.dart';
import 'outil_capture.dart';

void main() {
  group('Capture : LIVRES-1 avant', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(masquerRubanDebug);

    for (final (String nom, Size taille) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1440', const Size(1440, 900)),
    ]) {
      testWidgets('page 544 $nom', (WidgetTester tester) async {
        await monterPageMadina15(
          tester,
          page: 544,
          taille: taille,
          ecranComplet: true,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(PageMadina15), findsWidgets);
        debugPrint('PNG ${await capturer(tester, 'avant_mushaf_p544_$nom')}');
      });
    }
  });
}
