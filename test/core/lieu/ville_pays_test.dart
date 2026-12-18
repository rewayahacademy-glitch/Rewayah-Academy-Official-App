// H20 (directeur, 18/12/2026) : la ville choisie et le pays declare disent la
// meme chose. La lecture de l'ecart rendu par le serveur, l'ordre des villes
// (le pays declare d'abord), et la table des fuseaux du serveur, identique a
// celle de l'application.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/fuseaux_iana_pays.dart';
import 'package:rewayah_academy/core/lieu/choix_ville.dart';
import 'package:rewayah_academy/core/lieu/lieu.dart';
import 'package:rewayah_academy/core/lieu/ville_pays.dart';

const Ville _liberiaCr = Ville(
  id: 3623076,
  nom: 'Liberia',
  paysCode: 'CR',
  region: 'Guanacaste',
  fuseau: 'America/Costa_Rica',
);
const Ville _monrovia = Ville(
  id: 2274895,
  nom: 'Monrovia',
  paysCode: 'LR',
  region: 'Montserrado',
  fuseau: 'Africa/Monrovia',
);
const Ville _monroviaUs = Ville(
  id: 5374175,
  nom: 'Monrovia',
  paysCode: 'US',
  region: 'California',
  fuseau: 'America/Los_Angeles',
);

void main() {
  group('EcartVillePays.lire', () {
    test('une ville hors du pays declare, a corriger', () {
      final EcartVillePays? e = EcartVillePays.lire(<String, Object?>{
        'pays_declare': 'LR',
        'pays_ville': 'CR',
        'source': 'ville',
        'ville_id': 3623076,
        'ville': 'Liberia',
        'ville_ar': null,
        'ecart': true,
        'confirme_le': null,
        'a_corriger': true,
      });
      expect(e, isNotNull);
      expect(e!.paysDeclare, 'LR');
      expect(e.paysVille, 'CR');
      expect(e.parLaVille, isTrue);
      expect(e.aCorriger, isTrue);
      expect(e.confirme, isFalse);
      expect(e.villeId, 3623076);
    });

    test('la reponse « Oui, c\'est ma ville » se lit avec sa date', () {
      final EcartVillePays e = EcartVillePays.lire(<String, Object?>{
        'pays_declare': 'LR',
        'pays_ville': 'CR',
        'source': 'ville',
        'ville_id': 3623076,
        'ville': 'Liberia',
        'ecart': true,
        'confirme_le': '2026-12-18T14:05:00+00:00',
        'a_corriger': false,
      })!;
      expect(e.aCorriger, isFalse);
      expect(e.confirme, isTrue);
      expect(e.confirmeLe, DateTime.utc(2026, 12, 18, 14, 5));
    });

    test('sans ville : le pays du fuseau', () {
      final EcartVillePays e = EcartVillePays.lire(<String, Object?>{
        'pays_declare': 'GM',
        'pays_ville': 'SN',
        'source': 'fuseau',
        'ville_id': null,
        'ecart': true,
        'a_corriger': true,
      })!;
      expect(e.parLaVille, isFalse);
      expect(e.ville, isNull);
    });

    test('une reponse illisible ou vide ne se lit pas', () {
      expect(EcartVillePays.lire(null), isNull);
      expect(EcartVillePays.lire(<String, Object?>{'ecart': true}), isNull);
    });
  });

  group('villesDuPaysDAbord', () {
    test('les villes du pays declare en tete, sans doublon', () {
      final List<Ville> liste = villesDuPaysDAbord(
        <Ville>[_monroviaUs, _liberiaCr, _monrovia],
        <Ville>[_monrovia],
        'LR',
      );
      expect(liste, <Ville>[_monrovia, _monroviaUs, _liberiaCr]);
    });

    test('sans pays declare, la liste du serveur telle quelle', () {
      final List<Ville> liste = <Ville>[_monroviaUs, _liberiaCr];
      expect(villesDuPaysDAbord(liste, const <Ville>[], null), liste);
    });

    test('vingt villes au plus', () {
      final List<Ville> beaucoup = <Ville>[
        for (int i = 0; i < 30; i++)
          Ville(id: i, nom: 'V$i', paysCode: 'FR', fuseau: 'Europe/Paris'),
      ];
      expect(villesDuPaysDAbord(beaucoup, beaucoup, 'FR').length, 20);
    });
  });

  test('horsDuPaysDeclare', () {
    expect(horsDuPaysDeclare(_liberiaCr, 'LR'), isTrue);
    expect(horsDuPaysDeclare(_monrovia, 'LR'), isFalse);
    expect(horsDuPaysDeclare(_liberiaCr, null), isFalse);
    expect(horsDuPaysDeclare(_liberiaCr, ''), isFalse);
  });

  test('la table des fuseaux du serveur est celle de l\'application', () {
    final String sql = File(
      'supabase/migrations/20261219700000_h20_ville_pays.sql',
    ).readAsStringSync();
    final Map<String, String> serveur = <String, String>{
      for (final RegExpMatch m in RegExp(
        r"\('([^']+)', '([A-Z]{2})'\)",
      ).allMatches(sql))
        m.group(1)!: m.group(2)!,
    };
    expect(serveur, paysDesFuseaux);
  });
}
