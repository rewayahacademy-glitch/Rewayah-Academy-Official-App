// CAND-04 : les indicatifs telephoniques et la forme internationale du numero.
// Ce que le test prouve :
// - chaque pays de la liste (sauf Bouvet, sans indicatif) en a un, et chacun
//   est reconnu par le serveur : le test lit la liste dans la migration de
//   CAND-L3 ; un indicatif de plus ici qu'au serveur serait un numero refuse ;
// - le numero se compose comme le serveur le lit : « + », l'indicatif, le
//   numero sans son 0 national (sauf l'Italie, la Cote d'Ivoire, le Gabon et le
//   Benin), de 8 a 15 chiffres, et de la longueur admise pour le pays
//   (NUMERO-LONGUEUR-PAYS, 15/12/2026) ;
// - ce qui ne se lit pas rend `null` : rien n'est devine.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/indicatifs_telephoniques.dart';
import 'package:rewayah_academy/core/i18n/pays_iso.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

Set<String> _indicatifsDuServeur() {
  final String migration = File(
    'supabase/migrations/20261022000600_cand_l3_inscription_import_rapprochement.sql',
  ).readAsStringSync();
  final String debut = migration.split(
    'SELECT i FROM pg_catalog.unnest(ARRAY[',
  )[1];
  final String liste = debut.split(']) AS i;')[0];
  return <String>{
    for (final RegExpMatch m in RegExp(r"'(\d+)'").allMatches(liste))
      m.group(1)!,
  };
}

void main() {
  group('la table des indicatifs', () {
    test('tous les pays en ont un, sauf Bouvet', () {
      final List<String> sans = <String>[
        for (final PaysIso p in paysIso)
          if (indicatifDuPays(p.code) == null) p.code,
      ];
      expect(sans, <String>['BV']);
      // PE-B8 : tous les pays ISO sauf Bouvet, plus le Kosovo (+383).
      expect(
        paysAvecIndicatif.length,
        paysIso.length - 1 + paysHorsIsoAvecIndicatif.length,
      );
      expect(indicatifDuPays('XK'), '383');
      expect(nomPaysTelephone('XK'), 'Kosovo');
    });

    test('chaque indicatif est reconnu par le serveur', () {
      final Set<String> serveur = _indicatifsDuServeur();
      expect(serveur, isNotEmpty);
      final Set<String> manquants = <String>{
        for (final PaysIso p in paysAvecIndicatif)
          if (!serveur.contains(indicatifDuPays(p.code)))
            indicatifDuPays(p.code)!,
      };
      expect(manquants, isEmpty);
    });

    test('quelques pays connus', () {
      expect(indicatifDuPays('FR'), '33');
      expect(indicatifDuPays('fr'), '33');
      expect(indicatifDuPays('MA'), '212');
      expect(indicatifDuPays('SA'), '966');
      expect(indicatifDuPays('CA'), '1');
      expect(indicatifDuPays('US'), '1');
      expect(indicatifDuPays('XX'), isNull);
      expect(indicatifDuPays(null), isNull);
    });

    test('l indicatif s affiche isole, le plus en tete', () {
      expect(indicatifAffiche('33'), '\u2066+33\u2069');
    });
  });

  group('telephoneInternational', () {
    String? t(String indicatif, String saisie) =>
        telephoneInternational(indicatif: indicatif, saisie: saisie);

    test('le 0 national est retire', () {
      expect(t('33', '06 12 34 56 78'), '+33612345678');
      expect(t('33', '0612345678'), '+33612345678');
      expect(t('33', '612345678'), '+33612345678');
      expect(t('212', '0661-23-45-67'), '+212661234567');
    });

    test('les separateurs et les chiffres arabes sont lus', () {
      expect(t('966', '(050) 123.4567'), '+966501234567');
      expect(t('966', '٠٥٠١٢٣٤٥٦٧'), '+966501234567');
      expect(t('98', '۰۹۱۲۳۴۵۶۷۸۹'), '+989123456789');
      expect(t('33', '6 12 34 56 78'), '+33612345678');
    });

    test('le plan nord-americain garde la zone locale', () {
      expect(t('1', '514 555 0123'), '+15145550123');
    });

    test('l Italie, la Cote d Ivoire, le Gabon et le Benin gardent leur 0', () {
      expect(t('39', '06 698 4567'), '+39066984567');
      expect(t('225', '07 12 34 56 78'), '+2250712345678');
      expect(t('241', '06 12 34 56'), '+241061234 56'.replaceAll(' ', ''));
      expect(t('229', '01 97 12 34 56'), '+2290197123456');
    });

    test('ce qui ne se lit pas rend null, rien n est devine', () {
      expect(t('33', ''), isNull);
      expect(t('33', '   '), isNull);
      expect(t('33', '0'), isNull);
      expect(t('33', '+33 6 12 34 56 78'), isNull, reason: 'avec l\'indicatif');
      expect(t('33', '06 12 34 56 7a'), isNull, reason: 'une lettre');
      expect(t('33', '0033 6 12 34 56 78'), isNull, reason: 'un 0 de plus');
      expect(t('33', '12345'), isNull, reason: 'trop court');
      expect(t('33', '1234567890123456'), isNull, reason: 'trop long');
    });

    test('de 8 a 15 chiffres, indicatif compris', () {
      // L'Allemagne admet de 6 a 13 chiffres : seule la regle globale joue.
      expect(t('49', '12345'), isNull); // 7 chiffres
      expect(t('49', '123456'), '+49123456'); // 8 chiffres
      expect(t('49', '1234567890123'), '+491234567890123'); // 15 chiffres
      expect(t('49', '12345678901234'), isNull); // 16 chiffres
    });
  });

  // NUMERO-LONGUEUR-PAYS (directeur, 15/12/2026) : un numero WhatsApp a ete
  // accepte avec une longueur qu'aucun numero du pays n'a. Numeros fictifs
  // seulement : le depot est public.
  group('NUMERO-LONGUEUR-PAYS : la longueur admise par pays', () {
    String? t(String indicatif, String saisie) =>
        telephoneInternational(indicatif: indicatif, saisie: saisie);

    test('chaque indicatif de la liste a sa longueur', () {
      for (final PaysIso p in paysAvecIndicatif) {
        final String code = indicatifDuPays(p.code)!;
        final LongueurNationale? l = longueurNationale(code);
        expect(l, isNotNull, reason: '${p.code} (+$code)');
        expect(l!.min, lessThanOrEqualTo(l.max), reason: '+$code');
        expect(l.min, greaterThanOrEqualTo(4), reason: '+$code');
        expect(l.max, lessThanOrEqualTo(15), reason: '+$code');
      }
    });

    test('Senegal : 9 chiffres admis, 10 et 8 refuses', () {
      expect(longueurNationale('221'), (min: 9, max: 9));
      expect(t('221', '70 000 00 00'), '+221700000000');
      expect(t('221', '70 000 00 000'), isNull);
      expect(t('221', '70 000 000'), isNull);
      expect(longueurRefusee(indicatif: '221', saisie: '70 000 00 000'), (
        chiffres: 10,
        attendue: (min: 9, max: 9),
      ));
      expect(longueurRefusee(indicatif: '221', saisie: '700000000'), isNull);
    });

    test('Gambie : fixes a 7 chiffres et mobiles a 9 chiffres admis', () {
      expect(longueurNationale('220'), (min: 7, max: 9));
      expect(t('220', '700 0000'), '+2207000000');
      expect(t('220', '800 000 000'), '+220800000000');
      expect(t('220', '800 000 0000'), isNull);
    });

    test('Congo-Brazzaville et Burkina Faso gardent leur 0', () {
      expect(indicatifsQuiGardentLeZero, containsAll(<String>['242', '226']));
      expect(t('242', '06 000 0000'), '+242060000000');
      expect(t('226', '07 00 00 00'), '+22607000000');
      expect(t('226', '70 00 00 00'), '+22670000000');
    });

    test('France : 9 chiffres, le 0 national retire avant de compter', () {
      expect(t('33', '06 00 00 00 00'), '+33600000000');
      expect(t('33', '600000000'), '+33600000000');
      expect(t('33', '0600000000 0'), isNull);
      expect(longueurRefusee(indicatif: '33', saisie: '06 00 00 00 0'), (
        chiffres: 8,
        attendue: (min: 9, max: 9),
      ));
    });

    test('un pays a longueur variable : toute la plage passe', () {
      expect(longueurNationale('49'), (min: 5, max: 15));
      expect(t('49', '0300000000'), '+49300000000');
      expect(t('49', '03000000000'), '+493000000000');
      expect(longueurNationale('20'), (min: 8, max: 10));
      expect(t('20', '0100 000 0000'), '+201000000000');
      expect(t('20', '0100 000 00000'), isNull);
      expect(longueurRefusee(indicatif: '20', saisie: '0100 000 00000'), (
        chiffres: 11,
        attendue: (min: 8, max: 10),
      ));
    });

    test('ce qui ne se lit pas n est pas une affaire de longueur', () {
      expect(longueurRefusee(indicatif: '221', saisie: 'abc'), isNull);
      expect(longueurRefusee(indicatif: '221', saisie: ''), isNull);
      expect(longueurRefusee(indicatif: '999', saisie: '7000000'), isNull);
    });

    test('un indicatif hors de la table garde la regle globale', () {
      expect(longueurNationale('999'), isNull);
      expect(longueurNationaleAdmise('999', 3), isTrue);
    });

    test('un numero enregistre : l indicatif lu, la longueur comparee', () {
      expect(longueurEnregistreeRefusee('+221700000000'), isNull);
      expect(longueurEnregistreeRefusee('+2217000000000'), (
        indicatif: '221',
        chiffres: 10,
        attendue: (min: 9, max: 9),
      ));
      expect(longueurEnregistreeRefusee('+33600000000'), isNull);
      expect(longueurEnregistreeRefusee('+3360000000'), isNotNull);
      expect(longueurEnregistreeRefusee('+12025550000'), isNull);
      expect(longueurEnregistreeRefusee('+120255500001')?.indicatif, '1');
      expect(longueurEnregistreeRefusee('pas un numero'), isNull);
    });

    test(
      'le pays de l indicatif : son nom, ou l indicatif s il est partage',
      () {
        LocaleSettings.setLocaleSync(AppLocale.fr);
        expect(paysDeLIndicatif('221'), 'Sénégal');
        expect(paysDeLIndicatif('1'), indicatifAffiche('1'));
      },
    );

    test('la phrase vraie, en francais', () {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      expect(
        phraseLongueurRefusee((
          chiffres: 10,
          attendue: (min: 9, max: 9),
        ), pays: 'Sénégal'),
        'Ce numéro a 10 chiffres\u00a0; un numéro de ce pays (Sénégal) en a '
        '9.',
      );
      expect(
        phraseLongueurRefusee((
          chiffres: 11,
          attendue: (min: 8, max: 10),
        ), pays: 'Égypte'),
        'Ce numéro a 11 chiffres\u00a0; un numéro de ce pays (Égypte) en a '
        'de 8 à 10.',
      );
    });
  });

  group('PE-B8 : chercher un pays pour l indicatif', () {
    setUp(() => LocaleSettings.setLocale(AppLocale.fr));
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    List<String> codes(String saisie) => <String>[
      for (final PaysIso p in chercherPaysTelephone(saisie)) p.code,
    ];

    test('sans saisie : tous les pays, Kosovo compris', () {
      expect(codes(''), hasLength(paysAvecIndicatif.length));
      expect(codes(''), contains('XK'));
    });

    test('en arabe sans article : « جزائر » trouve l Algerie', () {
      expect(codes('جزائر'), contains('DZ'));
      expect(codes('مغرب'), contains('MA'));
      expect(codes('سعودية'), contains('SA'));
    });

    test('le nom anglais, quelle que soit la langue de l ecran', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      expect(codes('Morocco'), contains('MA'));
      expect(codes('Saudi'), contains('SA'));
      expect(codes('Ivory'), contains('CI'));
    });

    test('les autres noms courants : Angleterre, USA, بريطانيا, Kinshasa', () {
      expect(codes('Angleterre'), contains('GB'));
      expect(codes('usa'), contains('US'));
      expect(codes('بريطانيا'), contains('GB'));
      expect(codes('Kinshasa'), contains('CD'));
      expect(codes('Kosovo'), <String>['XK']);
    });

    test('un mot au milieu du nom : « congo » trouve les deux Congo', () {
      expect(codes('congo'), containsAll(<String>['CG', 'CD']));
    });

    test('par l indicatif, avec ou sans « + »', () {
      expect(codes('212'), contains('MA'));
      expect(codes('+212'), contains('MA'));
      expect(codes('383'), <String>['XK']);
    });

    test(
      'un bout de mot ne trouve rien : « ma » ne trouve pas l Allemagne',
      () {
        expect(codes('ma'), isNot(contains('DE')));
        expect(codes('arabie saoudite'), contains('SA'));
      },
    );

    test('ce qui commence par la saisie passe d abord', () {
      expect(codes('ma').indexOf('MA'), lessThan(codes('ma').indexOf('SM')));
    });
  });
}
