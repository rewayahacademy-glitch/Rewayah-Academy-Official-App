// Constat de la salle, defaut S-1 : au telephone, l'enseignant tourne la page
// au doigt. Le sens du geste est celui du support (mushaf : la page suivante
// vient en glissant vers la droite), pas celui de l'interface ; un outil
// retenu, ou l'absence de rappel, retire le geste.
//
// La page suit le doigt a 1:1 ; lachee au-dela du seuil, elle sort dans le sens
// du geste et ne repasse jamais par le centre avant l'action ; la feuille
// suivante arrive du cote oppose ; sous le seuil, la page revient ; mouvement
// reduit : changement immediat.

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

    /// Une page de la classe, qui change des que l'action est appelee ; rend ce
    /// qui a ete demande.
    Future<List<int>> poserClasse(
      WidgetTester tester, {
      int derniere = 604,
      Duration reponse = Duration.zero,
    }) async {
      int page = 10;
      final List<int> demandees = <int>[];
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
                Future<void> aller(int numero) async {
                  demandees.add(numero);
                  if (reponse > Duration.zero) {
                    await Future<void>.delayed(reponse);
                  }
                  setState(() => page = numero);
                }

                return GlisserPage(
                  cle: page,
                  onPrecedente: page == 1 ? null : () => aller(page - 1),
                  onSuivante: page == derniere ? null : () => aller(page + 1),
                  child: ColoredBox(
                    color: Colors.white,
                    child: SizedBox.expand(
                      key: const ValueKey<String>('page'),
                      child: Text('page $page'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      return demandees;
    }

    /// Un geste vif de [dx], en 80 ms.
    Future<void> vif(WidgetTester tester, double dx) => tester.timedDragFrom(
      Offset(195 - dx / 2, 300),
      Offset(dx, 0),
      const Duration(milliseconds: 80),
    );

    for (final int ecart in <int>[16, 60, 120, 200, 300]) {
      testWidgets('deux gestes a $ecart ms l un de l autre : deux pages', (
        WidgetTester tester,
      ) async {
        final List<int> demandees = await poserClasse(tester);
        await vif(tester, 120);
        await tester.pump(Duration(milliseconds: ecart));
        await vif(tester, 120);
        await tester.pumpAndSettle();
        expect(demandees, <int>[11, 12]);
        expect(_decalage(tester), 0);
        // Un aller et un retour.
        demandees.clear();
        await vif(tester, 120);
        await tester.pump(Duration(milliseconds: ecart));
        await vif(tester, -120);
        await tester.pumpAndSettle();
        expect(demandees, <int>[13, 12]);
        // Trois.
        demandees.clear();
        for (int i = 0; i < 3; i++) {
          await vif(tester, 120);
          await tester.pump(Duration(milliseconds: ecart));
        }
        await tester.pumpAndSettle();
        expect(demandees, <int>[13, 14, 15]);
        expect(_decalage(tester), 0);
      });
    }

    testWidgets('un doigt pendant la sortie : la page est tournee, la suivante '
        'vient sous lui, sans saut', (WidgetTester tester) async {
      final List<int> demandees = await poserClasse(tester);
      await vif(tester, 120);
      await tester.pump(const Duration(milliseconds: 60));
      final double avant = _decalage(tester);
      expect(avant, inExclusiveRange(1, 389), reason: 'elle sort');
      expect(demandees, isEmpty);
      final TestGesture second = await tester.startGesture(
        const Offset(100, 300),
      );
      await second.moveBy(const Offset(10, 0));
      expect(demandees, <int>[11], reason: 'tout de suite');
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('page 11'), findsOneWidget);
      // La place de la feuille qui arrivait, plus le chemin du doigt.
      expect(
        _decalage(tester),
        moreOrLessEquals(avant - 390 + 10, epsilon: 0.5),
      );
      await second.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        _decalage(tester),
        moreOrLessEquals(avant - 390 + 30, epsilon: 0.5),
      );
      // Il n'est pas alle assez loin : la page 11 prend sa place.
      await tester.pump(const Duration(milliseconds: 300));
      await second.up();
      await tester.pumpAndSettle();
      expect(demandees, <int>[11]);
      expect(_decalage(tester), 0);
    });

    testWidgets('un toucher pendant la sortie ne change rien', (
      WidgetTester tester,
    ) async {
      final List<int> demandees = await poserClasse(tester);
      await vif(tester, 120);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(const Offset(195, 300));
      await tester.pumpAndSettle();
      expect(demandees, <int>[11]);
      expect(_decalage(tester), 0);
    });

    testWidgets('a la fin du livre, le second geste n en tourne pas une de '
        'plus', (WidgetTester tester) async {
      final List<int> demandees = await poserClasse(tester, derniere: 11);
      await vif(tester, 120);
      await tester.pump(const Duration(milliseconds: 60));
      await vif(tester, 120);
      await tester.pumpAndSettle();
      expect(demandees, <int>[11]);
      expect(find.text('page 11'), findsOneWidget);
      expect(_decalage(tester), 0);
    });

    testWidgets('la page demandee tarde : le second geste n en saute pas une, '
        'et elle prend sa place en arrivant', (WidgetTester tester) async {
      final List<int> demandees = await poserClasse(
        tester,
        reponse: const Duration(milliseconds: 900),
      );
      await vif(tester, 120);
      await tester.pump(const Duration(milliseconds: 60));
      await vif(tester, 120);
      await tester.pump(const Duration(milliseconds: 400));
      expect(demandees, <int>[11]);
      expect(_decalage(tester), moreOrLessEquals(390, epsilon: 0.5));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.text('page 11'), findsOneWidget);
      expect(_decalage(tester), 0);
      await tester.pumpAndSettle();
      expect(demandees, <int>[11]);
    });

    testWidgets('un geste court tourne au meme elan que dans les livres', (
      WidgetTester tester,
    ) async {
      final List<int> demandees = await poserClasse(tester);
      // 40 points a 160 points par seconde : ni assez long, ni aussi vif
      // qu'avant (320).
      await tester.timedDragFrom(
        const Offset(150, 300),
        const Offset(40, 0),
        const Duration(milliseconds: 250),
      );
      await tester.pumpAndSettle();
      expect(demandees, <int>[11]);
      // Un doigt qui traine sans elan ne tourne rien.
      await tester.timedDragFrom(
        const Offset(150, 300),
        const Offset(40, 0),
        const Duration(milliseconds: 800),
      );
      await tester.pumpAndSettle();
      expect(demandees, <int>[11]);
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
