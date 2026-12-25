// L'adaptateur de la recharge payee chez Stripe. Les JSON de reference sont
// ceux que rendent reellement les RPC de la migration 20261018100000 sur une
// base rejouee (fixtures de `scenarios_fi_br06_recharge_stripe.sql`).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/capacites/recharge_foyer_supabase.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/formulaire_paiement.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/politique_commerciale.dart';
import 'package:rewayah_academy/core/finance/situation_paiement.dart';
import 'package:rewayah_academy/core/finance/suivi_paiement.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

const String _beneficiaires =
    '[{"id": "f6000000-0000-4000-8000-0000000000e2", "solde": {"devise": '
    '"USD", "mineur": 5000}, "prenom": "Bilal", "cleAvatar": null, '
    '"montantSuggere": {"devise": "USD", "mineur": 2000}, "montantsProposes": '
    '[{"devise": "USD", "mineur": 2000}, {"devise": "USD", "mineur": 5000}, '
    '{"devise": "USD", "mineur": 10000}, {"devise": "USD", "mineur": 15000}]}]';

// Tarifs du 18/10/2026 (FAC-E-01) : le mois regle, le trimestre et l'annee
// payes d'avance sont proposes avec leur formule.
const String _beneficiairesV2 =
    '[{"id": "fe000000-0000-4000-8000-0000000000e4", "solde": {"devise": '
    '"USD", "mineur": 0}, "prenom": "Aicha", "cleAvatar": null, '
    '"formules": [{"montant": {"devise": "USD", "mineur": 6500}, "formule": '
    '"mois"}, {"montant": {"devise": "USD", "mineur": 18500}, "formule": '
    '"trimestriel"}, {"montant": {"devise": "USD", "mineur": 70200}, '
    '"formule": "annuel"}], "montantSuggere": null, "montantsProposes": '
    '[{"devise": "USD", "mineur": 6500}, {"devise": "USD", "mineur": 18500}, '
    '{"devise": "USD", "mineur": 70200}]}]';

const String _recap =
    '{"id": "ba7d2b69-d814-485e-88a0-448ac82f5977", "total": {"devise": '
    '"USD", "mineur": 15000}, "lignes": [{"prenom": "Yasmine", "montant": '
    '{"devise": "USD", "mineur": 5000}, "cleAvatar": null, "beneficiaireId": '
    '"f6000000-0000-4000-8000-0000000000e1"}, {"prenom": "Bilal", "montant": '
    '{"devise": "USD", "mineur": 10000}, "cleAvatar": null, "beneficiaireId": '
    '"f6000000-0000-4000-8000-0000000000e2"}]}';

const String _termine =
    '{"date": "2026-10-18T03:53:29.902576+00:00", "etat": "completed", '
    '"motif": null, "moyen": "web_stripe", "total": {"devise": "USD", '
    '"mineur": 15000}, "reference": "RWY-DBC419E1", "commandeId": '
    '"fc8994b9-9870-4320-bbe2-c78ccb83e08a", "allocations": [{"prenom": '
    '"Yasmine", "montant": {"devise": "USD", "mineur": 5000}, "profilId": '
    '"f6000000-0000-4000-8000-0000000000e1", "nouveauSolde": {"devise": '
    '"USD", "mineur": 0}}, {"prenom": "Bilal", "montant": {"devise": "USD", '
    '"mineur": 10000}, "profilId": "f6000000-0000-4000-8000-0000000000e2", '
    '"nouveauSolde": {"devise": "USD", "mineur": 5000}}]}';

const String _echec =
    '{"date": "2026-10-18T03:53:29.924846+00:00", "etat": "failed", "motif": '
    '"paiement_refuse", "moyen": null, "total": {"devise": "USD", "mineur": '
    '5000}, "reference": "RWY-43446B1D", "commandeId": '
    '"c1e653ec-36f5-494d-947d-939f88589f1c", "allocations": [{"prenom": '
    '"Yasmine", "montant": {"devise": "USD", "mineur": 5000}, "profilId": '
    '"f6000000-0000-4000-8000-0000000000e1", "nouveauSolde": null}]}';

RechargeFoyerSupabase _port({
  Object? rpc,
  Object? fonction,
  List<(String, Map<String, dynamic>?)>? appels,
  List<Map<String, dynamic>>? corps,
  List<Uri>? pages,
}) => RechargeFoyerSupabase.avecAppels(
  (String f, Map<String, dynamic>? p) async {
    appels?.add((f, p));
    return rpc;
  },
  (Map<String, dynamic> c) async {
    corps?.add(c);
    if (fonction is Exception) throw fonction;
    return fonction;
  },
  adresseRetour: () =>
      'https://app.test/#/tuteur/foyer/recharge/result?commande=COMMANDE_ID',
  ouvrirPage: (Uri u) => pages?.add(u),
);

void main() {
  test(
    'beneficiaires : montants proposes et suggere, rendus tels quels',
    () async {
      final List<(String, Map<String, dynamic>?)> appels =
          <(String, Map<String, dynamic>?)>[];
      final List<BeneficiaireRecharge> b = await _port(
        rpc: jsonDecode(_beneficiaires),
        appels: appels,
      ).beneficiaires();
      expect(appels.single.$1, 'recharge_beneficiaires');
      expect(b.single.prenom, 'Bilal');
      expect(b.single.solde, const Montant(5000, 'USD'));
      expect(b.single.montantSuggere, const Montant(2000, 'USD'));
      expect(b.single.montantsProposes, hasLength(4));
    },
  );

  test('beneficiaires : le paiement a verifier, ses sommes telles quelles ; '
      'sans la cle, rien', () async {
    expect(
      (await _port(
        rpc: jsonDecode(_beneficiaires),
      ).beneficiaires()).single.aVerifier,
      isNull,
    );
    final List<dynamic> brut = jsonDecode(_beneficiaires) as List<dynamic>;
    (brut.single as Map<String, dynamic>)['aVerifier'] = <String, dynamic>{
      'reference': 'RWY-TEST-7',
      'depuis': '2026-12-24T10:00:00+00:00',
      'demande': <String, dynamic>{'mineur': 5500, 'devise': 'USD'},
      'recu': <String, dynamic>{'mineur': 4000, 'devise': 'EUR'},
    };
    final PaiementAVerifier p = (await _port(
      rpc: brut,
    ).beneficiaires()).single.aVerifier!;
    expect(p.reference, 'RWY-TEST-7');
    expect(p.demande, const Montant(5500, 'USD'));
    expect(p.recu, const Montant(4000, 'EUR'));
  });

  test('beneficiaires : le trimestre et l annee se lisent avec leur '
      'formule, le mois en montant', () async {
    final List<BeneficiaireRecharge> b = await _port(
      rpc: jsonDecode(_beneficiairesV2),
    ).beneficiaires();
    const Montant trimestre = Montant(18500, 'USD');
    const Montant annee = Montant(70200, 'USD');
    expect(b.single.montantsProposes, hasLength(3));
    expect(b.single.montantsRediges.keys, <Montant>[trimestre, annee]);
    expect(
      b.single.montantsRediges[trimestre],
      t.adulte.recharge.formules.trimestriel(
        montant: sansAncre(formaterMontant(trimestre)),
      ),
    );
    expect(
      b.single.montantsRediges[annee],
      t.adulte.recharge.formules.annuel(
        montant: sansAncre(formaterMontant(annee)),
      ),
    );
    final List<Object?> inconnue =
        jsonDecode(_beneficiairesV2) as List<Object?>;
    ((inconnue.single! as Map)['formules'] as List).add(<String, Object?>{
      'montant': <String, Object?>{'devise': 'USD', 'mineur': 1},
      'formule': 'semestriel',
    });
    expect(() => _port(rpc: inconnue).beneficiaires(), throwsFormatException);
  });

  test('recapitulatif : un montant par profil, le total arrete par le '
      'serveur', () async {
    final List<(String, Map<String, dynamic>?)> appels =
        <(String, Map<String, dynamic>?)>[];
    final RecapitulatifRecharge r =
        await _port(
          rpc: jsonDecode(_recap),
          appels: appels,
        ).verifierMontants(const <MontantRecharge>[
          MontantRecharge(beneficiaireId: 'e1', montant: Montant(5000, 'USD')),
        ]);
    expect(appels.single.$1, 'recharge_verifier_montants');
    expect(appels.single.$2, <String, dynamic>{
      'p_choix': <Map<String, Object>>[
        <String, Object>{'profilId': 'e1', 'mineur': 5000, 'devise': 'USD'},
      ],
    });
    expect(r.id, 'ba7d2b69-d814-485e-88a0-448ac82f5977');
    expect(r.total, formaterMontant(const Montant(15000, 'USD')));
    expect(r.lignes.map((LigneRecapitulatif l) => l.prenom), <String>[
      'Yasmine',
      'Bilal',
    ]);
  });

  test('payer : la commande, la page Stripe ouverte, l adresse de retour '
      'envoyee', () async {
    final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
    final List<Uri> pages = <Uri>[];
    final String commande = await _port(
      fonction: <String, dynamic>{
        'commandeId': 'fc8994b9-9870-4320-bbe2-c78ccb83e08a',
        'url': 'https://checkout.stripe.com/c/pay/cs_test_1',
      },
      corps: corps,
      pages: pages,
    ).payer(recapitulatifId: 'r1', cle: 'k1');
    expect(commande, 'fc8994b9-9870-4320-bbe2-c78ccb83e08a');
    expect(corps.single['recapitulatifId'], 'r1');
    expect(corps.single['cle'], 'k1');
    expect(
      corps.single['retour'],
      contains(RechargeFoyerSupabase.marqueCommande),
    );
    expect(pages.single.host, 'checkout.stripe.com');
  });

  // La langue des lignes part avec la demande ; un ancien formulaire non ferme
  // se dit. Plus de fond ni de forme (une seule forme, l'element de paiement).
  test(
    'PAY-UX : la langue part au serveur, ni fond ni forme (une seule forme)',
    () async {
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      await _port(
        fonction: <String, dynamic>{'commandeId': 'c1', 'url': null},
        corps: corps,
        pages: <Uri>[],
      ).payer(recapitulatifId: 'r1', cle: 'k1');
      expect(corps.single.containsKey('fond'), isFalse);
      expect(corps.single.containsKey('forme'), isFalse);
      expect(corps.single['langue'], anyOf('fr', 'ar'));
    },
  );

  // L'element de paiement est demande ; la forme et l'adresse rendues par le
  // serveur sont gardees pour la page.
  test(
    'GAINS : la chauffe demande seulement chauffer, et un echec se tait',
    () async {
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      _port(
        fonction: <String, dynamic>{'chaud': true},
        corps: corps,
        pages: <Uri>[],
      ).chaufferPaiement();
      await Future<void>.delayed(Duration.zero);
      expect(corps.single, <String, dynamic>{'chauffer': true});
      // Le serveur refuse : rien ne remonte.
      _port(fonction: const PaiementPrecedentOuvert()).chaufferPaiement();
      await Future<void>.delayed(Duration.zero);
    },
  );

  test('LINK-CHOIX : l adresse rendue est gardee pour la page', () async {
    final RechargeFoyerSupabase port = _port(
      fonction: <String, dynamic>{
        'commandeId': 'c1',
        'url': null,
        'secretClient': 'cs_test_1_secret_x',
        'clePublique': 'pk_test_x',
        'email': 'famille@exemple.test',
      },
      pages: <Uri>[],
    );
    await port.payer(recapitulatifId: 'r1', cle: 'k1');
    final FormulairePaiement? f = port.formulairePour('c1');
    expect(f?.secretClient, 'cs_test_1_secret_x');
    expect(f?.email, 'famille@exemple.test');
  });

  test(
    'LINK-CHOIX : sans adresse rendue, le formulaire se monte quand meme',
    () async {
      final RechargeFoyerSupabase port = _port(
        fonction: <String, dynamic>{
          'commandeId': 'c1',
          'url': null,
          'secretClient': 'cs_test_1_secret_x',
          'clePublique': 'pk_test_x',
        },
        pages: <Uri>[],
      );
      await port.payer(recapitulatifId: 'r1', cle: 'k1');
      final FormulairePaiement? f = port.formulairePour('c1');
      expect(f?.secretClient, 'cs_test_1_secret_x');
      expect(f?.email, isNull);
    },
  );

  test(
    'PAY-UX : ancien formulaire non ferme, l erreur dediee remonte',
    () async {
      await expectLater(
        _port(fonction: const PaiementPrecedentOuvert())
            .payer(recapitulatifId: 'r1', cle: 'k1'),
        throwsA(isA<PaiementPrecedentOuvert>()),
      );
    },
  );

  test(
    'payer, commande deja decidee : aucune page, le resultat le dira',
    () async {
      final List<Uri> pages = <Uri>[];
      final String commande = await _port(
        fonction: <String, dynamic>{'commandeId': 'c1', 'url': null},
        pages: pages,
      ).payer(recapitulatifId: 'r1', cle: 'k1');
      expect(commande, 'c1');
      expect(pages, isEmpty);
    },
  );

  test('payer, formulaire integre : aucune page externe, le formulaire est '
      'garde pour la page de resultat, puis oublie', () async {
    final List<Uri> pages = <Uri>[];
    final RechargeFoyerSupabase port = _port(
      fonction: <String, dynamic>{
        'commandeId': 'c1',
        'url': null,
        'secretClient': 'cs_test_1_secret_x',
        'clePublique': 'pk_test_x',
      },
      pages: pages,
    );
    final String commande = await port.payer(recapitulatifId: 'r1', cle: 'k1');
    expect(commande, 'c1');
    expect(pages, isEmpty);
    final FormulairePaiement? f = port.formulairePour('c1');
    expect(f?.clePublique, 'pk_test_x');
    expect(f?.secretClient, 'cs_test_1_secret_x');
    expect(port.formulairePour('autre'), isNull);
    port.oublierFormulaire('c1');
    expect(port.formulairePour('c1'), isNull);
  });

  test('payer, repli sur la page hebergee : aucun formulaire garde', () async {
    final RechargeFoyerSupabase port = _port(
      fonction: <String, dynamic>{
        'commandeId': 'c1',
        'url': 'https://checkout.stripe.com/c/pay/cs_test_1',
      },
      pages: <Uri>[],
    );
    await port.payer(recapitulatifId: 'r1', cle: 'k1');
    expect(port.formulairePour('c1'), isNull);
  });

  test('payer sans Stripe configure : capacite indisponible', () async {
    await expectLater(
      _port(fonction: const CapaciteIndisponible('FI-BR-06'))
          .payer(recapitulatifId: 'r1', cle: 'k1'),
      throwsA(isA<CapaciteIndisponible>()),
    );
  });

  test(
    'suivi termine : moyen, reference, repartition et nouveaux soldes',
    () async {
      final SuiviPaiement s = await _port(rpc: jsonDecode(_termine))
          .suivre('fc8994b9-9870-4320-bbe2-c78ccb83e08a');
      expect(s.etat, EtatPaiement.termine);
      expect(s.moyen, RailPaiement.webStripe);
      expect(s.reference, 'RWY-DBC419E1');
      expect(s.total, const Montant(15000, 'USD'));
      expect(s.allocations.last.nouveauSolde, const Montant(5000, 'USD'));
      expect(s.motif, isNull);
    },
  );

  test('suivi en echec : le motif redige, aucun nouveau solde', () async {
    final SuiviPaiement s = await _port(rpc: jsonDecode(_echec)).suivre('c');
    expect(s.etat, EtatPaiement.echec);
    expect(s.motif, t.adulte.recharge.source.motifs.paiementRefuse);
    expect(s.allocations.single.nouveauSolde, isNull);
    expect(s.moyen, isNull);
  });

  test('Stripe a encaisse un autre montant : a verifier, jamais un echec', () {
    final SuiviPaiement s = suiviPaiementJson(
      jsonDecode(_echec.replaceFirst('paiement_refuse', 'montant_incoherent')),
    );
    expect(s.etat, EtatPaiement.aVerifier);
    expect(s.motif, t.adulte.recharge.source.motifs.montantIncoherent);
  });

  test('la verification : ouverte, sans la cle, puis terminee', () {
    SuiviPaiement lire(Map<String, dynamic>? verification) {
      final Map<String, dynamic> j = jsonDecode(
        _echec.replaceFirst('paiement_refuse', 'montant_incoherent'),
      ) as Map<String, dynamic>;
      return suiviPaiementJson(<String, dynamic>{
        ...j,
        'verification': ?verification,
      });
    }

    expect(lire(null).etat, EtatPaiement.aVerifier);
    expect(
      lire(const <String, dynamic>{'issue': null}).etat,
      EtatPaiement.aVerifier,
    );
    final SuiviPaiement clos = lire(const <String, dynamic>{
      'issue': 'motif',
      'a_jour': false,
      'reste_a_payer_mineur': 5500,
      'reste_a_payer_devise': 'USD',
      'date_limite': '2027-01-10',
    });
    expect(clos.etat, EtatPaiement.verifie);
    expect(clos.verification!.issue, 'motif');
    expect(clos.verification!.situation.aJour, isFalse);
    expect(clos.verification!.situation.reste, const Montant(5500, 'USD'));
    expect(clos.verification!.situation.avant, DateTime(2027, 1, 10));
    // Conteste aupres de la banque : plus « ne payez pas », ce qui reste se lit.
    final SuiviPaiement conteste = lire(const <String, dynamic>{
      'issue': 'contestation',
      'a_jour': false,
      'reste_a_payer_mineur': 5500,
      'reste_a_payer_devise': 'USD',
      'frais_mineur': 1500,
      'date_limite': '2027-01-10',
    });
    expect(conteste.etat, EtatPaiement.verifie);
    expect(conteste.verification!.issue, 'contestation');
    expect(conteste.verification!.situation.reste, const Montant(5500, 'USD'));
    expect(conteste.verification!.situation.frais, const Montant(1500, 'USD'));
    expect(conteste.verification!.situation.avant, DateTime(2027, 1, 10));
    // a_jour absent : rien n'est affirme.
    final SituationPaiement muette = lire(const <String, dynamic>{
      'issue': 'compte',
    }).verification!.situation;
    expect(muette.aJour, isNull);
    expect(muette.reste, isNull);
  });

  test('chaque etat de la base se lit, un etat inconnu est refuse', () {
    for (final (String sql, EtatPaiement etat) in <(String, EtatPaiement)>[
      ('preparing', EtatPaiement.preparation),
      ('awaiting_confirmation', EtatPaiement.attenteConfirmation),
      ('confirmed', EtatPaiement.confirme),
      ('allocation_in_progress', EtatPaiement.allocationEnCours),
      ('completed', EtatPaiement.termine),
      ('failed', EtatPaiement.echec),
      ('cancelled', EtatPaiement.annule),
      ('stale', EtatPaiement.perime),
    ]) {
      expect(
        suiviPaiementJson(jsonDecode(_echec.replaceFirst('"failed"', '"$sql"')))
            .etat,
        etat,
      );
    }
    expect(
      () => suiviPaiementJson(
        jsonDecode(_echec.replaceFirst('"failed"', '"autre"')),
      ),
      throwsFormatException,
    );
  });
  group('H1', () {
    final String attente = _termine
        .replaceFirst('"completed"', '"awaiting_confirmation"')
        .replaceFirst('"web_stripe"', 'null');

    test('suivi termine : Stripe n est pas interroge', () async {
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      await _port(rpc: jsonDecode(_termine), corps: corps).suivre('c1');
      expect(corps, isEmpty);
    });

    test('FAM-3 : une commande en attente est verifiee chez Stripe ; '
        'creditee, l etat est relu une fois', () async {
      final List<String> lectures = <String>[];
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      final RechargeFoyerSupabase port = RechargeFoyerSupabase.avecAppels(
        (String f, Map<String, dynamic>? p) async {
          lectures.add(f);
          return jsonDecode(lectures.length == 1 ? attente : _termine);
        },
        (Map<String, dynamic> c) async {
          corps.add(c);
          return <String, dynamic>{
            'commandeId': 'c1',
            'verifie': true,
            'session': 'complete',
            'issue': 'credite',
          };
        },
        adresseRetour: () => 'https://app.test/#/r?commande=COMMANDE_ID',
        ouvrirPage: (Uri _) {},
      );
      final SuiviPaiement s = await port.suivre('c1');
      expect(corps.single, <String, dynamic>{'verifier': 'c1'});
      expect(lectures, <String>['recharge_suivre', 'recharge_suivre']);
      expect(s.etat, EtatPaiement.termine);
    });

    test('FAM-3 : session encore ouverte chez Stripe, l attente reste dite, '
        'sans seconde lecture', () async {
      final List<(String, Map<String, dynamic>?)> appels =
          <(String, Map<String, dynamic>?)>[];
      final SuiviPaiement s = await _port(
        rpc: jsonDecode(attente),
        appels: appels,
        fonction: <String, dynamic>{
          'commandeId': 'c1',
          'verifie': true,
          'session': 'open',
        },
      ).suivre('c1');
      expect(appels, hasLength(1));
      expect(s.etat, EtatPaiement.attenteConfirmation);
    });

    final String perimee = attente.replaceFirst(
      '"awaiting_confirmation"',
      '"stale"',
    );
    Map<String, dynamic> stripe(String session) => <String, dynamic>{
      'commandeId': 'c1',
      'verifie': true,
      'session': session,
    };

    test('commande perimee : Stripe est interroge avant de dire que rien n est '
        'paye', () async {
      for (final (String session, EtatPaiement etat)
          in <(String, EtatPaiement)>[
            ('expired', EtatPaiement.perime),
            ('open', EtatPaiement.perime),
            // Envoye, pas encore confirme par la banque.
            ('complete', EtatPaiement.attenteConfirmation),
          ]) {
        final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
        final SuiviPaiement s = await _port(
          rpc: jsonDecode(perimee),
          corps: corps,
          fonction: stripe(session),
        ).suivre('c1');
        expect(corps, hasLength(1));
        expect(s.etat, etat, reason: session);
      }
      // Stripe ou la fonction ne repond pas (502, 503, 404 sans corps) : on ne
      // sait pas, et la lecture le dit ; jamais « paiement indisponible ».
      for (final Exception panne in <Exception>[
        Exception('stripe ne repond pas'),
        for (final int statut in <int>[503, 404])
          RechargeFoyerSupabase.refusPaiement(
            FunctionException(status: statut),
          )!,
      ]) {
        await expectLater(
          _port(rpc: jsonDecode(perimee), fonction: panne).suivre('c1'),
          throwsA(isA<SuiviIncertain>()),
          reason: '$panne',
        );
      }
    });

    test('commande creditee entre la lecture et la verification : l etat est '
        'relu, l ancien « perime » n est pas rendu', () async {
      int lectures = 0;
      final SuiviPaiement s = await RechargeFoyerSupabase.avecAppels(
        (String f, Map<String, dynamic>? p) async =>
            jsonDecode(++lectures == 1 ? perimee : _termine),
        (Map<String, dynamic> c) async => <String, dynamic>{
          'commandeId': 'c1',
          'verifie': false,
        },
        adresseRetour: () => 'https://app.test/#/r?commande=COMMANDE_ID',
        ouvrirPage: (Uri _) {},
      ).suivre('c1');
      expect(lectures, 2);
      expect(s.etat, EtatPaiement.termine);
    });

    test('commande perimee, payee chez Stripe : creditee, relue', () async {
      int lectures = 0;
      final SuiviPaiement s = await RechargeFoyerSupabase.avecAppels(
        (String f, Map<String, dynamic>? p) async =>
            jsonDecode(++lectures == 1 ? perimee : _termine),
        (Map<String, dynamic> c) async => <String, dynamic>{
          ...stripe('complete'),
          'issue': 'credite',
        },
        adresseRetour: () => 'https://app.test/#/r?commande=COMMANDE_ID',
        ouvrirPage: (Uri _) {},
      ).suivre('c1');
      expect(lectures, 2);
      expect(s.etat, EtatPaiement.termine);
    });

    test(
      'chaque refus de la fonction de paiement a sa cause ; une panne n en a '
      'pas',
      () {
        Exception? refus(int statut, [Object? details]) =>
            RechargeFoyerSupabase.refusPaiement(
              FunctionException(status: statut, details: details),
            );
        Matcher cause(CausePaiementRefuse c) => isA<PaiementRefuse>().having(
          (PaiementRefuse e) => e.cause,
          'cause',
          c,
        );
        const Map<String, String> corps = <String, String>{'error': 'refuse'};
        expect(refus(400, corps), cause(CausePaiementRefuse.recapitulatif));
        expect(refus(404, corps), cause(CausePaiementRefuse.recapitulatif));
        expect(refus(401, corps), cause(CausePaiementRefuse.session));
        expect(refus(403, corps), cause(CausePaiementRefuse.titulaire));
        expect(refus(404), isA<CapaciteIndisponible>());
        expect(refus(503, corps), isA<CapaciteIndisponible>());
        expect(refus(409, corps), isA<PaiementPrecedentOuvert>());
        expect(refus(422, corps), isA<MontantChange>());
        expect(refus(502, corps), isNull);
        expect(refus(500), isNull);
      },
    );

    test('FAM-3 : la verification echoue, l etat lu est rendu, aucune '
        'relance', () async {
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      final SuiviPaiement s = await _port(
        rpc: jsonDecode(attente),
        corps: corps,
        fonction: Exception('stripe ne repond pas'),
      ).suivre('c1');
      expect(corps, hasLength(1));
      expect(s.etat, EtatPaiement.attenteConfirmation);
    });

    test('FAM-2 : une commande en attente se reprend sans la memoire de la '
        'session (page rechargee) : le serveur relit la commande', () async {
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      final RechargeFoyerSupabase port = _port(
        corps: corps,
        fonction: <String, dynamic>{
          'commandeId': 'c9',
          'url': null,
          'secretClient': 'cs_test_9_secret_x',
          'clePublique': 'pk_test_x',
        },
      );
      expect(port.peutRouvrir('c9'), isTrue);
      final FormulairePaiement? f = await port.rouvrirFormulaire('c9');
      expect(corps.single['reprendre'], 'c9');
      expect(corps.single.containsKey('recapitulatifId'), isFalse);
      expect(corps.single['retour'], contains('COMMANDE_ID'));
      expect(f?.secretClient, 'cs_test_9_secret_x');
    });

    test('reprise dans la meme session : le recapitulatif et la cle du '
        'depart, comme avant', () async {
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      final RechargeFoyerSupabase port = _port(
        corps: corps,
        fonction: <String, dynamic>{
          'commandeId': 'c1',
          'url': null,
          'secretClient': 'cs_test_1_secret_x',
          'clePublique': 'pk_test_x',
        },
      );
      await port.payer(recapitulatifId: 'r1', cle: 'k1');
      await port.rouvrirFormulaire('c1');
      expect(corps.last['recapitulatifId'], 'r1');
      expect(corps.last['cle'], 'k1');
      expect(corps.last.containsKey('reprendre'), isFalse);
    });

    test('le formulaire signale un envoi impossible : la cause part au '
        'serveur, un echec de cet envoi ne casse rien', () async {
      final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
      _port(
        corps: corps,
        fonction: Exception('hors ligne'),
      ).signalerFormulaire('c1', 'confirmation', 'total non lu');
      await Future<void>.delayed(Duration.zero);
      expect(corps.single['signaler'], <String, dynamic>{
        'commandeId': 'c1',
        'etape': 'confirmation',
        'message': 'total non lu',
      });
    });
  });
}
