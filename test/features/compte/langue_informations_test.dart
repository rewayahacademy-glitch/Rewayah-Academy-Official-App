// LANGUE-INFORMATIONS-EN-DUR (garde-cap, 12/11/2026) : le Compte dit la
// langue reellement choisie, et non plus « Francais » ecrit en dur.
//
// H12 (directeur, 18/12/2026 : « S'il y a des fonctionnalites doubles dans
// ces pages, tu les supprimes ») : la page Informations ne repete plus la
// langue en lecture seule ; elle se lit et se choisit a un seul endroit, la
// ligne « Langue » des Preferences du Compte. Ce fichier verifie la meme
// chose (la langue dite est la vraie, jamais le francais en dur) a cet
// endroit, et que la page Informations ne la repete plus.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/compte/compte_tuteur_page.dart';
import 'package:rewayah_academy/features/compte/informations_page.dart';

import '../../capture/outil_capture.dart';
import 'support_compte.dart';

Finder _dansLaPage(String texte) => find.descendant(
  of: find.byType(InformationsComptePage),
  matching: find.text(texte),
);

Finder _dansLeCompte(String texte) => find.descendant(
  of: find.byType(CompteTuteurPage),
  matching: find.text(texte),
);

Future<void> _langue(WidgetTester tester, AppLocale locale) async {
  await tester.runAsync(() => LocaleSettings.setLocale(locale));
  addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
}

void main() {
  group('LANGUE-INFORMATIONS-EN-DUR', () {
    testWidgets('en francais, le Compte dit « Français »', (
      WidgetTester tester,
    ) async {
      await _langue(tester, AppLocale.fr);
      await monterCompte(tester);
      expect(find.byType(CompteTuteurPage), findsOneWidget);
      expect(_dansLeCompte(t.commun.langue.francais), findsOneWidget);
      expect(_dansLeCompte(t.commun.langue.arabe), findsNothing);
    });

    testWidgets('en arabe, le Compte dit l arabe, jamais le francais', (
      WidgetTester tester,
    ) async {
      await _langue(tester, AppLocale.ar);
      await monterCompte(tester);
      expect(find.byType(CompteTuteurPage), findsOneWidget);
      expect(_dansLeCompte(t.commun.langue.arabe), findsOneWidget);
      expect(_dansLeCompte(t.compte.francais), findsNothing);
      expect(_dansLeCompte(t.commun.langue.francais), findsNothing);
    });

    testWidgets('H12 : la page Informations ne repete plus la langue', (
      WidgetTester tester,
    ) async {
      await _langue(tester, AppLocale.ar);
      await monterCompte(
        tester,
        depart: Routes.compteTuteurSousPage('informations'),
      );
      expect(find.byType(InformationsComptePage), findsOneWidget);
      expect(_dansLaPage(t.commun.langue.arabe), findsNothing);
      expect(_dansLaPage(t.commun.langue.francais), findsNothing);
    });
  });

  group('Capture : LANGUE-INFORMATIONS-EN-DUR', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final AppLocale locale in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double largeur in <double>[390, 1440]) {
        final String nom =
            'informations_${locale.languageCode}_${largeur.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          await _langue(tester, locale);
          await monterCompte(
            tester,
            depart: Routes.compteTuteurSousPage('informations'),
            taille: Size(largeur, 1000),
            direction: locale == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
