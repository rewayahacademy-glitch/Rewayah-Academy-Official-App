// P6-AGE-GENRE-CLASSE : pour qui est la classe (« Filles ») sous le nom de la
// classe chez l'enseignant (Aujourd'hui, Classes) et chez la famille (bloc
// seance de l'Accueil), 390 et 1440,
// clair et sombre, donnees de demonstration. Sautees sans CAPTURE_DIR
// (test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';

import '../support/demo/demo_enseignant_page.dart';
import '../support/demo/enseignant_demo.dart';
import 'outil_capture.dart';

void main() {
  group('Captures P6-AGE-GENRE-CLASSE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('390', const Size(390, 1900)),
      ('1440', const Size(1440, 1000)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        for (final EcranDemoEnseignant ecran in <EcranDemoEnseignant>[
          EcranDemoEnseignant.aujourdhui,
          EcranDemoEnseignant.classes,
        ]) {
          testWidgets('enseignant_${ecran.name}_${l}_${mode.name}', (
            WidgetTester tester,
          ) async {
            fixerVueCapture(tester, taille, 1);
            await tester.pumpWidget(
              hoteCapture(
                CoquilleEnseignantDemo(ecran: ecran),
                themeMode: mode,
              ),
            );
            await stabiliser(tester);
            await capturer(
              tester,
              'enseignant_${ecran.name}_${l}_${mode.name}',
            );
          });
        }

        testWidgets('famille_${l}_${mode.name}', (WidgetTester tester) async {
          fixerVueCapture(tester, Size(taille.width, 700), 1);
          final DateTime base = DateTime.utc(2026, 12, 14, 16);
          final AffichageSeance affichage = AffichageSeance.depuis(
            SeanceFamille(
              seanceId: 's14',
              eleveId: 'e1',
              debutUtc: base,
              finPrevueUtc: base.add(const Duration(minutes: 45)),
              enseignant: const EnseignantSeance(prenom: 'Maryam'),
              numero: 14,
              classePublic: 'enfant',
              classeGenre: 'femmes',
            ),
            maintenantServeurUtc: base.subtract(const Duration(days: 2)),
          );
          await tester.pumpWidget(
            hoteCapture(
              Padding(
                padding: const EdgeInsets.all(16),
                child: BlocSeance(affichage: affichage),
              ),
              themeMode: mode,
            ),
          );
          await stabiliser(tester);
          expect(find.byKey(BlocSeance.publicKey), findsOneWidget);
          await capturer(tester, 'famille_${l}_${mode.name}');
        });
      }
    }
  });
}
