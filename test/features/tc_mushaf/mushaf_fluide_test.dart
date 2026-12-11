// MUSHAF-FLUIDE (directeur, 10/12/2026) : « le changement de page du Moushaf
// est devenu plus lourd, comme de l'elastique [...] une sorte de blocage
// comme si ca plantait un peu avant d'afficher l'autre page ».
//
// 1. Le feuilletage garde la physique native de la plateforme, meme pose sous
//    le plafond du lancer de `PageShell` (`AppDefilement.plafonner`) :
//    `PageScrollPhysics` sur Bouncing (iOS) ou Clamping (Android), vitesse
//    maximale de Flutter (8000), aucun plafond. Sans `AppDefilement
//    .feuilletage`, la chaine contient `PhysiqueLancerPlafonne` et la vitesse
//    maximale tombe a 4000 : le test echoue.
// 2. Une pichenette a 8000 px/s tourne une page, une seule, en une animation
//    courte.
// 3. Au repos, N-1 et N+1 sont composees ; le glisser ne compose ni ne mesure
//    aucune page (la page N+2, montee des le premier point, attend le repos).
//    Contre-epreuve : un PageView nu construit N+2 au premier point.
// 4. La salle : la precedente et la suivante sont mesurees apres le tour
//    (`PreparationPagesMadina15`).

import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart' show kMaxFlingVelocity;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/preparation_pages_madina15.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart';

/// Vrai si la chaine de [p] contient une physique de type [T].
bool _contient<T extends ScrollPhysics>(ScrollPhysics? p) {
  for (; p != null; p = p.parent) {
    if (p is T) return true;
  }
  return false;
}

final TargetPlatformVariant _tactiles = TargetPlatformVariant.only(
  TargetPlatform.iOS,
)..values.add(TargetPlatform.android);

/// La page du mushaf sous le plafond de `PageShell`, pose exactement comme
/// `PageShell` le pose.
Widget _sousLePlafond(Widget vue) => Builder(
  builder: (BuildContext context) =>
      AppDefilement.plafonner(context, child: vue),
);

ScrollPosition _feuilletage(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(VuePageMushaf),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

int _page(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(VuePageMushaf)))
        .read(lectureCoranProvider)
        .page;

/// Laisse passer les taches du repos (la preparation des voisines).
Future<void> _repos(WidgetTester tester) async {
  for (int i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  setUp(() {
    masquerRubanDebug();
    MesuresMadina15.vider();
  });

  testWidgets('physique native du feuilletage, meme sous le plafond de '
      'PageShell', (WidgetTester tester) async {
    await monterPageMadina15(
      tester,
      page: 10,
      taille: const Size(390, 844),
      enrober: _sousLePlafond,
    );
    final ScrollPhysics physique = _feuilletage(tester).physics;
    expect(_contient<PageScrollPhysics>(physique), isTrue);
    expect(_contient<PhysiqueLancerPlafonne>(physique), isFalse);
    expect(physique.maxFlingVelocity, kMaxFlingVelocity);
    if (debugDefaultTargetPlatformOverride == TargetPlatform.iOS) {
      expect(_contient<BouncingScrollPhysics>(physique), isTrue);
    } else {
      expect(_contient<ClampingScrollPhysics>(physique), isTrue);
      expect(_contient<BouncingScrollPhysics>(physique), isFalse);
    }
  }, variant: _tactiles);

  testWidgets('une pichenette a 8000 px/s tourne une page, une seule, en '
      'une animation courte', (WidgetTester tester) async {
    await monterPageMadina15(
      tester,
      page: 10,
      taille: const Size(390, 844),
      enrober: _sousLePlafond,
    );
    final int avant = _page(tester);
    final ScrollPosition position = _feuilletage(tester);
    await tester.flingFrom(
      tester.getCenter(find.byType(VuePageMushaf)),
      const Offset(120, 0),
      8000,
    );
    int ms = 0;
    while (position.isScrollingNotifier.value && ms < 3000) {
      await tester.pump(const Duration(milliseconds: 16));
      ms += 16;
    }
    expect((_page(tester) - avant).abs(), 1);
    expect(ms, lessThan(800), reason: 'animation de $ms ms');
    expect(
      position.pixels % position.viewportDimension,
      moreOrLessEquals(0, epsilon: 0.5),
      reason: 'la page est posee',
    );
  }, variant: _tactiles);

  group('pages voisines pretes avant le glisser', () {
    Future<void> monter(WidgetTester tester) async {
      await monterPageMadina15(tester, page: 10, taille: const Size(390, 844));
      await _repos(tester);
    }

    testWidgets('au repos : N-1 et N+1 composees ; le '
        'glisser ne compose ni ne mesure aucune page', (
      WidgetTester tester,
    ) async {
      await monter(tester);
      Set<int> composees() => tester
          .widgetList<PageMadina15>(
            find.byType(PageMadina15, skipOffstage: false),
          )
          .map((PageMadina15 p) => p.vue.numero)
          .toSet();
      expect(composees(), containsAll(<int>[9, 10, 11]));
      final Set<int> avant = composees();
      final int mesures = MesuresMadina15.mesuresFaites;
      final TestGesture doigt = await tester.startGesture(
        tester.getCenter(find.byType(VuePageMushaf)),
      );
      for (int i = 0; i < 6; i++) {
        await doigt.moveBy(const Offset(25, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(composees(), avant, reason: 'aucune page composee au glisser');
      }
      expect(
        MesuresMadina15.mesuresFaites,
        mesures,
        reason: 'aucune mesure dans une image du glisser',
      );
      await doigt.up();
      await tester.pumpAndSettle();
      await _repos(tester);
      // Posee sur la suivante : ses deux voisines sont composees, au repos.
      final int ici = _page(tester);
      expect(composees(), containsAll(<int>[ici - 1, ici, ici + 1]));
    });
  });

  testWidgets('salle : la precedente et la suivante mesurees apres le tour', (
    WidgetTester tester,
  ) async {
    await monterPageMadina15(
      tester,
      page: 10,
      taille: const Size(390, 844),
      enrober: (Widget v) => PreparationPagesMadina15(page: 30, child: v),
    );
    PageMushafVM vue(int page) =>
        ProviderScope.containerOf(tester.element(find.byType(VuePageMushaf)))
            .read(pageMushafProvider(page))
            .value!;
    // Lues en avance par la salle (PAGES-FLUIDES) ; la lecture des livres est
    // une vraie lecture de fichier, hors du temps simule.
    final ProviderContainer conteneur = ProviderScope.containerOf(
      tester.element(find.byType(VuePageMushaf)),
    );
    final List<ProviderSubscription<Object?>> ecoutes =
        <ProviderSubscription<Object?>>[
          for (final int p in <int>[29, 31, 32])
            conteneur.listen(pageMushafProvider(p), (_, _) {}),
        ];
    addTearDown(() {
      for (final ProviderSubscription<Object?> e in ecoutes) {
        e.close();
      }
    });
    await tester.runAsync(
      () => Future.wait(<Future<PageMushafVM>>[
        for (final int p in <int>[29, 31, 32])
          conteneur.read(pageMushafProvider(p).future),
      ]),
    );
    await _repos(tester);
    expect(MesuresMadina15.estPrete(vue(29)), isTrue);
    expect(MesuresMadina15.estPrete(vue(31)), isTrue);
    expect(MesuresMadina15.estPrete(vue(32)), isFalse, reason: 'pas plus loin');
  });

  // La cause, montree sur un PageView nu (le feuilletage d'avant ce lot) :
  // des le premier point du glisser, la page N+2 est construite.
  testWidgets('contre-epreuve : un PageView nu construit N+2 au premier '
      'point du glisser', (WidgetTester tester) async {
    final List<int> construites = <int>[];
    final PageController controleur = PageController(initialPage: 10);
    addTearDown(controleur.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageView.builder(
          controller: controleur,
          allowImplicitScrolling: true,
          itemCount: 30,
          itemBuilder: (BuildContext _, int i) {
            construites.add(i);
            return const SizedBox.expand();
          },
        ),
      ),
    );
    expect(construites.toSet(), <int>{9, 10, 11});
    construites.clear();
    final TestGesture doigt = await tester.startGesture(const Offset(400, 300));
    await doigt.moveBy(const Offset(-30, 0));
    await tester.pump();
    await doigt.moveBy(const Offset(-5, 0));
    await tester.pump();
    expect(construites, contains(12));
    await doigt.up();
    await tester.pumpAndSettle();
  });

  testWidgets('PageConstruiteAuRepos : montee pendant un mouvement, loin de '
      'la position, elle attend le repos', (WidgetTester tester) async {
    final PageController controleur = PageController(initialPage: 10);
    addTearDown(controleur.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageView.builder(
          controller: controleur,
          allowImplicitScrolling: true,
          itemCount: 30,
          itemBuilder: (BuildContext _, int i) => PageConstruiteAuRepos(
            controleur: controleur,
            feuillet: i,
            child: Text('page $i'),
          ),
        ),
      ),
    );
    expect(find.text('page 11', skipOffstage: false), findsOneWidget);
    final TestGesture doigt = await tester.startGesture(const Offset(400, 300));
    await doigt.moveBy(const Offset(-30, 0));
    await tester.pump();
    await doigt.moveBy(const Offset(-5, 0));
    await tester.pump();
    // N+2 est montee, sans rien composer.
    expect(find.text('page 12', skipOffstage: false), findsNothing);
    await doigt.moveBy(const Offset(-500, 0));
    await doigt.up();
    await tester.pumpAndSettle();
    await _repos(tester);
    expect(controleur.page, 11);
    expect(find.text('page 12', skipOffstage: false), findsOneWidget);
  });
}
