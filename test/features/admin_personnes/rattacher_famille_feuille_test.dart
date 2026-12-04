// FLUIDITE-2, revue finale de #821 (pilote, 04/12/2026, points 5 et 6) : la
// vraie feuille « Rattacher a une autre famille » (menu des corrections du
// dossier). Le champ et « Rechercher » sont l'en-tete fixe de la feuille ;
// la feuille garde toute sa hauteur tant que la liste des familles existe,
// et descend quand la famille est choisie.
// Revue adverse finale (arbitrage du pilote du 04/12/2026, points 2 et 3a) :
// la phrase d'explication et l'aide du champ sont dans le corps qui defile ;
// la famille choisie, le champ et « Rechercher » restent au-dessus de
// « Famille choisie », comme sur `main`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/menu_corrections_dossier.dart';

import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/harnais.dart';

const Key _cleRecherche = ValueKey<String>('correction-recherche-famille');

LigneFamille _famille(int i) => LigneFamille(
  id: 'f$i',
  nom: 'Benali $i',
  etat: EtatFamille.active,
  titulairePrenom: 'Karim',
  titulaireNom: 'Benali',
  secondAdulte: false,
  eleves: 1,
  elevesActifs: 1,
  signaux: const <SignalEleve>[],
  dette: false,
  couleur: i,
);

const CibleCorrection _cible = CibleCorrection(
  id: 'e1',
  prenom: 'Yasmine',
  nom: 'Haddad',
  mineur: true,
  foyerId: 'f0',
);

Future<void> _ouvrir(WidgetTester tester, Size vue, {int familles = 3}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = vue;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Builder(
        builder: (BuildContext context) => Center(
          child: TextButton(
            onPressed: () => FeuilleCorrection.ouvrir(
              context,
              geste: GesteCorrection.rattacherEnfant,
              cible: _cible,
            ),
            child: const Text('Ouvrir'),
          ),
        ),
      ),
      surcharges: <Override>[
        portFamillesProvider.overrideWithValue(
          FauxFamilles(
            familles: <LigneFamille>[
              for (int i = 1; i <= familles; i++) _famille(i),
            ],
          ),
        ),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ouvrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    '412x1400 : recherche fixe et hauteur pleine pendant le choix ; la '
    'famille choisie, la feuille descend et la recherche reste au-dessus',
    (WidgetTester tester) async {
      // Une vue haute : la suite (apercu) y tient sans remplir la feuille,
      // la descente se mesure.
      const Size telephone = Size(412, 1400);
      await _ouvrir(tester, telephone);
      Rect feuille() => tester.getRect(find.byType(AppBottomSheet));
      final double pleine = feuille().height;
      expect(
        pleine,
        closeTo(AppBottomSheet.hauteurMaxFeuille(telephone.height), 1),
      );
      final Finder champ = find.byKey(_cleRecherche);
      expect(champ, findsOneWidget);
      // L'en-tete fixe ne defile pas avec le corps.
      expect(
        find.ancestor(of: champ, matching: find.byType(Scrollable)),
        findsNothing,
      );
      // Arbitrage du pilote (point 2) : la phrase d'explication et l'aide
      // sont dans le corps qui defile, une seule fois chacune.
      final Finder phrase = find.text(
        textesCorrection(GesteCorrection.rattacherEnfant, _cible).phrase,
      );
      final Finder aide = find.byKey(
        const ValueKey<String>('correction-recherche-aide'),
      );
      for (final Finder texte in <Finder>[phrase, aide]) {
        expect(texte, findsOneWidget);
        expect(
          find.ancestor(of: texte, matching: find.byType(Scrollable)),
          findsOneWidget,
        );
      }
      // L'en-tete fixe n'a que le champ et son bouton : aucune aide dans le
      // champ.
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: champ, matching: find.byType(TextField)),
            )
            .decoration
            ?.helperText,
        isNull,
      );
      await tester.enterText(
        find.descendant(of: champ, matching: find.byType(TextField)),
        'Benali',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('correction-famille-f1')),
        findsOneWidget,
      );
      expect(feuille().height, pleine);
      await tester.tap(
        find.byKey(const ValueKey<String>('correction-famille-f2')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('correction-famille-choisie')),
        findsOneWidget,
      );
      expect(feuille().height, lessThan(pleine));
      // Point 3a : le champ et « Rechercher » restent, au-dessus de
      // « Famille choisie », comme sur `main`.
      expect(champ, findsOneWidget);
      expect(
        tester.getRect(champ).bottom,
        lessThanOrEqualTo(
          tester
              .getRect(
                find.byKey(
                  const ValueKey<String>('correction-famille-choisie'),
                ),
              )
              .top,
        ),
      );
      expect(phrase, findsOneWidget);
    },
  );

  // Revue adverse de 6d6bbd36 (point 3) : les familles ne changent qu'avec
  // « Rechercher » ; la liste remonte en haut a l'arrivee des resultats,
  // jamais a la frappe.
  testWidgets(
    'la liste des familles remonte a l arrivee des resultats, pas a la '
    'frappe',
    (WidgetTester tester) async {
      await _ouvrir(tester, const Size(412, 700), familles: 10);
      final Finder saisie = find.descendant(
        of: find.byKey(_cleRecherche),
        matching: find.byType(TextField),
      );
      await tester.enterText(saisie, 'Benali');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final ScrollPosition liste = tester
          .state<ScrollableState>(
            find
                .ancestor(
                  of: find.byKey(
                    const ValueKey<String>('correction-famille-f1'),
                  ),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(liste.maxScrollExtent, greaterThan(150));
      liste.jumpTo(150);
      await tester.pump();
      // La frappe seule ne change pas les familles : la liste reste ou elle
      // est.
      await tester.enterText(saisie, 'Benali 1');
      await tester.pumpAndSettle();
      expect(liste.pixels, 150);
      await tester.enterText(saisie, 'Benali');
      await tester.pumpAndSettle();
      expect(liste.pixels, 150);
      // « Rechercher » : les familles arrivent (les memes dix, la liste peut
      // toujours defiler), la liste repart du debut.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(liste.maxScrollExtent, greaterThan(150));
      expect(liste.pixels, 0);
    },
  );
}
