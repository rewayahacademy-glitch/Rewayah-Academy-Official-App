// TABLEAU-COUCHE (directeur, 25/12/2026 : « le probleme c'est son affichage,
// tellement bordelique, tout s'affiche dans tous les sens sans aucun ordre
// logique ») : le tableau et l'ecriture sur une page, telephone couche.
// Saute sans CAPTURE_DIR. Prenoms inventes.
//
//   CAPTURE_DIR=docs/current/captures/E2E/SALLE-TABLEAU-COUCHE flutter test \
//     test/features/salle_telephone_couche/tableau_couche_capture_test.dart

import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle_seance/salle_seance.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import 'harnais_couche.dart';

void main() {
  final String prefixe = Platform.environment['CAPTURE_PREFIXE'] ?? 'apres';
  group('TABLEAU-COUCHE captures', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final (Size taille, EdgeInsets zone) in taillesCouchees) {
        for (final Surface surface in <Surface>[
          Surface.tableau,
          Surface.coran,
        ]) {
          final String nom =
              '$prefixe-${surface.name}-${taille.width.toInt()}-'
              '${langue.languageCode}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            await ouvrirCouchee(
              tester,
              taille: taille,
              zone: zone,
              surface: surface,
              densite: 2,
            );
            // Un debordement est dit par son bandeau raye a l'image.
            final Object? defaut = tester.takeException();
            if (defaut != null) {
              debugPrint(
                'DEBORDE $nom : ${defaut.toString().split('\n').first}',
              );
            }
            await capturer(tester, nom);
          });
        }
      }
    }

    for (final (Size taille, EdgeInsets zone) in taillesCouchees) {
      for (final Surface surface in <Surface>[Surface.tableau, Surface.coran]) {
        final String nom =
            '$prefixe-eleve-${surface.name}-${taille.width.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          await ouvrirEleveCouche(
            tester,
            taille: taille,
            zone: zone,
            surface: surface,
            densite: 2,
          );
          await capturer(tester, nom);
        });
      }
    }

    for (final (Size taille, EdgeInsets zone) in taillesCouchees.skip(2)) {
      for (final int eleves in <int>[4, 8]) {
        final String nom = '$prefixe-classe-${taille.width.toInt()}-$eleves';
        testWidgets(nom, (WidgetTester tester) async {
          await ouvrirCouchee(
            tester,
            taille: taille,
            zone: zone,
            surface: Surface.classe,
            densite: 2,
            eleves: eleves,
          );
          final Object? defaut = tester.takeException();
          if (defaut != null) debugPrint('DEBORDE $nom');
          await capturer(tester, nom);
        });
      }
    }

    // Les menus et les cas extremes, apres seulement.
    if (prefixe != 'apres') return;
    for (final (
          String nom,
          Size taille,
          EdgeInsets zone,
          Surface surface,
          double echelle,
          AppLocale langue,
          String geste,
        )
        in <(String, Size, EdgeInsets, Surface, double, AppLocale, String)>[
          for (final (Size taille, EdgeInsets zone) in taillesCouchees)
            for (final String g in <String>['plus', 'trait', 'eleves'])
              (
                '$g-${taille.width.toInt()}',
                taille, zone, Surface.tableau, 1, AppLocale.fr, g, //
              ),
          for (final (Size taille, EdgeInsets zone) in taillesCouchees)
            (
              'x2-${taille.width.toInt()}',
              taille, zone, Surface.tableau, 2, AppLocale.ar, 'plus', //
            ),
          (
            'pointeur-844', const Size(844, 390), taillesCouchees[2].$2,
            Surface.coran, 1, AppLocale.fr, 'pointeur', //
          ),
          for (final (Size taille, EdgeInsets zone) in taillesCourtes)
            for (final (String g, AppLocale langue) in <(String, AppLocale)>[
              ('', AppLocale.fr),
              ('', AppLocale.ar),
              ('plus', AppLocale.fr),
              ('trait', AppLocale.ar),
            ])
              (
                'court-${taille.height.toInt()}-${g.isEmpty ? 'repos' : g}-'
                    '${langue.languageCode}',
                taille, zone, Surface.tableau, 1, langue, g, //
              ),
          for (final (Size taille, EdgeInsets zone) in <(Size, EdgeInsets)>[
            taillesCouchees[0],
            taillesCouchees[2],
            taillesCourtes[2],
          ])
            for (final AppLocale langue in <AppLocale>[
              AppLocale.fr,
              AppLocale.ar,
            ])
              (
                'recite-${taille.width.toInt()}x${taille.height.toInt()}-'
                    '${langue.languageCode}',
                taille, zone, Surface.coran, 1, langue, 'recite', //
              ),
          (
            'temps-844', const Size(844, 390), taillesCouchees[2].$2,
            Surface.tableau, 1, AppLocale.fr, 'temps', //
          ),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await ouvrirCouchee(
          tester,
          taille: taille,
          zone: zone,
          surface: surface,
          echelle: echelle,
          densite: 2,
        );
        if (geste == 'recite') {
          final SalleSeance salle = salleMontee(tester);
          salle.actions.onChoisirPourReciter!(salle.vue.eleves.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
        } else if (geste.isNotEmpty) {
          await toucherCouche(tester, geste);
        }
        await capturer(tester, 'menu-$nom');
      });
    }
  });
}
