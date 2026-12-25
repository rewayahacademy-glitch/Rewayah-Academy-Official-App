// SOURATES : la feuille d'un eleve dans le cahier, avec les sourates des bases
// a cocher. Donnees fictives : le brouillon de demonstration de l'enseignant et
// les 17 sourates des bases, dont 3 deja validees. 390, clair, sombre et arabe.
//
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/sourates_classe.dart';

import '../support/demo/enseignant_demo.dart';
import 'outil_capture.dart';

/// Les dix-sept sourates des bases, dans l'ordre d'etude.
const List<int> _bases = <int>[
  1, 114, 113, 112, 111, 110, 109, 108, 107, //
  106, 105, 104, 103, 102, 101, 100, 99,
];

List<SourateBases> _sourates() => <SourateBases>[
  for (final (int i, int numero) in _bases.indexed)
    SourateBases(ordre: i + 1, numero: numero, validee: i < 3),
];

void main() {
  group('Capture : sourates du cahier', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String nom, AppLocale langue, ThemeMode theme)
        in <(String, AppLocale, ThemeMode)>[
          ('clair', AppLocale.fr, ThemeMode.light),
          ('sombre', AppLocale.fr, ThemeMode.dark),
          ('arabe', AppLocale.ar, ThemeMode.light),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        fixerVueCapture(tester, const Size(390, 2400), 2);
        final BrouillonCahier brouillon =
            DonneesEnseignantDemo.brouillonCahier();
        final ParticipantBrouillon eleve = brouillon.participants.first;
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: FeuilleAjusterCahier(
                  participant: eleve,
                  brouillon: brouillon,
                  decision: DecisionEleve(
                    studentId: eleve.membre.studentId,
                    souratesValidees: const <int>{112},
                  ),
                  sourates: _sourates(),
                ),
              ),
            ),
            themeMode: theme,
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'cahier_sourates_$nom')}');
      });
    }
  });
}
