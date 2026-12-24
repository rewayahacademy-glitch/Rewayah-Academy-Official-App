// « Apprendre » sur une tablette et un ordinateur (directeur, 24/12/2026 :
// « pour chaque appareil, les elements doivent etre dessines pour cet appareil,
// pas adaptes » ; 21/11/2026 : « jamais une carte ou une colonne de telephone
// etiree sur toute la largeur »).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/apprendre/affichage_planche.dart';
import 'package:rewayah_academy/core/apprendre/document_planche.dart';
import 'package:rewayah_academy/core/apprendre/planche_documents.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/ecrans_larges.dart';
import 'support_apprendre.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  final List<DocumentPlanche> documents = <DocumentPlanche>[
    coranDemo(),
    for (int i = 1; i <= 8; i++) documentDe('d$i', 'Document $i'),
  ];
  List<Rect> cartes(WidgetTester tester) => <Rect>[
    for (final DocumentPlanche d in documents)
      if (find.byKey(PlancheDocuments.cleDocument(d.id)).evaluate()
          case Iterable<Element>(isNotEmpty: true))
        tester.getRect(find.byKey(PlancheDocuments.cleDocument(d.id))),
  ];

  for (final (Size taille, int parRangee) in const <(Size, int)>[
    (telephone, 2),
    (tabletteDebout, 3),
    (tabletteCouchee, 4),
    (ordinateur, 4),
    (grandOrdinateur, 4),
  ]) {
    testWidgets('$taille, en grille : $parRangee couvertures par rangee', (
      WidgetTester tester,
    ) async {
      await monterApprendre(tester, taille: taille, documents: documents);
      expect(cartesParRangee(cartes(tester)), parRangee);
      verifierMemeLargeur(cartes(tester));
      expect(tester.takeException(), isNull);
    });
  }

  for (final (Size taille, int parRangee) in const <(Size, int)>[
    (telephone, 1),
    (tabletteDebout, 2),
    (tabletteCouchee, 2),
    (ordinateur, 3),
    (grandOrdinateur, 3),
  ]) {
    testWidgets('$taille, en liste : $parRangee document(s) par rangee', (
      WidgetTester tester,
    ) async {
      await monterApprendre(tester, taille: taille, documents: documents);
      await preferer(tester, AffichagePlanche.liste);
      expect(cartesParRangee(cartes(tester)), parRangee);
      verifierMemeLargeur(cartes(tester));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('grille ou liste : le choix en cours se voit', (
    WidgetTester tester,
  ) async {
    await monterApprendre(tester, taille: tabletteDebout, documents: documents);
    // L'icone pleine, pas seulement la semantique.
    bool choisi(Key cle, AppIcon icone) =>
        tester
            .widget<Icon>(
              find.descendant(of: find.byKey(cle), matching: find.byType(Icon)),
            )
            .icon ==
        icone.resoudre(selectionne: true);
    void attendre({required bool grille}) {
      expect(
        choisi(PlancheDocuments.cleAffichageGrille, AppIcons.grille),
        grille,
      );
      expect(
        choisi(PlancheDocuments.cleAffichageListe, AppIcons.liste),
        !grille,
      );
    }

    attendre(grille: true);
    await tester.tap(find.byKey(PlancheDocuments.cleAffichageListe));
    await tester.pumpAndSettle();
    attendre(grille: false);
  });
}
