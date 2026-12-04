// FLUIDITE-2, revue finale de #821 (pilote, 04/12/2026, points 5 et 6) : la
// vraie feuille « Rattacher a une autre famille » (menu des corrections du
// dossier). Le champ et « Rechercher » sont l'en-tete fixe de la feuille ;
// la feuille garde toute sa hauteur tant que la liste des familles existe,
// et descend, sans la recherche, quand la famille est choisie.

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

Future<void> _ouvrir(WidgetTester tester, Size vue) async {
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
              cible: const CibleCorrection(
                id: 'e1',
                prenom: 'Yasmine',
                nom: 'Haddad',
                mineur: true,
                foyerId: 'f0',
              ),
            ),
            child: const Text('Ouvrir'),
          ),
        ),
      ),
      surcharges: <Override>[
        portFamillesProvider.overrideWithValue(
          FauxFamilles(
            familles: <LigneFamille>[for (int i = 1; i <= 3; i++) _famille(i)],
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
    'famille choisie, la feuille descend et la recherche part',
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
      expect(champ, findsNothing);
    },
  );
}
