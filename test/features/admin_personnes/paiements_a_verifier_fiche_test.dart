// Les paiements a verifier dans le dossier de l'eleve : la verite sur l'objet,
// « Compter sur le solde » avec la reference imposee, « Clore avec un motif »,
// aucun geste qui rembourse, chaque refus avec sa cause ; rien quand le serveur
// n'envoie pas encore la liste.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction.dart';
import 'package:rewayah_academy/core/admin/fiche_eleve_direction_supabase.dart';
import 'package:rewayah_academy/core/capacites/paiements_saisis_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/feuille_confirmation.dart';
import 'package:rewayah_academy/features/admin_personnes/fiche_eleve_direction_page.dart';
import 'package:rewayah_academy/features/admin_personnes/paiements_a_verifier_fiche.dart';
import 'package:rewayah_academy/features/admin_personnes/section_paiement_fiche.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/harnais.dart';
import '../../support/tarifs_faux.dart';

/// Un paiement ouvert : 40 $ recus au lieu de 55 $, rien n'est fait.
const Map<String, dynamic> _ouvert = <String, dynamic>{
  'commande_id': 'c1',
  'reference': 'RWY-TEST-7',
  'depuis': '2026-12-24T10:00:00Z',
  'essai': false,
  'demande_mineur': 5500,
  'devise': 'USD',
  'recu_mineur': 4000,
  'recu_devise': 'USD',
  'rendu_mineur': 0,
  'compte_mineur': 0,
  'reste_mineur': 4000,
  'double_possible_mineur': 0,
  'rouvert_le': null,
  'contestation': null,
  'clos_le': null,
  'clos_comment': null,
  'clos_par': null,
  'clos_motif': null,
  'peut_etre_compte': true,
  'refus_compte': null,
  'issue': null,
};

PaiementAVerifierFiche _p([
  Map<String, dynamic> change = const <String, dynamic>{},
]) => PaiementAVerifierFiche.depuisJson(<String, dynamic>{
  ..._ouvert,
  ...change,
})!;

String _phrases([Map<String, dynamic> change = const <String, dynamic>{}]) =>
    phrasesPaiementAVerifier(_p(change)).join('\n');

class _Port implements PortFicheEleveDirection {
  _Port(
    this.liste, {
    this.refus,
    this.attente,
    this.etat = 'a_payer',
    this.tranche = 'enfant',
  });

  final String tranche;

  final String etat;

  final List<Map<String, dynamic>>? liste;
  final Object? refus;
  final Completer<bool>? attente;
  final List<(String, String)> clotures = <(String, String)>[];
  int lectures = 0;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async {
    lectures++;
    return FicheEleveDirection.depuisJson(<String, dynamic>{
      'identite': <String, dynamic>{
        'id': 'e1',
        'matricule': 'RA-26-4817',
        'prenom': 'Yasmine',
        'nom': 'Benali',
        'tranche': tranche,
        'etat_compte': 'active',
      },
      'classes': const <Object>[],
      'presences': const <String, dynamic>{'total': 0, 'dernieres': <Object>[]},
      'paiement': <String, dynamic>{
        'etat': etat,
        'deja_paye': false,
        'a_verifier': ?liste,
      },
    });
  }

  @override
  Future<ResultatDemandePaiement> demanderPaiement(String eleveId) async =>
      ResultatDemandePaiement.rienAPayer;

  @override
  Future<bool> clorePaiementAVerifier({
    required String commandeId,
    required String motif,
  }) async {
    clotures.add((commandeId, motif));
    if (refus case final Object e) return Future<bool>.error(e);
    return attente?.future ?? true;
  }
}

class _Saisie implements PortPaiementsSaisis {
  _Saisie([this.refus]);

  final Object? refus;
  final List<(Montant, String?)> envois = <(Montant, String?)>[];

  @override
  Future<PaiementEnregistre> enregistrer({
    required String profilId,
    required Montant montant,
    required String cle,
    String? reference,
  }) {
    envois.add((montant, reference));
    return Future<PaiementEnregistre>.error(refus ?? StateError('reseau'));
  }

  @override
  Future<List<ElevePourPaiement>> eleves() => throw UnimplementedError();

  @override
  Future<FacturesEmises> emettreFactures(DateTime mois) =>
      throw UnimplementedError();
}

Future<void> _monter(
  WidgetTester tester,
  _Port port, {
  PortPaiementsSaisis? saisie,
  bool horsLigne = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.adminPersonnesElevePour('e1'),
      routes: <RouteBase>[
        GoRoute(
          path: Routes.adminPersonnesEleve,
          builder: (BuildContext _, GoRouterState _) =>
              const FicheEleveDirectionPage(eleveId: 'e1'),
        ),
      ],
      surcharges: <Override>[
        portFicheEleveDirectionProvider.overrideWithValue(port),
        surchargeTarifs(),
        if (saisie != null)
          portPaiementsSaisisProvider.overrideWithValue(saisie),
        serviceReseauProvider.overrideWithValue(
          FauxServiceReseau(horsLigneRendu: horsLigne),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Les migrations du lot, ou vivent les messages lus par l'application.
String _migrations() => <String>[
  for (final FileSystemEntity f in Directory('supabase/migrations').listSync())
    if (f is File && f.path.contains('202612263902')) f.readAsStringSync(),
].join('\n');

/// Le champ du motif, dans la feuille.
final Finder _motif = find.descendant(
  of: find.byType(FeuilleConfirmation),
  matching: find.byType(EditableText),
);

void main() {
  final v = t.admin.ficheEleve.paiement.aVerifier;
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('la lecture', () {
    test('sans la cle : aucune ligne, le reste du paiement est lu', () {
      final PaiementFiche p = PaiementFiche.depuisJson(const <String, dynamic>{
        'etat': 'a_payer',
      })!;
      expect(p.aVerifier, isEmpty);
      expect(p.etat, EtatPaiementEleve.aPayer);
    });

    test('une ligne illisible s ignore, les autres se lisent', () {
      final PaiementFiche p = PaiementFiche.depuisJson(const <String, dynamic>{
        'etat': 'a_payer',
        'a_verifier': <Object?>[
          <String, dynamic>{'commande_id': 'x'},
          null,
          _ouvert,
        ],
      })!;
      expect(p.aVerifier.single.reference, 'RWY-TEST-7');
    });

    test('un reste inconnu n est jamais zero, et ne se compte pas', () {
      final PaiementAVerifierFiche p = _p(const <String, dynamic>{
        'recu_mineur': null,
        'recu_devise': null,
        'reste_mineur': null,
      });
      expect(p.reste, isNull);
      expect(p.recu, isNull);
      expect(p.aCompter, isNull);
    });

    test('compter : ouvert, meme devise, et un reste positif', () {
      expect(_p().aCompter, const Montant(4000, 'USD'));
      expect(_p(const <String, dynamic>{'reste_mineur': 0}).aCompter, isNull);
      expect(
        _p(const <String, dynamic>{'recu_devise': 'EUR'}).aCompter,
        isNull,
      );
      expect(
        _p(const <String, dynamic>{'clos_le': '2026-12-25T10:00:00Z'}).aCompter,
        isNull,
      );
    });

    test('clore : ouvert, ou peut-etre le meme argent', () {
      const Map<String, dynamic> clos = <String, dynamic>{
        'clos_le': '2026-12-25T10:00:00Z',
        'clos_comment': 'rendu',
      };
      expect(_p().aClore, isTrue);
      expect(_p(clos).aClore, isFalse);
      // Compte puis rendu : la somme sort seule du solde, rien a clore.
      expect(
        _p(const <String, dynamic>{
          'clos_le': '2026-12-25T10:00:00Z',
          'clos_comment': 'compte',
          'issue': 'compte',
          'rendu_mineur': 1500,
          'compte_mineur': 2500,
        }).aClore,
        isFalse,
      );
      expect(
        _p(const <String, dynamic>{...clos, 'double_possible_mineur': 100})
            .aClore,
        isTrue,
      );
    });
  });

  group('la phrase sur l objet', () {
    test('ouvert : recu, demande, reference ; rien de fait ne se dit pas', () {
      expect(_phrases(), allOf(contains('RWY-TEST-7'), contains('40')));
      expect(_phrases(), contains('55'));
      expect(phrasesPaiementAVerifier(_p()), hasLength(1));
    });

    test('rendu en partie : rendu, compte, reste ; reste inconnu dit tel', () {
      expect(
        _phrases(const <String, dynamic>{
          'rendu_mineur': 1500,
          'reste_mineur': 2500,
        }),
        allOf(contains('15'), contains('25')),
      );
      expect(
        _phrases(const <String, dynamic>{
          'rendu_mineur': 1500,
          'reste_mineur': null,
        }),
        contains('Reste inconnu'),
      );
    });

    test('clos : comment, par qui, pourquoi ; sans nom sous masquage', () {
      const Map<String, dynamic> clos = <String, dynamic>{
        'clos_le': '2026-12-25T10:00:00Z',
        'clos_comment': 'motif',
        'clos_motif': 'Vu avec la famille',
        'clos_par': 'Salma Idrissi',
      };
      expect(
        _phrases(clos),
        allOf(contains('Salma Idrissi'), contains('Vu avec la famille')),
      );
      expect(
        _phrases(<String, dynamic>{...clos, 'clos_par': null}),
        allOf(contains('Vu avec la famille'), isNot(contains('null'))),
      );
      expect(
        _phrases(<String, dynamic>{...clos, 'clos_comment': 'rendu'}),
        contains('remboursé en entier'),
      );
      expect(
        _phrases(<String, dynamic>{...clos, 'clos_comment': 'compte'}),
        contains('compté sur le solde par'),
      );
    });

    test('compte puis rendu : ce qui est rendu et ce qui reste au solde ; '
        'rendu en entier, sans la date du compte', () {
      const Map<String, dynamic> clos = <String, dynamic>{
        'clos_le': '2026-12-25T10:00:00Z',
        'clos_comment': 'compte',
        'clos_par': 'Salma Idrissi',
        'compte_mineur': 4000,
        'reste_mineur': 0,
        'issue': 'compte',
      };
      expect(_phrases(clos), isNot(contains('Encore sur le solde')));
      final String partie = _phrases(<String, dynamic>{
        ...clos,
        'rendu_mineur': 1500,
        'compte_mineur': 2500,
      });
      expect(
        partie,
        allOf(
          contains('compté sur le solde par'),
          matches(
            RegExp(r'Rendu\s:[^.]*15[^.]*\. Encore sur le solde\s:[^.]*25'),
          ),
          isNot(contains('en entier')),
        ),
      );
      final String entier = _phrases(<String, dynamic>{
        ...clos,
        'rendu_mineur': 4000,
        'compte_mineur': 0,
        'issue': 'rendu',
      });
      expect(
        entier,
        allOf(
          contains(v.renduSansDate(reference: 'RWY-TEST-7')),
          isNot(contains('compté sur le solde')),
          isNot(contains('25 décembre')),
        ),
      );
    });

    test('une question de la banque devient une contestation, puis une perte : '
        'rien ne reste de l ancien etat', () {
      PaiementAVerifierFiche lire(String statut, String? closLe) =>
          _p(<String, dynamic>{
            'contestation': <String, dynamic>{
              'statut': statut,
              'montant_mineur': 4000,
              'devise': 'USD',
              'ouvert_le': '2026-12-24T10:00:00Z',
              'clos_le': closLe,
            },
          });
      final PaiementAVerifierFiche enquete = lire('enquete', null);
      expect(enquete.conteste, isFalse);
      expect(enquete.enVerification, isTrue);
      expect(enquete.aClore, isTrue);
      final PaiementAVerifierFiche ouvert = lire('ouvert', null);
      expect(ouvert.commandeId, enquete.commandeId);
      expect(ouvert.enVerification, isFalse);
      expect(ouvert.aClore, isFalse);
      expect(
        phrasesPaiementAVerifier(ouvert).join(' '),
        allOf(
          contains('La famille conteste'),
          isNot(contains('pose une question')),
        ),
      );
      final String perdu = phrasesPaiementAVerifier(
        lire('perdu', '2026-12-25T10:00:00Z'),
      ).join(' ');
      expect(
        perdu,
        allOf(
          contains('Contestation perdue'),
          isNot(contains('La famille conteste')),
          isNot(contains('pose une question')),
        ),
      );
    });

    test('conteste ou perdu : une somme deja comptee n est plus au solde ; '
        'jamais comptee, rien n a change', () {
      Map<String, dynamic> cas(
        String statut, [
        Map<String, dynamic> change = const <String, dynamic>{},
      ]) => <String, dynamic>{
        'contestation': <String, dynamic>{
          'statut': statut,
          'montant_mineur': 4000,
          'devise': 'USD',
          'ouvert_le': '2026-12-24T10:00:00Z',
        },
        ...change,
      };
      const Map<String, dynamic> compte = <String, dynamic>{
        'clos_le': '2026-12-23T10:00:00Z',
        'clos_comment': 'compte',
        'issue': 'compte',
        'rendu_mineur': 1500,
        'compte_mineur': 2500,
        'reste_mineur': 0,
      };
      expect(
        _phrases(cas('ouvert', compte)),
        allOf(
          contains(v.sortiDuSolde),
          contains('Déjà rendu'),
          isNot(contains('Encore sur le solde')),
        ),
      );
      expect(
        _phrases(
          cas('perdu', <String, dynamic>{
            ...compte,
            'clos_comment': 'conteste',
            'issue': 'contestation_perdue',
          }),
        ),
        allOf(contains(v.sortiDuSolde), isNot(contains(v.soldeInchange))),
      );
      expect(
        _phrases(cas('perdu')),
        allOf(contains(v.soldeInchange), isNot(contains(v.sortiDuSolde))),
      );
      // Gagnee : l'argent est revenu.
      expect(
        _phrases(cas('gagne', compte)),
        allOf(contains('Encore sur le solde'), isNot(contains(v.sortiDuSolde))),
      );
    });

    test('gagnee sans que l ouverture soit jamais arrivee : le dossier le dit, '
        'rien ne se bloque', () {
      final PaiementAVerifierFiche p = _p(const <String, dynamic>{
        'contestation': <String, dynamic>{
          'statut': 'gagne',
          'montant_mineur': 0,
          'devise': 'USD',
          'ouvert_le': '2026-12-25T10:00:00Z',
          'clos_le': '2026-12-25T10:00:00Z',
        },
      });
      expect(
        phrasesPaiementAVerifier(p),
        contains(v.contesteGagne(le: '25 décembre 2026')),
      );
      expect(p.enVerification, isTrue);
      expect(p.aCompter, isNotNull);
    });

    test(
      'clos avec un motif, puis rendu en entier : le dossier dit le rendu',
      () {
        expect(
          _phrases(const <String, dynamic>{
            'clos_le': '2026-12-25T10:00:00Z',
            'clos_comment': 'motif',
            'clos_motif': 'Vu avec la famille',
            'rendu_mineur': 4000,
            'reste_mineur': 0,
          }),
          allOf(contains('Déjà rendu'), isNot(contains('ni compté'))),
        );
      },
    );

    test('clos avec un motif : la somme n est ni rendue ni comptee', () {
      const Map<String, dynamic> clos = <String, dynamic>{
        'clos_le': '2026-12-25T10:00:00Z',
        'clos_comment': 'motif',
        'clos_motif': 'Vu avec la famille',
      };
      expect(
        _phrases(clos),
        allOf(contains('40'), contains('ni rendus ni comptés')),
      );
      // Une part rendue se dit, puis ce que le reste est devenu.
      expect(
        _phrases(<String, dynamic>{
          ...clos,
          'rendu_mineur': 1500,
          'reste_mineur': 2500,
        }),
        allOf(contains('Déjà rendu'), contains(v.motifSansReste)),
      );
      // Reste inconnu : jamais zero, jamais passe sous silence.
      expect(
        _phrases(<String, dynamic>{...clos, 'reste_mineur': null}),
        contains(v.motifSansReste),
      );
      for (final Map<String, dynamic> autre in <Map<String, dynamic>>[
        <String, dynamic>{...clos, 'reste_mineur': 0},
        <String, dynamic>{...clos, 'clos_comment': 'rendu'},
        <String, dynamic>{...clos, 'clos_comment': 'compte'},
        const <String, dynamic>{},
      ]) {
        expect(_phrases(autre), isNot(contains('ni compté')));
      }
    });

    test('la banque tient l argent : il ne se compte pas, et le dossier dit '
        'pourquoi', () {
      Map<String, dynamic> litige(String statut) => <String, dynamic>{
        'contestation': <String, dynamic>{
          'statut': statut,
          'montant_mineur': 4000,
          'devise': 'USD',
          'ouvert_le': '2026-12-24T10:00:00Z',
        },
      };
      expect(_p(litige('ouvert')).aCompter, isNull);
      expect(_phrases(litige('ouvert')), contains(v.compterConteste));
      expect(_p(litige('ouvert')).aClore, isFalse);
      expect(_p(litige('perdu')).aClore, isTrue);
      expect(_p(litige('perdu')).aCompter, isNull);
      expect(_phrases(litige('perdu')), contains(v.comptePerdu));
      for (final String libre in <String>[
        'gagne',
        'enquete',
        'enquete_close',
      ]) {
        expect(_p(litige(libre)).aCompter, isNotNull, reason: libre);
        expect(
          _phrases(litige(libre)),
          isNot(anyOf(contains(v.compterConteste), contains(v.comptePerdu))),
          reason: libre,
        );
      }
    });

    test('« À vérifier » : ni un essai, ni un argent que la banque tient', () {
      EtatPaiementEleve etat(Map<String, dynamic> change) => PaiementFiche(
        etat: EtatPaiementEleve.aPayer,
        dejaPaye: false,
        aVerifier: <PaiementAVerifierFiche>[_p(change)],
      ).etatLu;
      expect(etat(const <String, dynamic>{}), EtatPaiementEleve.aVerifier);
      for (final Map<String, dynamic> change in <Map<String, dynamic>>[
        <String, dynamic>{'essai': true},
        <String, dynamic>{'clos_le': '2026-12-25T10:00:00Z'},
        for (final String statut in <String>['ouvert', 'perdu'])
          <String, dynamic>{
            'contestation': <String, dynamic>{
              'statut': statut,
              'montant_mineur': 4000,
              'devise': 'USD',
              'ouvert_le': '2026-12-24T12:00:00Z',
              'clos_le': null,
            },
          },
      ]) {
        expect(etat(change), EtatPaiementEleve.aPayer, reason: '$change');
      }
    });

    test('compter : jamais sans l accord du serveur ; son refus se dit', () {
      expect(
        _p(const <String, dynamic>{'peut_etre_compte': false}).aCompter,
        isNull,
      );
      expect(
        _p(const <String, dynamic>{'peut_etre_compte': null}).aCompter,
        isNull,
      );
      for (final (String refus, String phrase) in <(String, String)>[
        ('contestation', v.refus.contestation),
        ('devise', v.refus.autreDevise),
        ('somme_inconnue', v.compterInconnu),
      ]) {
        final Map<String, dynamic> change = <String, dynamic>{
          'peut_etre_compte': false,
          'refus_compte': refus,
        };
        expect(_phrases(change), contains(phrase), reason: refus);
        // Clos : il n'y a plus rien a compter, la raison se tait.
        expect(
          _phrases(<String, dynamic>{
            ...change,
            'clos_le': '2026-12-25T10:00:00Z',
            'issue': 'motif',
          }),
          isNot(contains(phrase)),
          reason: refus,
        );
      }
    });

    test('clos : ce que l eleve doit encore, dit par le serveur seul', () {
      const Map<String, dynamic> clos = <String, dynamic>{
        'clos_le': '2026-12-25T10:00:00Z',
        'issue': 'motif',
        'clos_comment': 'motif',
      };
      expect(
        _phrases(<String, dynamic>{
          ...clos,
          'a_jour': false,
          'reste_a_payer_mineur': 5500,
          'reste_a_payer_devise': 'USD',
          'date_limite': '2027-01-10',
        }),
        contains('au plus tard le 10 janvier 2027'),
      );
      expect(
        _phrases(<String, dynamic>{...clos, 'a_jour': true}),
        contains(v.aJourEleve),
      );
      expect(
        _phrases(<String, dynamic>{
          ...clos,
          'a_jour': false,
          'reste_a_payer_mineur': 0,
          'reste_a_payer_devise': 'USD',
          'frais_mineur': 1500,
        }),
        allOf(contains('sans date limite'), isNot(contains(v.aJourEleve))),
      );
      expect(
        _phrases(clos),
        isNot(anyOf(contains(v.aJourEleve), contains('Reste à payer'))),
      );
    });

    test('clos parce que la banque a repris l argent', () {
      expect(
        _phrases(const <String, dynamic>{
          'clos_le': '2026-12-25T10:00:00Z',
          'clos_comment': 'conteste',
        }),
        allOf(
          contains('la banque a repris'),
          isNot(contains('ni rendu')),
          isNot(contains('null')),
        ),
      );
    });

    test('peut-etre le meme argent : ouvert, avant de compter ; clos, avant '
        'de clore', () {
      const Map<String, dynamic> double = <String, dynamic>{
        'double_possible_mineur': 4000,
      };
      expect(
        _phrases(double),
        allOf(
          contains('avant de compter'),
          isNot(contains('Remboursé en entier')),
        ),
      );
      expect(
        _phrases(const <String, dynamic>{
          ...double,
          'clos_le': '2026-12-25T10:00:00Z',
          'clos_comment': 'rendu',
        }),
        contains('Remboursé en entier'),
      );
      // Clos par compte : « remboursé » serait faux.
      expect(
        _phrases(const <String, dynamic>{
          ...double,
          'clos_le': '2026-12-25T10:00:00Z',
          'clos_comment': 'compte',
          'issue': 'compte',
        }),
        allOf(contains('même argent'), isNot(contains('Remboursé'))),
      );
    });

    test('essai, banque, contestation et double se disent', () {
      Map<String, dynamic> litige(String statut) => <String, dynamic>{
        'contestation': <String, dynamic>{
          'statut': statut,
          'montant_mineur': 4000,
          'devise': 'USD',
          'ouvert_le': '2026-12-24T10:00:00Z',
          'clos_le': '2026-12-25T10:00:00Z',
        },
      };
      expect(
        _phrases(const <String, dynamic>{'essai': true}),
        contains(v.essai),
      );
      expect(
        _phrases(const <String, dynamic>{'rouvert_le': '2026-12-25T10:00:00Z'}),
        contains('refusé le remboursement'),
      );
      final Set<String> dites = <String>{
        for (final String s in <String>[
          'enquete',
          'enquete_close',
          'ouvert',
          'gagne',
          'perdu',
        ])
          phrasesPaiementAVerifier(_p(litige(s))).last,
      };
      expect(dites, hasLength(5));
      // Une contestation en cours : le dossier la dit, et un paiement deja clos
      // garde comment il l'a ete.
      final PaiementAVerifierFiche enCours = _p(<String, dynamic>{
        ...litige('ouvert'),
        'issue': 'contestation',
      });
      expect(enCours.issueLue, isNull);
      expect(enCours.enVerification, isFalse);
      expect(
        phrasesPaiementAVerifier(enCours).join(' '),
        contains('La famille conteste ce paiement'),
      );
      expect(
        _p(<String, dynamic>{
          ...litige('ouvert'),
          'issue': 'contestation',
          'clos_le': '2026-12-25T10:00:00Z',
          'clos_comment': 'rendu',
        }).issueLue,
        'rendu',
      );
      expect(
        _phrases(const <String, dynamic>{'double_possible_mineur': 4000}),
        contains('même argent'),
      );
    });
  });

  group('le dossier', () {
    testWidgets('sans la cle : la section comme avant, aucune zone neuve', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Port(null));
      expect(find.byKey(SectionPaiementFiche.cle), findsOneWidget);
      expect(find.byType(PaiementsAVerifierFiche), findsNothing);
      await _toucher(
        tester,
        find.byKey(SectionPaiementFiche.cleGeste('demander')),
      );
      expect(find.text(t.admin.ficheEleve.paiement.rienPhrase), findsOneWidget);
    });

    testWidgets('la phrase et les deux gestes ; aucun ne rembourse', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Port(<Map<String, dynamic>>[_ouvert]));
      expect(
        find.byKey(PaiementsAVerifierFiche.clePhrase('c1')),
        findsOneWidget,
      );
      expect(find.text(v.compter), findsOneWidget);
      expect(find.text(v.clore), findsOneWidget);
      expect(find.text('Rembourser'), findsNothing);
      await _toucher(
        tester,
        find.byKey(SectionPaiementFiche.cleGeste('demander')),
      );
      // « Aucune facture ne reste a payer » serait faux.
      expect(find.text(v.demandePhrase), findsOneWidget);
      expect(find.text(t.admin.ficheEleve.paiement.rienPhrase), findsNothing);
    });

    for (final (String cas, Map<String, dynamic> change, bool ouvert)
        in <(String, Map<String, dynamic>, bool)>[
          ('ouvert', const <String, dynamic>{}, true),
          (
            'clos',
            const <String, dynamic>{
              'clos_le': '2026-12-25T10:00:00Z',
              'clos_comment': 'motif',
            },
            false,
          ),
        ]) {
      testWidgets('l etat du paiement ne contredit pas la section : $cas', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          _Port(<Map<String, dynamic>>[
            <String, dynamic>{..._ouvert, ...change},
          ]),
        );
        final StatusPill pastille = tester.widget<StatusPill>(
          find.byKey(SectionPaiementFiche.cleEtat),
        );
        expect(
          pastille.libelle,
          ouvert ? 'À vérifier' : t.admin.ficheEleve.paiement.aPayer,
        );
      });
    }

    for (final (String etat, bool redevient) in <(String, bool)>[
      ('a_payer', true),
      ('en_retard', true),
      ('paye', false),
      ('exonere', false),
    ]) {
      testWidgets('clore : « redevient a payer » seulement si c est vrai : '
          '$etat', (WidgetTester tester) async {
        await _monter(
          tester,
          _Port(<Map<String, dynamic>>[_ouvert], etat: etat),
        );
        expect(
          find.text(v.cloreAide),
          redevient ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(v.cloreAideSansDette),
          redevient ? findsNothing : findsOneWidget,
        );
        await _toucher(
          tester,
          find.byKey(PaiementsAVerifierFiche.cleClore('c1')),
        );
        expect(
          find.descendant(
            of: find.byType(FeuilleConfirmation),
            matching: find.text(redevient ? v.cloreAide : v.cloreAideSansDette),
          ),
          findsOneWidget,
        );
      });
    }

    for (final (int reste, bool redevient) in <(int, bool)>[
      (5500, true),
      (0, false),
    ]) {
      testWidgets(
        'clore : la somme due dite par le serveur passe avant l etat : '
        '$reste',
        (WidgetTester tester) async {
          await _monter(
            tester,
            _Port(<Map<String, dynamic>>[
              <String, dynamic>{
                ..._ouvert,
                'a_jour': reste == 0,
                'reste_a_payer_mineur': reste,
                'reste_a_payer_devise': 'USD',
              },
            ], etat: redevient ? 'paye' : 'a_payer'),
          );
          expect(
            find.text(v.cloreAide),
            redevient ? findsOneWidget : findsNothing,
          );
        },
      );
    }

    testWidgets('conteste : ni « Compter » ni « Clore », la raison a leur '
        'place', (WidgetTester tester) async {
      await _monter(
        tester,
        _Port(<Map<String, dynamic>>[
          <String, dynamic>{
            ..._ouvert,
            'contestation': const <String, dynamic>{
              'statut': 'ouvert',
              'montant_mineur': 4000,
              'devise': 'USD',
              'ouvert_le': '2026-12-24T10:00:00Z',
            },
          },
        ]),
      );
      expect(
        find.byKey(PaiementsAVerifierFiche.cleCompter('c1')),
        findsNothing,
      );
      expect(find.text(v.compterConteste), findsOneWidget);
      expect(find.byKey(PaiementsAVerifierFiche.cleClore('c1')), findsNothing);
    });

    testWidgets('perdue pour une partie, cas ouvert : « Clore » reste, pas « '
        'Compter » ; seule la somme reprise est dite', (
      WidgetTester tester,
    ) async {
      final Map<String, dynamic> cas = <String, dynamic>{
        ..._ouvert,
        'issue': 'contestation_perdue',
        'peut_etre_compte': false,
        'refus_compte': 'contestation',
        'a_jour': false,
        'reste_a_payer_mineur': 5500,
        'reste_a_payer_devise': 'USD',
        'contestation': const <String, dynamic>{
          'statut': 'perdu',
          'montant_mineur': 1500,
          'devise': 'USD',
          'ouvert_le': '2026-12-24T10:00:00Z',
          'clos_le': '2026-12-25T10:00:00Z',
        },
      };
      await _monter(tester, _Port(<Map<String, dynamic>>[cas]));
      expect(
        find.byKey(PaiementsAVerifierFiche.cleClore('c1')),
        findsOneWidget,
      );
      expect(
        find.byKey(PaiementsAVerifierFiche.cleCompter('c1')),
        findsNothing,
      );
      expect(find.text(v.cloreAideSansDette), findsOneWidget);
      expect(
        phrasesPaiementAVerifier(PaiementAVerifierFiche.depuisJson(cas)!)
            .join('\n'),
        allOf(
          matches(RegExp(r'la banque a repris 15\D')),
          contains(v.comptePerdu),
          isNot(contains("a repris l'argent")),
          isNot(contains('cet argent')),
          isNot(contains('rembours')),
        ),
      );
    });

    test('perdue pour une partie, clos avec un motif : le motif reste dit', () {
      expect(
        _phrases(const <String, dynamic>{
          'clos_le': '2026-12-25T10:00:00Z',
          'clos_comment': 'motif',
          'clos_motif': 'Vu avec la famille',
          'issue': 'contestation_perdue',
          'contestation': <String, dynamic>{
            'statut': 'perdu',
            'montant_mineur': 1500,
            'devise': 'USD',
            'ouvert_le': '2026-12-24T10:00:00Z',
          },
        }),
        allOf(
          contains('Vu avec la famille'),
          isNot(contains("a repris l'argent")),
        ),
      );
    });

    testWidgets('une question devenue contestation : le dossier relu ne garde '
        'ni l ancienne phrase ni « Clore »', (WidgetTester tester) async {
      Map<String, dynamic> cas(String statut) => <String, dynamic>{
        ..._ouvert,
        'contestation': <String, dynamic>{
          'statut': statut,
          'montant_mineur': 4000,
          'devise': 'USD',
          'ouvert_le': '2026-12-24T10:00:00Z',
        },
      };
      final _Port port = _Port(<Map<String, dynamic>>[cas('enquete')]);
      await _monter(tester, port);
      expect(find.textContaining('pose une question'), findsOneWidget);
      await _toucher(
        tester,
        find.byKey(PaiementsAVerifierFiche.cleClore('c1')),
      );
      port.liste![0] = cas('ouvert');
      await tester.enterText(_motif, 'Vu avec la famille');
      await tester.pumpAndSettle();
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      Navigator.of(tester.element(find.text(v.cloreFait))).pop();
      await tester.pumpAndSettle();
      expect(find.textContaining('pose une question'), findsNothing);
      expect(find.textContaining('La famille conteste'), findsOneWidget);
      expect(find.byKey(PaiementsAVerifierFiche.cleClore('c1')), findsNothing);
    });

    testWidgets('peut-etre le meme argent : la fiche le dit avant d envoyer, '
        'et se tait sans double', (WidgetTester tester) async {
      for (final int mineur in <int>[4000, 0]) {
        await _monter(
          tester,
          _Port(<Map<String, dynamic>>[
            <String, dynamic>{..._ouvert, 'double_possible_mineur': mineur},
          ]),
          saisie: _Saisie(),
        );
        await _toucher(
          tester,
          find.byKey(PaiementsAVerifierFiche.cleCompter('c1')),
        );
        expect(
          find.byKey(FeuillePaiement.cleDouble),
          mineur > 0 ? findsOneWidget : findsNothing,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    for (final (String cas, bool? sans, String tranche, String? phrase)
        in <(String, bool?, String, String?)>[
          ('enfant', true, 'enfant', v.sansGarantieEnfant),
          ('adulte', true, 'adulte', v.sansGarantieEleve),
          ('faux', false, 'enfant', null),
          ('absent', null, 'enfant', null),
        ]) {
      testWidgets('sans classe : la fiche « Compter » le dit avant le geste, '
          '$cas', (WidgetTester tester) async {
        await _monter(
          tester,
          _Port(<Map<String, dynamic>>[
            <String, dynamic>{..._ouvert, 'sans_garantie': ?sans},
          ], tranche: tranche),
          saisie: _Saisie(),
        );
        expect(find.textContaining('pas encore de classe'), findsNothing);
        await _toucher(
          tester,
          find.byKey(PaiementsAVerifierFiche.cleCompter('c1')),
        );
        expect(
          find.textContaining('pas encore de classe'),
          phrase == null ? findsNothing : findsOneWidget,
        );
        if (phrase != null) expect(find.text(phrase), findsOneWidget);
      });
    }

    testWidgets('regarder n ecrit rien', (WidgetTester tester) async {
      final _Port port = _Port(<Map<String, dynamic>>[_ouvert]);
      final _Saisie saisie = _Saisie();
      await _monter(tester, port, saisie: saisie);
      expect(port.clotures, isEmpty);
      expect(saisie.envois, isEmpty);
    });

    testWidgets('compter : la reference se lit et ne se change pas, et part '
        'telle quelle', (WidgetTester tester) async {
      final _Saisie saisie = _Saisie(
        const RefusPaiement(MotifRefusPaiement.plusQueReste),
      );
      final _Port port = _Port(<Map<String, dynamic>>[_ouvert]);
      await _monter(tester, port, saisie: saisie);
      await _toucher(
        tester,
        find.byKey(PaiementsAVerifierFiche.cleCompter('c1')),
      );
      expect(find.byKey(FeuillePaiement.cleReference), findsNothing);
      expect(find.byKey(FeuillePaiement.cleReferenceImposee), findsOneWidget);
      await _toucher(tester, find.byKey(FeuillePaiement.cleEnregistrer));
      expect(saisie.envois.single, (const Montant(4000, 'USD'), 'RWY-TEST-7'));
      // La vraie cause, avec le reste.
      expect(find.textContaining('Il reste'), findsOneWidget);
      expect(find.text(t.admin.finance.pai.refusInvalide), findsNothing);
    });

    testWidgets('clore : un motif trop court ne part pas ; un bon motif part, '
        'et le dossier se relit', (WidgetTester tester) async {
      final Completer<bool> attente = Completer<bool>();
      final _Port port = _Port(<Map<String, dynamic>>[
        _ouvert,
      ], attente: attente);
      await _monter(tester, port);
      final int avant = port.lectures;
      await _toucher(
        tester,
        find.byKey(PaiementsAVerifierFiche.cleClore('c1')),
      );
      await tester.enterText(_motif, 'abc');
      await tester.pumpAndSettle();
      await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
      expect(port.clotures, isEmpty);
      expect(find.textContaining(v.refus.motif), findsWidgets);
      await tester.enterText(_motif, 'Vu avec la famille');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(FeuilleConfirmation.cleConfirmer));
      await tester.pump();
      // L'envoi attend : rien n'est annonce avant la reponse.
      expect(find.text(v.cloreFait), findsNothing);
      attente.complete(true);
      await tester.pumpAndSettle();
      expect(port.clotures, <(String, String)>[('c1', 'Vu avec la famille')]);
      expect(find.text(v.cloreFait), findsOneWidget);
      Navigator.of(tester.element(find.text(v.cloreFait))).pop();
      await tester.pumpAndSettle();
      expect(port.lectures, greaterThan(avant));
    });

    for (final (MotifRefusCloture motif, String phrase)
        in <(MotifRefusCloture, String)>[
          (MotifRefusCloture.droits, v.refus.droits),
          (MotifRefusCloture.introuvable, v.refus.introuvable),
          (MotifRefusCloture.contestation, v.refus.clotureContestee),
        ]) {
      testWidgets('clore refuse, ${motif.name} : la vraie cause', (
        WidgetTester tester,
      ) async {
        final _Port port = _Port(<Map<String, dynamic>>[
          _ouvert,
        ], refus: RefusCloture(motif));
        await _monter(tester, port);
        await _toucher(
          tester,
          find.byKey(PaiementsAVerifierFiche.cleClore('c1')),
        );
        await tester.enterText(_motif, 'Vu avec la famille');
        await tester.pumpAndSettle();
        await _toucher(tester, find.byKey(FeuilleConfirmation.cleConfirmer));
        expect(port.clotures.single, ('c1', 'Vu avec la famille'));
        expect(find.textContaining(phrase), findsWidgets);
      });
    }

    testWidgets('hors ligne : aucun geste ne s ouvre', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Port(<Map<String, dynamic>>[_ouvert]),
        horsLigne: true,
      );
      await _toucher(
        tester,
        find.byKey(PaiementsAVerifierFiche.cleClore('c1')),
      );
      expect(find.byType(FeuilleConfirmation), findsNothing);
    });
  });

  group('les refus du serveur, lus dans leur message', () {
    test('compter', () {
      expect(
        <MotifRefusPaiement?>[
          motifAVerifier("cette reference est celle d'une autre famille"),
          motifAVerifier('ce paiement est deja verifie'),
          motifAVerifier('paiement recu dans une autre devise'),
          motifAVerifier('plus que ce qui reste de ce paiement'),
          motifAVerifier("paiement d'essai : aucun argent recu"),
          motifAVerifier('montant invalide'),
        ],
        <MotifRefusPaiement?>[
          MotifRefusPaiement.autreFamille,
          MotifRefusPaiement.dejaVerifie,
          MotifRefusPaiement.autreDevise,
          MotifRefusPaiement.plusQueReste,
          MotifRefusPaiement.essai,
          null,
        ],
      );
      expect(<String?>{
        for (final MotifRefusPaiement m in <MotifRefusPaiement>[
          MotifRefusPaiement.autreFamille,
          MotifRefusPaiement.dejaVerifie,
          MotifRefusPaiement.autreDevise,
          MotifRefusPaiement.plusQueReste,
          MotifRefusPaiement.contestation,
          MotifRefusPaiement.essai,
        ])
          phraseRefusAVerifier(m),
      }, hasLength(6));
      expect(phraseRefusAVerifier(MotifRefusPaiement.invalide), isNull);
    });

    test('clore', () {
      MotifRefusCloture? de(String code) =>
          refusClotureDe(PostgrestException(message: 'x', code: code))?.motif;
      expect(de('42501'), MotifRefusCloture.droits);
      expect(de('22023'), MotifRefusCloture.motif);
      expect(de('P0002'), MotifRefusCloture.introuvable);
      expect(de('PV001'), MotifRefusCloture.contestation);
      expect(de('57014'), isNull);
    });

    test('les messages lus sont ceux des migrations du lot', () {
      // Un mot change dans la base rendrait la phrase generique.
      for (final String m in <String>[
        "cette reference est celle d''une autre famille",
        'ce paiement est deja verifie',
        'paiement recu dans une autre devise',
        'plus que ce qui reste de ce paiement',
        "paiement d''essai : aucun argent recu",
        "ERRCODE = 'PV001'",
        "'peut_etre_compte'",
        "'refus_compte'",
        "'sans_garantie'",
        "'reste_a_payer_mineur'",
        "'reste_a_payer_devise'",
        "'date_limite'",
        "'frais_mineur'",
        "'contestation_perdue'",
        "'verification'",
        "'aVerifier', x.id",
        "'paiement_peut_etre_compte_deux_fois'",
        "'paiement_rendu_peut_etre_compte'",
        "THEN 'contestation'",
        "AND v.compte_mineur = 0 THEN 'rendu'",
        "'double_possible_mineur'",
        "'rouvert_le'",
        "'enquete_close'",
        "'gagne'",
      ]) {
        expect(_migrations(), contains(m), reason: m);
      }
      // Retires : l'ecran ne les lit plus, le serveur ne les envoie plus.
      for (final String m in <String>[
        "'double_mineur'",
        "'paiement_rendu_et_compte'",
      ]) {
        expect(_migrations(), isNot(contains(m)), reason: m);
      }
    });
  });
}
