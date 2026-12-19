// H19-G (19/12/2026) : « le retour recule toujours d'un pas, et revient ou
// l'on etait ». La cause commune, corrigee une fois dans `lib/core/` :
//   - la fleche d'une page ecrivait une entree NOUVELLE dans l'historique du
//     navigateur (`pop` ou `go` vers le parent) : le retour du navigateur
//     rouvrait ensuite la page qu'on venait de fermer (famille S2-03,
//     direction S2-1, enseignant S2-1) ;
//   - un changement sur place (onglet, filtre, enfant) empilait une entree
//     par changement (famille S2-04, S2-05) ;
//   - la touche Echap et le geste du bord ne connaissaient pas la fleche de
//     la page (famille S2-15, S2-16).
// Ici, sur un routeur minimal et un navigateur simule
// (`test/support/navigateur_simule.dart`).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/router/retour_bureau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';

import '../../support/navigateur_simule.dart';

const Key _ouvrirDetail = Key('ouvrir-detail');
const Key _ongletB = Key('onglet-b');
const Key _champ = Key('champ');

GoRouter _routeur(String depart) => GoRouter(
  initialLocation: depart,
  routes: <RouteBase>[
    GoRoute(
      path: '/liste',
      builder: (BuildContext contexte, GoRouterState _) => Scaffold(
        body: Column(
          children: <Widget>[
            const Text('page:liste'),
            TextButton(
              key: _ouvrirDetail,
              onPressed: () =>
                  unawaited(GoRouter.of(contexte).push<void>('/detail')),
              child: const Text('ouvrir'),
            ),
          ],
        ),
      ),
    ),
    GoRoute(
      path: '/detail',
      builder: (BuildContext contexte, GoRouterState _) => Scaffold(
        body: Column(
          children: <Widget>[
            const Text('page:detail'),
            DisqueRetour(
              onPress: () => retourBureau(contexte, repli: '/liste'),
            ),
            const SizedBox(width: 200, child: TextField(key: _champ)),
          ],
        ),
      ),
    ),
    GoRoute(
      path: '/onglet/:o',
      builder: (BuildContext contexte, GoRouterState etat) => Scaffold(
        body: Column(
          children: <Widget>[
            Text('onglet:${etat.pathParameters['o']}'),
            TextButton(
              key: _ongletB,
              onPressed: () => sansEntreeNouvelle(
                contexte,
                () => unawaited(GoRouter.of(contexte).replace<void>('/onglet/b')),
              ),
              child: const Text('B'),
            ),
          ],
        ),
      ),
    ),
  ],
);

Future<GoRouter> _monter(WidgetTester tester, String depart) async {
  final GoRouter routeur = _routeur(depart);
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp.router(
        theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
        routerConfig: routeur,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

void main() {
  testWidgets('la fleche d une page empilee recule d un pas ; le retour du '
      'navigateur ne rouvre pas la page fermee (famille S2-03, direction '
      'S2-1, enseignant S2-1)', (WidgetTester tester) async {
    final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
    await _monter(tester, '/liste');
    await tester.tap(find.byKey(_ouvrirDetail));
    await tester.pumpAndSettle();
    // Une page empilee ecrit une entree (l'adresse affichee reste celle de
    // la liste : `optionURLReflectsImperativeAPIs` est faux).
    expect(navigateur.entrees, hasLength(2));
    expect(navigateur.rang, 1);

    await tester.tap(find.byType(DisqueRetour));
    await tester.pumpAndSettle();
    expect(find.text('page:liste'), findsOneWidget);
    expect(find.text('page:detail'), findsNothing);
    // La fleche a fait ce que fait le bouton de retour : un pas en arriere,
    // aucune entree nouvelle.
    expect(navigateur.reculsDemandes, 1);
    expect(navigateur.rang, 0);
    expect(navigateur.entrees, hasLength(2));
    // Avant H19-G : trois entrees (liste, detail, liste) ; le retour du
    // navigateur rouvrait le detail. Il n'y a plus rien avant la liste.
    expect(await navigateur.retour(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('page:liste'), findsOneWidget);
  });

  testWidgets('sans page d avant (lien direct) : le parent prend la place de '
      'la page dans l historique', (WidgetTester tester) async {
    final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
    await _monter(tester, '/detail');
    expect(navigateur.adresses, <String>['/detail']);

    await tester.tap(find.byType(DisqueRetour));
    await tester.pumpAndSettle();
    expect(find.text('page:liste'), findsOneWidget);
    expect(navigateur.reculsDemandes, 0);
    expect(navigateur.adresses, <String>['/liste']);
    expect(await navigateur.retour(), isFalse);
  });

  testWidgets('un changement sur place (onglet, enfant) n ajoute aucune '
      'entree (famille S2-04, S2-05)', (WidgetTester tester) async {
    final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
    final GoRouter routeur = await _monter(tester, '/liste');
    routeur.go('/onglet/a');
    await tester.pumpAndSettle();
    expect(navigateur.adresses, <String>['/liste', '/onglet/a']);

    await tester.tap(find.byKey(_ongletB));
    await tester.pumpAndSettle();
    expect(find.text('onglet:b'), findsOneWidget);
    expect(navigateur.adresses, <String>['/liste', '/onglet/b']);

    // Un seul retour quitte la page, quel que soit le nombre d'onglets vus.
    expect(await navigateur.retour(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('page:liste'), findsOneWidget);
  });

  group('Echap (famille S2-15) et la fleche de la page (S2-16)', () {
    setUp(RetourFermeFeuille.installer);
    tearDown(RetourFermeFeuille.desinstaller);

    testWidgets('Echap recule comme la fleche de la page affichee', (
      WidgetTester tester,
    ) async {
      NavigateurSimule.installer(tester);
      await _monter(tester, '/liste');
      await tester.tap(find.byKey(_ouvrirDetail));
      await tester.pumpAndSettle();
      expect(FlecheDePage.affichee(), isNotNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('page:liste'), findsOneWidget);
      expect(find.text('page:detail'), findsNothing);
      // La liste n'a pas de fleche : Echap n'y fait rien.
      expect(FlecheDePage.affichee(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('page:liste'), findsOneWidget);
    });

    testWidgets('Echap dans un champ de saisie ne quitte pas la page', (
      WidgetTester tester,
    ) async {
      NavigateurSimule.installer(tester);
      await _monter(tester, '/liste');
      await tester.tap(find.byKey(_ouvrirDetail));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_champ));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('page:detail'), findsOneWidget);
    });

    testWidgets('la fleche lue par les gestes est celle de la page du dessus, '
        'jamais celle de la page dessous', (WidgetTester tester) async {
      int appels = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: Builder(
            builder: (BuildContext contexte) => Scaffold(
              body: Column(
                children: <Widget>[
                  DisqueRetour(onPress: () => appels += 100),
                  TextButton(
                    onPressed: () => unawaited(
                      Navigator.of(contexte).push<void>(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) => Scaffold(
                            body: DisqueRetour(onPress: () => appels++),
                          ),
                        ),
                      ),
                    ),
                    child: const Text('dessus'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('dessus'));
      await tester.pumpAndSettle();
      FlecheDePage.affichee()!.call();
      expect(appels, 1);
    });
  });
}
