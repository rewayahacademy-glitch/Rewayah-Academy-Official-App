// L'adaptateur des validations de la direction. Les JSON de reference sont ceux
// que rendent reellement `finance_validations_lister`,
// `finance_validation_decider` et `finance_validation_journal` sur une base
// rejouee (migration 20261018090000, fixtures de
// `scenarios_fac_d_validation_paiements.sql`) : decodage strict, parametres
// envoyes, refus de decision et fonction absente.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/paiements_saisis_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/capacites/port_validations_finance.dart';
import 'package:rewayah_academy/core/capacites/port_versement_ordres.dart';
import 'package:rewayah_academy/core/capacites/validations_finance_supabase.dart';
import 'package:rewayah_academy/core/comptable/modeles_comptable.dart';
import 'package:rewayah_academy/core/comptable/statuts_comptable.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/admin_finance/a_valider/support_remboursement_direction.dart';
import '../../support/versements/reponses_serveur.dart';

/// Une demande en attente, lue par la comptable qui l'a faite.
const String _enAttenteServeur =
    '{"id": "8427efc8-ffb8-49ff-bc1e-f98087319628", "date": '
    '"2026-10-18T03:19:59.958581+00:00", "etat": "en_attente", "motif": '
    'null, "objet": "Yasmine F1 (FD-ELV-0001)", "nature": "paiement_recu", '
    '"raison": "paiement_hors_application", "actions": [], "montant": '
    '{"devise": "USD", "mineur": 5000}, "objetId": '
    '"fd000000-0000-4000-8000-0000000000e1", "blocages": {"approuver": '
    '"auto_paiement"}, "decideur": null, "demandeur": "Compta FD", '
    '"reference": "VIR-1", "dateDecision": null}';

/// La meme demande, lue par la direction.
const String _aDeciderServeur =
    '{"id": "8427efc8-ffb8-49ff-bc1e-f98087319628", "date": '
    '"2026-10-18T03:19:59.958581+00:00", "etat": "en_attente", "motif": '
    'null, "objet": "Yasmine F1 (FD-ELV-0001)", "nature": "paiement_recu", '
    '"raison": "paiement_hors_application", "actions": ["approuver"], '
    '"montant": {"devise": "USD", "mineur": 5000}, "objetId": '
    '"fd000000-0000-4000-8000-0000000000e1", "blocages": {}, "decideur": '
    'null, "demandeur": "Compta FD", "reference": "VIR-1", "dateDecision": '
    'null}';

/// Une demande refusee, avec son motif.
const String _refuseeServeur =
    '{"id": "b11b24f0-ba4d-413e-8354-999232e91331", "date": '
    '"2026-10-18T03:19:59.979216+00:00", "etat": "refusee", "motif": '
    '"Montant a verifier a la source", "objet": "Bilal F1 (FD-ELV-0002)", '
    '"nature": "paiement_recu", "raison": "paiement_hors_application", '
    '"actions": [], "montant": {"devise": "USD", "mineur": 5000}, '
    '"objetId": "fd000000-0000-4000-8000-0000000000e2", "blocages": {}, '
    '"decideur": "Direction FD", "demandeur": "Compta FD", "reference": '
    'null, "dateDecision": "2026-10-18T03:20:00.013635+00:00"}';

/// La decision de valider.
const String _valideeServeur =
    '{"id": "8427efc8-ffb8-49ff-bc1e-f98087319628", "date": '
    '"2026-10-18T03:19:59.958581+00:00", "etat": "validee", "motif": null, '
    '"objet": "Yasmine F1 (FD-ELV-0001)", "nature": "paiement_recu", '
    '"raison": "paiement_hors_application", "actions": [], "montant": '
    '{"devise": "USD", "mineur": 5000}, "objetId": '
    '"fd000000-0000-4000-8000-0000000000e1", "blocages": {}, "decideur": '
    '"Direction FD", "demandeur": "Compta FD", "reference": "VIR-1", '
    '"dateDecision": "2026-10-18T03:20:00.028591+00:00"}';

const String _journalServeur =
    '[{"id": "8427efc8-ffb8-49ff-bc1e-f98087319628:demande", "date": '
    '"2026-10-18T03:19:59.958581+00:00", "action": "demandee", "montant": '
    '{"devise": "USD", "mineur": 5000}, "reference": "VIR-1", "initiateur": '
    '"Compta FD"}, {"id": "8427efc8-ffb8-49ff-bc1e-f98087319628:decision", '
    '"date": "2026-10-18T03:20:00.028591+00:00", "action": "validee", '
    '"montant": null, "reference": null, "initiateur": "Direction FD"}]';

/// La saisie de la comptabilite : une demande, rien de credite.
const String _soumisServeur =
    '{"etat": "validation_demandee", "motif": null, "finance": {"age": null, '
    '"etat": "essai", "solde": {"devise": "USD", "mineur": 0}, "classe": '
    '"An-Nour FD", "manque": null, "prenom": "Yasmine", "periode": null, '
    '"profilId": "fd000000-0000-4000-8000-0000000000e1", "cleAccent": '
    '"fd000000-0000-4000-8000-0000000000e1", "cleAvatar": null, '
    '"estAdulte": false, "mensualite": {"devise": "USD", "mineur": 0}, '
    '"prochainDebit": null, "essaisUtilises": 0, "finConservation": null, '
    '"lignesMensualite": []}, "nouveau": true, "validation": '
    '"8427efc8-ffb8-49ff-bc1e-f98087319628"}';

ValidationsFinanceSupabase _port(Object? reponse) =>
    ValidationsFinanceSupabase.avecAppel(
      (String _, Map<String, dynamic>? _) async => reponse,
    );

void main() {
  test(
    'FN-109 : une ligne de paie (id compose) ne part jamais en p_objet',
    () async {
      final List<String> appels = <String>[];
      final ValidationsFinanceSupabase port =
          ValidationsFinanceSupabase.avecAppel((
            String f,
            Map<String, dynamic>? p,
          ) async {
            appels.add(f);
            // Le serveur refuserait : p_objet est un uuid (22P02).
            throw const FormatException('invalid input syntax for type uuid');
          });
      final List<DemandeValidation> liste = await port.demandes(
        const FiltreDemandesValidation(
          objetId: 'fd000000-0000-4000-8000-0000000000a1_2026-10-01',
        ),
      );
      expect(liste, isEmpty);
      expect(appels, isEmpty);
    },
  );

  test('lister : les parametres du filtre, la demande decodee', () async {
    final List<(String, Map<String, dynamic>?)> appels =
        <(String, Map<String, dynamic>?)>[];
    final ValidationsFinanceSupabase port =
        ValidationsFinanceSupabase.avecAppel((
          String f,
          Map<String, dynamic>? p,
        ) async {
          appels.add((f, p));
          return jsonDecode('[$_enAttenteServeur, $_refuseeServeur]');
        });
    final List<DemandeValidation> liste = await port.demandes(
      const FiltreDemandesValidation(
        etat: EtatDemandeValidation.enAttente,
        nature: NatureDemandeValidation.paiementRecu,
        objetId: 'fd000000-0000-4000-8000-0000000000e1',
      ),
    );
    expect(appels.single.$1, 'finance_validations_lister');
    expect(appels.single.$2, <String, dynamic>{
      'p_etat': 'en_attente',
      'p_nature': 'paiement_recu',
      'p_objet': 'fd000000-0000-4000-8000-0000000000e1',
    });
    expect(liste, hasLength(2));
    final DemandeValidation d = liste.first;
    expect(d.id, '8427efc8-ffb8-49ff-bc1e-f98087319628');
    expect(d.nature, NatureDemandeValidation.paiementRecu);
    expect(d.etat, EtatDemandeValidation.enAttente);
    expect(d.objet, 'Yasmine F1 (FD-ELV-0001)');
    expect(d.objetId, 'fd000000-0000-4000-8000-0000000000e1');
    expect(d.demandeur, 'Compta FD');
    expect(d.montant, const Montant(5000, 'USD'));
    expect(d.raison, RaisonBlocage.paiementHorsApplication);
    expect(d.precision, t.comptable.validation.reference(reference: 'VIR-1'));
    expect(d.decideur, isNull);
    expect(d.dateDecision, isNull);
    // Sa propre demande : elle ne la decide pas, la source le dit.
    expect(d.permissions.permet(ActionFinance.approuver), isFalse);
    expect(
      d.permissions.raisonDe(ActionFinance.approuver),
      RaisonBlocage.autoPaiement,
    );
    final DemandeValidation r = liste.last;
    expect(r.etat, EtatDemandeValidation.refusee);
    expect(r.motifDecision, 'Montant a verifier a la source');
    expect(r.decideur, 'Direction FD');
    expect(r.dateDecision, isNotNull);
    expect(r.precision, isNull);
  });

  test('lister sans filtre : aucun parametre impose', () async {
    Map<String, dynamic>? envoye;
    final ValidationsFinanceSupabase port =
        ValidationsFinanceSupabase.avecAppel((
          String _,
          Map<String, dynamic>? p,
        ) async {
          envoye = p;
          return jsonDecode('[$_aDeciderServeur]');
        });
    final List<DemandeValidation> liste = await port.demandes(
      FiltreDemandesValidation.tout,
    );
    expect(envoye, <String, dynamic>{
      'p_etat': null,
      'p_nature': null,
      'p_objet': null,
    });
    expect(liste.single.permissions.permet(ActionFinance.approuver), isTrue);
  });

  test('une nature inconnue de cette version reste a la source', () async {
    final List<DemandeValidation> liste = await _port(
      jsonDecode(
        '[${_aDeciderServeur.replaceAll('paiement_recu', 'autre_nature')}]',
      ),
    ).demandes(FiltreDemandesValidation.tout);
    expect(liste, isEmpty);
  });

  test('un versement a valider arrive avec son ordre', () async {
    Map<String, dynamic>? envoye;
    final ValidationsFinanceSupabase port =
        ValidationsFinanceSupabase.avecAppel((
          String _,
          Map<String, dynamic>? p,
        ) async {
          envoye = p;
          return reponsesVersements['a valider'];
        });
    final DemandeValidation d = (await port.demandes(
      const FiltreDemandesValidation(nature: NatureDemandeValidation.versement),
    )).single;
    expect(envoye?['p_nature'], 'versement');
    expect(d.nature, NatureDemandeValidation.versement);
    expect(d.raison, RaisonBlocage.validationRequise);
    expect(d.demandeur, 'Karima Essai');
    expect(d.permissions.permet(ActionFinance.approuver), isTrue);
    // L'ordre dit deja le mois et la voie : la reference ferait doublon.
    expect(d.precision, isNull);
    final OrdreVersement? o = d.versement;
    expect(o?.nom, 'Fatou Essai');
    expect(o?.mois, DateTime(2026, 10));
    expect(o?.voie, VoieVersement.verto);
    expect(o?.montant, const Montant(12000, 'USD'));
    expect(o?.numeroMasque, '••••1234');
  });

  test('un versement annule ne se valide plus : il sort de la liste', () async {
    final List<DemandeValidation> liste = await _port(
      reponsesVersements['toutes les demandes'],
    ).demandes(FiltreDemandesValidation.tout);
    expect(
      liste.map((DemandeValidation d) => d.etat),
      <EtatDemandeValidation>[
        EtatDemandeValidation.enAttente,
        EtatDemandeValidation.refusee,
        EtatDemandeValidation.validee,
      ],
    );
  });

  for (final (String message, String code, String cle)
      in <(String, String, String)>[
        ('versement_plafond_jour', '22023', 'versement_plafond_jour'),
        (
          'validation reservee a une session en double verification',
          '42501',
          RefusVersement.doubleVerification,
        ),
      ]) {
    test('valider un versement, refuse par le serveur : $cle', () async {
      final ValidationsFinanceSupabase port =
          ValidationsFinanceSupabase.avecAppel(
            (String _, Map<String, dynamic>? _) async =>
                throw PostgrestException(message: message, code: code),
          );
      await expectLater(
        port.decider(
          demandeId: 'd',
          decision: DecisionValidation.valider,
          cleIdempotence: 'c',
        ),
        throwsA(
          isA<RefusVersement>().having((RefusVersement r) => r.cle, 'cle', cle),
        ),
      );
    });
  }

  test('decider : les parametres exacts, la demande rendue', () async {
    Map<String, dynamic>? envoye;
    final ValidationsFinanceSupabase port =
        ValidationsFinanceSupabase.avecAppel((
          String f,
          Map<String, dynamic>? p,
        ) async {
          expect(f, 'finance_validation_decider');
          envoye = p;
          return jsonDecode(_valideeServeur);
        });
    final DemandeValidation d = await port.decider(
      demandeId: '8427efc8-ffb8-49ff-bc1e-f98087319628',
      decision: DecisionValidation.valider,
      cleIdempotence: 'fd000000-0000-4000-8000-00000000e001',
    );
    expect(envoye, <String, dynamic>{
      'p_demande': '8427efc8-ffb8-49ff-bc1e-f98087319628',
      'p_decision': 'valider',
      'p_motif': null,
      'p_cle': 'fd000000-0000-4000-8000-00000000e001',
    });
    expect(d.etat, EtatDemandeValidation.validee);
    expect(d.decideur, 'Direction FD');
  });

  for (final (String code, MotifRefusDecision motif)
      in <(String, MotifRefusDecision)>[
        ('RV001', MotifRefusDecision.demandeurNePeutPasValider),
        ('RV002', MotifRefusDecision.motifObligatoire),
        ('RV003', MotifRefusDecision.dejaDecidee),
      ]) {
    test('refus $code : RefusDecision(${motif.name})', () async {
      final ValidationsFinanceSupabase port =
          ValidationsFinanceSupabase.avecAppel(
            (String _, Map<String, dynamic>? _) async =>
                throw PostgrestException(message: 'refus', code: code),
          );
      await expectLater(
        port.decider(
          demandeId: 'd',
          decision: DecisionValidation.refuser,
          cleIdempotence: 'c',
          motif: 'm',
        ),
        throwsA(
          isA<RefusDecision>().having(
            (RefusDecision r) => r.motif,
            'motif',
            motif,
          ),
        ),
      );
    });
  }

  test('une autre erreur de decision remonte : issue inconnue', () async {
    final ValidationsFinanceSupabase port =
        ValidationsFinanceSupabase.avecAppel(
          (String _, Map<String, dynamic>? _) async =>
              throw const PostgrestException(message: 'droits', code: '42501'),
        );
    await expectLater(
      port.decider(
        demandeId: 'd',
        decision: DecisionValidation.valider,
        cleIdempotence: 'c',
      ),
      throwsA(isA<PostgrestException>()),
    );
  });

  test('journal : la demande puis la decision, en phrases', () async {
    final List<EntreeJournal> journal = await _port(jsonDecode(_journalServeur))
        .journal('8427efc8-ffb8-49ff-bc1e-f98087319628');
    final v = t.comptable.validation.journal;
    expect(journal, hasLength(2));
    expect(journal.first.objet, v.demandee);
    expect(journal.first.initiateur, 'Compta FD');
    expect(journal.first.montant, const Montant(5000, 'USD'));
    expect(journal.first.reference, 'VIR-1');
    expect(journal.last.objet, v.validee);
    expect(journal.last.initiateur, 'Direction FD');
    expect(journal.last.montant, isNull);
  });

  test('fonction absente : capacite indisponible', () async {
    final ValidationsFinanceSupabase port =
        ValidationsFinanceSupabase.avecAppel(
          (String _, Map<String, dynamic>? _) async =>
              throw const PostgrestException(
                message: 'absente',
                code: 'PGRST202',
              ),
        );
    await expectLater(
      port.demandes(FiltreDemandesValidation.tout),
      throwsA(isA<CapaciteIndisponible>()),
    );
  });

  test('forme inattendue : FormatException, jamais une valeur inventee', () {
    expect(
      () => demandeValidationJson(
        jsonDecode(_aDeciderServeur.replaceAll('"en_attente"', '"autre"')),
      ),
      throwsFormatException,
    );
  });

  group('les demandes de remboursement', () {
    test('la nature part au serveur ; une demande retiree par ses auteurs ne '
        's’affiche pas', () async {
      final List<Map<String, dynamic>?> recus = <Map<String, dynamic>?>[];
      final List<DemandeValidation> lues =
          await ValidationsFinanceSupabase.avecAppel((
            String _,
            Map<String, dynamic>? p,
          ) async {
            recus.add(p);
            return demandesDirection();
          }).demandes(
            const FiltreDemandesValidation(
              nature: NatureDemandeValidation.remboursement,
            ),
          );
      expect(recus.single, <String, dynamic>{
        'p_etat': null,
        'p_nature': 'remboursement',
        'p_objet': null,
      });
      expect(demandesDirection(), hasLength(9));
      expect(lues, hasLength(8));
      expect(
        lues.map((DemandeValidation d) => d.remboursement!.etape),
        <EtapeRemboursement>[
          EtapeRemboursement.demandee,
          EtapeRemboursement.demandee,
          EtapeRemboursement.demandee,
          EtapeRemboursement.refusee,
          EtapeRemboursement.acceptee,
          EtapeRemboursement.echec,
          EtapeRemboursement.remboursee,
          EtapeRemboursement.remboursee,
        ],
      );
      expect(
        lues.map((DemandeValidation d) => d.remboursement!.raison),
        <RaisonRemboursement>[
          RaisonRemboursement.autre,
          RaisonRemboursement.autre,
          RaisonRemboursement.retractation,
          RaisonRemboursement.autre,
          RaisonRemboursement.arret,
          RaisonRemboursement.academieArrete,
          RaisonRemboursement.autre,
          RaisonRemboursement.depart,
        ],
      );
    });

    test('ce que la direction peut faire vient du serveur', () {
      final DemandeValidation libre = demandeValidationJson(
        demandeDirection(autreSansSomme),
      );
      expect(libre.remboursement!.peutAccepter, isTrue);
      expect(libre.remboursement!.peutRefuser, isTrue);
      expect(libre.permissions.actions, contains(ActionFinance.approuver));
      final DemandeValidation due = demandeValidationJson(
        demandeDirection(annulation),
      );
      expect(due.remboursement!.peutAccepter, isTrue);
      expect(due.remboursement!.peutRefuser, isFalse);
      expect(due.remboursement!.refusPossible, isFalse);
      final DemandeValidation mienne = demandeValidationJson(
        demandeDirection(
          annulation,
          champs: <String, dynamic>{
            'actions': <String>[],
            'blocages': <String, dynamic>{'accepter': 'auto_paiement'},
          },
        ),
      );
      expect(mienne.remboursement!.peutAccepter, isFalse);
      expect(
        mienne.permissions.blocages[ActionFinance.approuver],
        RaisonBlocage.autoPaiement,
      );
    });

    test('une raison ou un effet inconnus se lisent, sans se decider ; une '
        'etape inconnue n’est jamais inventee', () {
      for (final Map<String, dynamic> d in <Map<String, dynamic>>[
        demandeDirection(
          annulation,
          champs: <String, dynamic>{'raison': 'raison_a_venir'},
        ),
        demandeDirection(
          annulation,
          remboursement: <String, dynamic>{'classe': 'effet_a_venir'},
        ),
      ]) {
        final RemboursementAValider r = demandeValidationJson(d).remboursement!;
        expect(r.peutAccepter, isFalse);
        expect(r.conseille.mineur, 5500);
      }
      expect(
        () => demandeValidationJson(
          demandeDirection(
            annulation,
            remboursement: <String, dynamic>{'etape': 'etape_a_venir'},
          ),
        ),
        throwsFormatException,
      );
    });

    test('une demande a renvoyer, ou a relancer, attend encore la direction', () {
      RemboursementAValider lu(Map<String, dynamic> d) =>
          demandeValidationJson(d).remboursement!;
      expect(lu(demandeDirection(arretAEnvoyer)).attendEnvoi, isTrue);
      final RemboursementAValider echec = lu(demandeDirection(echecBanque));
      expect(echec.aEnvoyer, isFalse);
      expect(echec.aRelancer, isTrue);
      expect(echec.attendEnvoi, isTrue);
      // Un paiement note a la main ne se renvoie pas, une somme deja rendue non
      // plus.
      expect(
        lu(
          demandeDirection(
            echecBanque,
            remboursement: <String, dynamic>{'reste': somme(0)},
          ),
        ).attendEnvoi,
        isFalse,
      );
      expect(lu(demandeDirection(departRembourse)).attendEnvoi, isFalse);
    });

    test(
      'un envoi reste sans reponse, un depart a enregistrer, un credit : lus '
      'tels quels, et absents partout ailleurs',
      () {
        RemboursementAValider lu(Map<String, dynamic> d) =>
            demandeValidationJson(d).remboursement!;
        final RemboursementAValider doute = lu(demandeCas('incertain'));
        expect(
          doute.incertainLe!.toUtc(),
          DateTime.utc(2026, 12, 24, 0, 43, 25, 275, 405),
        );
        expect(doute.etape, EtapeRemboursement.acceptee);
        expect(doute.attendEnvoi, isTrue);
        expect(doute.envoiId, isNotNull);
        expect(lu(demandeCas('depart_loin')).departAEnregistrer, isTrue);
        expect(
          lu(demandeCas('credit')).creditParrainage,
          const Montant(2000, 'USD'),
        );
        for (int i = 0; i < demandesDirection().length; i++) {
          final Map<String, dynamic> d = demandeDirection(i);
          // Une demande retiree ne s'affiche pas.
          if (d['etat'] == 'annulee') continue;
          // Une base d'avant ne connait aucun de ces champs.
          final Map<String, dynamic> avant = demandeDirection(i);
          (avant['remboursement'] as Map<String, dynamic>).removeWhere(
            (String cle, _) => <String>[
              'aSaisir',
              'creditParrainage',
              'incertainLe',
              'departAEnregistrer',
            ].contains(cle),
          );
          for (final Map<String, dynamic> une in <Map<String, dynamic>>[
            d,
            avant,
          ]) {
            expect(lu(une).incertainLe, isNull);
            expect(lu(une).creditParrainage, isNull);
            expect(lu(une).departAEnregistrer, isFalse);
          }
          expect(lu(avant).aSaisir, isFalse);
        }
      },
    );

    test('l’academie arrete : la somme arretee se lit, jamais une somme '
        'conseillee', () {
      final DemandeValidation d = demandeValidationJson(
        demandeCas('academie_arrete'),
      );
      expect(d.montant, const Montant(3000, 'USD'));
      expect(d.remboursement!.aSaisir, isTrue);
      // Ouverte, sans somme : ni zero pris pour un conseil, ni issues.
      final Map<String, dynamic> ouverte = demandeOuverte(
        'academie_arrete',
        'choisir',
        conseille: 0,
        aSaisir: true,
        issues: issues(0),
      )..['montant'] = null;
      final DemandeValidation lue = demandeValidationJson(ouverte);
      expect(lue.montant.mineur, 0);
      expect(lue.remboursement!.aSaisir, isTrue);
      expect(lue.remboursement!.issues, isNull);
      expect(lue.remboursement!.peutAccepter, isTrue);
    });
  });

  test('la saisie de la comptabilite : validation demandee, rien de '
      'credite', () async {
    final PaiementEnregistre r =
        await PaiementsSaisisSupabase.avecAppel(
          (String _, Map<String, dynamic>? _) async =>
              jsonDecode(_soumisServeur),
        ).enregistrer(
          profilId: 'fd000000-0000-4000-8000-0000000000e1',
          montant: const Montant(5000, 'USD'),
          cle: 'fd000000-0000-4000-8000-00000000d001',
        );
    expect(r.issue, IssuePaiement.validationDemandee);
    expect(r.nouveau, isTrue);
    expect(r.paiementId, isNull);
    expect(r.motifRefus, isNull);
  });

  test('une saisie refusee : le motif rendu', () {
    final PaiementEnregistre r = paiementEnregistreJson(
      jsonDecode(
        _soumisServeur
            .replaceAll('"validation_demandee"', '"refusee"')
            .replaceAll('"motif": null', '"motif": "Justificatif manquant"')
            .replaceAll('"nouveau": true', '"nouveau": false'),
      ),
    );
    expect(r.issue, IssuePaiement.refuse);
    expect(r.motifRefus, 'Justificatif manquant');
  });

  test('valider une saisie refusee pour un paiement a verifier : la vraie '
      'cause ; un autre 22023 reste une issue inconnue', () async {
    Future<Object?> decider(String message) async {
      try {
        await ValidationsFinanceSupabase.avecAppel(
          (String _, Map<String, dynamic>? _) => Future<Object?>.error(
            PostgrestException(message: message, code: '22023'),
          ),
        ).decider(
          demandeId: 'fd000000-0000-4000-8000-00000000d001',
          decision: DecisionValidation.valider,
          cleIdempotence: 'fd000000-0000-4000-8000-00000000d002',
        );
        return null;
      } on Object catch (e) {
        return e;
      }
    }

    expect(
      await decider('ce paiement est deja verifie'),
      isA<RefusPaiement>().having(
        (RefusPaiement r) => r.motif,
        'motif',
        MotifRefusPaiement.dejaVerifie,
      ),
    );
    expect(await decider('autre chose'), isA<PostgrestException>());
  });
}
