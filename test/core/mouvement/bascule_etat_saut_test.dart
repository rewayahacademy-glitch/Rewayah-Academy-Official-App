import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/mouvement/bascule_etat.dart';

// R-35-SAUT (directeur, video du 03/12/2026) : un squelette plus haut que le
// contenu faisait chuter la page d'un coup a la fin du fondu, et le
// defilement sautait.

const Key _cleBascule = Key('bascule');

Widget _page(
  ScrollController defilement, {
  required bool charge,
  bool reduit = false,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduit),
    child: Scaffold(
      body: SingleChildScrollView(
        controller: defilement,
        child: BasculeEtat(
          key: _cleBascule,
          etat: charge ? 'contenu' : 'chargement',
          child: charge
              ? const SizedBox(height: 1000, child: Text('contenu'))
              : const SizedBox(height: 2400, child: Text('squelette')),
        ),
      ),
    ),
  ),
);

double _hauteur(WidgetTester tester) =>
    tester.getSize(find.byKey(_cleBascule)).height;

void main() {
  testWidgets('defilement dans le contenu : la position ne bouge pas', (
    WidgetTester tester,
  ) async {
    final ScrollController c = ScrollController();
    addTearDown(c.dispose);
    await tester.pumpWidget(_page(c, charge: false));
    c.jumpTo(300);
    await tester.pump();
    await tester.pumpWidget(_page(c, charge: true));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(c.offset, closeTo(300, 1));
    }
    await tester.pumpAndSettle();
    expect(c.offset, closeTo(300, 1));
    expect(_hauteur(tester), 1000);
  });

  testWidgets('squelette plus haut : la hauteur descend sans chute brutale', (
    WidgetTester tester,
  ) async {
    final ScrollController c = ScrollController();
    addTearDown(c.dispose);
    await tester.pumpWidget(_page(c, charge: false));
    c.jumpTo(1200);
    await tester.pump();
    await tester.pumpWidget(_page(c, charge: true));
    double hauteur = _hauteur(tester);
    double position = c.offset;
    // Premiere image : rien ne bouge encore.
    expect(hauteur, 2400);
    expect(position, closeTo(1200, 1));
    double plusGrandeChute = 0;
    double plusGrandSaut = 0;
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final double h = _hauteur(tester);
      plusGrandeChute = (hauteur - h) > plusGrandeChute
          ? hauteur - h
          : plusGrandeChute;
      plusGrandSaut = (position - c.offset).abs() > plusGrandSaut
          ? (position - c.offset).abs()
          : plusGrandSaut;
      expect(h, greaterThanOrEqualTo(1000));
      hauteur = h;
      position = c.offset;
    }
    await tester.pumpAndSettle();
    expect(_hauteur(tester), 1000);
    expect(find.text('squelette'), findsNothing);
    // 1400 px repartis sur le fondu : jamais tout d'un coup (avant : 1400 px
    // en une image a 220 ms).
    expect(plusGrandeChute, lessThan(400));
    expect(plusGrandSaut, lessThan(400));
  });

  testWidgets('contenu plus haut que le squelette : place entiere tout de '
      'suite', (WidgetTester tester) async {
    Widget p(bool charge) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: BasculeEtat(
            key: _cleBascule,
            etat: charge,
            child: SizedBox(height: charge ? 1500 : 300),
          ),
        ),
      ),
    );
    await tester.pumpWidget(p(false));
    await tester.pumpWidget(p(true));
    expect(_hauteur(tester), 1500);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_hauteur(tester), 1500);
  });

  testWidgets('etat sortant touchable pendant le fondu', (
    WidgetTester tester,
  ) async {
    int touches = 0;
    Widget p(bool charge) => MaterialApp(
      home: Scaffold(
        body: BasculeEtat(
          etat: charge,
          child: charge
              ? const SizedBox(height: 10, width: 10)
              : GestureDetector(
                  onTap: () => touches++,
                  child: const SizedBox(
                    height: 200,
                    width: 200,
                    child: ColoredBox(color: Color(0xFF000000)),
                  ),
                ),
        ),
      ),
    );
    await tester.pumpWidget(p(false));
    await tester.pumpWidget(p(true));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tapAt(const Offset(100, 100));
    expect(touches, 1);
  });

  testWidgets('mouvement reduit : bascule immediate, aucune animation', (
    WidgetTester tester,
  ) async {
    final ScrollController c = ScrollController();
    addTearDown(c.dispose);
    await tester.pumpWidget(_page(c, charge: false, reduit: true));
    await tester.pumpWidget(_page(c, charge: true, reduit: true));
    await tester.pump();
    expect(_hauteur(tester), 1000);
    expect(find.text('squelette'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('arabe : l etat plus etroit reste au debut (a droite)', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            child: BasculeEtat(
              etat: 'a',
              child: SizedBox(width: 100, height: 50, key: Key('etroit')),
            ),
          ),
        ),
      ),
    );
    expect(tester.getTopRight(find.byKey(const Key('etroit'))).dx, 400);
  });
}
