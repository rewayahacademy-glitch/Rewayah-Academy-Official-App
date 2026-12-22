// Un message qui attend se voit sans ouvrir Messages : son nombre sur l'onglet
// de la famille et de l'enseignant, une ligne sur l'accueil de l'eleve adulte,
// dont la barre n'a pas d'onglet Messages (LG-1, 22/12/2026).
//
// CAPTURE_DIR : le temoin visuel, telephone et ordinateur.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../features/accueil_adulte/support_accueil_adulte_route.dart';
import '../features/com_messages/support_messages.dart';
import '../support/harnais.dart' show FausseSourceSession;
import 'support_routeur.dart';

/// Un serveur des messages qui ne rend que ses non-lus.
class _Port extends FauxMessagesMetier implements LectureNonLus {
  _Port(this.nombre);

  int nombre;
  int lectures = 0;

  @override
  Future<List<NonLusFil>> nonLus() async {
    lectures++;
    return <NonLusFil>[
      for (int i = 1; i <= nombre; i++)
        NonLusFil(
          filId: 'fil-$i',
          type: TypeObjetLie.eleve,
          objetId: 'e$i',
          nonLus: 2,
        ),
    ];
  }
}

List<Override> _avec(_Port port) => <Override>[
  portMessagesMetierProvider.overrideWithValue(port),
];

void main() {
  for (final (AppRole role, String chemin) in <(AppRole, String)>[
    (AppRole.guardian, Routes.tuteurMessages),
    (AppRole.teacher, Routes.enseignantMessages),
  ]) {
    testWidgets('$role : l onglet Messages porte le nombre de conversations '
        'non lues, dit au lecteur d ecran', (WidgetTester tester) async {
      await monterRouteur(
        tester,
        null,
        source: FausseSourceSession(sessionActive(role)),
        surcharges: _avec(_Port(3)),
      );
      final Finder pastille = find.byKey(NavShell.cleCompteur(chemin));
      expect(pastille, findsOneWidget);
      expect(
        find.descendant(of: pastille, matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(t.com.socle.conversationsNonLues(n: 3))),
        findsWidgets,
      );
    });

    testWidgets('$role : rien a lire, rien n est pose', (
      WidgetTester tester,
    ) async {
      await monterRouteur(
        tester,
        null,
        source: FausseSourceSession(sessionActive(role)),
        surcharges: _avec(_Port(0)),
      );
      expect(find.byKey(NavShell.cleCompteur(chemin)), findsNothing);
    });
  }

  group('l accueil de l eleve adulte', () {
    Future<GoRouter> monter(WidgetTester tester, _Port port) =>
        monterAccueilAdulteReel(
          tester,
          depart: Routes.eleveAdulte,
          surcharges: <Override>[
            ...surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
            ..._avec(port),
          ],
        );

    testWidgets('une conversation : la ligne l annonce et l ouvre', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monter(tester, _Port(1));
      expect(find.text(t.com.socle.conversationsNonLues(n: 1)), findsOneWidget);
      await tester.tap(find.byKey(AccueilAdultePage.messagesKey));
      await stabiliser(tester);
      expect(lieu(routeur), Routes.tuteurFilPour('fil-1'));
    });

    testWidgets('plusieurs : la ligne ouvre la liste', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monter(tester, _Port(2));
      await tester.tap(find.byKey(AccueilAdultePage.messagesKey));
      await stabiliser(tester);
      expect(lieu(routeur), Routes.tuteurMessages);
    });

    testWidgets('rien a lire : aucune ligne', (WidgetTester tester) async {
      await monter(tester, _Port(0));
      expect(find.byKey(AccueilAdultePage.messagesKey), findsNothing);
    });
  });
}
