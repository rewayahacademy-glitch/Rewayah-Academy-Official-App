// FLUIDITE-1, correction du pilote (04/12/2026) : « rien ne bouge sans l'ordre
// du directeur, et le mushaf est sensible ».
//
// 1. Un defilement PAGINE (`PageView`) garde la physique de la plateforme
//    (sur Android : arret net, sans rebond) ; un defilement ordinaire prend le
//    rebond.
// 2. Le VRAI `PageView` du mushaf (`VuePageMushaf`), sous `AppDefilement`, sur
//    Android : un lancer fort vers la page suivante, depuis la derniere page
//    (604), ne depasse jamais la fin ; depuis la page 1, un lancer vers la
//    page precedente ne depasse jamais le debut.
// 3. Le repli « lancer plafonne » est pret, et n'est pas branche.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../capture/outil_capture.dart';
import '../support/mushaf_15l.dart';

/// La physique effective du `Scrollable` trouve par [quel].
ScrollPhysics _physique(WidgetTester tester, Finder quel) =>
    tester.state<ScrollableState>(quel).position.physics;

bool _contientRebond(ScrollPhysics? p) {
  for (; p != null; p = p.parent) {
    if (p is BouncingScrollPhysics) return true;
  }
  return false;
}

/// Lance la page du mushaf de [dx] a [vitesse] et releve la position a
/// chaque image ; rend le pire depassement des bornes et le plus grand
/// deplacement depuis le depart, en points.
Future<({double depassement, double course})> _lancer(
  WidgetTester tester, {
  required double dx,
  double vitesse = 6000,
}) async {
  final Finder defileur = find.descendant(
    of: find.byType(VuePageMushaf),
    matching: find.byType(Scrollable),
  );
  final ScrollPosition position = tester
      .state<ScrollableState>(defileur.first)
      .position;
  double pire = 0;
  double course = 0;
  final double depart = position.pixels;
  void relever() {
    course = <double>[
      course,
      (position.pixels - depart).abs(),
    ].reduce((a, b) => a > b ? a : b);
    final double avant = position.minScrollExtent - position.pixels;
    final double apres = position.pixels - position.maxScrollExtent;
    pire = <double>[pire, avant, apres].reduce((a, b) => a > b ? a : b);
  }

  position.addListener(relever);
  // Au centre de la page visible (le `Scrollable` lui-meme a des pages
  // hors ecran, d'ou un point d'appui ambigu).
  await tester.flingFrom(
    tester.getCenter(find.byType(VuePageMushaf)),
    Offset(dx, 0),
    vitesse,
  );
  for (int i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  position.removeListener(relever);
  return (depassement: pire, course: course);
}

/// Lance vers la borne puis dans l'autre sens. Une borne : aucun
/// depassement. L'autre sens prouve que le geste a bien atteint la page
/// (elle a tourne) et que la page d'arrivee ne deborde pas non plus.
Future<void> _deuxSens(WidgetTester tester) async {
  final List<({double depassement, double course})> mesures =
      <({double depassement, double course})>[
        await _lancer(tester, dx: 300),
        await _lancer(tester, dx: -300),
        await _lancer(tester, dx: 300),
      ];
  for (final m in mesures) {
    expect(m.depassement, lessThanOrEqualTo(0.5));
  }
  expect(
    mesures.map((m) => m.course).reduce((a, b) => a > b ? a : b),
    greaterThan(100),
    reason: 'le geste a bien fait tourner une page',
  );
  expect(tester.takeException(), isNull);
}

Widget _sousAppDefilement(Widget vue) =>
    ScrollConfiguration(behavior: const AppDefilement(), child: vue);

void main() {
  group('defilement pagine', () {
    testWidgets('PageView : physique de la plateforme ; liste : rebond', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppDefilement(),
          home: Column(
            children: <Widget>[
              Expanded(
                child: PageView(
                  key: const ValueKey<String>('pages'),
                  children: const <Widget>[
                    SizedBox.expand(),
                    SizedBox.expand(),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey<String>('liste'),
                  children: <Widget>[
                    for (int i = 0; i < 40; i++) const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      final ScrollPhysics pages = _physique(
        tester,
        find.descendant(
          of: find.byKey(const ValueKey<String>('pages')),
          matching: find.byType(Scrollable),
        ),
      );
      final ScrollPhysics liste = _physique(
        tester,
        find.descendant(
          of: find.byKey(const ValueKey<String>('liste')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(AppDefilement.estPagine(pages), isTrue);
      expect(_contientRebond(pages), isFalse, reason: 'aucun rebond en page');
      bool clampe = false;
      for (ScrollPhysics? p = pages; p != null; p = p.parent) {
        if (p is ClampingScrollPhysics) clampe = true;
      }
      expect(clampe, isTrue, reason: 'Android : arret net, comme avant');
      expect(_contientRebond(liste), isTrue);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('mushaf sur Android sous AppDefilement', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(masquerRubanDebug);

    testWidgets('page 604 : aucun depassement apres la derniere page', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await monterPageMadina15(
        tester,
        page: 604,
        taille: const Size(412, 915),
        enrober: _sousAppDefilement,
      );
      final Finder defileur = find.descendant(
        of: find.byType(VuePageMushaf),
        matching: find.byType(Scrollable),
      );
      expect(_contientRebond(_physique(tester, defileur.first)), isFalse);
      // RTL : glisser vers la droite = page suivante. Dans les deux sens,
      // pour couvrir la borne quelle que soit l'orientation.
      await _deuxSens(tester);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('page 1 : aucun depassement avant la premiere page', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await monterPageMadina15(
        tester,
        page: 1,
        taille: const Size(412, 915),
        enrober: _sousAppDefilement,
      );
      await _deuxSens(tester);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  test('repli plafonne : pret, clampe, 4000, non branche', () {
    const ScrollPhysics repli = AppDefilement.repliPlafonne;
    expect(repli, isA<ClampingScrollPhysics>());
    expect(repli.maxFlingVelocity, PhysiqueLancerPlafonne.plafond);
    expect(PhysiqueLancerPlafonne.plafond, 4000);
    expect(
      repli.applyTo(const AlwaysScrollableScrollPhysics()).maxFlingVelocity,
      4000,
    );
    expect(identical(AppDefilement.physique, repli), isFalse);
    expect(AppDefilement.physique, isA<BouncingScrollPhysics>());
  });
}
