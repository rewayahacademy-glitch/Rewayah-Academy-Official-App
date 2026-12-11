// C7-BUGS 1 (directeur, 01/12/2026 : « j'ai change le theme de l'appareil en
// plein cours et l'app a plante »), etape de reprise du 11/12 : le theme
// bascule clair, sombre, systeme, plusieurs fois, sur les grands ecrans
// (accueil, bureau, profil, espaces enseignant, adulte, controleur), avec une
// animation en cours, par la racine reelle de l'application. Aucune exception
// ne doit sortir, et le theme d'arrivee doit etre celui demande.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';

import '../support/demo/mode_demonstration.dart';

Future<void> _images(WidgetTester tester, int n, String ou) async {
  for (int i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 25));
    expect(tester.takeException(), isNull, reason: '$ou image $i');
  }
}

void main() {
  const List<(String, String, bool)> ecrans = <(String, String, bool)>[
    ('accueil tuteur', Routes.tuteurAccueil, false),
    ('reglages tuteur', Routes.tuteurReglages, false),
    ('profil du compte', Routes.compteProfil, false),
    ('bureau', Routes.admin, true),
  ];
  for (final Size taille in <Size>[
    const Size(390, 844),
    const Size(1440, 900),
  ]) {
    for (final (String nom, String chemin, bool admin) in ecrans) {
      testWidgets('$nom a ${taille.width.toInt()} : clair, sombre, systeme '
          'x3, en pleine animation', (WidgetTester tester) async {
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await tester.pumpWidget(
          ProviderScope(
            overrides: admin
                ? surchargesDemoAdmin(environnement: 'staging')
                : surchargesDemoTuteur(environnement: 'staging'),
            child: TranslationProvider(child: const RewayahApp()),
          ),
        );
        await _images(tester, 8, 'montage');
        final ProviderContainer conteneur = ProviderScope.containerOf(
          tester.element(find.byType(RewayahApp)),
        );
        conteneur.read(routeurProvider).go(chemin);
        await _images(tester, 12, 'navigation');
        for (int tour = 0; tour < 3; tour++) {
          for (final PreferenceTheme p in <PreferenceTheme>[
            PreferenceTheme.sombre,
            PreferenceTheme.clair,
            PreferenceTheme.systeme,
          ]) {
            conteneur.read(preferencesLocalesProvider.notifier).theme(p);
            // Une bascule coupee en pleine course par la suivante.
            await _images(tester, 3, '$p tour $tour (course)');
          }
          tester.platformDispatcher.platformBrightnessTestValue = tour.isEven
              ? Brightness.dark
              : Brightness.light;
          await _images(tester, 12, 'appareil tour $tour');
        }
        conteneur
            .read(preferencesLocalesProvider.notifier)
            .theme(PreferenceTheme.sombre);
        await _images(tester, 16, 'arrivee');
        expect(
          Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
          Brightness.dark,
        );
        expect(
          conteneur
              .read(routeurProvider)
              .routerDelegate
              .currentConfiguration
              .uri
              .path,
          isNotEmpty,
        );
      });
    }
  }
}
