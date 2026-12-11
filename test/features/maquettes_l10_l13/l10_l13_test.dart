// L10 a L13 (maquettes de l'enseignant, 11/12/2026) : le comportement de la
// mise en page, sur la demonstration de l'enseignant (aucun serveur).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/enseignant_classes/mes_classes_page.dart';

import '../../capture/outil_capture.dart'
    show fixerVueCapture, hoteCapture, stabiliser;
import '../../support/demo/classe_demo.dart';
import '../../support/demo/demo_classe_page.dart';
import '../../support/demo/demo_enseignant_page.dart';
import '../../support/demo/enseignant_demo.dart';
import '../../support/harnais.dart' show FauxDepotRapports;

Future<void> _monter(WidgetTester tester, Size taille, Widget ecran) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      ecran,
      surcharges: <Override>[
        depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
      ],
    ),
  );
  await stabiliser(tester);
}

void main() {
  group('L10 Aujourd hui', () {
    testWidgets('le remplacement urgent passe avant la carte de la seance', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const Size(1440, 900),
        const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.aujourdhui),
      );
      final Finder bandeau = find.byKey(
        const ValueKey<String>('journee-bandeau-urgent'),
      );
      expect(bandeau, findsOneWidget);
      final Finder carte = find.byKey(
        const ValueKey<String>('journee-carte-classe'),
      );
      expect(
        tester.getTopLeft(bandeau).dy,
        lessThan(tester.getTopLeft(carte).dy),
      );
      expect(find.text(t.enseignant.journee.avantDeRentrer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sur ordinateur, Ma journee est a droite de la pile', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const Size(1440, 900),
        const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.aujourdhui),
      );
      final double carte = tester
          .getTopLeft(
            find.byKey(const ValueKey<String>('journee-carte-classe')),
          )
          .dx;
      expect(
        tester.getTopLeft(find.text(t.enseignant.journee.maJournee)).dx,
        greaterThan(carte + 600),
      );
    });
  });

  group('L11 Classes', () {
    testWidgets('a 1280, « Commun a toutes vos classes » est a droite', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const Size(1280, 800),
        const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes),
      );
      final Finder commun = find.byKey(
        const ValueKey<String>('classes-commun'),
      );
      expect(commun, findsOneWidget);
      expect(
        tester.getTopLeft(commun).dx,
        greaterThan(
          tester
                  .getTopLeft(
                    find.text(t.enseignant.classes.titreClasse(nom: 'An-Nour')),
                  )
                  .dx +
              400,
        ),
      );
      expect(find.byType(MesClassesPage), findsOneWidget);
    });

    testWidgets('a 390, la Bibliotheque reste en tete, pas de colonne', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const Size(390, 900),
        const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes),
      );
      expect(
        find.byKey(const ValueKey<String>('classes-commun')),
        findsNothing,
      );
    });

    testWidgets('les reglages rares sont derriere « Reglages de la classe »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const Size(1440, 1200),
        const EcranEnseignantDemo(etat: EtatDemoClasse.fenetreOuverte),
      );
      final Finder ligne = find.byKey(
        const ValueKey<String>('fiche-reglages-classe'),
      );
      expect(ligne, findsOneWidget);
      await tester.ensureVisible(ligne);
      await tester.tap(ligne);
      await stabiliser(tester);
      expect(
        find.text(t.enseignant.ficheGroupe.reglagesReplier),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
