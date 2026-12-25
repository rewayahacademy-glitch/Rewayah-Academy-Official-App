// TABLETTE-ORDINATEUR, lot 3 (directeur, 24/12/2026 : « pour chaque appareil,
// les elements doivent etre dessines pour cet appareil, pas adaptes […] surtout
// pour les tablettes ») : la page Messages, une conversation ouverte, pour la
// famille, l'enseignant et la direction ; tablette debout d'abord.
//
// Donnees inventees (`messages_par_role.dart`). Saute sans CAPTURE_DIR.
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/tablette_messages_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

import '../support/ecrans_larges.dart';
import '../support/messages_par_role.dart';
import 'outil_capture.dart' hide stabiliser;

void main() {
  group('Captures TABLETTE-ORDINATEUR-3', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final RoleMessages role in RoleMessages.values) {
      final String nom = role.name;
      for (final Size taille in const <Size>[
        telephone,
        telephoneCouche,
        Size(740, 360),
        Size(744, 1133),
        tabletteDebout,
        Size(810, 1080),
        Size(820, 1180),
        Size(834, 1194),
        tabletteCouchee,
        ordinateur,
        grandOrdinateur,
      ]) {
        final int large = taille.width.toInt();
        testWidgets('$nom $large', (WidgetTester tester) async {
          await monterMessagesPour(tester, role, taille: taille);
          await capturerVue(tester, 'messages-$nom-$large');
        });

        testWidgets('$nom $large, aucune conversation ouverte', (
          WidgetTester tester,
        ) async {
          await monterMessagesPour(
            tester,
            role,
            taille: taille,
            ouverte: false,
          );
          await capturerVue(tester, 'liste-$nom-$large');
        });
      }

      for (final Size taille in const <Size>[tabletteDebout, Size(820, 1180)]) {
        final int large = taille.width.toInt();
        for (final double echelle in <double>[1.3, 2]) {
          testWidgets('$nom $large, texte x $echelle', (
            WidgetTester tester,
          ) async {
            await monterMessagesPour(
              tester,
              role,
              taille: taille,
              echelle: echelle,
            );
            await capturerVue(tester, 'messages-$nom-$large-x$echelle');
          });
        }

        testWidgets('$nom $large en arabe', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
          addTearDown(
            () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
          );
          await monterMessagesPour(tester, role, taille: taille, arabe: true);
          await capturerVue(tester, 'messages-$nom-$large-ar');
        });

        testWidgets('$nom $large sombre', (WidgetTester tester) async {
          await monterMessagesPour(
            tester,
            role,
            taille: taille,
            themeMode: ThemeMode.dark,
          );
          await capturerVue(tester, 'messages-$nom-$large-sombre');
        });
      }
    }
  });
}
