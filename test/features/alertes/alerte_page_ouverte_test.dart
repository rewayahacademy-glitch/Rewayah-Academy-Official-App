// Une alerte urgente arrive ou se traite pendant que la direction travaille :
// la page ouverte ne repart pas de zero. Elle etait reconstruite : la liste
// revenait en haut, le texte en cours de saisie se perdait, le curseur sortait
// de la conversation.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/alertes/bandeau_alerte_urgente.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../router/support_routeur.dart' hide stabiliser;
import '../../support/alertes_ouvertes.dart';
import '../../support/ecrans_larges.dart';
import '../../support/harnais.dart';
import '../../support/listes_direction_demo.dart';
import '../../support/messages_par_role.dart';
import '../../support/monter_admin_demo.dart';
import '../com_messages/support_messages.dart';

final Finder _bandeau = find.byKey(BandeauAlerteUrgente.cle);

/// Les champs ou l'on peut ecrire.
final Finder _champs = find.byWidgetPredicate(
  (Widget w) => w is EditableText && !w.readOnly,
);

String _texte(WidgetTester tester, Finder champ) =>
    tester.widget<EditableText>(champ).controller.text;

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final Size taille in const <Size>[
    Size(390, 844),
    Size(768, 1024),
    Size(1024, 768),
    Size(1280, 800),
    Size(1440, 900),
  ]) {
    testWidgets(
      'Élèves, ${taille.width.toInt()} : la liste reste où on la lit',
      (WidgetTester tester) async {
        final AlertesOuvertes alertes = AlertesOuvertes();
        await monterAdminDemo(
          tester,
          route: RoutesGestionEleves.eleves,
          taille: taille,
          plus: <Override>[...surchargesListesDirection(), alertes.surcharge],
        );
        await alertes.aucune(tester);
        final State page = tester.state(find.byType(ElevesPage));
        defilementDeLaPage(tester).jumpTo(300);
        await stabiliser(tester);

        await alertes.urgente(tester);
        expect(_bandeau, findsOneWidget);
        expect(tester.state(find.byType(ElevesPage)), same(page));
        expect(defilementDeLaPage(tester).pixels, 300);

        await alertes.aucune(tester);
        expect(_bandeau, findsNothing);
        expect(tester.state(find.byType(ElevesPage)), same(page));
        expect(defilementDeLaPage(tester).pixels, 300);
      },
    );
  }

  for (final (String nom, String route) in <(String, String)>[
    ('Élèves', RoutesGestionEleves.eleves),
    ('Familles', RoutesGestionEleves.familles),
    ('Classes', RoutesGestionEleves.classes),
    ('Nouvelle offre', Routes.adminOperationsOffresNouvelle),
    ('Accès des agents', Routes.adminSecuriteAuditAccesAgents),
  ]) {
    testWidgets('$nom : le texte en cours de saisie reste', (
      WidgetTester tester,
    ) async {
      final AlertesOuvertes alertes = AlertesOuvertes();
      await monterAdminDemo(
        tester,
        route: route,
        taille: const Size(1280, 1600),
        plus: <Override>[...surchargesListesDirection(), alertes.surcharge],
      );
      await alertes.aucune(tester);
      await tester.enterText(_champs.first, 'Texte commencé');

      await alertes.urgente(tester);
      expect(_bandeau, findsOneWidget);
      expect(_texte(tester, _champs.first), 'Texte commencé');

      await alertes.aucune(tester);
      expect(_texte(tester, _champs.first), 'Texte commencé');
    });
  }

  // Un telephone couche est a part : l'alerte y pousse la case sous le bord, et
  // la premiere lettre la ramene.
  for (final (Size taille, double clavier) in const <(Size, double)>[
    (Size(844, 390), 200),
    (Size(932, 430), 200),
    (Size(768, 1024), 340),
    (Size(1280, 800), 0),
  ]) {
    testWidgets(
      'Messages, ${taille.width.toInt()} : on continue d\'écrire sans '
      'retoucher la case',
      (WidgetTester tester) async {
        final AlertesOuvertes alertes = AlertesOuvertes();
        await monterRouteur(
          tester,
          RoleMessages.direction.fil,
          source: FausseSourceSession(sessionActive(AppRole.admin)),
          taille: taille,
          surcharges: <Override>[
            portMessagesMetierProvider.overrideWithValue(
              messagesParRole(RoleMessages.direction, anciens: 40),
            ),
            capaciteEcrireOuverteTest,
            alertes.surcharge,
          ],
        );
        await alertes.aucune(tester);
        final Finder champ = find.byKey(FilDiscussion.champKey);
        final Finder saisie = find.descendant(
          of: champ,
          matching: find.byType(EditableText),
        );
        await tester.tap(champ);
        await tester.pump();
        if (clavier > 0) await ouvrirClavier(tester, clavier);
        await tester.enterText(saisie, 'Bonjour');
        await stabiliser(tester);

        await alertes.urgente(tester);
        expect(_bandeau, findsOneWidget);
        expect(_texte(tester, saisie), 'Bonjour');
        expect(tester.widget<EditableText>(saisie).focusNode.hasFocus, isTrue);

        tester.testTextInput.enterText('Bonjour à vous');
        await stabiliser(tester);
        expect(_texte(tester, saisie), 'Bonjour à vous');
        final Rect place = tester.getRect(champ);
        expect(
          place.top,
          greaterThanOrEqualTo(tester.getRect(_bandeau).bottom),
        );
        expect(place.bottom, lessThanOrEqualTo(taille.height - clavier));
      },
    );
  }

  testWidgets(
    'un petit téléphone couché : la cloche des alertes arrive, la page reste',
    (WidgetTester tester) async {
      final AlertesOuvertes alertes = AlertesOuvertes();
      await monterAdminDemo(
        tester,
        route: RoutesGestionEleves.eleves,
        taille: const Size(740, 360),
        plus: <Override>[...surchargesListesDirection(), alertes.surcharge],
      );
      final State page = tester.state(find.byType(ElevesPage));
      final double titre = tester.getRect(find.byKey(PageShell.teteKey)).top;

      await alertes.aucune(tester);
      // Une icone de plus : elles quittent toutes la ligne du titre.
      expect(
        tester.getRect(find.byKey(PageShell.teteKey)).top,
        greaterThan(titre),
      );
      expect(tester.state(find.byType(ElevesPage)), same(page));
    },
  );
}
