// L'epreuve du directeur (25/12/2026 : « apres 1 mois ou 2, on devra scroller
// des dizaines de pages ») : un an de cours et trois enfants, sur le vrai
// routeur. La page ne grandit plus avec les cours.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/historique_d_un_an.dart';
import '../../support/mois_de_cours.dart';

/// La hauteur de la page, a defiler comprise.
double _hauteur(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .where((ScrollableState s) => s.position.axis == Axis.vertical)
    .map(
      (ScrollableState s) =>
          s.position.maxScrollExtent + s.position.viewportDimension,
    )
    .reduce((double a, double b) => a > b ? a : b);

void main() {
  // Une hauteur n'a de sens qu'avec les vraies polices.
  setUpAll(chargerPolicesDuDepot);

  // Mesure avant : 9,8 ecrans chez la famille, 32,9 chez l'eleve, 13,2 chez
  // l'eleve adulte, et un cours de plus allongeait la page.
  for (final (LecteurDUnAn lecteur, double ecrans) in <(LecteurDUnAn, double)>[
    (LecteurDUnAn.famille, 2),
    (LecteurDUnAn.eleve, 1.7),
    (LecteurDUnAn.adulte, 1),
  ]) {
    testWidgets('${lecteur.name} : la page tient en $ecrans ecran(s) de '
        'telephone au plus, un mois ou un an de cours', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await monterHistoriqueDUnAn(tester, lecteur: lecteur);
      final double unAn = _hauteur(tester);
      expect(unAn / 844, lessThanOrEqualTo(ecrans));
      // Janvier, un an plus tot, se lit de la meme facon.
      await tournerJusqua(tester, DateTime(2026));
      expect(tester.takeException(), isNull);
      expect(_hauteur(tester) / 844, lessThanOrEqualTo(ecrans));

      // Les onze cours de decembre seulement : la meme hauteur.
      await monterHistoriqueDUnAn(tester, lecteur: lecteur, cours: 11);
      expect(_hauteur(tester), unAn);
    });
  }
}
