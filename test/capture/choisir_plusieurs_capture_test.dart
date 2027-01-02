// Captures du lot CHOISIR-PLUSIEURS : les listes de la direction avec trois
// personnes cochees, a 390, 1280 et 1440, puis les feuilles des actions.
// CAPTURE_DIR=docs/current/captures/E2E/CHOISIR-PLUSIEURS
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/features/selection_personnes/barre_choix.dart';

import '../features/selection_personnes/listes_a_cocher.dart';
import '../support/barre_choix.dart';
import '../support/monter_recrutement.dart';
import 'outil_capture.dart';

Future<void> _cocher(WidgetTester tester, List<int> qui) async {
  for (final int i in qui) {
    final Finder f = find.byWidgetPredicate(
      (Widget w) => w is CaseACocher && w.libelle.contains(personne(i)),
    );
    await tester.ensureVisible(f);
    await laisser(tester, fois: 2);
    await tester.tap(f);
    await laisser(tester);
  }
}

void main() {
  group('captures CHOISIR-PLUSIEURS', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final int l = taille.width.toInt();
      for (final ListeACocher liste in listesACocher) {
        final String nom = liste.nom.replaceAll(' ', '_');
        testWidgets('${liste.nom} $l', (WidgetTester tester) async {
          await liste.monter(tester, taille);
          await _cocher(tester, <int>[1, 2, 4]);
          await capturerVue(tester, '${nom}_$l');
        });
      }
      testWidgets('menu et feuilles $l', (WidgetTester tester) async {
        final ListeACocher eleves = listesACocher.first;
        await eleves.monter(tester, taille);
        await _cocher(tester, <int>[0, 1, 2]);
        // A l'ordinateur, tout tient en boutons : pas de menu.
        if (find.byKey(BarreChoix.cleAutres).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(BarreChoix.cleAutres));
          await laisser(tester);
          await capturerVue(tester, 'eleves_menu_$l');
          await tester.tapAt(const Offset(4, 4));
          await laisser(tester);
        }
        await toucherActionDeLaBarre(tester, null, t.choisir.actions.ecrire);
        await capturerVue(tester, 'eleves_ecrire_$l');
        await tester.pumpWidget(const SizedBox());
      });
      testWidgets('ajouter a une classe $l', (WidgetTester tester) async {
        await listesACocher.first.monter(tester, taille);
        await _cocher(tester, <int>[0, 1, 2]);
        await toucherActionDeLaBarre(tester, null, t.choisir.actions.classe);
        await capturerVue(tester, 'eleves_classe_$l');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });
}
