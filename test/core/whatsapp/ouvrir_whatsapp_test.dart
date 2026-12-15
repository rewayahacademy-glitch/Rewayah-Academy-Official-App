// OUVRIR-WHATSAPP (directeur, 14/12/2026) : le lien qui ouvre une
// conversation WhatsApp, selon le systeme lu dans l'agent utilisateur.
// Numeros fictifs uniquement.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';

void main() {
  group('le systeme lu dans l agent utilisateur', () {
    test('Android, iOS, ordinateur, illisible', () {
      expect(
        systemeDeLAgent(
          'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36',
        ),
        SystemeAppareil.android,
      );
      expect(
        systemeDeLAgent(
          'Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) '
          'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148',
        ),
        SystemeAppareil.ios,
      );
      expect(
        systemeDeLAgent(
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/131.0 Safari/537.36',
        ),
        SystemeAppareil.autre,
      );
      expect(systemeDeLAgent(null), SystemeAppareil.autre);
    });
  });

  group('le lien', () {
    test('wa.me ignore tout ce qui n est pas un chiffre', () {
      expect(
        lienWhatsapp('+33 6 00 00 00 00').toString(),
        'https://wa.me/33600000000',
      );
    });

    test('Android : intent vers WhatsApp Business, wa.me encode en repli', () {
      final String lien = lienOuvertureWhatsapp(
        '+33600000000',
        SystemeAppareil.android,
      ).toString();
      expect(
        lien,
        'intent://send/?phone=33600000000#Intent;scheme=whatsapp;package=com.whatsapp.w4b;'
        'S.browser_fallback_url=https%3A%2F%2Fwa.me%2F33600000000;end',
      );
      expect(lien, contains('package=com.whatsapp.w4b;'));
    });

    test('iOS : wa.me', () {
      expect(
        lienOuvertureWhatsapp('+33600000000', SystemeAppareil.ios).toString(),
        'https://wa.me/33600000000',
      );
    });

    test('ordinateur : WhatsApp Web directement sur la conversation', () {
      expect(
        lienOuvertureWhatsapp('+33600000000', SystemeAppareil.autre).toString(),
        'https://web.whatsapp.com/send?phone=33600000000',
      );
    });
  });

  group('le message pose dans la zone de saisie (WHATSAPP-MODELES)', () {
    const String texte = 'Assalamou alaykum Karim,\nC\'est prêt & réglé ?';

    test('wa.me et iOS : text= encode', () {
      final Uri lien = lienWhatsapp('+33600000000', texte: texte);
      expect(lien.host, 'wa.me');
      expect(lien.path, '/33600000000');
      expect(lien.queryParameters['text'], texte);
      expect(lien.toString(), contains('Assalamou%20alaykum'));
      expect(lien.toString(), isNot(contains('+')));
      expect(
        lienOuvertureWhatsapp(
          '+33600000000',
          SystemeAppareil.ios,
          texte: texte,
        ),
        lien,
      );
    });

    test('ordinateur : phone puis text sur WhatsApp Web', () {
      final Uri lien = lienOuvertureWhatsapp(
        '+33600000000',
        SystemeAppareil.autre,
        texte: texte,
      );
      expect(lien.host, 'web.whatsapp.com');
      expect(lien.queryParameters['phone'], '33600000000');
      expect(lien.queryParameters['text'], texte);
    });

    test('Android : text dans l intent, repli wa.me avec le meme texte', () {
      final String lien = lienOuvertureWhatsapp(
        '+33600000000',
        SystemeAppareil.android,
        texte: texte,
      ).toString();
      expect(
        lien,
        startsWith(
          'intent://send/?phone=33600000000&text='
          '${Uri.encodeComponent(texte)}#Intent;',
        ),
      );
      // Espaces en %20, jamais en + (que WhatsApp ne lit pas toujours).
      expect(lien, isNot(contains('+')));
      expect(lien, contains('package=com.whatsapp.w4b;'));
      expect(
        lien,
        contains(
          'S.browser_fallback_url='
          '${Uri.encodeComponent(lienWhatsapp('+33600000000', texte: texte).toString())};end',
        ),
      );
    });

    test('sans texte : les liens d avant, a l octet pres', () {
      for (final SystemeAppareil s in SystemeAppareil.values) {
        expect(
          lienOuvertureWhatsapp('+33600000000', s, texte: null).toString(),
          lienOuvertureWhatsapp('+33600000000', s).toString(),
        );
      }
      expect(
        lienWhatsapp('+33600000000').toString(),
        'https://wa.me/33600000000',
      );
    });
  });
}
