// SALLE-FIN-ET-ENTREE : captures R3 (vraies polices, donnees fictives), 390 et
// 1440. Sautees sans `CAPTURE_DIR` :
// CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-FIN-ENTREE \
//   flutter test test/features/salle_fin_entree/salle_fin_entree_capture_test.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/fin_1d.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';
import 'salle_fin_entree_test.dart' show monterArrivee;

class _ImageDemo extends StatelessWidget {
  const _ImageDemo();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFF6B5B95), Color(0xFF2E2547)],
      ),
    ),
    child: Center(child: Icon(Icons.person, size: 96, color: Colors.white70)),
  );
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  setUp(masquerRubanDebug);

  group('SALLE-FIN-ET-ENTREE : captures', skip: sautSansCapture, () {
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1440, 900),
    ]) {
      final String n = '${taille.width.toInt()}';
      testWidgets('$n : avant-salle de la salle ouverte', (
        WidgetTester tester,
      ) async {
        debugDefaultTargetPlatformOverride = taille.width < 600
            ? TargetPlatform.android
            : null;
        try {
          await monterArrivee(
            tester,
            role: 'teacher',
            taille: taille,
            essai: FauxEssaiMateriel(
              imageDemo: const _ImageDemo(),
              liste: const <AppareilEssai>[
                AppareilEssai(id: 'c1', libelle: 'camera', camera: true),
                AppareilEssai(id: 'm1', libelle: 'micro', camera: false),
              ],
            ),
          );
          await stabiliser(tester);
          await capturerVue(tester, '$n-01-avant-salle-enseignant');
          await tester.pumpWidget(const SizedBox());
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

      testWidgets('$n : seul apres la fin, commandes gardees', (
        WidgetTester tester,
      ) async {
        await monterFin(
          tester,
          personne: enseignantFin,
          maintenant: finDemo.add(const Duration(minutes: 6)),
          taille: taille,
        );
        await stabiliser(tester);
        await capturerVue(tester, '$n-02-apres-fin-enseignant-seul');
      });

      testWidgets('$n : eleve apres la fin, commandes gardees', (
        WidgetTester tester,
      ) async {
        await monterFin(
          tester,
          personne: adulteFin,
          maintenant: finDemo.add(const Duration(minutes: 6)),
          taille: taille,
          seul: false,
        );
        await stabiliser(tester);
        await capturerVue(tester, '$n-03-apres-fin-eleve');
      });
    }

    testWidgets('390 : la page, puis un toucher cache l ile et la barre', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', microMoi: true);
      await capturerVue(tester, '390-04-page-commandes');
      await tester.tapAt(const Offset(195, 450));
      // Deux images : la premiere lance le fondu, la seconde le termine,
      // toujours bien avant le masquage automatique.
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 300));
      await capturerVue(tester, '390-05-apres-un-toucher');
    });
  });
}
