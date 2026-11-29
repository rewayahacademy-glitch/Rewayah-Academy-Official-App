// Une seule source pour la navigation d'un domaine (directeur, 29/11/2026 :
// « Equipe de la direction » introuvable en portrait). A 390 px il n'y a pas
// de panneau lateral : la page d'entree de chaque domaine montre, dans sa
// sous-navigation, chaque page que le panneau montrerait
// (`sousLiensAdmin()[domaine]`).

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
import 'package:rewayah_academy/core/widgets/sous_navigation_domaine.dart';

import '../support/demo/mode_demonstration.dart';

late GoRouter _routeur;

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _ouvrir(
  WidgetTester tester,
  String adresse, {
  List<Override> surcharges = const <Override>[],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesDemoAdmin(environnement: 'staging'),
        ...surcharges,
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

String _sansRequete(String chemin) => Uri.parse(chemin).path;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  // Un lien n'est montre que si sa page est ouverte, dans le panneau comme en
  // portrait : la Finance se mesure interrupteurs ouverts, puis fermes.
  final List<({bool vue, bool reserve})> etats = <({bool vue, bool reserve})>[
    (vue: true, reserve: true),
    (vue: false, reserve: false),
  ];
  for (final AdminDomaine domaine in AdminDomaine.values) {
    for (final ({bool vue, bool reserve}) e
        in domaine == AdminDomaine.finance
            ? etats
            : <({bool vue, bool reserve})>[(vue: true, reserve: true)]) {
      final List<SousLien> pages =
          sousLiensAdmin(
            vueGlobaleFinance: e.vue,
            reserveDelegation: e.reserve,
          )[domaine] ??
          const <SousLien>[];
      if (pages.length < 2 || domaine.chemin == null) continue;
      testWidgets('390 : la page d\'entree de ${domaine.name}'
          '${domaine == AdminDomaine.finance ? ' (vue ${e.vue}, reserve ${e.reserve})' : ''}'
          ' atteint chaque page du panneau', (WidgetTester tester) async {
        await _ouvrir(
          tester,
          domaine.chemin!,
          surcharges: <Override>[
            vueGlobaleFinanceOuverteProvider.overrideWithValue(e.vue),
            reserveDelegationOuverteProvider.overrideWithValue(e.reserve),
          ],
        );
        final Finder nav = find.byType(SousNavigationDomaine);
        final Set<String> atteintes = <String>{
          for (final Element el in nav.evaluate())
            for (final SousLien o
                in (el.widget as SousNavigationDomaine).onglets)
              _sansRequete(o.chemin),
        };
        final List<String> absentes = <String>[
          for (final SousLien lien in pages)
            if (!atteintes.contains(_sansRequete(lien.chemin))) lien.libelle,
        ];
        expect(absentes, isEmpty, reason: 'absentes : ${absentes.join(', ')}');
        // Une page de la Finance fermee n'est pas montree, comme dans le
        // panneau.
        if (domaine == AdminDomaine.finance) {
          expect(
            atteintes.difference(<String>{
              for (final SousLien l in pages) _sansRequete(l.chemin),
            }),
            isEmpty,
            reason: 'page fermee montree',
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
