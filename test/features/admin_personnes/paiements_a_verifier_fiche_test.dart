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
  'double_mineur': 0,
  'double_possible_mineur': 0,
  'rouvert_le': null,
  'contestation': null,
  'clos_le': null,
  'clos_comment': null,
  'clos_par': null,
  'clos_motif': null,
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
  _Port(this.liste, {this.refus, this.attente});

  final List<Map<String, dynamic>>? liste;
  final Object? refus;
  final Completer<bool>? attente;
  final List<(String, String)> clotures = <(String, String)>[];
  int lectures = 0;

  @override
  Future<FicheEleveDirection?> lire(String eleveId) async {
    lectures++;
    return FicheEleveDirection.depuisJson(<String, dynamic>{
      'identite': const <String, dynamic>{
        'id': 'e1',
        'matricule': 'RA-26-4817',
        'prenom': 'Yasmine',
        'nom': 'Benali',
        'tranche': 'enfant',
        'etat_compte': 'active',
      },
      'classes': const <Object>[],
      'presences': const <String, dynamic>{'total': 0, 'dernieres': <Object>[]},
      'paiement': <String, dynamic>{
        'etat': 'a_payer',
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

    test('clore : ouvert, ou de l argent compte et rendu a la fois', () {
      const Map<String, dynamic> clos = <String, dynamic>{
        'clos_le': '2026-12-25T10:00:00Z',
        'clos_comment': 'rendu',
      };
      expect(_p().aClore, isTrue);
      expect(_p(clos).aClore, isFalse);
      expect(
        _p(const <String, dynamic>{...clos, 'double_mineur': 100}).aClore,
        isTrue,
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
      expect(
        _phrases(const <String, dynamic>{'double_mineur': 4000}),
        contains(v.double(montant: r'X').split('X').last),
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
          motifAVerifier('montant invalide'),
        ],
        <MotifRefusPaiement?>[
          MotifRefusPaiement.autreFamille,
          MotifRefusPaiement.dejaVerifie,
          MotifRefusPaiement.autreDevise,
          MotifRefusPaiement.plusQueReste,
          null,
        ],
      );
      expect(<String?>{
        for (final MotifRefusPaiement m in <MotifRefusPaiement>[
          MotifRefusPaiement.autreFamille,
          MotifRefusPaiement.dejaVerifie,
          MotifRefusPaiement.autreDevise,
          MotifRefusPaiement.plusQueReste,
        ])
          phraseRefusAVerifier(m),
      }, hasLength(4));
      expect(phraseRefusAVerifier(MotifRefusPaiement.invalide), isNull);
    });

    test('clore', () {
      MotifRefusCloture? de(String code) =>
          refusClotureDe(PostgrestException(message: 'x', code: code))?.motif;
      expect(de('42501'), MotifRefusCloture.droits);
      expect(de('22023'), MotifRefusCloture.motif);
      expect(de('P0002'), MotifRefusCloture.introuvable);
      expect(de('57014'), isNull);
    });

    test('les messages lus sont ceux des migrations du lot', () {
      // Un mot change dans la base rendrait la phrase generique.
      for (final String m in <String>[
        "cette reference est celle d''une autre famille",
        'ce paiement est deja verifie',
        'paiement recu dans une autre devise',
        'plus que ce qui reste de ce paiement',
      ]) {
        expect(_migrations(), contains(m), reason: m);
      }
    });
  });
}
