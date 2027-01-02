// La barre des personnes cochees porte ses actions les plus courantes en
// boutons, les autres dans un menu, selon la largeur. Les essais demandent ici
// une action, ou qu'elle soit.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/features/selection_personnes/barre_choix.dart';

/// Touche l'action [cle] si elle est un bouton, sinon son entree [libelle] du
/// menu de la barre.
Future<void> toucherActionDeLaBarre(
  WidgetTester tester,
  Key? cle,
  String libelle,
) async {
  final Finder bouton = cle == null
      ? find.descendant(
          of: find.byType(BarreChoix),
          matching: find.text(libelle),
        )
      : find.byKey(cle);
  if (bouton.hitTestable().evaluate().isNotEmpty) {
    await tester.tap(bouton.hitTestable().first);
  } else {
    await tester.tap(find.byKey(BarreChoix.cleAutres));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text(libelle).hitTestable().last);
  }
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// La case d'en-tete d'un tableau : elle coche la page.
Finder caseDeLaPage() => find.byWidgetPredicate(
  (Widget w) => w is CaseACocher && w.libelle == t.commun.listes.cocherPage,
);

/// La case d'une ligne de table ou d'une carte de cle [ligne].
Finder caseDeLaLigne(Key ligne) =>
    find.descendant(of: find.byKey(ligne), matching: find.byType(CaseACocher));
