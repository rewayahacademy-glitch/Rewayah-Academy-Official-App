// GE V1-S-ANTIFUITE (correctif, 29/11/2026) : le signe `⟦contact masqué⟧` du
// serveur devient une pastille traduite, lue par les lecteurs d'ecran ; un
// message sans signe est rendu comme avant.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/communications/texte_contact_masque.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/harnais.dart';

const TextesFilDiscussion _textes = TextesFilDiscussion(
  aideChamp: 'Répondre…',
  libelleChamp: 'Répondre',
  envoyer: 'Envoyer',
  champVide: 'Écrivez un message pour pouvoir l envoyer.',
  enCours: 'Envoi en cours.',
  envoye: 'Envoyé.',
  echec: 'L envoi n est pas confirmé.',
  reessayer: 'Réessayer',
  auteurSoi: 'Vous',
  annonce: _annonce,
);

String _annonce(String a, String t) => '$a : $t';

Future<void> _monter(WidgetTester tester, String texte, {Size? taille}) async {
  tester.view.physicalSize = taille ?? const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      PageShell(
        titre: 'Classe Al-Badr',
        defilante: false,
        child: FilDiscussion(
          messages: <MessageFil>[
            MessageFil(
              id: '1',
              auteur: 'Maryam',
              texte: texte,
              horodatage: '09:30',
              deSoi: false,
            ),
          ],
          textes: _textes,
          onEnvoyer: (String _) async {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  test('le motif lit le signe long et le signe court, rien d\'autre', () {
    expect(aContactMasque('Appelez ⟦contact masqué⟧ merci'), isTrue);
    expect(aContactMasque('a ⟦…⟧ b'), isTrue);
    expect(aContactMasque('Sourate 2:255 à 18h30, 55 \$'), isFalse);
    expect(aContactMasque('⟦ pas fermé'), isFalse);
    expect(
      texteSansSigneMasque('A ⟦contact masqué⟧ et ⟦…⟧', 'Coordonnées masquées'),
      'A Coordonnées masquées et Coordonnées masquées',
    );
  });

  testWidgets('un message sans signe reste un simple texte', (tester) async {
    await _monter(tester, 'Salam, séance à 18h30.');
    expect(find.text('Salam, séance à 18h30.'), findsOneWidget);
    expect(find.text('Coordonnées masquées'), findsNothing);
  });

  for (final Size taille in <Size>[const Size(390, 800), const Size(1440, 900)]) {
    testWidgets('le signe devient la pastille « Coordonnées masquées » '
        '(${taille.width.toInt()})', (tester) async {
      final SemanticsHandle sem = tester.ensureSemantics();
      await _monter(
        tester,
        'Appelez-moi au ⟦contact masqué⟧ ou ⟦contact masqué⟧, merci',
        taille: taille,
      );
      expect(find.textContaining('⟦'), findsNothing);
      expect(find.text('Coordonnées masquées'), findsNWidgets(2));
      expect(
        find.bySemanticsLabel(
          RegExp(
            'Appelez-moi au Coordonnées masquées ou Coordonnées masquées, merci',
          ),
        ),
        findsOneWidget,
      );
      sem.dispose();
    });
  }

  testWidgets('le signe court est rendu aussi', (tester) async {
    await _monter(tester, 'a ⟦…⟧ b');
    expect(find.textContaining('⟦'), findsNothing);
    expect(find.text('Coordonnées masquées'), findsOneWidget);
  });
}
