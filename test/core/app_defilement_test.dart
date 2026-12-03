// FLUIDITE-1 (03/12/2026) : la physique de defilement, posee une fois.
//
// 1. Dans la VRAIE racine `RewayahApp`, sur Android, la physique en vigueur
//    est `BouncingScrollPhysics` (avant : `ClampingScrollPhysics`).
// 2. Sur un contenu de 1,5 ecran, un lancer n'atteint pas la fin en moins de
//    3 images, et ses pas diminuent d'image en image. La meme mesure avec
//    l'ancienne physique est relevee a cote (avant / apres de la PR) : a
//    vitesse egale, les deux decelerent au meme rythme ; seule la butee
//    change (arret net avant, depassement amorti et retour apres).
// 3. Tirer pour actualiser (`AlwaysScrollableScrollPhysics` de `PageShell`)
//    marche toujours par-dessus.
// 4. Les barres de defilement et les appareils qui glissent restent ceux de
//    `MaterialScrollBehavior`.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../support/harnais.dart';

const Size _telephone = Size(412, 915);

void _vue(WidgetTester tester) {
  tester.view
    ..physicalSize = _telephone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Les positions image par image (16 ms) d'un lancer sur un contenu de 1,5
/// ecran, sous [comportement], a partir du lacher.
Future<({List<double> positions, double fin})> _lancer(
  WidgetTester tester,
  ScrollBehavior comportement, {
  double vitesse = 1500,
}) async {
  final ScrollController defileur = ScrollController();
  addTearDown(defileur.dispose);
  // Un arbre neuf : sinon le `Scrollable` garde la position du lancer
  // precedent (il la reprend dans sa nouvelle position).
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      scrollBehavior: comportement,
      home: Scaffold(
        body: SingleChildScrollView(
          controller: defileur,
          child: SizedBox(
            key: const ValueKey<String>('contenu'),
            height: _telephone.height * 1.5,
            width: double.infinity,
          ),
        ),
      ),
    ),
  );
  // Un petit geste : 120 px de glissement lache a 1500 px/s.
  await tester.fling(
    find.byKey(const ValueKey<String>('contenu')),
    const Offset(0, -120),
    vitesse,
  );
  final List<double> positions = <double>[defileur.offset];
  for (int i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    positions.add(defileur.offset);
  }
  await tester.pumpAndSettle();
  return (positions: positions, fin: defileur.position.maxScrollExtent);
}

/// Le nombre d'images apres le lacher pour atteindre la fin (null : jamais
/// dans la fenetre relevee).
int? _imagesJusquALaFin(List<double> positions, double fin) {
  for (int i = 0; i < positions.length; i++) {
    if (positions[i] >= fin - 0.5) return i;
  }
  return null;
}

void main() {
  group('RewayahApp pose AppDefilement une fois', () {
    testWidgets('Android : la physique en vigueur est BouncingScrollPhysics', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      ScrollPhysics? lue;
      ScrollBehavior? comportement;
      final ProviderContainer c = ProviderContainer(
        overrides: <Override>[
          stockagePreferencesProvider.overrideWithValue(
            StockagePreferencesMemoire(),
          ),
          sourceSessionProvider.overrideWithValue(FausseSourceSession()),
          routeurProvider.overrideWithValue(
            GoRouter(
              routes: <RouteBase>[
                GoRoute(
                  path: '/',
                  builder: (BuildContext context, GoRouterState _) {
                    comportement = ScrollConfiguration.of(context);
                    lue = comportement!.getScrollPhysics(context);
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: TranslationProvider(child: const RewayahApp()),
        ),
      );
      await tester.pump();
      expect(comportement, isA<AppDefilement>());
      expect(lue, isA<BouncingScrollPhysics>());
      expect(lue!.parent, isA<RangeMaintainingScrollPhysics>());
      // Debug seulement : la plateforme est remise a la fin du test.
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('un lancer sur un contenu de 1,5 ecran', () {
    testWidgets('apres : pas de fin en moins de 3 images, des pas qui '
        'diminuent', (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      _vue(tester);
      final ({List<double> positions, double fin}) apres = await _lancer(
        tester,
        const AppDefilement(),
      );
      // Mesure avant / apres de la PR : l'ancienne physique d'Android.
      final ({List<double> positions, double fin}) avant = await _lancer(
        tester,
        const MaterialScrollBehavior(),
      );
      String serie(List<double> p) =>
          p.take(14).map((double x) => x.toStringAsFixed(1)).join(' ');
      debugPrint('FLUIDITE-1 fin=${apres.fin.toStringAsFixed(1)}');
      debugPrint('FLUIDITE-1 avant (Clamping) : ${serie(avant.positions)}');
      debugPrint('FLUIDITE-1 apres (Bouncing) : ${serie(apres.positions)}');
      debugPrint(
        'FLUIDITE-1 images jusqu a la fin : avant '
        '${_imagesJusquALaFin(avant.positions, avant.fin)}, apres '
        '${_imagesJusquALaFin(apres.positions, apres.fin)}',
      );

      final int? images = _imagesJusquALaFin(apres.positions, apres.fin);
      expect(images == null || images >= 3, isTrue, reason: '$images');

      // Les pas tant que la page avance (avant la butee) : chacun plus petit
      // que le precedent, jamais un arret net.
      // La premiere image apres le lacher peut ne pas encore bouger : la
      // simulation part a l'image suivante.
      final List<double> pas = <double>[];
      for (int i = 1; i < apres.positions.length; i++) {
        final double d = apres.positions[i] - apres.positions[i - 1];
        if (pas.isEmpty && d.abs() <= 0.01) continue;
        if (d <= 0.01 || apres.positions[i - 1] >= apres.fin) break;
        pas.add(d);
      }
      expect(pas.length, greaterThanOrEqualTo(3), reason: '$pas');
      for (int i = 1; i < pas.length; i++) {
        expect(pas[i], lessThanOrEqualTo(pas[i - 1] + 0.01), reason: '$pas');
      }
      debugDefaultTargetPlatformOverride = null;
    });

    // Ce que la physique change vraiment : a vitesse egale, la page avance
    // au meme rythme jusqu'a la fin (les deux physiques decelerent pareil).
    // En butee, l'ancienne s'arrete net ; la nouvelle depasse un peu,
    // ralentit, puis revient a la fin.
    testWidgets('en butee : plus d arret net, un retour amorti', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      _vue(tester);
      final ({List<double> positions, double fin}) avant = await _lancer(
        tester,
        const MaterialScrollBehavior(),
        vitesse: 5000,
      );
      final ({List<double> positions, double fin}) apres = await _lancer(
        tester,
        const AppDefilement(),
        vitesse: 5000,
      );
      String serie(List<double> p) =>
          p.take(16).map((double x) => x.toStringAsFixed(0)).join(' ');
      debugPrint('FLUIDITE-1 5000 px/s avant : ${serie(avant.positions)}');
      debugPrint('FLUIDITE-1 5000 px/s apres : ${serie(apres.positions)}');
      // Avant : jamais au-dela de la fin, arret net des qu'elle est atteinte.
      expect(avant.positions.every((double x) => x <= avant.fin + 0.5), isTrue);
      // Apres : un depassement, puis le retour exactement a la fin.
      final double plusLoin = apres.positions.reduce(
        (double a, double b) => a > b ? a : b,
      );
      expect(plusLoin, greaterThan(apres.fin + 1));
      expect(apres.positions.last, lessThan(plusLoin));
      final ScrollPosition position = Scrollable.of(
        tester.element(find.byKey(const ValueKey<String>('contenu'))),
      ).position;
      expect(position.pixels, closeTo(apres.fin, 0.5));
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('tirer pour actualiser par-dessus AppDefilement', () {
    testWidgets('au doigt, sur Android : la page relit', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      _vue(tester);
      int relectures = 0;
      final Completer<void> fin = Completer<void>();
      await tester.pumpWidget(
        ProviderScope(
          child: TranslationProvider(
            child: MaterialApp(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              scrollBehavior: const AppDefilement(),
              home: RelecturePage(
                relire: () {
                  relectures++;
                  return fin.future;
                },
                relireAuRetour: () {},
                child: const PageShell(
                  titre: 'Accueil',
                  child: SizedBox(height: 80, child: Text('contenu')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ScrollPosition position = Scrollable.of(
        tester.element(find.text('contenu')),
      ).position;
      // La physique de la page : toujours defilable, sur AppDefilement.
      expect(position.physics, isA<AlwaysScrollableScrollPhysics>());
      expect(position.physics.parent, isA<BouncingScrollPhysics>());

      await tester.fling(find.text('contenu'), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(relectures, 1);
      fin.complete();
      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('ce qui ne change pas', () {
    testWidgets('barres de defilement et appareils qui glissent', (
      WidgetTester tester,
    ) async {
      const AppDefilement nouveau = AppDefilement();
      const MaterialScrollBehavior ancien = MaterialScrollBehavior();
      expect(nouveau.dragDevices, ancien.dragDevices);
      expect(nouveau.dragDevices, contains(PointerDeviceKind.trackpad));
      expect(nouveau.dragDevices, contains(PointerDeviceKind.touch));

      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      _vue(tester);
      await tester.pumpWidget(
        const MaterialApp(
          scrollBehavior: nouveau,
          home: Scaffold(
            body: SingleChildScrollView(child: SizedBox(height: 3000)),
          ),
        ),
      );
      // Sur ordinateur, la barre de defilement de Material reste posee.
      expect(find.byType(Scrollbar), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
