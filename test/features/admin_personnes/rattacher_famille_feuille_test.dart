// FLUIDITE-2, revue finale de #821 (pilote, 04/12/2026, points 5 et 6) : la
// vraie feuille « Rattacher a une autre famille » (menu des corrections du
// dossier). Le champ et « Rechercher » sont l'en-tete fixe de la feuille ;
// la feuille garde toute sa hauteur tant que la liste des familles existe,
// et descend quand la famille est choisie.
// Revue adverse finale (arbitrage du pilote du 04/12/2026, point 3a) : la
// phrase d'explication est dans le corps qui defile ; la famille choisie, le
// champ et « Rechercher » restent au-dessus de « Famille choisie », comme sur
// `main`. Revue de 82a04da9 : l'aide revient sous le champ (point 3), la
// croix ne change jamais de place (point 2), « Rechercher » clavier ouvert
// ne deplace pas le champ (point 1).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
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

Future<void> _ouvrir(
  WidgetTester tester,
  Size vue, {
  int familles = 3,
  List<Override> surcharges = const <Override>[],
}) async {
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
        ...surcharges,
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
      // La phrase d'explication est dans le corps qui defile, une seule
      // fois.
      final Finder phrase = find.text(
        textesCorrection(GesteCorrection.rattacherEnfant, _cible).phrase,
      );
      expect(phrase, findsOneWidget);
      expect(
        find.ancestor(of: phrase, matching: find.byType(Scrollable)),
        findsOneWidget,
      );
      // Revue de 82a04da9 (point 3) : l'aide reste sous le champ, comme sur
      // `main` (texte d'aide du champ), et monte avec lui dans l'en-tete
      // fixe ; aucune seconde aide dans le corps.
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: champ, matching: find.byType(TextField)),
            )
            .decoration
            ?.helperText,
        t.ge.comptes.champs.rechercherAide,
      );
      expect(
        find.byKey(const ValueKey<String>('correction-recherche-aide')),
        findsNothing,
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

  // Revue de 82a04da9 (point 2) : la croix « Fermer » passait du titre a la
  // barre fine a chaque etape (l'en-tete fixe part et revient). Elle reste a
  // la meme place pendant tout le parcours : ouverture, resultats, famille
  // choisie, apercu, retour.
  for (final Size vue in const <Size>[Size(390, 844), Size(412, 700)]) {
    testWidgets(
      '${vue.width.toInt()}x${vue.height.toInt()} : la croix ne change '
      'jamais de place',
      (WidgetTester tester) async {
        await _ouvrir(
          tester,
          vue,
          familles: 10,
          surcharges: <Override>[
            portCorrectionsComptesProvider.overrideWithValue(
              FauxCorrectionsComptes(),
            ),
          ],
        );
        final Finder croix = find.byKey(AppBottomSheet.cleFermer);
        expect(croix, findsOneWidget);
        // La place dans la feuille : la feuille elle-meme descend quand la
        // famille est choisie (comme sur `main`), la croix descend avec
        // elle, toujours a cote du titre.
        Offset dansLaFeuille() =>
            tester.getTopLeft(croix) -
            tester.getTopLeft(find.byType(AppBottomSheet));
        final Offset place = dansLaFeuille();
        void memePlace(String etape) {
          expect(croix, findsOneWidget, reason: etape);
          final Offset ici = dansLaFeuille();
          expect(ici.dx, closeTo(place.dx, 0.5), reason: etape);
          expect(ici.dy, closeTo(place.dy, 0.5), reason: etape);
        }

        final Finder saisie = find.descendant(
          of: find.byKey(_cleRecherche),
          matching: find.byType(TextField),
        );
        await tester.enterText(saisie, 'Benali');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        memePlace('resultats');
        final Finder f2 = find.byKey(
          const ValueKey<String>('correction-famille-f2'),
        );
        await tester.ensureVisible(f2);
        await tester.pumpAndSettle();
        memePlace('resultats defiles');
        await tester.tap(f2);
        await tester.pumpAndSettle();
        memePlace('famille choisie');
        final Finder continuer = find.byKey(FeuilleCorrection.cleContinuer);
        await tester.ensureVisible(continuer);
        await tester.pumpAndSettle();
        await tester.tap(continuer);
        await tester.pumpAndSettle();
        expect(find.byKey(FeuilleCorrection.cleApercu), findsOneWidget);
        memePlace('apercu');
        final Finder retour = find.text(t.ge.comptes.etapes.retour).last;
        await tester.ensureVisible(retour);
        await tester.pumpAndSettle();
        await tester.tap(retour);
        await tester.pumpAndSettle();
        memePlace('retour');
      },
    );
  }
}
