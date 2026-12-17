// SALLE-DECOMPTE-BARRE x SALLE-UX-SUITE-1216 (seconde revue independante,
// 17/12/2026) : sur le web, semantiques actives, commandes masquees, la
// barre retenue visible pendant la fin n'est pas une zone « Afficher les
// commandes de l'appel » : la toucher ne declencherait pas cette action.

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/commandes_masquables.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';

import '../../capture/outil_capture.dart';
import '../../support/scene_salle.dart' show commandesVisibles;
import 'harnais_decompte.dart';

Rect _global(SemanticsNode n) {
  Rect r = n.rect;
  for (SemanticsNode? c = n; c != null; c = c.parent) {
    final Matrix4? m = c.transform;
    if (m != null) r = MatrixUtils.transformRect(m, r);
  }
  return r;
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() {
    CommandesMasquables.debugWeb = null;
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  for (final String role in <String>['teacher', 'student']) {
    testWidgets('$role 390 : la barre retenue ne porte pas « Afficher les '
        'commandes »', (WidgetTester tester) async {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      CommandesMasquables.debugWeb = true;
      final SemanticsHandle h = tester.ensureSemantics();
      final (_, void Function(DateTime) regler) = await monterSalleDecompte(
        tester,
        role,
      );
      await allerA(
        tester,
        regler,
        finDecompte.subtract(const Duration(minutes: 5)),
        instantDecompte,
      );
      expect(
        find.descendant(
          of: capsuleBarre(),
          matching: find.text(t.salle.finSeance.fermeDansMoinsUneMinute),
        ),
        findsOneWidget,
      );
      expect(commandesVisibles(tester), isFalse);
      final Rect barre = tester.getRect(capsuleBarre());
      for (final SemanticsNode n
          in find.semantics
              .byLabel(t.salle.seance.afficherCommandesAppel)
              .evaluate()) {
        // Le noeud racine porte la densite : on revient en points logiques.
        final double d = tester.view.devicePixelRatio;
        final Rect p = _global(n);
        final Rect r = Rect.fromLTRB(
          p.left / d,
          p.top / d,
          p.right / d,
          p.bottom / d,
        );
        expect(
          r.overlaps(barre),
          isFalse,
          reason: 'noeud $r sur la barre retenue $barre',
        );
      }
      expect(
        find.byKey(CoucheFinSeance.cleCompte).evaluate().length +
            find.byKey(CoucheFinSeance.cleCompteFort).evaluate().length,
        1,
      );
      h.dispose();
      await tester.pumpWidget(const SizedBox());
    });
  }
}
