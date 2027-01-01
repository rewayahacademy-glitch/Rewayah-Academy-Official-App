// ENVOI-ENGORGE (01/01/2027) : captures R3
// (docs/current/captures/E2E/ENVOI-ENGORGE/). La vraie salle de l'enseignant,
// un faux moteur qui dit « mediocre » comme le vrai pendant l'engorgement : la
// camera est coupee, la phrase le dit. Prenoms inventes. Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';

import '../features/salle_telephone_couche/harnais_couche.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

void main() {
  group('Capture : envoi engorge', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final AppLocale langue in AppLocale.values.where(
      (AppLocale l) => <String>['fr', 'ar'].contains(l.languageCode),
    )) {
      for (final (Size taille, String nom) in <(Size, String)>[
        (const Size(390, 844), '390'),
        (const Size(800, 1280), 'tablette-800'),
        (const Size(1280, 800), '1280'),
      ]) {
        testWidgets('$nom ${langue.languageCode}', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final FauxMoteurSalle moteur = await ouvrirCouchee(
            tester,
            taille: taille,
            surface: Surface.classe,
            camera: false,
          );
          moteur
            ..publierQualite(QualiteLien.mediocre)
            ..poser(EtatSalle.instable);
          // L'ile s'ouvre apres une image : plusieurs images, pas un saut.
          for (int i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 500));
          }
          expect(find.text(t.salle.videoSuspendue), findsWidgets);
          expect(tester.takeException(), isNull);
          await capturerVue(
            tester,
            'enseignant-image-coupee-$nom-${langue.languageCode}-light',
            finesse: 2,
          );
          await tester.pumpAndSettle();
        });
      }
    }
  });
}
