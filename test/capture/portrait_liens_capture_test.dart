// PORTRAIT-LIENS (directeur, 29/11/2026) : captures R3. Des pages de la
// direction a 390 en portrait et a 844 x 390 en paysage, sous la vraie
// coquille. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

import '../support/demo/mode_demonstration.dart';
import 'outil_capture.dart';

Future<void> _monter(WidgetTester tester, String adresse) async {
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
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('PORTRAIT-LIENS', skip: sautSansCapture, () {
    final List<(String, String)> pages = <(String, String)>[
      ('operations-pilotage', Routes.adminOperationsPilotage),
      ('operations-communications', Routes.adminOperationsCommunications),
      ('classes-groupes', Routes.adminOperationsGroupes),
      ('finance-paiements', '/admin/finance/paiements'),
      ('configuration-regles', '/admin/configuration/regles'),
    ];
    for (final (String nom, String adresse) in pages) {
      for (final (String cadre, Size taille) in <(String, Size)>[
        ('390', const Size(390, 844)),
        ('844x390', const Size(844, 390)),
      ]) {
        testWidgets('$nom $cadre', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          await _monter(tester, adresse);
          debugPrint('PNG ${await capturerVue(tester, '${nom}_$cadre')}');
        });
      }
    }
  });
}
