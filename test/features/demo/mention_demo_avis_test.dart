// LOT 4 (CONTRAT-COMPORTEMENT §2, verificateur du 14/12/2026) : la mention
// « Donnees fictives, aucun envoi. » de la demonstration est une information
// neutre : ni coche de reussite, ni icone d'echec ; et elle ne reste pas
// d'une page a l'autre (retiree quand son ecran s'en va).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/features/demo/classes_disponibles_demo.dart';
import 'package:rewayah_academy/features/demo/enseignant_demo.dart';

import '../../support/harnais.dart';

void main() {
  testWidgets('la mention de la demonstration : neutre, retiree quand la '
      'page s en va', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      hote(
        const Scaffold(
          body: SingleChildScrollView(
            child: ClassesDisponiblesDemo(offres: DonneesEnseignantDemo.offres),
          ),
        ),
        avis: true,
      ),
    );
    await tester.pumpAndSettle();
    final Finder carte = find.text('Ar-Rahma');
    await tester.ensureVisible(carte);
    await tester.tap(carte);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.enseignant.creneaux.reserver));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.enseignant.creneaux.confirmer));
    await tester.pumpAndSettle();

    final Finder avis = find.byType(AvisFlottant);
    expect(
      find.descendant(of: avis, matching: find.text(t.enseignant.demo.mention)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: avis, matching: find.byIcon(AppIcons.succes.repos)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: avis,
        matching: find.byIcon(AppIcons.avertissement.repos),
      ),
      findsNothing,
    );

    // Retour a la liste : la mention ne suit pas la personne.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('Ar-Rahma'), findsWidgets);
    expect(find.text(t.enseignant.demo.mention), findsNothing);
  });
}
