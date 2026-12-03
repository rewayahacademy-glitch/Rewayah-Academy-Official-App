// CY-E2 : captures de la page d'une demande de creneau (ce que la direction
// ouvre depuis la notification et depuis la liste), a 390, 1280 et 1440,
// clair en francais et sombre en arabe : la demande d'une famille dont le
// creneau peut ouvrir une classe, la demande d'avant la vitrine, et la
// feuille « Proposer un autre creneau » avec le choix de la minute. Rangees
// dans `docs/current/captures/E2E/CY-E2/<date>/`. Sautees sans CAPTURE_DIR.
// Noms fictifs.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demande_creneau_page.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/routes_demandes_creneaux.dart';

import '../support/faux_demandes_creneaux.dart';
import 'outil_capture.dart';

Widget _hote({
  required String id,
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
            initialLocation: RoutesDemandesCreneaux.demandePour(id),
            routes: <RouteBase>[
              GoRoute(
                path: RoutesDemandesCreneaux.liste,
                builder: (BuildContext _, GoRouterState _) =>
                    const SizedBox.shrink(),
              ),
              GoRoute(
                path: RoutesDemandesCreneaux.demande,
                builder: (BuildContext _, GoRouterState etat) =>
                    DemandeCreneauPage(
                      demandeId: etat.pathParameters['demandeId']!,
                    ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

/// Deux demandes en cours : celle d'une famille dont le creneau peut ouvrir
/// une classe (deux familles, seuil atteint), et celle d'avant la vitrine.
FauxDemandeEntiere _entiere() => FauxDemandeEntiere(
  demandes: <String, Map<String, Object?>>{
    'd1': demandeEntiereJson('d1', etat: 'prise_en_charge'),
    'd3': demandeEntiereJson(
      'd3',
      prenom: 'Maryam',
      etat: 'prise_en_charge',
      origine: 'avant_vitrine',
    ),
  },
);

void main() {
  group('Capture : CY-E2', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (String, Size, ThemeMode, AppLocale) cas
        in <(String, Size, ThemeMode, AppLocale)>[
          ('390_fr_clair', const Size(390, 844), ThemeMode.light, AppLocale.fr),
          (
            '1280_fr_clair',
            const Size(1280, 800),
            ThemeMode.light,
            AppLocale.fr,
          ),
          (
            '1440_fr_clair',
            const Size(1440, 900),
            ThemeMode.light,
            AppLocale.fr,
          ),
          ('390_ar_sombre', const Size(390, 844), ThemeMode.dark, AppLocale.ar),
          (
            '1280_ar_sombre',
            const Size(1280, 800),
            ThemeMode.dark,
            AppLocale.ar,
          ),
          (
            '1440_ar_sombre',
            const Size(1440, 900),
            ThemeMode.dark,
            AppLocale.ar,
          ),
        ]) {
      Future<void> monter(WidgetTester tester, String id, Size taille) async {
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$4));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          _hote(
            id: id,
            themeMode: cas.$3,
            surcharges: surchargesDemandesCreneaux(
              FauxDemandesCreneaux(),
              entiere: _entiere(),
            ),
          ),
        );
        await stabiliser(tester);
      }

      testWidgets('demande ${cas.$1}', (WidgetTester tester) async {
        await monter(tester, 'd1', cas.$2);
        debugPrint('PNG ${await capturer(tester, 'demande_${cas.$1}')}');
      });

      // Au telephone, la page entiere (ce qu'on voit en la faisant defiler).
      if (cas.$2.width < 900) {
        testWidgets('demande entiere ${cas.$1}', (WidgetTester tester) async {
          await monter(tester, 'd1', Size(cas.$2.width, 2600));
          debugPrint(
            'PNG ${await capturer(tester, 'demande_entiere_${cas.$1}')}',
          );
        });
      }

      testWidgets('avant la vitrine ${cas.$1}', (WidgetTester tester) async {
        await monter(tester, 'd3', cas.$2);
        debugPrint('PNG ${await capturer(tester, 'avant_vitrine_${cas.$1}')}');
      });

      testWidgets('minute ${cas.$1}', (WidgetTester tester) async {
        await monter(tester, 'd1', cas.$2);
        final Finder proposer = find.byKey(
          const ValueKey<String>('cy-detail-proposer'),
        );
        await tester.ensureVisible(proposer);
        await tester.tap(proposer);
        await stabiliser(tester);
        for (final int j in <int>[2, 4, 6]) {
          final Finder jour = find.byKey(
            ValueKey<String>('cy-proposer-jour-$j'),
          );
          await tester.ensureVisible(jour);
          await tester.tap(jour);
          await stabiliser(tester);
        }
        await tester.enterText(find.byKey(ChampHeure.champKey), '19');
        await stabiliser(tester);
        final Finder minute = find.byKey(
          const ValueKey<String>('cy-proposer-minute-30'),
        );
        await tester.ensureVisible(minute);
        await tester.tap(minute);
        await stabiliser(tester);
        debugPrint('PNG ${await capturer(tester, 'minute_${cas.$1}')}');
      });
    }
  });
}
