// Captures de recette SALLE-DECOMPTE-BARRE (directeur, 16/12/2026) : la vraie
// salle (`SallePage`, faux moteur, la page 42 presentee a la classe), au
// telephone 390, en francais et en arabe, chez l'enseignant et chez l'eleve,
// a « 0:06 » : le decompte dans la barre du haut, a la place du temps.
// Aussi la salle sans page (scene), ou la mention permanente partage la
// rangee de la barre.
//
// **Captures de test, pas de la vraie application** : faux moteur, horloge
// figee. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

import '../features/salle_decompte_barre/harnais_decompte.dart';
import 'outil_capture.dart';

void main() {
  group('Capture : SALLE-DECOMPTE-BARRE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    final DateTime avant = finDecompte.subtract(const Duration(minutes: 5));
    for (final bool page in <bool>[true, false]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        for (final (String role, String nomRole) in <(String, String)>[
          ('teacher', 'enseignant'),
          ('student', 'eleve'),
        ]) {
          final String nom =
              'decompte_${page ? 'page' : 'scene'}_${nomRole}_390_${langue.name}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            final (_, void Function(DateTime) regler) =
                await monterSalleDecompte(tester, role, page: page);
            await allerA(tester, regler, avant, instantDecompte);
            expect(find.text('0:06'), findsOneWidget);
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturer(tester, nom)}');
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });
}
