// MUSHAF-FLUIDE (directeur, 10/12/2026, pendant le cours : « comme de
// l'elastique ») : la vraie salle de l'enseignant au telephone (390 x 844),
// page 42 du Coran ; le doigt tourne la page. Captures pendant le geste,
// pendant la sortie, et la page suivante arrivee ; la suite des decalages de
// la page, image par image (16 ms), est ecrite dans la sortie du test
// (`docs/current/captures/E2E/MUSHAF-FLUIDE/LIRE.md`).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart'
    show ContenuPresente;
import 'package:rewayah_academy/features/salle_seance/glisser_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';

import '../features/pages_fluides_salle_test.dart' show monterSalleAvecPage;
import '../support/mushaf_15l.dart' show chargerPoliceMadina15;
import 'outil_capture.dart';

double _decalage(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(GlisserPage.clePage))
    .transform
    .getTranslation()
    .x;

void main() {
  group('Capture : MUSHAF-FLUIDE, salle', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });

    for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      testWidgets('salle enseignant 390 ${mode.name} : tourner la page', (
        WidgetTester tester,
      ) async {
        final moteur = await monterSalleAvecPage(
          tester,
          role: 'teacher',
          taille: const Size(390, 844),
          theme: mode,
          densite: 2,
        );
        expect(find.byType(GlisserPage), findsOneWidget);
        final String suffixe = mode.name;
        final int mesuresAvant = MesuresMadina15.mesuresFaites;
        final TestGesture doigt = await tester.startGesture(
          tester.getCenter(find.byKey(GlisserPage.clePage)),
        );
        final List<String> suite = <String>[];
        await doigt.moveBy(const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 16));
        for (int i = 0; i < 6; i++) {
          await doigt.moveBy(const Offset(20, 0));
          await tester.pump(const Duration(milliseconds: 16));
          suite.add('doigt ${_decalage(tester).toStringAsFixed(0)}');
        }
        debugPrint(
          'PNG ${await capturer(tester, 'salle_glisser_${suffixe}_1_doigt')}',
        );
        final int mesuresGeste = MesuresMadina15.mesuresFaites - mesuresAvant;
        await doigt.up();
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          suite.add(
            '${(i + 1) * 16} ms ${_decalage(tester).toStringAsFixed(0)}',
          );
          if (i == 5) {
            debugPrint(
              'PNG ${await capturer(tester, 'salle_glisser_${suffixe}_2_sortie')}',
            );
          }
        }
        // La classe recoit la page suivante (le partage revient).
        moteur.publierContenu(
          ContenuPresente(
            page: 43,
            sourate: 2,
            verset: 262,
            presentePar: 't1',
            emisLe: DateTime.now(),
          ),
        );
        await tester.pump();
        suite.add('page 43 arrivee ${_decalage(tester).toStringAsFixed(0)}');
        await tester.pumpAndSettle();
        debugPrint(
          'PNG ${await capturer(tester, 'salle_glisser_${suffixe}_3_suivante')}',
        );
        debugPrint('MUSHAF-FLUIDE salle $suffixe : ${suite.join(' | ')}');
        debugPrint(
          'MUSHAF-FLUIDE salle $suffixe : pages mesurees pendant le geste '
          '$mesuresGeste',
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
