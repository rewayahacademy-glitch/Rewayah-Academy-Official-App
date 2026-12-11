// SALLE-1C (reprise du 10/12/2026, T07, laisse par 1B) : la Bibliotheque de la
// salle ne garde qu'UNE croix, celle de sa tete, qui ferme le panneau.
// « Ranger le document » est une ligne nommee (un document que l'on range),
// jamais une seconde croix dont on ne sait pas ce qu'elle ferme.
//
// Le test echoue sur la salle d'avant : « Ranger le document » y portait la
// meme croix que la tete du panneau, deux croix pour deux actions.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_bibliotheque_salle.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/scene_salle.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final Size taille in const <Size>[
    Size(1024, 768),
    Size(1280, 800),
    Size(1440, 900),
  ]) {
    testWidgets('T07 ${taille.width.toInt()}x${taille.height.toInt()} : la '
        'Bibliotheque a UNE croix, « Ranger le document » n en est pas une', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: taille);
      final Finder panneau = find.byKey(PanneauBibliothequeSalle.cle);
      // Large, la Bibliotheque est deja ouverte ; sinon un toucher l'ouvre.
      if (panneau.evaluate().isEmpty) {
        await tester.tap(
          find.byKey(const ValueKey<String>('salle-bibliotheque')),
        );
        await tester.pumpAndSettle();
      }
      expect(panneau, findsOneWidget);
      // Une seule croix dans le panneau : celle de sa tete.
      expect(
        find.descendant(
          of: panneau,
          matching: find.byIcon(AppIcons.fermer.repos),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: panneau,
          matching: find.byKey(const ValueKey<String>('bibliotheque-fermer')),
        ),
        findsOneWidget,
      );
      // « Ranger le document » : un document, jamais une croix.
      final Finder ranger = find.byKey(TiroirCommandesTelephone.cleRanger);
      expect(ranger, findsOneWidget);
      expect(
        find.descendant(
          of: ranger,
          matching: find.text(t.salle.seance.rangement.rangerSupport),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ranger,
          matching: find.byIcon(AppIcons.fermer.repos),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: ranger,
          matching: find.byIcon(AppIcons.supports.repos),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
