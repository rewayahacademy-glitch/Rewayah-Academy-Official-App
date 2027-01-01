// Les ecrans d'un mois en pause, a 390, 1280 et 1440, en francais et en arabe :
// le Foyer, les Finances (avec et sans dette), les acces, et les feuilles de la
// direction. Donnees d'essai seulement.
//
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/calendrier/port_calendrier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;

import '../support/calendrier_pauses_faux.dart';
import '../support/monter_admin_demo.dart';
import '../support/pause_facture.dart';
import 'outil_capture.dart';

void main() {
  group('Capture PAUSE-FACTURE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double largeur in <double>[390, 1280, 1440]) {
        final String fin = '${largeur.toInt()}-${langue.languageCode}';
        final bool tel = largeur < 600;
        for (final (String nom, String route) in <(String, String)>[
          ('foyer', Routes.tuteurFoyer),
          ('finances', Routes.ficheEleveSousPage(enPause, 'finances')),
          (
            'finances-dette',
            Routes.ficheEleveSousPage(enPauseAvecDette, 'finances'),
          ),
          (
            'finances-reporte',
            Routes.ficheEleveSousPage(pauseAVenir, 'finances'),
          ),
          ('acces', Routes.ficheEleveSousPage(enPause, 'acces')),
          ('compte-acces', Routes.compteTuteurSousPage('acces')),
        ]) {
          testWidgets('$nom $fin', (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            await monterFoyerPause(
              tester,
              route,
              taille: Size(
                largeur,
                nom == 'foyer'
                    ? (tel ? 2300 : 1500)
                    : tel
                    ? 1200
                    : 900,
              ),
            );
            for (int i = 0; i < 6; i++) {
              await tester.pump(const Duration(milliseconds: 500));
            }
            await capturerVue(tester, '$nom-$fin');
          });
        }

        for (final (
              String nom,
              DateTime jour,
              Map<String, Object?> demande,
              Finder Function() ou,
            )
            in <(String, DateTime, Map<String, Object?>, Finder Function())>[
              (
                'direction-exception',
                DateTime(2027, 1, 12),
                const <String, Object?>{},
                () => find.byKey(const ValueKey<String>('pause-exception')),
              ),
              (
                'direction-mois-a-venir',
                DateTime(2027, 1, 12),
                const <String, Object?>{
                  'demandee_le': '2027-01-11T09:00:00+00:00',
                  'repondre_avant': '2027-01-14',
                  'mois_commence': false,
                },
                () => find.text('Mariam Benali').first,
              ),
              (
                'direction-mois-deja-paye',
                DateTime(2027, 1, 12),
                const <String, Object?>{
                  'demandee_le': '2027-01-11T09:00:00+00:00',
                  'repondre_avant': '2027-01-14',
                  'mois_commence': false,
                  'mois_paye': true,
                  'dette_avant': true,
                },
                () => find.text('Mariam Benali').first,
              ),
              (
                'direction-mois-commence',
                DateTime(2027, 2),
                const <String, Object?>{
                  'demandee_le': '2027-01-29T09:00:00+00:00',
                  'repondre_avant': '2027-02-01',
                  'mois_commence': true,
                },
                () => find.text('Mariam Benali').first,
              ),
            ]) {
          testWidgets('$nom $fin', (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            await monterAdminDemo(
              tester,
              route: Routes.adminPedagogieCalendrier,
              taille: Size(largeur, tel ? 1500 : 900),
              direction: langue == AppLocale.ar ? TextDirection.rtl : null,
              plus: <Override>[
                portCalendrierDirectionProvider.overrideWithValue(
                  FauxCalendrierDirection(),
                ),
                portPausesProvider.overrideWithValue(
                  FausPauses(
                    file: filePauseServeur(regle: true, demande: demande),
                  ),
                ),
                horlogeFormulairesProvider.overrideWithValue(() => jour),
              ],
            );
            await tester.tap(find.text(t.calendrier.sections.pauses));
            for (int i = 0; i < 4; i++) {
              await tester.pump(const Duration(milliseconds: 500));
            }
            await tester.tap(ou());
            for (int i = 0; i < 4; i++) {
              await tester.pump(const Duration(milliseconds: 500));
            }
            await capturerVue(tester, '$nom-$fin');
          });
        }
      }
    }
  });
}
