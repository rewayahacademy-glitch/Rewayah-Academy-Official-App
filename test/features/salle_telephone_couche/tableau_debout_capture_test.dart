// TABLEAU-DEBOUT (directeur, 25/12/2026 : « Quand le telephone est en vertical,
// il n'y a pas d'action pour activer le tableau »). Saute sans CAPTURE_DIR.
// Prenoms inventes.
//
//   CAPTURE_DIR=docs/current/captures/E2E/SALLE-TABLEAU-DEBOUT flutter test \
//     test/features/salle_telephone_couche/tableau_debout_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart'
    show EtatSalle;

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart' show FauxMoteurSalle;
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import 'harnais_couche.dart';

void main() {
  group('TABLEAU-DEBOUT captures', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final (Size taille, EdgeInsets zone) in taillesDebout) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        for (final double echelle in <double>[1, 2]) {
          for (final Surface surface in <Surface>[
            Surface.tableau,
            Surface.coran,
          ]) {
            for (final String geste in <String>['', 'trait', 'plus']) {
              // Ouvrir, depuis la page qu'on lit : « Plus » avant d'ecrire.
              final bool lire = geste == 'plus' && surface == Surface.coran;
              final String nom =
                  '${surface.name}-${taille.width.toInt()}-'
                  '${langue.languageCode}-x${echelle.toInt()}'
                  '${geste.isEmpty ? '' : '-$geste'}';
              testWidgets(nom, (WidgetTester tester) async {
                await tester.runAsync(() => LocaleSettings.setLocale(langue));
                await ouvrirCouchee(
                  tester,
                  taille: taille,
                  zone: zone,
                  surface: surface,
                  echelle: echelle,
                  ecrire: !lire,
                  densite: 2,
                );
                if (geste.isNotEmpty) await toucherCouche(tester, geste);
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
      }
    }
    for (final (Size taille, EdgeInsets zone) in taillesDebout) {
      for (final double echelle in <double>[1, 2]) {
        final String nom = 'huit-${taille.width.toInt()}-x${echelle.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          await ouvrirCouchee(
            tester,
            taille: taille,
            zone: zone,
            surface: Surface.tableau,
            echelle: echelle,
            eleves: 8,
            densite: 2,
          );
          await capturer(tester, nom);
        });
      }
    }
    // Le reseau coupe, la camera refusee : a l'arrivee, puis une fois lu.
    for (final (Size taille, EdgeInsets zone) in taillesDebout) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        for (final String cas in <String>[
          'reseau',
          'reseau-lu',
          'camera',
          'reseau-coran',
          'reseau-coran-x2',
        ]) {
          final String nom =
              '$cas-${taille.width.toInt()}-${langue.languageCode}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            final FauxMoteurSalle moteur = await ouvrirCouchee(
              tester,
              taille: taille,
              zone: zone,
              surface: cas.contains('coran') ? Surface.coran : Surface.tableau,
              echelle: cas.endsWith('x2') ? 2 : 1,
              camera: cas != 'camera',
              densite: 2,
            );
            if (cas == 'camera') {
              moteur.erreurCamera = StateError('NotAllowedError');
              salleMontee(tester).actions.onCamera!();
            } else {
              moteur.poser(EtatSalle.reconnexion);
            }
            await tester.pump();
            for (int i = 0; i < (cas == 'reseau-lu' ? 100 : 10); i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            await capturer(tester, nom);
          });
        }
      }
    }
  });
}
