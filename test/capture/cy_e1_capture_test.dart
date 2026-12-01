// CY-E1 : captures de « Demandes de creneaux » (Par creneau, Une par une),
// a 390 et 1440, clair en francais et sombre en arabe, et du suivi de la
// famille avec un autre creneau propose. Rangees dans
// `docs/current/captures/E2E/CY-E1/<date>/`. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_suivi_demandes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/core/widgets/pile_cartes.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demandes_creneaux_page.dart';
import 'package:rewayah_academy/features/suivi_demandes/suivi_demandes_page.dart';

import '../support/faux_demandes_creneaux.dart';
import 'outil_capture.dart';

Widget _hote(
  Widget ecran, {
  required ThemeMode themeMode,
  List<Override> surcharges = const <Override>[],
}) => ProviderScope(
  overrides: surcharges,
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Builder(
        builder: (BuildContext context) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
          themeMode: themeMode,
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: GoRouter(
            initialLocation: '/',
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (BuildContext _, GoRouterState _) => ecran,
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('Capture : CY-E1', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (String, Size, ThemeMode, AppLocale) cas
        in <(String, Size, ThemeMode, AppLocale)>[
          ('390_fr_clair', const Size(390, 844), ThemeMode.light, AppLocale.fr),
          (
            '1440_fr_clair',
            const Size(1440, 900),
            ThemeMode.light,
            AppLocale.fr,
          ),
          ('390_ar_sombre', const Size(390, 844), ThemeMode.dark, AppLocale.ar),
          (
            '1440_ar_sombre',
            const Size(1440, 900),
            ThemeMode.dark,
            AppLocale.ar,
          ),
        ]) {
      testWidgets('demandes ${cas.$1}', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$4));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        fixerVueCapture(tester, cas.$2, 1);
        await tester.pumpWidget(
          _hote(
            const DemandesCreneauxPage(),
            themeMode: cas.$3,
            surcharges: surchargesDemandesCreneaux(FauxDemandesCreneaux()),
          ),
        );
        await stabiliser(tester);
        debugPrint('PNG ${await capturer(tester, 'par_creneau_${cas.$1}')}');
        await tester.tap(find.text(t.cy.uneParUne).first);
        await stabiliser(tester);
        debugPrint('PNG ${await capturer(tester, 'une_par_une_${cas.$1}')}');
      });

      testWidgets('famille ${cas.$1}', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$4));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        fixerVueCapture(tester, cas.$2, 1);
        final SuiviDemande d = SuiviDemande(
          demandeId: 'd1',
          eleveId: 'e1',
          prenom: 'Yusuf',
          etape: EtapeDemande.envoyee,
          creneau: CreneauDemande(
            occurrences: const <OccurrenceCreneau>[
              OccurrenceCreneau(jourIso: 2, heure: 19),
              OccurrenceCreneau(jourIso: 4, heure: 19),
              OccurrenceCreneau(jourIso: 6, heure: 19),
            ],
          ),
          fuseauIana: 'Europe/Paris',
          contreProposition: ContrePropositionFamille(
            jours: const <int>[1, 3, 5],
            heures: const <int>[18, 18, 18],
            echeance: DateTime.utc(2026, 12, 4, 10),
          ),
        );
        await tester.pumpWidget(
          _hote(
            PageShell(
              titre: t.suiviDemandes.titre,
              child: PileCartes(children: <Widget>[CarteDemande(demande: d)]),
            ),
            themeMode: cas.$3,
          ),
        );
        await stabiliser(tester);
        debugPrint('PNG ${await capturer(tester, 'famille_${cas.$1}')}');
      });
    }
  });
}
