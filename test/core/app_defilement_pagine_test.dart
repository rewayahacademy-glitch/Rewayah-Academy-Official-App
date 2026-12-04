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
// 3. Arbitrages du pilote (consigne 34) : hors Android (iOS, ordinateurs),
//    et sous mouvement reduit, la physique est exactement celle d'avant ; la
//    trace des lancers ne s'ecrit que derriere son drapeau.
// 4. Le repli « lancer plafonne » est pret, et n'est pas branche.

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

/// Les types de la chaine de physique, de la plus haute a la plus basse.
List<Type> _chaine(ScrollPhysics? p) => <Type>[
  for (; p != null; p = p.parent) p.runtimeType,
];

/// La physique effective d'une liste longue sous [comportement].
Future<ScrollPhysics> _physiqueListe(
  WidgetTester tester,
  ScrollBehavior comportement, {
  bool mouvementReduit = false,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      scrollBehavior: comportement,
      builder: (BuildContext context, Widget? enfant) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: mouvementReduit),
        child: enfant!,
      ),
      home: ListView(
        children: <Widget>[
          for (int i = 0; i < 60; i++) const SizedBox(height: 40),
        ],
      ),
    ),
  );
  return _physique(
    tester,
    find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    ),
  );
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

  group('arbitrages du pilote (consigne 34, 04/12/2026)', () {
    for (final TargetPlatform plateforme in <TargetPlatform>[
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    ]) {
      testWidgets('${plateforme.name} : la physique d\'avant, inchangee', (
        WidgetTester tester,
      ) async {
        debugDefaultTargetPlatformOverride = plateforme;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final List<Type> apres = _chaine(
          await _physiqueListe(tester, const AppDefilement()),
        );
        final List<Type> avant = _chaine(
          await _physiqueListe(tester, const MaterialScrollBehavior()),
        );
        expect(apres, avant);
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('Android, mouvement reduit : arret net, sans rebond', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final ScrollPhysics reduit = await _physiqueListe(
        tester,
        const AppDefilement(),
        mouvementReduit: true,
      );
      expect(_contientRebond(reduit), isFalse);
      expect(
        _chaine(reduit),
        _chaine(
          await _physiqueListe(
            tester,
            const MaterialScrollBehavior(),
            mouvementReduit: true,
          ),
        ),
      );
      // Sans mouvement reduit, le rebond revient.
      expect(
        _contientRebond(await _physiqueListe(tester, const AppDefilement())),
        isTrue,
      );
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('trace du lancer : une ligne par lancer, derriere un drapeau', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      // Eteinte par defaut : la physique est exactement celle d'avant.
      expect(TraceLancer.active, isFalse);
      expect(
        _chaine(await _physiqueListe(tester, const AppDefilement())),
        isNot(contains(TraceLancer)),
      );

      final List<String> lignes = <String>[];
      final void Function(String) ecrireAvant = TraceLancer.ecrire;
      TraceLancer.active = true;
      TraceLancer.ecrire = lignes.add;
      addTearDown(() {
        TraceLancer.active = false;
        TraceLancer.ecrire = ecrireAvant;
      });
      final ScrollPhysics tracee = await _physiqueListe(
        tester,
        const AppDefilement(),
      );
      expect(_chaine(tracee), contains(TraceLancer));
      expect(_contientRebond(tracee), isTrue);
      await tester.fling(find.byType(ListView), const Offset(0, -200), 2500);
      await tester.pumpAndSettle();
      expect(lignes, hasLength(1));
      expect(
        lignes.single,
        matches(
          RegExp(
            r'^trace_lancer vitesse=-?\d+ position=-?\d+ fin=\d+ '
            r'ecran=\d+ physique=\w+$',
          ),
        ),
      );
      TraceLancer.active = false;
      TraceLancer.ecrire = ecrireAvant;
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
