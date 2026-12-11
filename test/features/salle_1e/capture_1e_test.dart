// SALLE-1E : captures de preuve de la revue UX (donnees de demonstration).
//   CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1E flutter test \
//     test/features/salle_1e/capture_1e_test.dart
// Chaque image : `<taille>-<profil>-<theme>-<scene>.png`.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';

const List<Size> tailles1e = <Size>[
  Size(390, 844),
  Size(844, 390),
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('SALLE-1E : captures de la scene', skip: sautSansCapture, () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final (String profil, String role, InterfaceMode mode) p
          in <(String, String, InterfaceMode)>[
            ('enseignant', 'teacher', InterfaceMode.standard),
            ('adulte', 'student', InterfaceMode.standard),
            ('enfant', 'student', InterfaceMode.enfant),
          ]) {
        for (final Size taille in tailles1e) {
          testWidgets('${_n(taille)} ${p.$1} ${theme.name} : Coran', (
            WidgetTester tester,
          ) async {
            await monterScene(
              tester,
              role: p.$2,
              taille: taille,
              theme: theme,
              mode: p.$3,
            );
            await capturerVue(
              tester,
              '${_n(taille)}-${p.$1}-${theme.name}-coran',
            );
          });
        }
      }
    }
  });
}
