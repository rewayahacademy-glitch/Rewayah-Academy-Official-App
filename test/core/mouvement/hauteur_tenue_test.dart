// Ce qu'on relit garde sa hauteur, et la page ne raccourcit pas sous le doigt.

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

  testWidgets('toujours tenue : elle grandit, elle ne raccourcit pas', (
    WidgetTester tester,
  ) async {
    expect(await hauteur(tester, tenir: true, contenu: 100), 100);
    expect(await hauteur(tester, tenir: true, contenu: 250), 250);
    expect(await hauteur(tester, tenir: true, contenu: 90), 250);
    // Le telephone tourne : la hauteur d'avant ne dit plus rien.
    expect(await hauteur(tester, tenir: true, contenu: 90, largeur: 400), 90);
  });
}
