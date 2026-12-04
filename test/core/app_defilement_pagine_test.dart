// FLUIDITE-1, arbitrage du pilote (04/12/2026) : « rien ne bouge sans
// l'ordre du directeur, et le mushaf est sensible ». Le plafond du lancer
// (`PhysiqueLancerPlafonne`) ne vaut que pour une `PageShell` et ce
// qu'elle contient ; le mushaf n'est pas dans une
// `PageShell` et garde exactement sa physique d'avant : ni plafond, ni
// rebond.
//
// 1. Le `PageView` du mushaf (`VuePageMushaf`) : un lancer fort depuis la
//    derniere page (604) et depuis la premiere ne depasse jamais la borne.
// 2. Le defilement interieur du mushaf (`SingleChildScrollView` de
//    `VuePageMushaf`, page sans police) : aucun depassement.
// 3. Un champ de texte de plusieurs lignes, pose DANS une `PageShell` :
//    il herite du plafond de la page (arbitrage du 04/12/2026 : tout
//    defilement d'une `PageShell`), mais son bord ne change pas : aucun
//    rebond, aucun depassement.
//
// Les contre-epreuves sont dans le meme fichier : un rebond pose a la main
// sur le champ de texte, ou donne au `PageView` du mushaf par un
// `ScrollConfiguration` (le chemin par lequel il y arriverait), depasse, et
// la chaine de physique le montre (le test saurait le voir).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../capture/outil_capture.dart';
import '../support/mushaf_15l.dart';

/// Vrai si la chaine de [p] contient une physique de type [T].
bool _chaineContient<T extends ScrollPhysics>(ScrollPhysics? p) {
  for (; p != null; p = p.parent) {
    if (p is T) return true;
  }
  return false;
}

/// Vrai si la chaine de [p] change la physique d'avant d'Android : un
/// rebond, ou le plafond du lancer de `PageShell`.
bool _physiqueChangee(ScrollPhysics? p) {
  for (; p != null; p = p.parent) {
    if (p is PhysiqueLancerPlafonne || p is BouncingScrollPhysics) return true;
  }
  return false;
}

/// Android, pose et retire par `flutter_test` lui-meme (la plateforme est
/// remise a la fin de chaque test, meme en echec).
final TargetPlatformVariant _android = TargetPlatformVariant.only(
  TargetPlatform.android,
);

/// Lance [cible] de [decalage] a [vitesse] depuis [point] et releve la
/// position de [position] a chaque image ; rend le pire depassement des
/// bornes et le plus grand deplacement depuis le depart, en points.
Future<({double depassement, double course})> _lancer(
  WidgetTester tester,
  ScrollPosition position,
  Offset point,
  Offset decalage, {
  double vitesse = 6000,
}) async {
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
  await tester.flingFrom(point, decalage, vitesse);
  for (int i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  position.removeListener(relever);
  return (depassement: pire, course: course);
}

/// Le `PageView` du mushaf : vers la borne, puis dans l'autre sens. Une
/// borne : aucun depassement. L'autre sens prouve que le geste a bien
/// atteint la page (elle a tourne).
Future<void> _deuxSensMushaf(WidgetTester tester) async {
  final ScrollableState defileur = tester.state<ScrollableState>(
    find
        .descendant(
          of: find.byType(VuePageMushaf),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  expect(_physiqueChangee(defileur.position.physics), isFalse);
  final Offset centre = tester.getCenter(find.byType(VuePageMushaf));
  final List<({double depassement, double course})> mesures =
      <({double depassement, double course})>[
        await _lancer(tester, defileur.position, centre, const Offset(300, 0)),
        await _lancer(tester, defileur.position, centre, const Offset(-300, 0)),
        await _lancer(tester, defileur.position, centre, const Offset(300, 0)),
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

/// Un champ de texte de plusieurs lignes, dans une `PageShell`, avec
/// [physique] posee a la main (null : celle de l'application).
Future<ScrollPosition> _champDansLaPage(
  WidgetTester tester, {
  ScrollPhysics? physique,
}) async {
  final TextEditingController texte = TextEditingController(
    text: List<String>.generate(40, (int i) => 'ligne $i').join('\n'),
  );
  addTearDown(texte.dispose);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: PageShell(
            titre: 'Message',
            child: Material(
              child: TextField(
                key: const ValueKey<String>('champ'),
                controller: texte,
                maxLines: 4,
                scrollPhysics: physique,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('champ')),
          matching: find.byType(Scrollable),
        ),
      )
      .position;
}

void main() {
  group('mushaf sur Android : rien ne change', () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(masquerRubanDebug);

    testWidgets('page 604 : aucun depassement apres la derniere page', (
      WidgetTester tester,
    ) async {
      await monterPageMadina15(tester, page: 604, taille: const Size(412, 915));
      await _deuxSensMushaf(tester);
    }, variant: _android);

    testWidgets('page 1 : aucun depassement avant la premiere page', (
      WidgetTester tester,
    ) async {
      await monterPageMadina15(tester, page: 1, taille: const Size(412, 915));
      await _deuxSensMushaf(tester);
    }, variant: _android);

    testWidgets('contre-epreuve, page 604 : un rebond donne au '
        'PageView depasse, et la chaine la montre', (
      WidgetTester tester,
    ) async {
      await monterPageMadina15(
        tester,
        page: 604,
        taille: const Size(412, 915),
        enrober: (Widget vue) =>
            ScrollConfiguration(behavior: const _Rebond(), child: vue),
      );
      final ScrollableState defileur = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(VuePageMushaf),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(_physiqueChangee(defileur.position.physics), isTrue);
      final Offset centre = tester.getCenter(find.byType(VuePageMushaf));
      double pire = 0;
      for (final Offset sens in const <Offset>[
        Offset(300, 0),
        Offset(-300, 0),
      ]) {
        final m = await _lancer(tester, defileur.position, centre, sens);
        if (m.depassement > pire) pire = m.depassement;
      }
      expect(pire, greaterThan(0.5), reason: 'le test voit un depassement');
      await tester.pumpAndSettle();
    }, variant: _android);

    testWidgets('defilement interieur (page sans police) : physique d\'avant, '
        'aucun depassement', (WidgetTester tester) async {
      await monterPageMadina15(
        tester,
        page: 50,
        taille: const Size(412, 500),
        policeMushaf: false,
      );
      final Finder interieur = find.descendant(
        of: find.byType(VuePageMushaf),
        matching: find.byType(SingleChildScrollView),
      );
      expect(interieur, findsWidgets);
      final ScrollableState defileur = tester.state<ScrollableState>(
        find
            .descendant(of: interieur.first, matching: find.byType(Scrollable))
            .first,
      );
      expect(_physiqueChangee(defileur.position.physics), isFalse);
      final Offset centre = tester.getCenter(interieur.first);
      for (final Offset sens in const <Offset>[
        Offset(0, -400),
        Offset(0, 400),
      ]) {
        final m = await _lancer(tester, defileur.position, centre, sens);
        expect(m.depassement, lessThanOrEqualTo(0.5));
      }
      expect(tester.takeException(), isNull);
    }, variant: _android);
  });

  group('champ de texte de plusieurs lignes dans une PageShell, Android', () {
    testWidgets('bord d\'avant (aucun rebond, aucun depassement) ; le '
        'plafond de la page s\'y ajoute', (WidgetTester tester) async {
      final ScrollPosition position = await _champDansLaPage(tester);
      // Arbitrage du pilote (04/12/2026) : tout defilement d'une PageShell
      // herite du plafond du lancer ; son bord ne change pas.
      expect(_chaineContient<BouncingScrollPhysics>(position.physics), isFalse);
      expect(_chaineContient<PhysiqueLancerPlafonne>(position.physics), isTrue);
      expect(position.maxScrollExtent, greaterThan(0));
      final Offset centre = tester.getCenter(
        find.byKey(const ValueKey<String>('champ')),
      );
      final m1 = await _lancer(tester, position, centre, const Offset(0, -300));
      final m2 = await _lancer(tester, position, centre, const Offset(0, 300));
      expect(m1.depassement, lessThanOrEqualTo(0.5));
      expect(m2.depassement, lessThanOrEqualTo(0.5));
      expect(m1.course, greaterThan(10), reason: 'le champ a bien defile');
    }, variant: _android);

    testWidgets('contre-epreuve : un rebond pose a la main depasse', (
      WidgetTester tester,
    ) async {
      final ScrollPosition position = await _champDansLaPage(
        tester,
        physique: const BouncingScrollPhysics(),
      );
      final Offset centre = tester.getCenter(
        find.byKey(const ValueKey<String>('champ')),
      );
      final m = await _lancer(tester, position, centre, const Offset(0, -300));
      expect(m.depassement, greaterThan(0.5));
    }, variant: _android);
  });
}

/// Un rebond donne par un `ScrollBehavior` a tout defilement en
/// dessous : la contre-epreuve du `PageView` du mushaf.
class _Rebond extends MaterialScrollBehavior {
  const _Rebond();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics();
}
