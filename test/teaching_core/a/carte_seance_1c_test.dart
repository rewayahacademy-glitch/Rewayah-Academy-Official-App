// SALLE-1C (reprise du 10/12/2026, `fonctions.json` E06) : la carte de la
// seance montre l'heure locale UNE fois, puis le bouton. Plus de troisieme
// bloc d'heures (« En ce moment », l'heure courante de chacun) : une carte dit
// quand la seance a lieu, pas l'heure qu'il est.
//
// Joue dans le VRAI Espace Classe (`EspaceGroupePage`), pour l'eleve et pour
// l'enseignant, aux six tailles de la recette. Le test echoue sur la carte
// d'avant, qui montait « En ce moment » et la seconde « Chez vous ».
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_horloge/demonstration_horloge.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/carte_session.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/espace_groupe_page.dart';

import '../../capture/outil_capture.dart'
    show
        capturerVue,
        chargerPolicesDuDepot,
        masquerRubanDebug,
        sautSansCapture,
        hoteCapture;
import 'support/hote_tc_a.dart';

const List<Size> tailles = <Size>[
  Size(390, 844),
  Size(844, 390),
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

void main() {
  for (final RoleEspaceGroupe role in <RoleEspaceGroupe>[
    RoleEspaceGroupe.eleve,
    RoleEspaceGroupe.enseignant,
  ]) {
    for (final Size taille in tailles) {
      testWidgets('E06 ${role.name} ${_n(taille)} : l heure locale une fois, '
          'puis le bouton, qui entre en un toucher', (
        WidgetTester tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = taille;
        addTearDown(tester.view.reset);
        int entrees = 0;
        await tester.pumpWidget(
          hoteTcA(
            EspaceGroupePage(
              groupeId: GroupesDemonstration.anNour,
              role: role,
              onRejoindre: (GroupSummaryVM _) => entrees++,
            ),
            surcharges: surchargesDemonstration(),
          ),
        );
        await tester.pump();
        await tester.pump();

        final Finder carte = find.byType(CarteSession);
        expect(carte, findsOneWidget);
        // L'heure locale, UNE fois dans la carte.
        expect(
          find.descendant(of: carte, matching: find.text('‎13:45 Paris')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: carte,
            matching: find.text(t.tc.groupe.horloges.chezVous),
          ),
          findsOneWidget,
        );
        // Plus de troisieme bloc : l'heure qu'il est n'est pas dans la carte.
        expect(find.text(t.tc.groupe.horloges.enCeMoment), findsNothing);

        // Un bouton, un seul, qui entre.
        final Finder bouton = find.descendant(
          of: carte,
          matching: find.byType(ActionPrincipale),
        );
        expect(bouton, findsOneWidget);
        await tester.ensureVisible(bouton);
        await tester.pump();
        final Rect zone = tester.getRect(bouton);
        expect(zone.height, greaterThanOrEqualTo(48));
        expect(zone.width, greaterThanOrEqualTo(48));
        // Au telephone, le bouton prend la largeur de la carte (une main).
        if (taille.width < 600) {
          final Rect cadre = tester.getRect(carte);
          expect(zone.width, greaterThan(cadre.width * 0.6));
        }
        await tester.tap(bouton);
        await tester.pump();
        expect(entrees, 1, reason: 'un seul toucher entre');
        expect(tester.takeException(), isNull);
      });
    }
  }

  // SALLE-1C (E06) : les captures de la carte de la seance (donnees de
  // demonstration), en clair et en sombre, pour l'enseignant et pour l'eleve.
  group('SALLE-1C : captures de la carte de seance', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final RoleEspaceGroupe role in <RoleEspaceGroupe>[
        RoleEspaceGroupe.eleve,
        RoleEspaceGroupe.enseignant,
      ]) {
        for (final Size taille in const <Size>[
          Size(390, 844),
          Size(1280, 800),
        ]) {
          final String nom =
              '${_n(taille)}-${role == RoleEspaceGroupe.enseignant ? 'enseignant' : 'eleve'}-'
              '${theme == ThemeMode.light ? 'clair' : 'sombre'}-e06-carte';
          testWidgets(nom, (WidgetTester tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = taille;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              hoteCapture(
                EspaceGroupePage(
                  groupeId: GroupesDemonstration.anNour,
                  role: role,
                  onRejoindre: (GroupSummaryVM _) {},
                ),
                surcharges: surchargesDemonstration(),
                themeMode: theme,
              ),
            );
            await tester.pump();
            await tester.pump();
            await capturerVue(tester, nom);
          });
        }
      }
    }
  });
}
