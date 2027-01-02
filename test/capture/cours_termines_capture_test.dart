// Les cours termines sur le planning de la direction (lot COURS-TERMINES,
// 02/01/2027). Personnes inventees. Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/absences_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';
import 'package:rewayah_academy/features/demo/planning_incidents_demo.dart';

import '../support/banc_absences_eleve.dart';

import '../support/faux_absences_eleve.dart';
import 'outil_capture.dart';

void main() {
  group('Capture : cours termines', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (AppLocale langue, ThemeMode theme, double largeur)
        in const <(AppLocale, ThemeMode, double)>[
          (AppLocale.fr, ThemeMode.light, 390),
          (AppLocale.ar, ThemeMode.dark, 390),
          (AppLocale.fr, ThemeMode.light, 1280),
        ]) {
      final String suite =
          '${largeur.toInt()}-${langue.languageCode}-${theme.name}';
      testWidgets(suite, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await monterAbsences(
          tester,
          PlanningPage(semaineInitiale: DateTime(2027, 1, 4)),
          port: FauxAbsencesEleve(
            const AbsencesLues(eleves: <EleveEtAbsences>[]),
          ),
          theme: theme,
          taille: Size(largeur, 1100),
          plus: <Override>[
            portPlanningDirectionProvider.overrideWithValue(
              PlanningDirectionDemo(maintenant: () => DateTime(2027, 1, 11)),
            ),
          ],
        );
        await laisserAbsences(tester);
        await capturerVue(tester, 'planning-$suite');
      });
    }
  });
}
