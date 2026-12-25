// Une alerte urgente arrive ou se traite pendant que la direction travaille :
// la page ouverte ne repart pas de zero, et la ligne ou l'on ecrit se voit
// toujours. Elle etait reconstruite : la liste revenait en haut, le texte en
// cours de saisie se perdait, le curseur sortait de la conversation ; et sur un
// telephone, l'alerte poussait le champ sous le clavier.

import 'dart:math' as math;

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

const List<(String, String)> _pages = <(String, String)>[
  ('Élèves', RoutesGestionEleves.eleves),
  ('Familles', RoutesGestionEleves.familles),
  ('Classes', RoutesGestionEleves.classes),
  ('Nouvelle offre', Routes.adminOperationsOffresNouvelle),
  ('Accès des agents', Routes.adminSecuriteAuditAccesAgents),
];

final (String, String) _messages = ('Messages', RoleMessages.direction.fil);

final Finder _bandeau = find.byKey(BandeauAlerteUrgente.cle);

/// Les champs ou l'on peut ecrire.
final Finder _champs = find.byWidgetPredicate(
  (Widget w) => w is EditableText && !w.readOnly,
);

String _texte(WidgetTester tester, Finder champ) =>
    tester.widget<EditableText>(champ).controller.text;

/// Le haut de ce qui reste a la page de [champ], sous l'alerte et sous la barre
/// de la direction.
double _haut(WidgetTester tester, Finder champ) => <double>[
  tester.getRect(_bandeau).bottom,
  for (final RenderBox zone in tester.renderObjectList<RenderBox>(
    find.ancestor(of: champ, matching: find.byType(Scrollable)),
  ))
    zone.localToGlobal(Offset.zero).dy,
].reduce(math.max);

/// Ouvre une page de la direction, sans alerte.
Future<AlertesOuvertes> _ouvrir(
  WidgetTester tester,
  String route,
  Size taille,
) async {
  final AlertesOuvertes alertes = AlertesOuvertes();
  if (route == _messages.$2) {
    await monterRouteur(
      tester,
      route,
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
  } else {
    await monterAdminDemo(
      tester,
      route: route,
      taille: taille,
      plus: <Override>[...surchargesListesDirection(), alertes.surcharge],
    );
  }
  await alertes.aucune(tester);
  return alertes;
}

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
        final AlertesOuvertes alertes = await _ouvrir(
          tester,
          RoutesGestionEleves.eleves,
          taille,
        );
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

  for (final (String nom, String route) in _pages) {
    testWidgets('$nom : le texte en cours de saisie reste', (
      WidgetTester tester,
    ) async {
      final AlertesOuvertes alertes = await _ouvrir(
        tester,
        route,
        const Size(1280, 1600),
      );
      await tester.enterText(_champs.first, 'Texte commencé');

      await alertes.urgente(tester);
      expect(_bandeau, findsOneWidget);
      expect(_texte(tester, _champs.first), 'Texte commencé');

      await alertes.aucune(tester);
      expect(_texte(tester, _champs.first), 'Texte commencé');
    });
  }

  // Debout, une conversation ouverte prend tout l'ecran : l'alerte n'y est pas.
  for (final (EcranClavier ecran, List<(String, String)> pages)
      in <(EcranClavier, List<(String, String)>)>[
        (clavierDebout, _pages),
        (
          (taille: const Size(740, 360), clavier: 180),
          <(String, String)>[..._pages, _messages],
        ),
      ]) {
    for (final (String nom, String route) in pages) {
      testWidgets(
        '$nom, ${ecran.taille.width.toInt()} : la ligne où on écrit se voit '
        'toujours',
        (WidgetTester tester) async {
          final AlertesOuvertes alertes = await _ouvrir(
            tester,
            route,
            ecran.taille,
          );
          final Finder champ = _champs.first;
          await Scrollable.ensureVisible(tester.element(champ), alignment: 1);
          await tester.pump();
          await tester.tap(champ);
          await tester.pump();
          await ouvrirClavier(tester, ecran.clavier);
          final double bas = ecran.taille.height - ecran.clavier;
          verifierLigneVisible(tester, champ, haut: 0, bas: bas);

          await alertes.urgente(tester);
          verifierLigneVisible(
            tester,
            champ,
            haut: _haut(tester, champ),
            bas: bas,
          );
        },
      );
    }
  }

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
        final AlertesOuvertes alertes = await _ouvrir(
          tester,
          _messages.$2,
          taille,
        );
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
        final double haut = tester.getRect(_bandeau).bottom;
        final double bas = taille.height - clavier;
        expect(_texte(tester, saisie), 'Bonjour');
        expect(tester.widget<EditableText>(saisie).focusNode.hasFocus, isTrue);
        verifierLigneVisible(tester, saisie, haut: haut, bas: bas);

        tester.testTextInput.enterText('Bonjour à vous');
        await stabiliser(tester);
        expect(_texte(tester, saisie), 'Bonjour à vous');
        final Rect place = tester.getRect(champ);
        expect(place.top, greaterThanOrEqualTo(haut));
        expect(place.bottom, lessThanOrEqualTo(bas));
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
