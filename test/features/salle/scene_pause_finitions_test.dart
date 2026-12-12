// SALLE-FINITIONS, SALF-02 : la pause montre le Praxis unique et sa pancarte,
// quelle que soit la taille de la classe.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/scene_pause.dart';

import '../../support/harnais.dart';

Future<void> _monter(
  WidgetTester tester, {
  Size taille = const Size(1280, 800),
  bool reduit = false,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final DateTime serveur = DateTime.utc(2026, 12, 11, 17, 40);
  await tester.pumpWidget(
    hote(
      MediaQuery(
        data: MediaQueryData(size: taille, disableAnimations: reduit),
        child: Scaffold(
          body: ScenePause(
            repriseUtc: serveur.add(const Duration(minutes: 10)),
            priere: false,
            tutoie: false,
          ),
        ),
      ),
      surcharges: <Override>[
        ancreServeurMesureeProvider.overrideWith(
          (Ref _) async =>
              AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

String _phrase(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(PraxisPancarte.clePanneau),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  tearDown(() => PraxisPancarte.boucle = false);

  testWidgets('SALF-02a : la pause porte une pancarte de Praxis', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    expect(find.byType(PraxisPancarte), findsOneWidget);
    expect(find.byKey(PraxisPancarte.clePanneau), findsOneWidget);
    expect(find.byKey(ScenePause.cleCompte), findsOneWidget);
  });

  testWidgets('SALF-02b : le dessin bouge a 1 s d ecart, immobile en '
      'mouvement reduit', (WidgetTester tester) async {
    PraxisPancarte.boucle = true;
    await _monter(tester);
    Future<void> attendre(Duration d) async {
      for (int i = 0; i < d.inMilliseconds ~/ 16; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    double angle() => tester
        .widgetList<Transform>(
          find.ancestor(
            of: find.byKey(PraxisPancarte.clePanneau),
            matching: find.byType(Transform),
          ),
        )
        .elementAt(1)
        .transform
        .entry(1, 0);
    await attendre(AppMouvement.leveePancarte);
    // Deux images a 1 s d'ecart, puis tout le balancement : le dessin change.
    final double a = angle();
    await attendre(const Duration(seconds: 1));
    final double b = angle();
    final List<double> vues = <double>[a, b];
    for (int i = 0; i < 8; i++) {
      await attendre(AppMouvement.balancementPancarte ~/ 8);
      vues.add(angle());
    }
    expect(vues.reduce(math.max) - vues.reduce(math.min), greaterThan(0.05));
    await tester.pumpWidget(const SizedBox.shrink());

    await _monter(tester, reduit: true);
    final double r = angle();
    await attendre(const Duration(seconds: 1));
    expect(angle(), r);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('SALF-02c : la phrase change, le panneau change et reste une '
      'region vivante', (WidgetTester tester) async {
    await _monter(tester);
    final String avant = _phrase(tester);
    await tester.pump(ScenePause.rythme);
    await tester.pump(const Duration(seconds: 2));
    expect(_phrase(tester), isNot(avant));
    final Iterable<Semantics> vives = tester
        .widgetList<Semantics>(
          find.descendant(
            of: find.byType(PraxisPancarte),
            matching: find.byType(Semantics),
          ),
        )
        .where((Semantics s) => s.properties.liveRegion == true);
    expect(vives, isNotEmpty);
  });

  for (final Size taille in const <Size>[
    Size(390, 844),
    Size(768, 1024),
    Size(1080, 810),
    Size(1280, 800),
  ]) {
    testWidgets('SALF-02d : aucun debordement a ${taille.width.toInt()}x'
        '${taille.height.toInt()}', (WidgetTester tester) async {
      await _monter(tester, taille: taille);
      expect(tester.takeException(), isNull);
      final Rect r = tester.getRect(find.byType(PraxisPancarte));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(taille.width));
    });
  }
}
