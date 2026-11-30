// PORTRAIT-LIENS (directeur, 29/11/2026) : « les liens ne s'affichent pas sur
// telephone en mode vertical ». Le test du lot V1-MENAGE ne mesurait que la
// page d'entree de chaque domaine. Celui-ci mesure CHAQUE page de
// `sousLiensAdmin()` : a 390 en portrait, la page montre un moyen d'aller vers
// chacune des autres pages de son domaine, une seule fois ; a 1440, le panneau
// les montre et la page ne les repete pas.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/capacites/port_delegation_finance.dart'
    show reserveDelegationOuverteProvider;
import 'package:rewayah_academy/core/capacites/port_finance_direction.dart'
    show vueGlobaleFinanceOuverteProvider;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/controle_segmente.dart';
import 'package:rewayah_academy/core/widgets/selecteur_section.dart';

import '../support/demo/mode_demonstration.dart';

late GoRouter _routeur;

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _ouvrir(WidgetTester tester, String adresse, Size taille) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = taille;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesDemoAdmin(environnement: 'staging'),
        vueGlobaleFinanceOuverteProvider.overrideWithValue(true),
        reserveDelegationOuverteProvider.overrideWithValue(true),
      ],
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
  await _laisser(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final AdminDomaine domaine in AdminDomaine.values) {
    final List<SousLien> pages =
        sousLiensAdmin()[domaine] ?? const <SousLien>[];
    if (pages.length < 2) continue;
    for (final SousLien page in pages) {
      testWidgets('390 portrait : ${domaine.name} ${page.chemin} montre les '
          'autres pages', (WidgetTester tester) async {
        await _ouvrir(tester, page.chemin, const Size(390, 844));
        // Au moins un selecteur porte TOUTES les pages du domaine (les
        // communications en ont deux : les pages, puis leurs fonctions).
        final List<Set<String>> portees = <Set<String>>[
          for (final Element el
              in find.byType(SelecteurSection<int>).evaluate())
            <String>{
              for (final Segment<int> g
                  in (el.widget as SelecteurSection<int>).sections)
                g.libelle,
            },
        ];
        final Set<String> attendues = <String>{
          for (final SousLien l in pages) l.libelle,
        };
        expect(
          portees.any((Set<String> p) => p.containsAll(attendues)),
          isTrue,
          reason:
              'pages absentes de la sous-navigation : '
              '${attendues.difference(portees.fold<Set<String>>(<String>{}, (Set<String> a, Set<String> b) => a..addAll(b))).join(', ')}',
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('390 : le tiroir Menu de ${domaine.name} ${page.chemin} '
          'montre chaque page du domaine', (WidgetTester tester) async {
        await _ouvrir(tester, page.chemin, const Size(390, 844));
        tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
        await _laisser(tester);
        final Finder tiroir = find.byKey(AdminShell.tiroirKey);
        expect(tiroir, findsOneWidget);
        final List<String> absentes = <String>[
          for (final SousLien lien in pages)
            if (find
                .descendant(of: tiroir, matching: find.text(lien.libelle))
                .evaluate()
                .isEmpty)
              lien.libelle,
        ];
        expect(absentes, isEmpty, reason: 'absentes du tiroir : $absentes');
        expect(tester.takeException(), isNull);
      });

      // Configuration garde son selecteur sur ordinateur, voulu : le panneau
      // ne porte pas la politique KYC (app_router.dart, NAV-SOUS-LIENS).
      if (domaine != AdminDomaine.configuration) {
        testWidgets('1440 : ${domaine.name} ${page.chemin} ne double pas le '
            'panneau', (WidgetTester tester) async {
          await _ouvrir(tester, page.chemin, const Size(1440, 900));
          // Aucun selecteur ne repete les pages que le panneau montre (les
          // fonctions propres d'une page, comme Annonces / Messages, restent).
          final Set<String> attendues = <String>{
            for (final SousLien l in pages) l.libelle,
          };
          for (final Element el
              in find.byType(SelecteurSection<int>).evaluate()) {
            final Set<String> libelles = <String>{
              for (final Segment<int> g
                  in (el.widget as SelecteurSection<int>).sections)
                g.libelle,
            };
            expect(
              libelles.intersection(attendues).length < 2,
              isTrue,
              reason: 'pages du panneau repetees : $libelles',
            );
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
