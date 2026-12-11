import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  const tailles = <Size>[Size(390, 844), Size(844, 390), Size(768, 1024), Size(1024, 768), Size(1280, 800), Size(1440, 900)];
  for (final role in ['teacher', 'student']) {
    for (final t in tailles) {
      testWidgets('$role ${t.width.toInt()}x${t.height.toInt()}', (tester) async {
        await monterScene(tester, role: role, taille: t, theme: ThemeMode.light);
        await capturerVue(tester, '${role}_${t.width.toInt()}x${t.height.toInt()}_c');
      });
    }
  }
}
