// L'historique avec un an de cours et trois enfants, un mois a la fois : chez
// la famille, l'eleve et l'eleve adulte. Donnees inventees.
//
//   CAPTURE_DIR=... flutter test --no-pub \
//     test/capture/historique_mois_capture_test.dart
//
// Saute sans CAPTURE_DIR. La page validee par le directeur le 25/12/2026 est le
// modele : docs/current/captures/E2E/historique-mois.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

import '../support/historique_d_un_an.dart';
import '../support/mois_de_cours.dart';
import 'outil_capture.dart';

/// La hauteur de l'image de telephone : la page entiere.
const Map<LecteurDUnAn, double> _hauteurs = <LecteurDUnAn, double>{
  LecteurDUnAn.famille: 1572,
  LecteurDUnAn.eleve: 1290,
  LecteurDUnAn.adulte: 844,
};

Future<void> _monter(
  WidgetTester tester, {
  required Size taille,
  AppLocale langue = AppLocale.fr,
  LecteurDUnAn lecteur = LecteurDUnAn.famille,
  ThemeMode theme = ThemeMode.light,
  double echelle = 1,
}) async {
  masquerRubanDebug();
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  fixerVueCapture(tester, taille, 2);
  await monterHistoriqueDUnAn(
    tester,
    lecteur: lecteur,
    langue: langue,
    theme: theme,
    echelle: echelle,
    cadre: cadreCapture,
  );
  expect(tester.takeException(), isNull);
}

Future<void> _png(WidgetTester tester, String nom) async =>
    debugPrint('PNG ${await capturer(tester, 'mois_$nom')}');

void main() {
  group('Historique, un an et trois enfants', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final LecteurDUnAn l in LecteurDUnAn.values) {
        for (final (Size taille, ThemeMode theme) in <(Size, ThemeMode)>[
          (Size(390, _hauteurs[l]!), ThemeMode.light),
          (Size(390, _hauteurs[l]!), ThemeMode.dark),
          (const Size(1280, 1290), ThemeMode.light),
        ]) {
          final String nom =
              '${l.name}_${langue.name}_${taille.width.round()}'
              '${theme == ThemeMode.dark ? '_sombre' : ''}';
          testWidgets(nom, (WidgetTester tester) async {
            await _monter(
              tester,
              taille: taille,
              langue: langue,
              lecteur: l,
              theme: theme,
            );
            await _png(tester, nom);
          });
        }
      }
    }

    for (final (String nom, Size taille, double echelle, AppLocale langue)
        in <(String, Size, double, AppLocale)>[
          ('320', const Size(320, 1700), 1, AppLocale.fr),
          ('390_x15', const Size(390, 2300), 1.5, AppLocale.fr),
          ('390_x2', const Size(390, 3000), 2, AppLocale.fr),
          ('320_x2_ar', const Size(320, 3300), 2, AppLocale.ar),
          ('768', const Size(768, 1300), 1, AppLocale.fr),
          ('1440', const Size(1440, 1300), 1, AppLocale.fr),
        ]) {
      testWidgets('tenue $nom', (WidgetTester tester) async {
        await _monter(tester, taille: taille, echelle: echelle, langue: langue);
        await _png(tester, 'tenue_$nom');
      });
    }

    testWidgets('le jour touche', (WidgetTester tester) async {
      await _monter(tester, taille: const Size(390, 1640));
      for (final int jour in <int>[7, 16, 21, 11]) {
        await toucherLeJour(tester, jour);
        await _png(tester, 'jour_$jour');
      }
      await tournerLeMois(tester);
      await _png(tester, 'novembre');
    });
  });
}
