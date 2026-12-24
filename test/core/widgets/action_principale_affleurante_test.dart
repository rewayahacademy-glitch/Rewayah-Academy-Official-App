// Un bouton texte en bout de ligne : son texte touche le bord, sa marge interne
// deborde. Au debut (`affleurant`) ou a la fin (`affleurantEnFin`), en miroir
// en arabe ; sans l'une ni l'autre, rien ne bouge.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';

import '../../support/hote_theme.dart';

const String _libelle = 'Voir tout';

Future<Rect> _poser(
  WidgetTester tester, {
  required TextDirection sens,
  bool debut = false,
  bool fin = false,
  bool reduite = false,
  VoidCallback? onPress,
}) async {
  await tester.pumpWidget(
    hoteTheme(
      Directionality(
        textDirection: sens,
        child: Center(
          child: SizedBox(
            key: const ValueKey<String>('ligne'),
            width: 400,
            child: Row(
              mainAxisAlignment: debut
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.end,
              children: <Widget>[
                ActionPrincipale(
                  libelle: _libelle,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  margeHorizontaleReduite: reduite,
                  affleurant: debut,
                  affleurantEnFin: fin,
                  onPress: onPress ?? () {},
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return tester.getRect(find.byKey(const ValueKey<String>('ligne')));
}

void main() {
  for (final bool reduite in <bool>[false, true]) {
    final String marge = reduite ? 'marge reduite' : 'marge normale';

    testWidgets('en fin de ligne, le texte finit au bord ($marge)', (
      WidgetTester tester,
    ) async {
      final Rect ligne = await _poser(
        tester,
        sens: TextDirection.ltr,
        fin: true,
        reduite: reduite,
      );
      expect(
        tester.getRect(find.text(_libelle)).right,
        closeTo(ligne.right, 0.5),
      );
    });

    testWidgets('en arabe, la fin de la ligne est a gauche ($marge)', (
      WidgetTester tester,
    ) async {
      final Rect ligne = await _poser(
        tester,
        sens: TextDirection.rtl,
        fin: true,
        reduite: reduite,
      );
      expect(
        tester.getRect(find.text(_libelle)).left,
        closeTo(ligne.left, 0.5),
      );
    });

    testWidgets('en debut de ligne, le texte part du bord ($marge)', (
      WidgetTester tester,
    ) async {
      final Rect ligne = await _poser(
        tester,
        sens: TextDirection.ltr,
        debut: true,
        reduite: reduite,
      );
      expect(
        tester.getRect(find.text(_libelle)).left,
        closeTo(ligne.left, 0.5),
      );
    });
  }

  testWidgets('sans option, le bouton garde sa marge', (
    WidgetTester tester,
  ) async {
    final Rect ligne = await _poser(tester, sens: TextDirection.ltr);
    expect(
      ligne.right - tester.getRect(find.text(_libelle)).right,
      closeTo(20, 0.5),
    );
  });

  testWidgets('le texte au bord se touche', (WidgetTester tester) async {
    int appuis = 0;
    await _poser(
      tester,
      sens: TextDirection.ltr,
      fin: true,
      reduite: true,
      onPress: () => appuis++,
    );
    final Rect texte = tester.getRect(find.text(_libelle));
    await tester.tapAt(texte.centerRight - const Offset(2, 0));
    await tester.tapAt(texte.centerLeft + const Offset(2, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(appuis, 2);
  });
}
