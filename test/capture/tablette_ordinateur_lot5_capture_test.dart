// TABLETTE-ORDINATEUR, lot 5 (pilote, 25/12/2026), pour les trois roles :
// - « sur ordinateur la place existe, le nom doit etre entier » : la liste des
//   conversations a cote de l'une d'elles ;
// - « le champ qui passe sous l'ecran quand le clavier se referme » : une
//   conversation, le clavier ouvert puis referme, sur un telephone couche et sur
//   une tablette ;
// - « corrige l'alerte de la direction » : une alerte urgente arrive pendant
//   qu'on lit la liste des eleves, une recherche ecrite.
//
// Donnees inventees. Saute sans CAPTURE_DIR.
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/tablette_ordinateur_lot5_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';

import '../support/alertes_ouvertes.dart';
import '../support/ecrans_larges.dart';
import '../support/listes_direction_demo.dart';
import '../support/messages_par_role.dart';
import '../support/monter_admin_demo.dart';
import 'outil_capture.dart' hide stabiliser;

void main() {
  group('Captures TABLETTE-ORDINATEUR-5', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final RoleMessages role in RoleMessages.values) {
      for (final Size taille in const <Size>[
        tabletteDebout,
        tabletteCouchee,
        ordinateur,
        grandOrdinateur,
      ]) {
        final String nom = '${role.name}-${taille.width.toInt()}';
        testWidgets('noms, $nom', (WidgetTester tester) async {
          await monterMessagesPour(
            tester,
            role,
            taille: taille,
            familles: true,
          );
          await capturerVue(tester, 'noms-$nom');
        });
      }

      for (final (Size taille, double clavier, double echelle, int anciens)
          in const <(Size, double, double, int)>[
            (Size(740, 360), 180, 1, 0),
            (Size(740, 360), 180, 1.5, 0),
            (telephoneCouche, 200, 1, 0),
            (tabletteDebout, 330, 1, 40),
            (tabletteCouchee, 400, 1, 40),
            // La meme, sous la barre du navigateur.
            (Size(1024, 690), 400, 1, 40),
          ]) {
        final String nom =
            '${role.name}-${taille.width.toInt()}x${taille.height.toInt()}'
            '${echelle == 1 ? '' : '-x$echelle'}';
        testWidgets('clavier, $nom', (WidgetTester tester) async {
          await monterMessagesPour(
            tester,
            role,
            taille: taille,
            echelle: echelle,
            anciens: anciens,
          );
          final Finder champ = find.byKey(FilDiscussion.champKey);
          await tester.ensureVisible(champ);
          await tester.pump();
          await capturerVue(tester, 'clavier-$nom-0-avant');
          await tester.tap(champ);
          await tester.pump();
          await ouvrirClavier(tester, clavier);
          await capturerVue(tester, 'clavier-$nom-1-ouvert');
          await fermerClavier(tester, clavier);
          await capturerVue(tester, 'clavier-$nom-2-referme');
        });
      }
    }

    for (final Size taille in const <Size>[
      tabletteDebout,
      tabletteCouchee,
      ordinateur,
      grandOrdinateur,
    ]) {
      final String nom = '${taille.width.toInt()}';
      testWidgets('alerte, $nom', (WidgetTester tester) async {
        final AlertesOuvertes alertes = AlertesOuvertes();
        await monterAdminDemo(
          tester,
          route: RoutesGestionEleves.eleves,
          taille: taille,
          plus: <Override>[...surchargesListesDirection(), alertes.surcharge],
        );
        await alertes.aucune(tester);
        await tester.enterText(
          find
              .byWidgetPredicate((Widget w) => w is EditableText && !w.readOnly)
              .first,
          'e',
        );
        await stabiliser(tester);
        defilementDeLaPage(tester).jumpTo(600);
        await stabiliser(tester);
        await capturerVue(tester, 'alerte-$nom-0-avant');
        await alertes.urgente(tester);
        await capturerVue(tester, 'alerte-$nom-1-arrivee');
      });
    }
  });
}
