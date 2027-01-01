// Au telephone, on remonte dans une conversation : sa barre se replie. Un
// message arrive, l'avis le dit ; le toucher y descend, et la barre ne revient
// pas couvrir le debut de ce message.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/veille_messages.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/features/com_messages/barre_conversation.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/demo/communications/demo_communications_page.dart';
import 'support_messages.dart';
import 'support_serveur_fiable.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  bool repliee(WidgetTester tester) =>
      tester.widget<BarreConversation>(find.byType(BarreConversation)).replie;

  Future<void> attendre(WidgetTester tester) async {
    for (int i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  for (final (Size taille, int recus) in const <(Size, int)>[
    (Size(390, 844), 40),
    (Size(390, 844), 1),
    (Size(320, 568), 40),
    (Size(320, 568), 1),
  ]) {
    testWidgets(
      '$taille, $recus messages arrives : le toucher de l avis montre '
      'le premier en entier',
      (WidgetTester tester) async {
        final ServeurFiable serveur = ServeurFiable(
          portDemo(RoleDemoCommunications.enseignant),
        );
        await serveur.preparer(anciens: 50);
        await monterFilPleinEcran(
          tester,
          port: serveur,
          taille: taille,
          avecAvis: true,
        );
        for (int i = 0; i < 4; i++) {
          await tester.drag(listeDesMessages(), const Offset(0, 150));
          await attendre(tester);
        }
        expect(repliee(tester), isTrue);

        for (int i = 1; i <= recus; i++) {
          serveur.arrive('Arrivee fictive $i.');
        }
        ProviderScope.containerOf(tester.element(find.byType(FilDiscussion)))
            .read(etatVeilleMessagesProvider.notifier)
            .relire();
        await attendre(tester);
        expect(find.text(t.com.messages.direct.nouveau), findsOneWidget);

        await tester.tap(find.byType(AvisFlottant));
        await attendre(tester);
        final Rect vue = tester.getRect(listeDesMessages());
        final Rect premier = tester.getRect(find.text('Arrivee fictive 1.'));
        expect(premier.top, greaterThanOrEqualTo(vue.top));
        expect(premier.bottom, lessThanOrEqualTo(vue.bottom));
        expect(
          vue.top,
          greaterThanOrEqualTo(
            tester.getRect(find.byType(BarreConversation)).bottom,
          ),
        );
        // Menee a la fin, la barre revient ; sinon, elle reste repliee.
        expect(repliee(tester), recus > 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  // Au-dela de cinq lignes, le champ defile en lui-meme : son defilement se
  // lisait comme une remontee dans les messages, et le nom disparaissait.
  testWidgets('un long message s ecrit : la barre de la conversation reste', (
    WidgetTester tester,
  ) async {
    final ServeurFiable serveur = ServeurFiable(
      portDemo(RoleDemoCommunications.enseignant),
    );
    await serveur.preparer(anciens: 50);
    await monterFilPleinEcran(tester, port: serveur);
    final Finder champ = find.byType(TextField);
    for (int lignes = 1; lignes <= 9; lignes++) {
      await tester.enterText(
        champ,
        List<String>.generate(lignes, (int i) => 'Ligne $i').join('\n'),
      );
      await attendre(tester);
      expect(repliee(tester), isFalse, reason: '$lignes lignes');
    }
    await tester.drag(champ, const Offset(0, -60));
    await attendre(tester);
    expect(repliee(tester), isFalse, reason: 'le champ tire au doigt');
  });
}
