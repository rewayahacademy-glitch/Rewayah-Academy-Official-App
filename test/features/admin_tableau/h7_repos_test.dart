// H7 (17/12/2026, directeur : « les pages cote admin sont tres lourdes, surtout
// la page d'accueil ») : a l'arret, le tableau de bord ne repeint que ce qui
// vit (Praxis eveille, l'eau, une lumiere qui tourne), jamais tout l'ecran.
//
// Cause prouvee (H7-DIAGNOSTIC) : Praxis, l'eau et le parcours des candidats
// se reconstruisaient a chaque image sous le `LayoutBuilder` du bento ; toute
// la page etait remise en page et repeinte a chaque image (environ 790 objets
// peints par image au telephone). Les ilots ([IlotVivant]) bornent ce travail.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';

import '../../support/demo/mode_demonstration.dart';
import '../../support/demo/repere_demonstration.dart';

/// Ouvre le tableau de bord de la demonstration et le laisse se poser.
Future<void> _ouvrirTableau(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: surchargesDemoAdmin(
        environnement: 'staging',
        avecAlertes: true,
      ),
      child: TranslationProvider(
        child: RewayahApp(
          builder: (BuildContext context, Widget? child) =>
              RepereDemonstration(child: child),
        ),
      ),
    ),
  );
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  final GoRouter routeur = ProviderScope.containerOf(
    tester.element(find.byType(RewayahApp)),
  ).read(routeurProvider);
  routeur.go('/admin');
  // Les lumieres font leurs tours, les ressorts se posent.
  for (int i = 0; i < 400; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Les objets peints sur [images] images a l'arret, par type.
Future<Map<String, int>> _peintsALArret(
  WidgetTester tester, {
  int images = 30,
}) async {
  final Map<String, int> peints = <String, int>{};
  debugProfilePaintsEnabled = true;
  debugOnProfilePaint = (RenderObject r) {
    final String type = '${r.runtimeType}';
    peints[type] = (peints[type] ?? 0) + 1;
  };
  try {
    for (int i = 0; i < images; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  } finally {
    debugProfilePaintsEnabled = false;
    debugOnProfilePaint = null;
  }
  return peints;
}

void main() {
  for (final (String nom, Size taille, double densite)
      in <(String, Size, double)>[
        ('telephone 412 a 2,625', const Size(412, 915), 2.625),
        ('ordinateur 1440', const Size(1440, 900), 1),
      ]) {
    testWidgets("a l'arret, seul ce qui vit se repeint ($nom)", (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = taille * densite;
      tester.view.devicePixelRatio = densite;
      addTearDown(tester.view.reset);
      await _ouvrirTableau(tester);
      const int images = 30;
      final Map<String, int> peints = await _peintsALArret(
        tester,
        images: images,
      );
      final int total = peints.values.fold(0, (int a, int b) => a + b);
      // Avant H7 : environ 790 objets par image au telephone. Praxis eveille
      // seul en peint 4 par image dans son ilot.
      expect(
        total,
        lessThanOrEqualTo(images * 10),
        reason: 'Peints sur $images images : $peints',
      );
      // Aucun texte ne se repeint a l'arret.
      expect(peints['RenderParagraph'], isNull, reason: '$peints');
    });
  }
}
