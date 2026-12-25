// Demander un remboursement : ce que le serveur rend se decode sans rien
// calculer ni deviner. Les reponses de reference
// (`test/fixtures/remboursement/serveur.json`) sont celles des vraies fonctions
// de la migration 20261226390400, sur une base rejouee et des foyers fictifs.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/demandes_remboursement_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

Map<String, dynamic> _serveur() => jsonDecode(
  File('test/fixtures/remboursement/serveur.json').readAsStringSync(),
) as Map<String, dynamic>;

PrevisionRemboursement _prevoir(String cle) => previsionRemboursementJson(
  (_serveur()['prevoir'] as Map<String, dynamic>)[cle],
);

CasRemboursement _cas(PrevisionRemboursement p, RaisonRemboursement r) =>
    p.cas.singleWhere((CasRemboursement c) => c.raison == r);

PostgrestException _refus(String code, [String? detail]) =>
    PostgrestException(message: 'refuse', code: code, details: detail);

void main() {
  group('Ce que le contrat prevoit', () {
    test('dans les 14 jours : la somme, la classe, et chaque refus', () {
      final PrevisionRemboursement p = _prevoir('dans_delai');
      expect(p.dansDelai, isTrue);
      expect(p.enClasse, isTrue);
      expect(p.parCarte, isTrue);
      expect(p.paye, const Montant(5500, 'USD'));
      expect(p.reste, const Montant(5500, 'USD'));
      expect(p.peutDemander, isTrue);

      final CasRemboursement annuler = _cas(
        p,
        RaisonRemboursement.retractation,
      );
      expect(annuler.possible, isTrue);
      expect(annuler.montant, const Montant(4654, 'USD'));
      expect(annuler.seancesSuivies, 2);
      expect(annuler.classe, EffetClasse.sort);
      expect(annuler.motRequis, isFalse);

      expect(
        <RaisonRemboursement, CauseImpossible?>{
          for (final CasRemboursement c in p.impossibles) c.raison: c.cause,
        },
        <RaisonRemboursement, CauseImpossible>{
          RaisonRemboursement.pasCommence: CauseImpossible.coursCommences,
          RaisonRemboursement.enDouble: CauseImpossible.unSeulPaiement,
          RaisonRemboursement.mauvaiseSomme: CauseImpossible.sommeConforme,
          RaisonRemboursement.arret: CauseImpossible.moisCommence,
        },
      );
      expect(p.jamais, JamaisRembourse.values);
    });

    test('« autre » n\'annonce aucune somme et demande un mot', () {
      final CasRemboursement autre = _cas(
        _prevoir('dans_delai'),
        RaisonRemboursement.autre,
      );
      expect(autre.possible, isTrue);
      expect(autre.montant, isNull);
      expect(autre.motRequis, isTrue);
      expect(autre.classe, EffetClasse.choisir);
      expect(autre.issues, isNull, reason: 'reserve a la direction');
    });

    test('un arret porte la date du dernier cours', () {
      final CasRemboursement arret = _cas(
        _prevoir('arret'),
        RaisonRemboursement.arret,
      );
      expect(arret.possible, isTrue);
      expect(arret.classe, EffetClasse.finDuMois);
      expect(arret.finLe, DateTime(2026, 12, 31));
    });

    test('paye le 24 decembre, le delai va jusqu\'au 7 janvier', () {
      final PrevisionRemboursement p = _prevoir('dans_delai');
      expect(p.payeLe.toUtc().day, 24);
      expect(
        p.finDelai!.toUtc(),
        DateTime.utc(2027, 1, 8),
        reason: 'le serveur rend le minuit qui suit, exclu',
      );
      expect(
        dernierJourDuDelai(p.finDelai!, (DateTime i) => i.toUtc()),
        DateTime(2027, 1, 7),
      );
    });

    test('le dernier jour est entier dans chaque fuseau', () {
      DateTime dernier(DateTime fin, int heures) => dernierJourDuDelai(
        fin,
        (DateTime i) => i.toUtc().add(Duration(hours: heures)),
      );
      // Minuit a Montreal (UTC-5) : le 7 s'y termine a cet instant.
      expect(dernier(DateTime.utc(2027, 1, 8, 5), -5), DateTime(2027, 1, 7));
      // Minuit UTC, lu a La Mecque : 3 h du matin le 8.
      expect(dernier(DateTime.utc(2027, 1, 8), 3), DateTime(2027, 1, 7));
      // Un premier du mois.
      expect(dernier(DateTime.utc(2027, 3), 0), DateTime(2027, 2, 28));
    });

    test('une demande ouverte de la famille ferme le bouton', () {
      final PrevisionRemboursement p = _prevoir('demandee');
      expect(p.demande!.etape, EtapeRemboursement.demandee);
      expect(p.demande!.raison, RaisonRemboursement.autre);
      expect(p.demandeOuverteId, p.demande!.id);
      expect(p.peutDemander, isFalse);
    });

    test('un depart ecrit par le serveur ne le ferme pas', () {
      final Map<String, dynamic> brut =
          (_serveur()['prevoir'] as Map<String, dynamic>)['demandee']
              as Map<String, dynamic>;
      final Map<String, dynamic> demande =
          brut['demande'] as Map<String, dynamic>;
      demande['raison'] = 'depart';
      demande['classe'] = null;
      demande['mot'] = null;
      final PrevisionRemboursement p = previsionRemboursementJson(brut);
      expect(p.demande!.parLaFamille, isFalse);
      expect(p.peutDemander, isTrue);
    });

    test('la direction lit les deux issues, et la demande qui attend', () {
      final PrevisionRemboursement p = _prevoir('direction');
      final IssuesRemboursement i = _cas(p, RaisonRemboursement.autre).issues!;
      expect(i.sort, const Montant(4654, 'USD'));
      expect(i.reste, const Montant(4654, 'USD'));
      expect(i.geste, const Montant(4654, 'USD'));
      expect(i.aVenir, isNull);
      expect(p.demandeOuverteId, isNull);

      final PrevisionRemboursement attend = _prevoir('direction_demandee');
      expect(attend.demande, isNull, reason: 'pas la forme de la famille');
      expect(attend.demandeOuverteId, isNotNull);
    });

    test('l\'academie arrete : des faits, aucune somme conseillee', () {
      final CasRemboursement c = _cas(
        _prevoir('direction'),
        RaisonRemboursement.academieArrete,
      );
      expect(c.possible, isTrue);
      expect(c.aSaisir, isTrue);
      expect(c.montant, isNull);
      expect(c.issues, isNull);
      expect(c.classe, EffetClasse.choisir);
      expect(c.motRequis, isFalse);
      expect(c.faits!.seancesSuivies, 2);
      expect(c.faits!.seancesManquees, 0);
      expect(c.faits!.seancesRestantes, 1);
      expect(c.faits!.moisAVenir, const Montant(0, 'USD'));
      expect(
        _cas(
          _prevoir('direction_mois_a_venir'),
          RaisonRemboursement.academieArrete,
        ).faits!.moisAVenir,
        const Montant(3500, 'USD'),
      );
      // Les autres raisons gardent la somme du contrat.
      for (final CasRemboursement autre in _prevoir('direction').cas) {
        if (autre.raison == RaisonRemboursement.academieArrete) continue;
        expect(autre.aSaisir, isFalse, reason: autre.raison.code);
        expect(autre.faits, isNull, reason: autre.raison.code);
      }
    });

    test('le credit de parrainage : lu par la direction seule, a part', () {
      for (final CasRemboursement c in _prevoir('direction_credit').cas) {
        expect(c.creditParrainage, const Montant(2000, 'USD'));
      }
      for (final String cas in <String>['direction', 'dans_delai']) {
        for (final CasRemboursement c in _prevoir(cas).cas) {
          expect(c.creditParrainage, isNull, reason: cas);
        }
      }
    });

    test(
      'un paiement conteste : aucune raison possible, et la cause le dit',
      () {
        for (final String cas in <String>['contestee', 'direction_contestee']) {
          final PrevisionRemboursement p = _prevoir(cas);
          expect(p.contestee, isTrue, reason: cas);
          expect(p.possibles, isEmpty, reason: cas);
          expect(p.peutDemander, isFalse, reason: cas);
          expect(
            p.impossibles.map((CasRemboursement c) => c.cause).toSet(),
            <CauseImpossible>{CauseImpossible.contestationOuverte},
            reason: cas,
          );
        }
        expect(_prevoir('dans_delai').contestee, isFalse);
      },
    );

    test('un code inconnu n\'est pas montre ; une cause inconnue reste sans '
        'bouton', () {
      final Map<String, dynamic> brut =
          (_serveur()['prevoir'] as Map<String, dynamic>)['dans_delai']
              as Map<String, dynamic>;
      final List<dynamic> raisons = brut['raisons'] as List<dynamic>;
      (raisons[0] as Map<String, dynamic>)['code'] = 'nouvelle_raison';
      (raisons[1] as Map<String, dynamic>)['cause'] = 'nouvelle_cause';
      final PrevisionRemboursement p = previsionRemboursementJson(brut);
      expect(p.cas, hasLength(5));
      expect(p.impossibles.first.cause, CauseImpossible.inconnue);
    });
  });

  group('Les demandes', () {
    test('chaque etape se decode, avec ses seules dates notees', () {
      final List<DemandeRemboursement> l = <DemandeRemboursement>[
        for (final Object? d in _serveur()['demandes'] as List<dynamic>)
          demandeRemboursementJson(d),
      ];
      expect(
        l.map((DemandeRemboursement d) => d.etape).toSet(),
        EtapeRemboursement.values.toSet()..remove(EtapeRemboursement.retiree),
      );
      for (final DemandeRemboursement d in l) {
        expect(
          d.envoyeLe != null,
          d.etape == EtapeRemboursement.envoyee,
          reason: d.etape.name,
        );
        expect(
          d.rembourseLe != null,
          d.etape == EtapeRemboursement.remboursee,
          reason: d.etape.name,
        );
        expect(
          d.echecLe != null,
          d.etape == EtapeRemboursement.echec,
          reason: d.etape.name,
        );
        expect(
          d.motif != null,
          d.etape == EtapeRemboursement.refusee,
          reason: d.etape.name,
        );
      }
    });

    test('des dates absentes restent absentes, sans erreur', () {
      final Map<String, dynamic> brut =
          (_serveur()['demandes'] as List<dynamic>)[4] as Map<String, dynamic>
            ..remove('envoyeLe')
            ..remove('rembourseLe')
            ..remove('echecLe');
      final DemandeRemboursement d = demandeRemboursementJson(brut);
      expect(d.etape, EtapeRemboursement.envoyee);
      expect(d.envoyeLe, isNull);
    });
  });

  group('Les appels', () {
    test('la demande part avec sa cle, une fois', () async {
      final List<(String, Map<String, dynamic>?)> appels =
          <(String, Map<String, dynamic>?)>[];
      final DemandesRemboursementSupabase port =
          DemandesRemboursementSupabase.avecAppel((
            String f,
            Map<String, dynamic>? p,
          ) async {
            appels.add((f, p));
            return (_serveur()['demandes'] as List<dynamic>)[1];
          });
      final DemandeRemboursement d = await port.demander(
        paiementId: '42',
        raison: RaisonRemboursement.retractation,
        cle: 'cle-1',
      );
      expect(d.etape, EtapeRemboursement.demandee);
      expect(appels, hasLength(1));
      expect(appels.single.$1, 'remboursement_demander');
      expect(appels.single.$2, <String, dynamic>{
        'p_paiement': 42,
        'p_raison': 'retractation',
        'p_mot': null,
        'p_cle': 'cle-1',
      });
    });

    test('les fonctions absentes de la base se disent indisponibles', () async {
      final DemandesRemboursementSupabase port =
          DemandesRemboursementSupabase.avecAppel(
            (_, _) => throw _refus('PGRST202'),
          );
      await expectLater(
        port.mesDemandes(),
        throwsA(isA<CapaciteIndisponible>()),
      );
      await expectLater(
        port.prevoir('1'),
        throwsA(isA<CapaciteIndisponible>()),
      );
    });

    test('chaque refus du serveur garde son motif et son detail', () async {
      Future<RefusRemboursement> refus(String code, [String? detail]) async {
        try {
          await DemandesRemboursementSupabase.avecAppel(
            (_, _) => throw _refus(code, detail),
          ).prevoir('1');
        } on RefusRemboursement catch (e) {
          return e;
        }
        fail('aucun refus pour $code');
      }

      for (final MotifRefusRemboursement m in MotifRefusRemboursement.values) {
        if (m == MotifRefusRemboursement.autre) continue;
        expect((await refus(m.code)).motif, m);
      }
      // Un refus que cette version ne connait pas reste un refus : la base n'a
      // rien enregistre.
      for (final String code in <String>['57014', 'XX000', 'RB099', '23505']) {
        expect((await refus(code)).motif, MotifRefusRemboursement.autre);
      }
      expect(
        (await refus('RB002', 'mois_commence')).cause,
        CauseImpossible.moisCommence,
      );
      expect((await refus('RB006', '4654')).mineur, 4654);
      expect((await refus('RB007', '5500')).mineur, 5500);
      expect((await refus('RB014', '5500')).mineur, 5500);
      expect((await refus('RB010', 'un-id')).mineur, isNull);
      expect((await refus('RB013', 'un-id')).mineur, isNull);
      // Le remboursement deja accorde, pour le montrer.
      expect((await refus('RB013', 'un-id')).demandeId, 'un-id');
      expect((await refus('RB013')).demandeId, isNull);
      expect((await refus('RB010', 'un-id')).demandeId, isNull);
      expect(
        (await refus('RB002', 'contestation_ouverte')).cause,
        CauseImpossible.contestationOuverte,
      );
    });

    test('sans reponse de la base, ce n\'est pas un refus : personne ne sait '
        'si le geste est enregistre', () async {
      for (final String code in <String>['504', '502', '08006', '57P01']) {
        await expectLater(
          DemandesRemboursementSupabase.avecAppel((_, _) => throw _refus(code))
              .mesDemandes(),
          throwsA(isA<PostgrestException>()),
          reason: code,
        );
      }
    });
  });
}
