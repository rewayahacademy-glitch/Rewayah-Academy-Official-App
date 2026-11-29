// GE V1-S-ANTIFUITE, captures R3 : un fil ou deux contacts ont ete masques.
//   CAPTURE_DIR=docs/current/captures/E2E/ge-antifuite \
//     flutter test test/capture/ge_antifuite_capture_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/fil_discussion.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import 'outil_capture.dart';

const TextesFilDiscussion _textes = TextesFilDiscussion(
  aideChamp: 'Écrire à Maryam…',
  libelleChamp: 'Écrire à Maryam',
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

const List<MessageFil> _fr = <MessageFil>[
  MessageFil(
    id: '1',
    auteur: 'Maryam',
    texte: 'Salam, la séance est à 18h30 le 28/11/2026, sourate 2:255.',
    horodatage: '09:30',
    deSoi: false,
  ),
  MessageFil(
    id: '2',
    auteur: 'Maryam',
    texte:
        'Appelez-moi au ⟦contact masqué⟧ ou écrivez à ⟦contact masqué⟧, merci.',
    horodatage: '09:31',
    deSoi: false,
  ),
  MessageFil(
    id: '3',
    auteur: 'Vous',
    texte: 'Voici mon numéro : ⟦contact masqué⟧, appelez-moi.',
    horodatage: '09:40',
    deSoi: true,
  ),
];

const List<MessageFil> _ar = <MessageFil>[
  MessageFil(
    id: '1',
    auteur: 'مريم',
    texte: 'السلام عليكم، الدرس الساعة ١٨:٣٠',
    horodatage: '09:30',
    deSoi: false,
  ),
  MessageFil(
    id: '2',
    auteur: 'مريم',
    texte: 'اتصلي بي على ⟦contact masqué⟧ شكرا',
    horodatage: '09:31',
    deSoi: false,
  ),
  MessageFil(
    id: '3',
    auteur: 'أنت',
    texte: 'رقمي ⟦contact masqué⟧',
    horodatage: '09:40',
    deSoi: true,
  ),
];

Future<void> _capturer(
  WidgetTester tester, {
  required String nom,
  required Size taille,
  required List<MessageFil> messages,
  ThemeMode mode = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      PageShell(
        titre: 'Classe Al-Badr',
        defilante: false,
        child: FilDiscussion(
          messages: messages,
          textes: _textes,
          onEnvoyer: (String _) async {},
        ),
      ),
      themeMode: mode,
    ),
  );
  await stabiliser(tester);
  debugPrint('PNG ${await capturer(tester, nom)}');
}

void main() {
  group(
    'Capture : GE-ANTIFUITE pastille de contact masque',
    skip: sautSansCapture,
    () {
      setUpAll(chargerPolicesDuDepot);

      testWidgets('fil_masque_fr_390_clair', (WidgetTester tester) async {
        await _capturer(
          tester,
          nom: 'fil_masque_fr_390_clair',
          taille: const Size(390, 700),
          messages: _fr,
        );
      });
      testWidgets('fil_masque_fr_390_sombre', (WidgetTester tester) async {
        await _capturer(
          tester,
          nom: 'fil_masque_fr_390_sombre',
          taille: const Size(390, 700),
          messages: _fr,
          mode: ThemeMode.dark,
        );
      });
      testWidgets('fil_masque_fr_1440_clair', (WidgetTester tester) async {
        await _capturer(
          tester,
          nom: 'fil_masque_fr_1440_clair',
          taille: const Size(1440, 900),
          messages: _fr,
        );
      });
      testWidgets('fil_masque_ar_390_clair', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        await _capturer(
          tester,
          nom: 'fil_masque_ar_390_clair',
          taille: const Size(390, 700),
          messages: _ar,
        );
      });
    },
  );
}
