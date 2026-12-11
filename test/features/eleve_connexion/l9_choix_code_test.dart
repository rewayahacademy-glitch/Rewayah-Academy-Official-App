// L9 (maquettes, 11/12/2026) : le choix du profil et le code, sans carte,
// centres. Vrai routeur de l'appareil de l'eleve, profils locaux fictifs.
//
// Ce que le test garde : chaque profil et « Ajouter » restent des cibles d'au
// moins 48 points ; une rangee de quatre sur bureau, jamais une colonne de
// telephone etiree ; un seul nom a l'ecran du code ; « Changer de profil » et
// « Je suis le tuteur » menent la ou menait le disque retour.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/lecteur_qr.dart';
import 'package:rewayah_academy/core/appairage/profils_locaux.dart';
import 'package:rewayah_academy/core/cache/secure/stockage_securise.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/eleve_connexion/eleve_connexion_page.dart';
import 'package:rewayah_academy/features/eleve_connexion/saisie_code_page.dart';

import '../../support/harnais.dart';

class _Profils implements ProfilsLocaux {
  _Profils(this.n);

  final int n;

  @override
  Future<List<ProfilLocal>> lister() async => <ProfilLocal>[
    for (int i = 0; i < n; i++)
      ProfilLocal(
        id: 'p$i',
        prenom: const <String>['Mariam', 'Yusuf', 'Aicha', 'Omar', 'Awa'][i],
        identifiantImmuable: 'i$i',
      ),
  ];

  @override
  Future<void> enregistrer(ProfilLocal profil) async {}

  @override
  Future<void> oublier(String profilId) async {}
}

Future<GoRouter> _monter(
  WidgetTester tester, {
  required Size taille,
  int profils = 3,
  double echelle = 1,
  TextDirection sens = TextDirection.ltr,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GoRouter routeur = GoRouter(
    initialLocation: Routes.connexionEleve,
    routes: <RouteBase>[
      GoRoute(
        path: Routes.connexionEleve,
        builder: (BuildContext _, GoRouterState _) =>
            const EleveConnexionPage(),
      ),
      GoRoute(
        path: Routes.connexionEleveCode,
        builder: (BuildContext _, GoRouterState _) => const SaisieCodePage(),
      ),
      GoRoute(
        path: Routes.connexion,
        builder: (BuildContext _, GoRouterState _) =>
            const Text('page de connexion'),
      ),
    ],
  );
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        profilsLocauxProvider.overrideWithValue(_Profils(profils)),
        stockageSecuriseProvider.overrideWithValue(FauxStockageSecurise()),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        lecteurQrDisponibleProvider.overrideWithValue(true),
      ],
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.enfant, Brightness.light),
          routerConfig: routeur,
          builder: (BuildContext c, Widget? app) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              textScaler: TextScaler.linear(echelle),
            ),
            child: Directionality(textDirection: sens, child: app!),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

String _lieu(GoRouter routeur) =>
    routeur.routerDelegate.currentConfiguration.uri.path;

Finder _carte(String id) => find.byKey(EleveConnexionPage.carteKey(id));

void main() {
  group('L9 : « Qui apprend aujourd\'hui ? »', () {
    testWidgets('1280 : une rangee de quatre, centree, sans colonne etiree', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(1280, 800));
      expect(find.text(t.eleveConnexion.choisirProfil), findsOneWidget);
      final Rect a = tester.getRect(_carte('p0'));
      final Rect b = tester.getRect(_carte('p1'));
      final Rect c = tester.getRect(_carte('p2'));
      final Rect plus = tester.getRect(
        find.byKey(EleveConnexionPage.ajouterKey),
      );
      // Quatre cartes sur une meme ligne, du meme gabarit.
      for (final Rect r in <Rect>[b, c, plus]) {
        expect(r.top, moreOrLessEquals(a.top, epsilon: 1));
        expect(r.width, moreOrLessEquals(a.width, epsilon: 1));
        expect(r.height, moreOrLessEquals(a.height, epsilon: 1));
      }
      expect(plus.left, greaterThan(c.right));
      // La colonne est bornee : jamais la page entiere.
      final Rect colonne = tester.getRect(
        find.byKey(EleveConnexionPage.colonneKey),
      );
      expect(colonne.width, lessThanOrEqualTo(800));
      expect(colonne.center.dx, moreOrLessEquals(640, epsilon: 1));
    });

    for (final TextDirection sens in TextDirection.values) {
      testWidgets('390 (${sens.name}) : deux colonnes, cibles de 48 et plus', (
        WidgetTester tester,
      ) async {
        await _monter(tester, taille: const Size(390, 844), sens: sens);
        // Tries par prenom : Aicha (p2) et Mariam (p0) forment la 1re rangee.
        final Rect a = tester.getRect(_carte('p2'));
        final Rect b = tester.getRect(_carte('p0'));
        expect(b.top, moreOrLessEquals(a.top, epsilon: 1));
        for (final Finder f in <Finder>[
          _carte('p0'),
          _carte('p1'),
          _carte('p2'),
          find.byKey(EleveConnexionPage.ajouterKey),
          find.byKey(EleveConnexionPage.tuteurKey),
        ]) {
          final Size s = tester.getSize(f);
          expect(s.height, greaterThanOrEqualTo(48));
          expect(s.width, greaterThanOrEqualTo(48));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('texte x2 : une carte par ligne, rien ne deborde', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(320, 800), echelle: 2);
      final Rect a = tester.getRect(_carte('p2'));
      final Rect b = tester.getRect(_carte('p0'));
      expect(b.top, greaterThan(a.bottom - 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('« Ajouter un profil » mene a la saisie du code', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        taille: const Size(390, 844),
      );
      expect(find.text(t.eleveConnexion.profils.ajouter), findsOneWidget);
      expect(find.text(t.eleveConnexion.profils.ajouterLegende), findsOneWidget);
      await tester.tap(find.byKey(EleveConnexionPage.ajouterKey));
      await tester.pumpAndSettle();
      expect(_lieu(routeur), Routes.connexionEleveCode);
    });

    testWidgets('« Je suis le tuteur » mene a la connexion', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        taille: const Size(390, 844),
      );
      final Finder lien = find.byKey(EleveConnexionPage.tuteurKey);
      await tester.ensureVisible(lien);
      await tester.pumpAndSettle();
      await tester.tap(lien);
      await tester.pumpAndSettle();
      expect(_lieu(routeur), Routes.connexion);
    });

    testWidgets('un seul profil : deux cartes, centrees', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(1280, 800), profils: 1);
      final Rect a = tester.getRect(_carte('p0'));
      final Rect plus = tester.getRect(
        find.byKey(EleveConnexionPage.ajouterKey),
      );
      expect(plus.top, moreOrLessEquals(a.top, epsilon: 1));
      expect(plus.left, greaterThan(a.right));
    });
  });

  group('L9 : le code', () {
    testWidgets('un seul nom, « Changer de profil » en haut, retour au choix', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(390, 844));
      await tester.tap(_carte('p0'));
      await tester.pumpAndSettle();
      // Creation du code (appareil neuf) : « Bonjour Mariam » une seule fois.
      expect(
        find.text(t.eleveConnexion.pin.bonjour(prenom: 'Mariam')),
        findsOneWidget,
      );
      expect(find.text('Mariam'), findsNothing);
      expect(find.text(t.eleveConnexion.pin.creer), findsOneWidget);
      final Finder retour = find.byKey(EleveConnexionPage.changerProfilKey);
      expect(retour, findsOneWidget);
      expect(tester.getSize(retour).height, greaterThanOrEqualTo(48));
      // Le lien est au-dessus du portrait.
      expect(
        tester.getRect(retour).bottom,
        lessThanOrEqualTo(
          tester
              .getRect(find.text(t.eleveConnexion.pin.bonjour(prenom: 'Mariam')))
              .top,
        ),
      );
      await tester.tap(retour);
      await tester.pumpAndSettle();
      expect(find.text(t.eleveConnexion.choisirProfil), findsOneWidget);
    });

    testWidgets('1280 : le pave reste une colonne de 480 au plus', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(1280, 800));
      await tester.tap(_carte('p0'));
      await tester.pumpAndSettle();
      final Rect colonne = tester.getRect(
        find.byKey(EleveConnexionPage.colonneKey),
      );
      expect(colonne.width, lessThanOrEqualTo(480));
      expect(colonne.center.dx, moreOrLessEquals(640, epsilon: 1));
      expect(tester.takeException(), isNull);
    });
  });
}
