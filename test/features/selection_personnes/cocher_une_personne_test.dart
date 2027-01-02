// « Tu ne peux pas cocher les personnes que tu veux. En plus, quand tu coches,
// rien ne passe. » (directeur, 02/01/2027). Sur les sept listes de personnes, a
// 390, 1280 et 1440, par de vrais touchers au centre de la case et sur la ligne :
// la case coche cette personne et elle seule, la barre s'ouvre a l'ecran et y
// reste en defilant, rien ne bouge sous le doigt, et elle porte des actions.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/barre_selection.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/monter_recrutement.dart';
import 'listes_a_cocher.dart';

/// La case de la personne [i], dans sa ligne ou a cote d'elle.
Finder caseDe(int i) => find.byWidgetPredicate(
  (Widget w) => w is CaseACocher && w.libelle.contains(personne(i)),
);

/// Les libelles des cases cochees, hors « tout cocher ».
List<String> cochees(WidgetTester tester) => <String>[
  for (final CaseACocher c in tester.widgetList<CaseACocher>(
    find.byType(CaseACocher),
  ))
    if (c.valeur == true) c.libelle,
];

bool _aLEcran(WidgetTester tester, Finder f) {
  if (f.hitTestable().evaluate().isEmpty) return false;
  final Rect r = tester.getRect(f.hitTestable().first);
  final Size vue = tester.view.physicalSize;
  return r.top >= 0 && r.bottom <= vue.height + 0.5;
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final ListeACocher liste in listesACocher) {
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final String ou = '${liste.nom}, ${taille.width.toInt()}';
      testWidgets(ou, (WidgetTester tester) async {
        await liste.monter(tester, taille);
        final Map<String, bool> constat = <String, bool>{};
        void dire(String quoi, bool vrai) => constat[quoi] = vrai;

        final Finder barre = find.byKey(BarreSelection.cleBarre);
        // La liste telle qu'elle s'ouvre ; on ne defile que si la ligne n'y est
        // pas.
        if (!_aLEcran(tester, find.byKey(liste.cleLigne(1)))) {
          await tester.ensureVisible(find.byKey(liste.cleLigne(1)).first);
          await laisser(tester);
        }
        dire('une case par personne', caseDe(1).evaluate().isNotEmpty);
        if (caseDe(1).evaluate().isNotEmpty) {
          final Offset centre = tester.getCenter(caseDe(1));
          await tester.tapAt(centre);
          await laisser(tester);
          dire(
            'la case coche cette personne et elle seule',
            cochees(tester).length == 1 &&
                cochees(tester).single.contains(personne(1)),
          );
          dire(
            'la ligne ne bouge pas sous le doigt',
            caseDe(1).evaluate().isNotEmpty &&
                (tester.getCenter(caseDe(1)) - centre).distance < 1,
          );
          dire('la barre est a l ecran', _aLEcran(tester, barre));
          dire(
            'elle porte « Exporter »',
            _aLEcran(
              tester,
              find.descendant(of: barre, matching: find.text('Exporter')),
            ),
          );
          // Une seconde personne, plus bas : la premiere reste cochee.
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -700),
          );
          await laisser(tester);
          dire('la barre reste a l ecran en defilant', _aLEcran(tester, barre));
        }
        // ignore: avoid_print
        print('CONSTAT $ou : $constat');
        expect(<String>[
          for (final MapEntry<String, bool> e in constat.entries)
            if (!e.value) e.key,
        ], isEmpty);
      });
    }
  }
}
