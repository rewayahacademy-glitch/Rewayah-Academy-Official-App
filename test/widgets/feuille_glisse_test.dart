// GARDE-FOUS-COHERENCE (11/12/2026) : une feuille du bas (`AppBottomSheet`,
// telephone) dont le contenu est plus haut que l'ecran se ferme quand on la
// tire vers le bas, meme si le doigt part du milieu du contenu, tant que le
// contenu est tout en haut (defilement a 0). C'est le geste de toutes les
// feuilles du systeme : le contenu defile vers le haut, la feuille descend.
//
// Corrige par NAV-FAMILLE-ENSEIGNANT (11/12/2026) : `_GardeGlissement`
// (`app_bottom_sheet.dart`) ecoute le defilement du corps.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';

import '../support/harnais.dart';

Widget _contenu() => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: <Widget>[
    for (int i = 0; i < 40; i++) SizedBox(height: 72, child: Text('Ligne $i')),
  ],
);

void main() {
  testWidgets(
    'telephone 390 : tirer vers le bas depuis le milieu du contenu, '
    'defilement a 0, ferme la feuille',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          Builder(
            builder: (BuildContext context) => Center(
              child: TextButton(
                onPressed: () => AppBottomSheet.ouvrir<void>(
                  context,
                  titre: 'Feuille longue',
                  constructeur: (BuildContext _) => _contenu(),
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
          surcharges: <Override>[
            serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();
      expect(find.byType(AppBottomSheet), findsOneWidget);

      // Le contenu est plus haut que l'ecran, et tout en haut.
      final Rect feuille = tester.getRect(find.byType(AppBottomSheet));
      final Finder defilement = find
          .descendant(
            of: find.byType(AppBottomSheet),
            matching: find.byType(Scrollable),
          )
          .first;
      final ScrollableState etat = tester.state<ScrollableState>(defilement);
      expect(etat.position.maxScrollExtent, greaterThan(0));
      expect(etat.position.pixels, 0);

      // Le doigt part du milieu de la feuille et descend franchement.
      await tester.timedDragFrom(
        feuille.center,
        const Offset(0, 400),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(AppBottomSheet),
        findsNothing,
        reason: 'la feuille est restee ouverte apres un glissement vers le bas',
      );
    },
  );

  // NAV-FAMILLE-ENSEIGNANT, correctif CI (AD-11) : le clavier qui arrive
  // ramene le champ (defilement) pendant que la mise en page change ; la
  // garde du glissement ne lit jamais une taille sale.
  testWidgets('telephone 390 : feuille avec un champ, le clavier arrive, '
      'aucune erreur', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      hote(
        Builder(
          builder: (BuildContext context) => Center(
            child: TextButton(
              onPressed: () => AppBottomSheet.ouvrir<void>(
                context,
                titre: 'Feuille avec champ',
                constructeur: (BuildContext _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < 6; i++) ...<Widget>[
                      SizedBox(height: 72, child: Text('Ligne $i')),
                      TextField(key: ValueKey<String>('champ-$i')),
                    ],
                  ],
                ),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
        surcharges: <Override>[
          serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('champ-0')));
    await tester.pump();
    // Le clavier virtuel arrive ; puis Tab de champ en champ : chaque champ
    // est ramene a l'ecran (defilement) pendant que la mise en page change.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    for (int i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      for (int j = 0; j < 6; j++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AppBottomSheet), findsOneWidget);
    tester.view.resetViewInsets();
  });
}
