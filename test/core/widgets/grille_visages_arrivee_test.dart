// Un cadre qui arrive ne se pose jamais sur un autre : les autres se rangent
// d'abord (directeur, 02/01/2027 : « comme si plusieurs effets se
// bousculaient »).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/grille_visages.dart';

import '../../capture/outil_capture.dart';

Widget _grille(int n) => hoteCapture(
  Scaffold(
    body: GrilleVisages(
      cadres: <EntreeGrille>[
        for (int i = 0; i < n; i++)
          EntreeGrille(
            cle: ValueKey<int>(i),
            cadre: SizedBox.expand(key: ValueKey<String>('cadre-$i')),
          ),
      ],
    ),
  ),
);

double _opacite(WidgetTester t, int i) => t
    .widget<Opacity>(
      find
          .ancestor(
            of: find.byKey(ValueKey<String>('cadre-$i')),
            matching: find.byType(Opacity),
          )
          .first,
    )
    .opacity;

void main() {
  for (final int avant in <int>[1, 2, 3]) {
    testWidgets('de $avant a ${avant + 1} cadres : aucune superposition '
        'visible', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(390, 700), 1);
      await tester.pumpWidget(_grille(avant));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_grille(avant + 1));
      for (int ms = 0; ms < 700; ms += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        if (_opacite(tester, avant) < 0.02) continue;
        final Rect neuf = tester.getRect(
          find.byKey(ValueKey<String>('cadre-$avant')),
        );
        for (int i = 0; i < avant; i++) {
          final Rect r = tester.getRect(
            find.byKey(ValueKey<String>('cadre-$i')),
          );
          expect(
            r.deflate(1).overlaps(neuf.deflate(1)),
            isFalse,
            reason: 'cadre $i, a $ms ms',
          );
        }
      }
      expect(_opacite(tester, avant), 1);
    });
  }
}
