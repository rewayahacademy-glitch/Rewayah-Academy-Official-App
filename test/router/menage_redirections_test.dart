// V1-MENAGE (directeur, 29/11/2026) : les pages remplacees n'existent plus, leurs
// anciennes adresses (notifications deja envoyees, favoris) menent a la page qui
// les remplace. Le routeur est monte pour de vrai, en demonstration.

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

late GoRouter _routeur;

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _ouvrir(WidgetTester tester, String adresse) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1280, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: surchargesDemoAdmin(environnement: 'staging'),
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) {
            _routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: _routeur,
            );
          },
        ),
      ),
    ),
  );
  await _laisser(tester);
  _routeur.go(adresse);
  await _laisser(tester);
}

String get _chemin => _routeur.routerDelegate.currentConfiguration.uri.path;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  final Map<String, String> anciennes = <String, String>{
    // L'Espace de traitement n'etait qu'une file de renvoi.
    Routes.adminOperationsTraitement: RoutesGestionEleves.inscriptions,
    // La racine d'Operations ouvre sa premiere page de la barre (CL-E1 :
    // les offres ont rejoint Classes, la premiere est maintenant les
    // Communications).
    Routes.adminOperations: Routes.adminCommunicationsAnnonces,
    // Les demandes d'admission (notifications deja envoyees).
    Routes.adminPersonnesAdmissions: RoutesGestionEleves.inscriptions,
  };

  anciennes.forEach((String ancienne, String nouvelle) {
    testWidgets('$ancienne ouvre $nouvelle', (WidgetTester tester) async {
      await _ouvrir(tester, ancienne);
      expect(_chemin, nouvelle);
      expect(tester.takeException(), isNull);
    });
  });

  // LOT 3B, ligne 90 (13/12/2026) : les acces echus des familles n'ont
  // qu'une page, Familles sur le signal `acces_echu` ; ceux d'une vue de
  // l'equipe restent dans Comptes.
  testWidgets('comptes?filtre=echus ouvre Familles, acces echus', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, '${Routes.adminPersonnesComptes}?filtre=echus');
    expect(
      _routeur.routerDelegate.currentConfiguration.uri.toString(),
      Routes.adminPersonnesComptesEchus,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('les acces echus d’une vue de l’equipe restent dans Comptes', (
    WidgetTester tester,
  ) async {
    await _ouvrir(
      tester,
      '${Routes.adminPersonnesComptes}?vue=enseignants&filtre=echus',
    );
    expect(_chemin, Routes.adminPersonnesComptes);
    expect(tester.takeException(), isNull);
  });
}
