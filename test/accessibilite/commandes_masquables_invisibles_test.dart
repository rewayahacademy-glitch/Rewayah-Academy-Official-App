// Une barre invisible ne se touche pas, meme quand elle n'a pas eu a s'effacer :
// apres le clavier, elle etait SOUS le contenu, et disparait d'un coup (lecteur
// du Coran en Accessibilite, relecture de #1155).

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/commandes_masquables.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/mouvement/mouvement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

const Duration _delai = Duration(seconds: 1);

void main() {
  for (final bool reservee in <bool>[true, false]) {
    for (final bool clavier in <bool>[true, false]) {
      testWidgets('place reservee : $reservee, clavier d abord : $clavier : '
          'cachee, le premier toucher la ramene sans l actionner', (
        WidgetTester tester,
      ) async {
        int suivante = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            home: Scaffold(
              body: CommandesMasquables(
                delai: _delai,
                placeReservee: reservee,
                contenu: const MasqueAuToucher(
                  child: ColoredBox(
                    color: Color(0xFF000000),
                    child: SizedBox.expand(),
                  ),
                ),
                commandes: TextButton(
                  onPressed: () => suivante++,
                  child: const Text('Page suivante'),
                ),
              ),
            ),
          ),
        );
        if (clavier) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }
        await tester.tapAt(
          const Offset(200, 200),
          kind: PointerDeviceKind.touch,
        );
        await tester.pumpAndSettle();
        await tester.pump(_delai * 5);
        await tester.pumpAndSettle();
        final Offset ou = tester.getCenter(find.text('Page suivante'));
        await tester.tapAt(ou);
        await tester.pump();
        expect(suivante, 0);
        await tester.pump(Mouvement.moyen * 2);
        await tester.tapAt(ou);
        await tester.pump();
        expect(suivante, 1);
        await tester.pump(_delai * 5);
      });
    }
  }
}
