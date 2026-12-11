// GARDE-FOUS-COHERENCE (11/12/2026) : une feuille du bas (`AppBottomSheet`,
// telephone) dont le contenu est plus haut que l'ecran se ferme quand on la
// tire vers le bas, meme si le doigt part du milieu du contenu, tant que le
// contenu est tout en haut (defilement a 0). C'est le geste de toutes les
// feuilles du systeme : le contenu defile vers le haut, la feuille descend.
//
// SAUTE, raison : « corrigé en PR 2 ». Mesure du 11/12/2026 sur main
// (449ea0802) : la feuille reste ouverte (le defilement du contenu prend le
// geste). Retirer `skip` dans la PR 2 qui corrige la feuille.

import 'package:flutter/material.dart';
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
    skip: true, // corrigé en PR 2
  );
}
