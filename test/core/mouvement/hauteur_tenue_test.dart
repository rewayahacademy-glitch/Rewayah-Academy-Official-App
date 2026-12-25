// Ce qu'on relit garde sa hauteur, et la page ne glisse pas sous le doigt.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/mouvement/hauteur_tenue.dart';

void main() {
  Future<double> hauteur(
    WidgetTester tester, {
    required bool tenir,
    required double contenu,
    double largeur = 200,
  }) async {
    await tester.pumpWidget(
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: largeur,
          child: Column(
            textDirection: TextDirection.ltr,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              HauteurTenue(
                tenir: tenir,
                child: SizedBox(key: const Key('contenu'), height: contenu),
              ),
            ],
          ),
        ),
      ),
    );
    // Le contenu garde son dessin : le vide est dessous.
    expect(tester.getRect(find.byKey(const Key('contenu'))).top, 0);
    expect(tester.getSize(find.byKey(const Key('contenu'))).height, contenu);
    return tester.getSize(find.byType(HauteurTenue)).height;
  }

  testWidgets('une lecture : la place attend, puis suit le contenu', (
    WidgetTester tester,
  ) async {
    expect(await hauteur(tester, tenir: false, contenu: 300), 300);
    expect(await hauteur(tester, tenir: true, contenu: 80), 300);
    expect(await hauteur(tester, tenir: false, contenu: 120), 120);
  });

  testWidgets('le telephone tourne : la hauteur d avant ne dit plus rien', (
    WidgetTester tester,
  ) async {
    expect(await hauteur(tester, tenir: true, contenu: 250), 250);
    expect(await hauteur(tester, tenir: true, contenu: 90), 250);
    expect(await hauteur(tester, tenir: true, contenu: 90, largeur: 400), 90);
  });

  group('la page', () {
    // 500 points au-dessus du contenu, 100 dessous, une fenetre de 600.
    Future<ScrollPosition> poser(
      WidgetTester tester,
      double contenu, {
      double largeur = 200,
    }) async {
      tester.view.physicalSize = Size(largeur, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 500),
                HauteurUtile(
                  child: SizedBox(key: const Key('contenu'), height: contenu),
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(const Key('contenu'))).height, contenu);
      return tester.state<ScrollableState>(find.byType(Scrollable)).position;
    }

    double tenue(WidgetTester tester) =>
        tester.getSize(find.byType(HauteurUtile)).height;

    testWidgets('en haut, aucun vide', (WidgetTester tester) async {
      await poser(tester, 1500);
      final ScrollPosition page = await poser(tester, 300);
      expect(tenue(tester), 300);
      expect(page.maxScrollExtent, 300);
    });

    testWidgets('plus bas, juste le vide qu il faut, et il part quand on '
        'remonte, le doigt leve', (WidgetTester tester) async {
      final ScrollPosition page = await poser(tester, 1500);
      page.jumpTo(700);
      await tester.pump();
      await poser(tester, 300);
      // Rien ne bouge : 700 reste la fin de la page, 400 points de vide au lieu
      // de 1 200.
      expect(page.pixels, 700);
      expect(page.maxScrollExtent, 700);
      expect(tenue(tester), 700);

      final TestGesture doigt = await tester.startGesture(
        const Offset(100, 100),
      );
      await doigt.moveBy(const Offset(0, 50));
      await doigt.moveBy(const Offset(0, 250));
      await tester.pump();
      final double ici = page.pixels;
      expect(ici, inExclusiveRange(300, 500));
      expect(tenue(tester), 700, reason: 'le doigt est encore pose');
      // Il s'arrete, puis se leve : la page ne part pas sur son elan.
      await tester.pump(const Duration(seconds: 1));
      await doigt.up();
      await tester.pumpAndSettle();
      expect(page.pixels, ici);
      expect(page.maxScrollExtent, ici);

      await tester.drag(find.byType(Scrollable), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(tenue(tester), 300);
      expect(page.maxScrollExtent, 300);
    });

    testWidgets('elle grandit avec son contenu, puis reprend le meme compte', (
      WidgetTester tester,
    ) async {
      final ScrollPosition page = await poser(tester, 1500);
      page.jumpTo(700);
      await tester.pump();
      for (final double contenu in <double>[300, 1100, 200, 900, 300]) {
        await poser(tester, contenu);
        expect(page.pixels, 700, reason: '$contenu');
        expect(tenue(tester), contenu < 700 ? 700 : contenu);
      }
    });

    testWidgets('une page qui ne defile pas n a aucun vide', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const Align(
          alignment: Alignment.topLeft,
          child: HauteurUtile(child: SizedBox(width: 100, height: 80)),
        ),
      );
      await tester.pumpWidget(
        const Align(
          alignment: Alignment.topLeft,
          child: HauteurUtile(child: SizedBox(width: 100, height: 30)),
        ),
      );
      expect(tenue(tester), 30);
    });

    testWidgets('le telephone tourne : la page repart de son contenu', (
      WidgetTester tester,
    ) async {
      final ScrollPosition page = await poser(tester, 1500);
      page.jumpTo(700);
      await tester.pump();
      await poser(tester, 300);
      expect(tenue(tester), 700);
      await poser(tester, 300, largeur: 400);
      expect(tenue(tester), 300);
    });
  });
}
