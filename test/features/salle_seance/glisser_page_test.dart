// Constat de la salle, defaut S-1 (11/11/2026) : au telephone, l'enseignant
// tourne la page au doigt. Le sens du geste est celui du support (mushaf :
// la page suivante vient en glissant vers la droite), pas celui de
// l'interface ; un outil retenu, ou l'absence de rappel, retire le geste.
//
// MUSHAF-FLUIDE (10/12/2026, « comme de l'elastique ») : la page suit le
// doigt a 1:1 ; lachee au-dela du seuil, elle sort dans le sens du geste et
// ne repasse jamais par le centre avant l'action ; la feuille suivante arrive
// du cote oppose ; sous le seuil, la page revient ; mouvement reduit :
// changement immediat.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_outils/etat_outils.dart';
import 'package:rewayah_academy/core/tc_outils/port_dock_hote.dart';
import 'package:rewayah_academy/features/salle_seance/glisser_page.dart';

Future<ProviderContainer> _poser(
  WidgetTester tester, {
  VoidCallback? onPrecedente,
  VoidCallback? onSuivante,
  bool droiteAGauche = true,
  TextDirection interface = TextDirection.ltr,
  bool mouvementReduit = false,
  Object? cle,
}) async {
  tester.view.physicalSize = const Size(390, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final ProviderContainer conteneur = ProviderContainer();
  addTearDown(conteneur.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: conteneur,
      child: MaterialApp(
        builder: (BuildContext context, Widget? app) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: mouvementReduit),
          child: app!,
        ),
        home: Directionality(
          textDirection: interface,
          child: GlisserPage(
            onPrecedente: onPrecedente,
            onSuivante: onSuivante,
            droiteAGauche: droiteAGauche,
            cle: cle,
            papier: const ColoredBox(
              color: Colors.white,
              child: SizedBox.expand(key: ValueKey<String>('papier')),
            ),
            child: const ColoredBox(
              color: Colors.white,
              child: SizedBox.expand(key: ValueKey<String>('page')),
            ),
          ),
        ),
      ),
    ),
  );
  return conteneur;
}

Future<void> _glisser(WidgetTester tester, double dx) async {
  await tester.drag(find.byKey(const ValueKey<String>('page')), Offset(dx, 0));
  await tester.pumpAndSettle();
}

/// Le decalage de la page, en points.
double _decalage(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(GlisserPage.clePage))
    .transform
    .getTranslation()
    .x;

/// Pose le doigt au milieu, le deplace de [dx] en [pas] pas (16 ms chacun)
/// et rend le geste, doigt encore pose.
Future<TestGesture> _poserDoigt(
  WidgetTester tester,
  double dx, {
  int pas = 5,
}) async {
  final TestGesture doigt = await tester.startGesture(
    tester.getCenter(find.byKey(const ValueKey<String>('page'))),
  );
  // Le seuil du glisser (18 points) est passe d'abord.
  await doigt.moveBy(Offset(dx.sign * 20, 0));
  await tester.pump(const Duration(milliseconds: 16));
  for (int i = 0; i < pas; i++) {
    await doigt.moveBy(Offset(dx / pas, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return doigt;
}

void main() {
  testWidgets('la page suit le doigt a 1:1', (WidgetTester tester) async {
    await _poser(tester, onSuivante: () {}, onPrecedente: () {});
    final TestGesture doigt = await _poserDoigt(tester, 60);
    // Le doigt a parcouru 80 points (20 de seuil, puis 60) : la page aussi.
    expect(_decalage(tester), moreOrLessEquals(80, epsilon: 1));
    // La feuille suivante arrive du cote oppose, collee a la page.
    final double papier = tester
        .widget<Transform>(find.byKey(GlisserPage.clePapier))
        .transform
        .getTranslation()
        .x;
    expect(papier, moreOrLessEquals(80 - 390, epsilon: 1));
    await doigt.up();
    await tester.pumpAndSettle();
  });

  testWidgets('lache au-dela du seuil : aucune image ou le decalage repasse '
      'par 0 avant l appel de l action', (WidgetTester tester) async {
    bool appelee = false;
    double? decalageALAppel;
    await _poser(
      tester,
      onSuivante: () {
        appelee = true;
        decalageALAppel = _decalage(tester);
      },
      onPrecedente: () {},
    );
    final TestGesture doigt = await _poserDoigt(tester, 100);
    final List<double> images = <double>[_decalage(tester)];
    await doigt.up();
    for (int i = 0; i < 40 && !appelee; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (!appelee) images.add(_decalage(tester));
    }
    expect(appelee, isTrue);
    for (int i = 1; i < images.length; i++) {
      expect(images[i], greaterThan(0), reason: 'image $i : ${images[i]}');
      expect(
        images[i],
        greaterThanOrEqualTo(images[i - 1]),
        reason: 'la page continue dans le sens du geste',
      );
    }
    expect(decalageALAppel, moreOrLessEquals(390, epsilon: 0.5));
    await tester.pumpAndSettle();
  });

  testWidgets('avec la cle de la page : la page partie reste dehors '
      'jusqu a la suivante, qui prend le centre dans la meme image', (
    WidgetTester tester,
  ) async {
    int page = 10;
    late StateSetter changer;
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ProviderContainer conteneur = ProviderContainer();
    addTearDown(conteneur.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: conteneur,
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              changer = setState;
              return GlisserPage(
                cle: page,
                onPrecedente: () {},
                // La page suivante arrive plus tard (partage, puis lecture).
                onSuivante: () {},
                child: const ColoredBox(
                  color: Colors.white,
                  child: SizedBox.expand(key: ValueKey<String>('page')),
                ),
              );
            },
          ),
        ),
      ),
    );
    final TestGesture doigt = await _poserDoigt(tester, 100);
    await doigt.up();
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Sortie, et toujours dehors : la suivante n'est pas encore la.
    expect(_decalage(tester), moreOrLessEquals(390, epsilon: 0.5));
    changer(() => page = 11);
    await tester.pump();
    expect(_decalage(tester), 0);
    await tester.pumpAndSettle();
  });

  testWidgets('avec la cle : sans page suivante, la page revient', (
    WidgetTester tester,
  ) async {
    await _poser(tester, onSuivante: () {}, onPrecedente: () {}, cle: 10);
    final TestGesture doigt = await _poserDoigt(tester, 100);
    await doigt.up();
    for (int i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_decalage(tester), moreOrLessEquals(390, epsilon: 0.5));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(_decalage(tester), 0);
  });

  testWidgets('sous le seuil : la page revient a sa place, rien ne tourne', (
    WidgetTester tester,
  ) async {
    int suivante = 0;
    await _poser(tester, onSuivante: () => suivante++, onPrecedente: () {});
    await tester.timedDrag(
      find.byKey(const ValueKey<String>('page')),
      const Offset(50, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(suivante, 0);
    expect(_decalage(tester), 0);
  });

  testWidgets('mouvement reduit : le changement est immediat', (
    WidgetTester tester,
  ) async {
    int suivante = 0;
    await _poser(
      tester,
      onSuivante: () => suivante++,
      onPrecedente: () {},
      mouvementReduit: true,
    );
    final TestGesture doigt = await _poserDoigt(tester, 100);
    await doigt.up();
    await tester.pump();
    await tester.pump();
    expect(suivante, 1);
    expect(_decalage(tester), 0);
  });

  testWidgets('mushaf : glisser vers la droite amene la page suivante', (
    WidgetTester tester,
  ) async {
    int suivante = 0;
    int precedente = 0;
    await _poser(
      tester,
      onSuivante: () => suivante++,
      onPrecedente: () => precedente++,
    );
    await _glisser(tester, 200);
    expect((suivante, precedente), (1, 0));
    await _glisser(tester, -200);
    expect((suivante, precedente), (1, 1));
  });

  testWidgets('le sens est celui du support, pas celui de l interface', (
    WidgetTester tester,
  ) async {
    int suivante = 0;
    // Interface en arabe, support qui se lit de droite a gauche : meme geste.
    await _poser(
      tester,
      onSuivante: () => suivante++,
      onPrecedente: () {},
      interface: TextDirection.rtl,
    );
    await _glisser(tester, 200);
    expect(suivante, 1);
  });

  testWidgets('support de gauche a droite : le geste s inverse', (
    WidgetTester tester,
  ) async {
    int suivante = 0;
    await _poser(
      tester,
      onSuivante: () => suivante++,
      onPrecedente: () {},
      droiteAGauche: false,
    );
    await _glisser(tester, 200);
    expect(suivante, 0);
    await _glisser(tester, -200);
    expect(suivante, 1);
  });

  testWidgets('un petit geste lent ne tourne rien', (
    WidgetTester tester,
  ) async {
    int suivante = 0;
    await _poser(tester, onSuivante: () => suivante++, onPrecedente: () {});
    // Lent (timedDrag) et court : sous le seuil de distance et sans elan.
    await tester.timedDrag(
      find.byKey(const ValueKey<String>('page')),
      const Offset(30, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(suivante, 0);
  });

  testWidgets('a la fin du support : rien de ce cote, l autre marche encore', (
    WidgetTester tester,
  ) async {
    int precedente = 0;
    await _poser(tester, onPrecedente: () => precedente++);
    await _glisser(tester, 200); // vers la suivante : il n'y en a pas
    expect(precedente, 0);
    await _glisser(tester, -200);
    expect(precedente, 1);
  });

  testWidgets('sans aucun rappel (eleve) : le geste n existe pas', (
    WidgetTester tester,
  ) async {
    await _poser(tester);
    expect(find.byType(GestureDetector), findsNothing);
  });

  testWidgets(
    'un outil retenu (Pointeur, ecriture) : le doigt ne tourne plus',
    (WidgetTester tester) async {
      int suivante = 0;
      final ProviderContainer c = await _poser(
        tester,
        onSuivante: () => suivante++,
        onPrecedente: () {},
      );
      c.read(etatOutilsProvider.notifier).choisirOutil(OutilDock.pointeur);
      await tester.pump();
      expect(find.byType(GestureDetector), findsNothing);
      await _glisser(tester, 200);
      expect(suivante, 0);
    },
  );

  // Revue de #849.
  group('pendant la sortie', () {
    Future<void> sortir(WidgetTester tester) async {
      final TestGesture doigt = await _poserDoigt(tester, 100);
      await doigt.up();
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_decalage(tester), greaterThan(100));
      expect(_decalage(tester), lessThan(390));
    }

    testWidgets('une page changee d ailleurs annule la sortie sans action', (
      WidgetTester tester,
    ) async {
      int page = 10;
      int suivante = 0;
      late StateSetter changer;
      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ProviderContainer conteneur = ProviderContainer();
      addTearDown(conteneur.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: conteneur,
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                changer = setState;
                return GlisserPage(
                  cle: page,
                  onPrecedente: () {},
                  onSuivante: () => suivante++,
                  child: const ColoredBox(
                    color: Colors.white,
                    child: SizedBox.expand(key: ValueKey<String>('page')),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await sortir(tester);
      // La fleche, « Aller a » ou l'etat partage change la page.
      changer(() => page = 20);
      await tester.pump();
      expect(_decalage(tester), 0);
      await tester.pumpAndSettle();
      expect(suivante, 0, reason: 'la classe n avance pas de deux pages');
      expect(_decalage(tester), 0);
    });

    testWidgets('un nouveau doigt ne fige pas la page a mi-course', (
      WidgetTester tester,
    ) async {
      int suivante = 0;
      double? decalageALAppel;
      await _poser(
        tester,
        onSuivante: () {
          suivante++;
          decalageALAppel = _decalage(tester);
        },
        onPrecedente: () {},
      );
      await sortir(tester);
      final TestGesture second = await tester.startGesture(
        const Offset(100, 300),
      );
      await second.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await second.moveBy(const Offset(30, 0));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(suivante, 1);
      expect(decalageALAppel, moreOrLessEquals(390, epsilon: 0.5));
      await second.up();
      await tester.pumpAndSettle();
      expect(suivante, 1);
      expect(_decalage(tester), 0);
    });

    testWidgets('demontage pendant la sortie : aucune exception, aucune '
        'action', (WidgetTester tester) async {
      int suivante = 0;
      await _poser(tester, onSuivante: () => suivante++, onPrecedente: () {});
      await sortir(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
      expect(suivante, 0);
    });
  });
}
