// FLUIDITE-2 : captures R3 de la feuille de choix a hauteur fixe et a
// recherche fixe (la liste des pays de l'inscription, la meme pour le numero
// WhatsApp de la famille). Jamais sans `CAPTURE_DIR` (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/FLUIDITE-2 \
//     flutter test test/capture/fluidite_2_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/features/inscription/etapes/telephone_etape.dart';

import 'outil_capture.dart';

Future<void> _ouvrir(WidgetTester tester, Size taille, ThemeMode mode) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => choisirPays(context, 'FR'),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
      themeMode: mode,
    ),
  );
  await stabiliser(tester);
  await tester.tap(find.text('Ouvrir'));
  await stabiliser(tester);
}

void main() {
  group('Capture : FLUIDITE-2', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('412', const Size(412, 915)),
      ('1280', const Size(1280, 800)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String suffixe = '${l}_${mode.name}';
        testWidgets('fluidite2_pays_$suffixe', (WidgetTester tester) async {
          await _ouvrir(tester, taille, mode);
          final Rect ouverte = tester.getRect(find.byType(AppBottomSheet));
          debugPrint(
            'PNG ${await capturer(tester, 'fluidite2_1_ouverte_$suffixe')}',
          );

          await tester.enterText(
            find.byKey(TelephoneEtape.rechercheKey),
            'zzz',
          );
          await stabiliser(tester);
          final Rect vide = tester.getRect(find.byType(AppBottomSheet));
          debugPrint(
            'MESURE $suffixe : feuille ${ouverte.top.toStringAsFixed(1)} -> '
            '${vide.top.toStringAsFixed(1)} (aucun resultat)',
          );
          debugPrint(
            'PNG ${await capturer(tester, 'fluidite2_2_aucun_$suffixe')}',
          );

          await tester.enterText(find.byKey(TelephoneEtape.rechercheKey), '');
          await stabiliser(tester);
          await tester.dragFrom(
            Offset(taille.width / 2, taille.height * 0.75),
            const Offset(0, -500),
          );
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'fluidite2_3_defile_$suffixe')}',
          );
        });
      }
    }
  });
}
