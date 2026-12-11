import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/mouvement/apparition_douce.dart';
import 'package:rewayah_academy/core/mouvement/bascule_etat.dart';

Widget _page(Widget enfant, {bool reduit = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduit),
    child: Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[enfant],
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('BasculeEtat : un squelette plus haut ne retient plus la '
      'hauteur pendant le fondu', (WidgetTester tester) async {
    Widget bloc(bool charge) => BasculeEtat(
      etat: charge,
      child: SizedBox(height: charge ? 400 : 100, child: Text('$charge')),
    );
    await tester.pumpWidget(_page(bloc(true)));
    expect(tester.getSize(find.byType(BasculeEtat)).height, 400);
    await tester.pumpWidget(_page(bloc(false)));
    await tester.pump(const Duration(milliseconds: 20));
    // Avant R-35 : 400 jusqu'a la fin du fondu, puis un saut a 100.
    expect(tester.getSize(find.byType(BasculeEtat)).height, 100);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(BasculeEtat)).height, 100);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ApparitionPresence : la place s\'ouvre en douceur', (
    WidgetTester tester,
  ) async {
    Widget p(bool la) => _page(
      ApparitionPresence(child: la ? const SizedBox(height: 80) : null),
    );
    await tester.pumpWidget(p(false));
    expect(tester.getSize(find.byType(ApparitionPresence)).height, 0);
    await tester.pumpWidget(p(true));
    await tester.pump(const Duration(milliseconds: 60));
    final double milieu = tester
        .getSize(find.byType(ApparitionPresence))
        .height;
    expect(milieu, greaterThan(0));
    expect(milieu, lessThan(80));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ApparitionPresence)).height, 80);
  });

  testWidgets('ApparitionPresence : mouvement reduit, aucune animation', (
    WidgetTester tester,
  ) async {
    Widget p(bool la) => _page(
      ApparitionPresence(child: la ? const SizedBox(height: 80) : null),
      reduit: true,
    );
    await tester.pumpWidget(p(false));
    await tester.pumpWidget(p(true));
    await tester.pump();
    expect(tester.getSize(find.byType(ApparitionPresence)).height, 80);
  });
}
