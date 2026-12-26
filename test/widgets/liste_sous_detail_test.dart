// Une liste et le detail qu'elle ouvre sur la meme page. Le detail n'a pas
// d'adresse : le retour du NAVIGATEUR le referme, comme celui du telephone, et
// ne quitte la page que depuis la liste. Une boite posee par-dessus se ferme la
// premiere ; un onglet quitte n'intercepte rien ; un detail ouvert par son
// adresse a son entree dans l'historique, et son retour mene d'ou l'on vient.
//
// Les pages qui l'emploient, sur le vrai routeur :
// `test/router/retour_detail_sous_liste_test.dart`.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/liste_sous_detail.dart';

import '../support/harnais.dart' show sansPersonneConnectee;
import '../support/navigateur_simule.dart';

/// Une liste de trois lignes ; le detail d'une ligne pose une question.
class _Page extends StatefulWidget {
  const _Page({this.ouvert});

  final int? ouvert;

  @override
  State<_Page> createState() => _PageEtat();
}

class _PageEtat extends State<_Page> {
  late int? _ouvert = widget.ouvert;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListeSousDetail(
      onRetour: () => setState(() => _ouvert = null),
      liste: Column(
        children: <Widget>[
          for (int i = 1; i <= 3; i++)
            TextButton(
              onPressed: () => setState(() => _ouvert = i),
              child: Text('Ligne $i'),
            ),
        ],
      ),
      detailParAdresse: _ouvert == widget.ouvert,
      detail: switch (_ouvert) {
        final int i => Column(
          children: <Widget>[
            Text('Détail $i'),
            TextButton(
              onPressed: () => unawaited(
                AppBottomSheet.ouvrir<void>(
                  context,
                  titre: 'Question',
                  constructeur: (BuildContext _) => const SizedBox(height: 80),
                ),
              ),
              child: const Text('Demander'),
            ),
            TextButton(
              onPressed: () => GoRouter.of(context).go('/liste/fil'),
              child: const Text('Écrire'),
            ),
          ],
        ),
        null => null,
      },
    ),
  );
}

Future<(GoRouter, NavigateurSimule)> _monter(
  WidgetTester tester, {
  Size vue = const Size(390, 844),
}) async {
  tester.view.physicalSize = vue;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Comme `lib/main.dart` : avant le routeur.
  RetourFermeFeuille.installer();
  addTearDown(RetourFermeFeuille.desinstaller);
  final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
  final GoRouter routeur = GoRouter(
    initialLocation: '/accueil',
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (
          BuildContext _,
          GoRouterState _,
          StatefulNavigationShell coque,
        ) => coque,
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/accueil',
                builder: (BuildContext _, GoRouterState _) =>
                    const Scaffold(body: Text('Accueil')),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/liste',
                builder: (BuildContext _, GoRouterState etat) => _Page(
                  ouvert: int.tryParse(etat.uri.queryParameters['ligne'] ?? ''),
                ),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'fil',
                    builder: (BuildContext _, GoRouterState _) =>
                        const Scaffold(body: Text('Le fil')),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  // Comme `routeurProvider` : le routeur se dit, chaque adresse montree est notee.
  RetourFermeFeuille.routeur = () => routeur;
  final GoRouterDelegate pages = routeur.routerDelegate;
  void noter() =>
      RetourFermeFeuille.noterAdresse(pages.currentConfiguration.uri);
  pages.addListener(noter);
  addTearDown(() {
    pages.removeListener(noter);
    RetourFermeFeuille.oublier();
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[sansPersonneConnectee()],
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          routerConfig: routeur,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (routeur, navigateur);
}

Future<void> _aller(WidgetTester tester, GoRouter routeur, String vers) async {
  routeur.go(vers);
  await tester.pumpAndSettle();
}

Future<void> _toucher(WidgetTester tester, String texte) async {
  await tester.tap(find.text(texte));
  await tester.pumpAndSettle();
}

Future<void> _retour(WidgetTester tester, NavigateurSimule navigateur) async {
  expect(await navigateur.retour(), isTrue);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'le retour du navigateur referme le detail et garde la page ; le suivant '
    'quitte la page ; l avance ne rouvre rien',
    (WidgetTester tester) async {
      final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
        tester,
      );
      await _aller(tester, routeur, '/liste');
      await _toucher(tester, 'Ligne 2');
      expect(find.text('Détail 2'), findsOneWidget);
      expect(find.text('Ligne 2'), findsNothing);

      await _retour(tester, navigateur);
      expect(find.text('Détail 2'), findsNothing);
      expect(find.text('Ligne 2'), findsOneWidget);
      expect(routeur.state.matchedLocation, '/liste');
      // La barre d'adresse dit la page montree.
      expect(navigateur.courante, '/liste');
      expect(FeuillesOuvertes.nombre, 0);

      await _retour(tester, navigateur);
      expect(find.text('Accueil'), findsOneWidget);
      expect(await navigateur.avance(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Ligne 2'), findsOneWidget);
      expect(find.text('Détail 2'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  // Au telephone, la question est une feuille du meme navigateur ; sur
  // ordinateur, une boite du navigateur racine.
  for (final Size vue in const <Size>[Size(390, 844), Size(1440, 900)]) {
    testWidgets(
      'a ${vue.width.round()}, une question posee sur le detail se ferme la '
      'premiere, puis le detail, puis la page',
      (WidgetTester tester) async {
        final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
          tester,
          vue: vue,
        );
        await _aller(tester, routeur, '/liste');
        await _toucher(tester, 'Ligne 1');
        await _toucher(tester, 'Demander');
        expect(find.text('Question'), findsOneWidget);

        await _retour(tester, navigateur);
        expect(find.text('Question', skipOffstage: false), findsNothing);
        expect(find.text('Détail 1'), findsOneWidget);
        await _retour(tester, navigateur);
        expect(find.text('Ligne 1'), findsOneWidget);
        expect(navigateur.courante, '/liste');
        await _retour(tester, navigateur);
        expect(find.text('Accueil'), findsOneWidget);
      },
    );
  }

  for (final Size vue in const <Size>[Size(390, 844), Size(1440, 900)]) {
    testWidgets(
      'a ${vue.width.round()}, « Avancer » rouvre la page ouverte depuis le detail, '
      'qui attend dessous ; une question posee entre-temps se ferme',
      (WidgetTester tester) async {
        final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
          tester,
          vue: vue,
        );
        Future<void> avancer() async {
          expect(await navigateur.avance(), isTrue);
          await tester.pumpAndSettle();
        }

        await _aller(tester, routeur, '/liste');
        await _toucher(tester, 'Ligne 2');
        await _toucher(tester, 'Écrire');
        expect(find.text('Le fil'), findsOneWidget);
        await _retour(tester, navigateur);
        expect(find.text('Détail 2'), findsOneWidget);

        await avancer();
        expect(find.text('Le fil'), findsOneWidget);
        expect(navigateur.courante, '/liste/fil');
        await _retour(tester, navigateur);
        expect(find.text('Détail 2'), findsOneWidget);

        await _toucher(tester, 'Demander');
        await avancer();
        expect(find.text('Le fil'), findsOneWidget);
        expect(find.text('Question', skipOffstage: false), findsNothing);
        await _retour(tester, navigateur);
        expect(find.text('Détail 2'), findsOneWidget);

        // Le retour garde sa regle : le detail, puis la page.
        await _retour(tester, navigateur);
        expect(find.text('Ligne 2'), findsOneWidget);
        expect(find.text('Détail 2'), findsNothing);
        await _retour(tester, navigateur);
        expect(find.text('Accueil'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('le detail reste ouvert pendant que l adresse de sa page change deux fois : '
      'le retour le referme encore', (WidgetTester tester) async {
    final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
      tester,
    );
    await _aller(tester, routeur, '/liste');
    await _toucher(tester, 'Ligne 2');
    await _toucher(tester, 'Écrire');
    await _retour(tester, navigateur);
    await _aller(tester, routeur, '/liste?vue=2');
    await _aller(tester, routeur, '/liste?vue=3');
    expect(find.text('Détail 2'), findsOneWidget);

    await _retour(tester, navigateur);
    expect(find.text('Détail 2'), findsNothing);
    expect(find.text('Ligne 2'), findsOneWidget);
    expect(navigateur.courante, '/liste?vue=3');
  });

  testWidgets(
    'un detail laisse ouvert dans un onglet quitte n intercepte rien, et '
    'attend',
    (WidgetTester tester) async {
      final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
        tester,
      );
      await _aller(tester, routeur, '/liste');
      await _toucher(tester, 'Ligne 3');
      await _aller(tester, routeur, '/accueil');

      await _retour(tester, navigateur);
      expect(routeur.state.matchedLocation, '/liste');
      expect(find.text('Détail 3'), findsOneWidget);
    },
  );

  testWidgets(
    'un detail ouvert par son adresse : le retour mene d ou l on vient ; une '
    'fois referme, la liste reprend la regle commune',
    (WidgetTester tester) async {
      final (GoRouter routeur, NavigateurSimule navigateur) = await _monter(
        tester,
      );
      await _aller(tester, routeur, '/liste?ligne=2');
      expect(find.text('Détail 2'), findsOneWidget);
      // La liste n'est pas lue tant qu'on n'y va pas.
      expect(find.text('Ligne 1', skipOffstage: false), findsNothing);
      await _retour(tester, navigateur);
      expect(find.text('Accueil'), findsOneWidget);

      await navigateur.avance();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _toucher(tester, 'Ligne 1');
      await _retour(tester, navigateur);
      expect(find.text('Ligne 1'), findsOneWidget);
    },
  );

  testWidgets('le registre ne garde pas un detail dont la page est partie', (
    WidgetTester tester,
  ) async {
    final (GoRouter routeur, NavigateurSimule _) = await _monter(tester);
    await _aller(tester, routeur, '/liste');
    await _toucher(tester, 'Ligne 1');
    expect(FeuillesOuvertes.nombre, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(FeuillesOuvertes.nombre, 0);
  });
}
