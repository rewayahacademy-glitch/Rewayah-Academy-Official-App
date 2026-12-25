// TABLETTE-ORDINATEUR, lot 2 (directeur, 24/12/2026 : « pour chaque appareil,
// les elements doivent etre dessines pour cet appareil, pas adaptes […] surtout
// pour les tablettes ») : les quatre listes de la direction, Eleves, Familles,
// Classes et Inscriptions, a la tablette debout et couchee, a l'ordinateur, au
// telephone couche (l'application le traite en petite tablette) et au telephone
// debout, qui ne change pas.
//
// Donnees inventees (`listes_direction_demo.dart`). Saute sans CAPTURE_DIR.
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/tablette_ordinateur_lot2_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';

import '../support/listes_direction_demo.dart';
import '../support/monter_admin_demo.dart' show monterAdminDemo;
import 'outil_capture.dart';

const Size _telephone = Size(390, 844);
const Size _telephoneCouche = Size(844, 390);
const Size _debout = Size(768, 1024);
const Size _couchee = Size(1024, 768);
const Size _petitOrdinateur = Size(1200, 800);
const Size _ordinateur = Size(1280, 800);
const Size _grandOrdinateur = Size(1440, 900);

const List<(String, String)> _pages = <(String, String)>[
  ('eleves', RoutesGestionEleves.eleves),
  ('familles', RoutesGestionEleves.familles),
  ('classes', RoutesGestionEleves.classes),
  ('inscriptions', RoutesGestionEleves.inscriptions),
];

void main() {
  group('Captures TABLETTE-ORDINATEUR-2', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (String nom, String adresse) in _pages) {
      for (final Size taille in const <Size>[
        _telephone,
        _telephoneCouche,
        _debout,
        _couchee,
        _petitOrdinateur,
        _ordinateur,
        _grandOrdinateur,
      ]) {
        testWidgets('$nom ${taille.width.toInt()}', (
          WidgetTester tester,
        ) async {
          await monterAdminDemo(
            tester,
            route: adresse,
            taille: taille,
            plus: surchargesListesDirection(),
          );
          await capturerVue(tester, '$nom-${taille.width.toInt()}');
        });
      }
    }

    // Les classes en cartes, a chaque largeur ou leur nombre par rangee compte.
    for (final Size taille in const <Size>[
      _telephone,
      _debout,
      _couchee,
      _petitOrdinateur,
      _ordinateur,
    ]) {
      final int large = taille.width.toInt();
      for (final String presentation in <String>['Grille', 'Par horaire']) {
        testWidgets('classes $large $presentation', (
          WidgetTester tester,
        ) async {
          await monterAdminDemo(
            tester,
            route: RoutesGestionEleves.classes,
            taille: taille,
            plus: surchargesListesDirection(),
          );
          await tester.tap(find.text(presentation).last);
          await stabiliser(tester);
          await capturerVue(
            tester,
            'etat-classes-$large-${presentation.toLowerCase().replaceAll(' ', '-')}',
          );
        });
      }
    }

    // Les memes pages dans leurs autres etats : ce qu'une capture de la page
    // au repos ne montre pas.
    for (final Size taille in const <Size>[
      _telephone,
      _debout,
      _couchee,
      _ordinateur,
    ]) {
      final int large = taille.width.toInt();
      for (final (String nom, String adresse) in _pages) {
        testWidgets('$nom $large texte agrandi', (WidgetTester tester) async {
          await monterAdminDemo(
            tester,
            route: adresse,
            taille: taille,
            echelle: 2,
            plus: surchargesListesDirection(),
          );
          await capturerVue(tester, 'etat-$nom-$large-x2');
        });

        testWidgets('$nom $large en arabe', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
          addTearDown(
            () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
          );
          await monterAdminDemo(
            tester,
            route: adresse,
            taille: taille,
            plus: surchargesListesDirection(),
          );
          await capturerVue(tester, 'etat-$nom-$large-ar');
        });
      }

      if (taille == _telephone) continue;
      testWidgets('eleves $large avec des lignes retenues', (
        WidgetTester tester,
      ) async {
        await monterAdminDemo(
          tester,
          route: RoutesGestionEleves.eleves,
          taille: taille,
          plus: surchargesListesDirection(),
        );
        for (final int i in <int>[1, 2]) {
          await tester.tap(find.byType(CaseACocher).at(i));
          await stabiliser(tester);
        }
        await capturerVue(tester, 'etat-eleves-$large-retenus');
      });
    }
  });
}
