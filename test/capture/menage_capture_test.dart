// V1-MENAGE (directeur, 29/11/2026) : captures R3 de la barre de la console et
// des pages qui restent apres le menage, a 1280 et a 390. Sautees sans
// CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

import '../support/demo/mode_demonstration.dart';
import '../support/selecteur_section.dart';
import 'outil_capture.dart';

Future<GoRouter> _monter(WidgetTester tester, String adresse) async {
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: surchargesDemoAdmin(environnement: 'staging'),
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(adresse);
  await stabiliser(tester);
  await stabiliser(tester);
  return routeur;
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  final List<(String, String)> pages = <(String, String)>[
    ('equipe', RoutesGestionEleves.equipe),
    ('eleves-familles', RoutesGestionEleves.familles),
    ('reprises', Routes.adminPersonnesReprises),
    ('operations-offres', Routes.adminOperations),
    ('dossiers-a-valider', Routes.adminPersonnesDossiers),
    ('inscriptions', RoutesGestionEleves.inscriptions),
    ('demandes-des-familles', Routes.adminOperationsDemandes),
    ('securite', Routes.adminSecuriteAudit),
    ('finance', Routes.adminFinance),
    ('personnes-redirige', Routes.adminPersonnes),
  ];

  group('V1-MENAGE', skip: sautSansCapture, () {
    for (final (String nom, String adresse) in pages) {
      for (final Size vue in const <Size>[Size(1280, 800), Size(390, 844)]) {
        testWidgets('$nom ${vue.width.toInt()}', (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(AppLocale.fr);
          fixerVueCapture(tester, vue, 1);
          await _monter(tester, adresse);
          debugPrint(
            'PNG ${await capturerVue(tester, '${nom}_${vue.width.toInt()}')}',
          );
        });
      }
    }

    // Directeur, 29/11/2026 : en portrait, l'Equipe de la direction s'atteint
    // par la sous-navigation des Candidatures (meme liste que le panneau).
    testWidgets('equipe par la sous-navigation 390', (
      WidgetTester tester,
    ) async {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      fixerVueCapture(tester, const Size(390, 844), 1);
      await _monter(tester, Routes.adminPersonnesCandidatures);
      debugPrint(
        'PNG ${await capturerVue(tester, 'equipe_depuis_candidatures_390_avant')}',
      );
      await choisirSection(tester, t.ge.barre.equipeDirection);
      await stabiliser(tester);
      debugPrint(
        'PNG ${await capturerVue(tester, 'equipe_depuis_candidatures_390')}',
      );
    });
  });
}
