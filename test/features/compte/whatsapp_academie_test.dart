// Le WhatsApp de l'academie : ouvert dans le WhatsApp de la personne, jamais
// impose a WhatsApp Business (qui est celui de la direction), et jamais montre
// sans compte.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/marque/contact_academie.dart';

void main() {
  test('la personne garde son WhatsApp ; la direction garde le sien', () {
    const String n = ContactAcademie.whatsapp;
    final String personne = lienOuvertureWhatsapp(
      n,
      SystemeAppareil.android,
      professionnel: false,
    ).toString();
    expect(personne, contains('phone=442046206465'));
    expect(personne, isNot(contains('package=')));
    expect(
      lienOuvertureWhatsapp(n, SystemeAppareil.android).toString(),
      contains('package=$paquetWhatsappBusiness'),
    );
    for (final SystemeAppareil s in <SystemeAppareil>[
      SystemeAppareil.ios,
      SystemeAppareil.autre,
    ]) {
      expect(
        lienOuvertureWhatsapp(n, s, professionnel: false).toString(),
        'https://wa.me/442046206465',
      );
    }
  });

  // Le directeur craint les spams (22/12/2026).
  test('aucun ecran ouvert sans compte ne porte le numero', () {
    for (final String dossier in <String>[
      'lib/features/connexion',
      'lib/features/dossier',
      'lib/features/candidature',
      'lib/features/juridique',
    ]) {
      for (final FileSystemEntity f in Directory(
        dossier,
      ).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final String s = f.readAsStringSync();
        expect(
          s.contains('ContactAcademie.whatsapp') ||
              s.contains('ligneWhatsappAcademie'),
          isFalse,
          reason: f.path,
        );
      }
    }
  });
}
