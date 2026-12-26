// Lot I (COM-RC5), D-FUS-3 choix a (decision du directeur du 05/10, revue
// COM-R, R-03) : sur une page des Communications hors ligne, un seul signal, et
// jamais la phrase generique (`reseau.horsLigne`, « l'envoi attendra »).
//
// Ce signal n'est plus un bandeau (directeur, 12/12/2026 : « la barre du reseau
// coupe ne doit pas pousser le contenu ») : « Vous etes hors ligne » dans
// l'en-tete de la conversation ou sous le titre de la page, ou l'icone du cercle
// Compte la ou la barre du bas la montre. Que rien ne bouge a la coupure ni au
// retour : `coupure_sans_bouger_test.dart` et
// `test/core/reseau/coupure_des_pages_test.dart`.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../../support/coupure.dart';
import '../../support/demo/communications/demo_communications_page.dart';
import '../com_annonces/admin_banc.dart' as annonces;
import '../com_communaute/banc_communaute.dart' as communaute;
import '../historique/support_historique.dart' as historique;
import 'support_messages.dart' as messages;

/// La coupure se dit une seule fois, sans bandeau : par l'icone du cercle Compte
/// ([auCercle]), sinon en toutes lettres.
void _unSeulSignal({bool auCercle = false}) {
  expect(
    find.byWidgetPredicate(
      (Widget w) => w is OfflineBanner && w.message != null,
    ),
    findsNothing,
  );
  expect(find.text(t.reseau.horsLigne), findsNothing);
  expect(find.text(t.com.socle.composants.etats.horsLigne), findsNothing);
  expect(mentionHorsLigne, auCercle ? findsNothing : findsOneWidget);
  expect(coupureAuCercle, auCercle ? findsOneWidget : findsNothing);
}

void main() {
  group('D-FUS-3 : un seul signal hors ligne sur les Communications', () {
    testWidgets('Messages, fil ouvert', (WidgetTester tester) async {
      await messages.monterMessages(
        tester,
        port: messages.portDemo(RoleDemoCommunications.enseignant),
        depart: messages.cheminFilTest('fil-adam'),
        horsLigne: true,
      );
      _unSeulSignal();
    });

    testWidgets('Communaute', (WidgetTester tester) async {
      await communaute.monterCommunaute(tester, horsLigne: true);
      _unSeulSignal(auCercle: true);
    });

    testWidgets('Administration des communications (annonces)', (
      WidgetTester tester,
    ) async {
      await annonces.monterAdministration(tester, horsLigne: true);
      _unSeulSignal();
    });

    testWidgets('Publier une annonce de Classe', (WidgetTester tester) async {
      await annonces.monterPublierClasse(tester, horsLigne: true);
      _unSeulSignal();
    });

    testWidgets('hors des Communications, le bandeau generique reste', (
      WidgetTester tester,
    ) async {
      await historique.monterHistorique(tester, horsLigne: true);
      expect(find.text(t.reseau.horsLigne), findsNothing);
      final PageShell page = tester.widget<PageShell>(
        find.byType(PageShell).first,
      );
      expect(page.bandeauHorsLigne, isA<OfflineBanner>());
    });
  });
}
