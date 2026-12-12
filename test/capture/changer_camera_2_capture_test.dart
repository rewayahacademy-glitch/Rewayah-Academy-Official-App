// CHANGER-CAMERA-2 : le menu « Plus » de la salle avec « Changer de camera »,
// en 390 px, clair et sombre, donnees de demonstration. Saute sans
// CAPTURE_DIR.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/salle_seance/changer_camera_2_test.dart'
    show
        iPadCouche,
        monterSalleCamera,
        ouvrirBibliothequeOrdinateur,
        ouvrirMenuPlus;
import '../support/mushaf_15l.dart' show chargerPoliceMadina15;
import 'outil_capture.dart';

void main() {
  group('Capture : CHANGER-CAMERA-2, menu Plus', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });

    for (final (ThemeMode theme, String nom) in <(ThemeMode, String)>[
      (ThemeMode.light, 'clair'),
      (ThemeMode.dark, 'sombre'),
    ]) {
      testWidgets('390 : menu Plus, $nom', (WidgetTester tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await monterSalleCamera(tester, cameraOuverte: true, theme: theme);
        await ouvrirMenuPlus(tester);
        await stabiliser(tester);
        await capturer(tester, 'menu_plus_changer_camera_390_$nom');
      });
    }

    testWidgets('1194 x 834 : iPad couche, Bibliotheque', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await monterSalleCamera(tester, cameraOuverte: true, taille: iPadCouche);
      await ouvrirBibliothequeOrdinateur(tester);
      await stabiliser(tester);
      await capturer(tester, 'ipad_couche_changer_camera_1194');
    });
  });
}
