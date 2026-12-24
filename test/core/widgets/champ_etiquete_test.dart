// Le champ etiquete tient le meme contrat sur une ou plusieurs lignes : sa cle,
// sa phrase d'erreur et son verrou pendant l'envoi. Sur plusieurs lignes, les
// trois etaient perdus en silence (24/12/2026).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/champ_etiquete.dart';

import '../../support/harnais.dart';

void main() {
  const Key cle = ValueKey<String>('champ');
  for (final int lignes in <int>[1, 4]) {
    for (final bool obligatoire in <bool>[false, true]) {
      testWidgets('$lignes ligne(s), obligatoire $obligatoire : la cle, '
          'l erreur et le verrou', (tester) async {
        final TextEditingController texte = TextEditingController(text: 'Lu');
        addTearDown(texte.dispose);
        await tester.pumpWidget(
          hote(
            Scaffold(
              body: ChampEtiquete(
                cleChamp: cle,
                libelle: 'Motif',
                controller: texte,
                maxLines: lignes,
                obligatoire: obligatoire,
                erreur: 'Écrivez un motif.',
                lectureSeule: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(cle), findsOneWidget);
        expect(find.text('Écrivez un motif.'), findsOneWidget);
        await tester.enterText(find.byKey(cle), 'Changé');
        await tester.pumpAndSettle();
        expect(texte.text, 'Lu');
      });
    }
  }
}
