// FN-115c (pilote, 02/11/2026) : « Rembourser » dans le menu « ... » de la
// ligne d'un eleve de Finance > Paiements.
//
// - le menu n'existe que pour un eleve que le serveur dit remboursable ;
// - la feuille montre le montant propose par le serveur et son detail (rien
//   n'est calcule ici) ;
// - un double toucher sur « Rembourser » ne confirme et n'envoie qu'une fois ;
//   « Reessayer » apres une coupure rejoue la meme cle et la meme demande ;
// - un envoi note comme refuse se dit sans affirmer que rien n'est parti, et ne
//   se rejoue pas d'ici ;
// - un refus du serveur dit pourquoi : la somme se relit, et « Rembourser 0 »
//   n'existe pas ;
// - l'adaptateur Supabase decode la reponse du serveur.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_saisis.dart';
import 'package:rewayah_academy/core/capacites/port_remboursements_direction.dart';
import 'package:rewayah_academy/core/capacites/port_validations_finance.dart';
import 'package:rewayah_academy/core/capacites/remboursements_direction_supabase.dart';
import 'package:rewayah_academy/core/comptable/modeles_comptable.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/ligne_cle_valeur.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/remboursement_direction.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, PostgrestException;

import '../../support/harnais.dart';
import '../foyer/support_remboursement.dart' show refusBase;
import 'a_valider/support_remboursement_direction.dart';

class _SansValidations implements PortValidationsFinance {
  @override
  Future<List<DemandeValidation>> demandes(FiltreDemandesValidation filtre) =>
      Future<List<DemandeValidation>>.value(const <DemandeValidation>[]);

  @override
  Future<DemandeValidation> decider({
    required String demandeId,
    required DecisionValidation decision,
    required String cleIdempotence,
    String? motif,
  }) => throw UnimplementedError();

  @override
  Future<List<EntreeJournal>> journal(String demandeId) =>
      Future<List<EntreeJournal>>.value(const <EntreeJournal>[]);
}

final PaiementRemboursable _paiement = PaiementRemboursable(
  commandeId: 'c1',
  reference: 'RA-REC-1',
  payeLe: DateTime(2026, 11, 1, 10),
  paye: const Montant(5500, 'USD'),
  propose: const Montant(4654, 'USD'),
  regle: RegleRemboursement.delai,
  seancesSuivies: 2,
  prixSeance: const Montant(423, 'USD'),
  delaiJours: 7,
);

class _Remboursements implements PortRemboursementsDirection {
  _Remboursements({
    this.issues = const <Object>[IssueRemboursement.envoye],
    this.attente,
    PaiementRemboursable? paiement,
  }) : paiement = paiement ?? _paiement;

  final PaiementRemboursable paiement;
  final Set<String> remboursables = const <String>{'e2'};
  final List<Object> issues;
  final Completer<String>? attente;
  final List<String> cles = <String>[];
  final List<String> envois = <String>[];
  int lectures = 0;

  @override
  Future<Set<String>> elevesRemboursables() async {
    lectures++;
    return remboursables;
  }

  @override
  Future<List<PaiementRemboursable>> paiements(String profilId) async =>
      <PaiementRemboursable>[paiement];

  @override
  Future<String> confirmer({
    required String commandeId,
    required String profilId,
    required Montant montant,
    required String cle,
  }) {
    cles.add(cle);
    return attente?.future ?? Future<String>.value('d1');
  }

  @override
  Future<DemandeValidation> decider({
    required String demandeId,
    required bool accepter,
    required String cle,
    Montant? montant,
    bool? resteEnClasse,
    String? motif,
    String? reference,
  }) => throw UnimplementedError();

  @override
  Future<DemandeValidation> rendre({
    required String paiementId,
    required RaisonRemboursement raison,
    required String cle,
    Montant? montant,
    String? mot,
    bool? resteEnClasse,
    String? reference,
  }) => throw UnimplementedError();

  @override
  Future<IssueRemboursement> envoyer(String demandeId) {
    envois.add(demandeId);
    final Object r = issues[envois.length - 1];
    return r is IssueRemboursement
        ? Future<IssueRemboursement>.value(r)
        : Future<IssueRemboursement>.error(r);
  }
}

const ElevePourPaiement _bilal = ElevePourPaiement(
  profilId: 'e2',
  prenom: 'Bilal',
  nom: 'F1',
  matricule: 'RA-26-4817',
  resteAPayer: Montant(0, 'USD'),
);

const ElevePourPaiement _yasmine = ElevePourPaiement(
  profilId: 'e1',
  prenom: 'Yasmine',
  nom: 'F1',
  matricule: 'RA-26-1203',
  resteAPayer: Montant(0, 'USD'),
);

class _Port implements PortPaiementsSaisis {
  @override
  Future<List<ElevePourPaiement>> eleves() async => const <ElevePourPaiement>[
    _bilal,
    _yasmine,
  ];

  @override
  Future<FacturesEmises> emettreFactures(DateTime mois) =>
      throw UnimplementedError();

  @override
  Future<PaiementEnregistre> enregistrer({
    required String profilId,
    required Montant montant,
    required String cle,
    String? reference,
  }) => throw UnimplementedError();
}

Widget _hote(
  PortPaiementsSaisis port, {
  PortRemboursementsDirection? remboursements,
  double echelle = 1,
  Brightness luminosite = Brightness.light,
  TextDirection sens = TextDirection.ltr,
  bool horsLigne = false,
}) => ProviderScope(
  overrides: <Override>[
    serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
    horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    sansPersonneConnectee(),
    portPaiementsSaisisProvider.overrideWithValue(port),
    portValidationsFinanceProvider.overrideWithValue(_SansValidations()),
    if (remboursements != null)
      portRemboursementsDirectionProvider.overrideWithValue(remboursements),
  ],
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
      themeMode: luminosite == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (BuildContext context, Widget? app) => Directionality(
        textDirection: sens,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(echelle)),
          child: app!,
        ),
      ),
      home: const Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: PaiementsBloc(),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _monter(WidgetTester tester, Widget hote) async {
  tester.view.physicalSize = const Size(1440, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(hote);
  await tester.pumpAndSettle();
}

Future<void> _ouvrirFeuille(WidgetTester tester) async {
  await tester.tap(find.byKey(PaiementsBloc.cleMenuEleve('e2')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.admin.finance.pai.rembourser).last);
  await tester.pumpAndSettle();
}

/// La seconde confirmation : « Oui, rembourser ».
Future<void> _oui(WidgetTester tester) async {
  await tester.tap(find.text(t.admin.finance.pai.rembOui));
  await tester.pumpAndSettle();
}

/// L'adaptateur de l'application, branche sur [s].
RemboursementsDirectionSupabase source(ServeurDirection s) =>
    RemboursementsDirectionSupabase.avecAppels(s.appeler, s.envoyer);

/// La base d'avant, avec ces [paiements].
ServeurDirection _baseDAvant([List<Object?>? paiements]) =>
    ServeurDirection(demandes: <Map<String, dynamic>>[])
      ..baseDAvant = true
      ..eleves = <String>['e2']
      ..paiementsDAvant = paiements ?? <Object?>[paiementDAvant()];

/// Un montant tel que l'ecran l'ecrit.
String _argent(int mineur) => formaterMontant(Montant(mineur, 'USD'));

void main() {
  testWidgets(
    'le menu « Rembourser » n existe que pour un eleve remboursable',
    (WidgetTester tester) async {
      await _monter(tester, _hote(_Port(), remboursements: _Remboursements()));
      expect(find.byKey(PaiementsBloc.cleMenuEleve('e2')), findsOneWidget);
      expect(find.byKey(PaiementsBloc.cleMenuEleve('e1')), findsNothing);
    },
  );

  testWidgets('sans source : aucun menu', (WidgetTester tester) async {
    await _monter(tester, _hote(_Port()));
    expect(find.byKey(PaiementsBloc.cleMenuEleve('e2')), findsNothing);
  });

  testWidgets('la feuille dit le montant du serveur et son detail ; un double '
      'toucher ne rembourse qu une fois', (WidgetTester tester) async {
    final Completer<String> attente = Completer<String>();
    final _Remboursements port = _Remboursements(attente: attente);
    await _monter(tester, _hote(_Port(), remboursements: port));
    await _ouvrirFeuille(tester);
    final p = t.admin.finance.pai;
    expect(
      find.text(formaterMontant(const Montant(4654, 'USD'))),
      findsWidgets,
    );
    expect(
      find.text(
        p.rembFois(n: 2, prix: formaterMontant(const Montant(423, 'USD'))),
      ),
      findsOneWidget,
    );
    expect(
      find.text(LibellesGroupe.insecable(p.rembRegleDelai(jours: 7))),
      findsOneWidget,
    );
    final Finder bouton = find.byKey(FeuilleRemboursement.cleConfirmer);
    // Un double appui rapide : le second tombe a cote de la seconde
    // confirmation, qui se ferme comme « Annuler » ; rien ne part.
    await tester.tap(bouton);
    await tester.pump();
    await tester.tap(bouton, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text(p.rembOui), findsNothing);
    expect(port.cles, isEmpty);
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(find.text(p.rembOui), findsOneWidget);
    await tester.tap(find.text(p.rembOui));
    await tester.pump();
    // Pendant l'envoi, le bouton ne repart pas.
    await tester.tap(bouton, warnIfMissed: false);
    await tester.pump();
    attente.complete('d1');
    await tester.pumpAndSettle();
    expect(port.cles, hasLength(1));
    expect(port.envois, <String>['d1']);
    expect(find.byKey(FeuilleRemboursement.cleEnvoye), findsOneWidget);
  });

  testWidgets('apres une coupure, « Reessayer » rejoue la meme demande', (
    WidgetTester tester,
  ) async {
    final _Remboursements port = _Remboursements(
      issues: <Object>[Exception('coupure'), IssueRemboursement.envoye],
    );
    await _monter(tester, _hote(_Port(), remboursements: port));
    await _ouvrirFeuille(tester);
    await tester.tap(find.byKey(FeuilleRemboursement.cleConfirmer));
    await tester.pumpAndSettle();
    await _oui(tester);
    expect(find.text(t.admin.finance.pai.rembErreur), findsOneWidget);
    // Rien ne dit que la banque l'a refuse.
    expect(find.text(t.admin.finance.pai.rembRefuseTitre), findsNothing);
    await tester.tap(find.byKey(FeuilleRemboursement.cleConfirmer));
    await tester.pumpAndSettle();
    // La demande deja confirmee repart sans seconde question.
    expect(find.text(t.admin.finance.pai.rembOui), findsNothing);
    // Une seule confirmation (la demande est gardee), deux envois de la
    // meme demande (idempotents chez le prestataire).
    expect(port.cles, hasLength(1));
    expect(port.envois, <String>['d1', 'd1']);
    expect(find.byKey(FeuilleRemboursement.cleEnvoye), findsOneWidget);
  });

  group('la feuille se ferme pendant l’envoi : l’issue se dit en haut, une '
      'fois, et la liste se relit', () {
    /// Confirme, ferme la feuille, puis laisse le serveur repondre.
    Future<(String?, NatureAvis)> fermer(
      WidgetTester tester,
      _Remboursements port, {
      Object? refus,
    }) async {
      await _monter(tester, _hote(_Port(), remboursements: port));
      await _ouvrirFeuille(tester);
      await tester.tap(find.byKey(FeuilleRemboursement.cleConfirmer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.admin.finance.pai.rembOui));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final BuildContext feuille = tester.element(
        find.byType(FeuilleRemboursement),
      );
      final ProviderContainer c = ProviderScope.containerOf(
        tester.element(find.byType(PaiementsBloc)),
      );
      Navigator.of(feuille).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FeuilleRemboursement), findsNothing);
      expect(c.read(avisEphemereProvider), isNull);
      final int avant = port.lectures;
      refus == null
          ? port.attente!.complete('d1')
          : port.attente!.completeError(refus);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(port.cles, hasLength(1));
      expect(port.lectures, greaterThan(avant));
      final (String?, NatureAvis) dit = (
        c.read(avisEphemereProvider),
        c.read(avisEphemereProvider.notifier).nature,
      );
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      return dit;
    }

    for (final IssueRemboursement parti in <IssueRemboursement>[
      IssueRemboursement.envoye,
      IssueRemboursement.rembourse,
    ]) {
      testWidgets('parti (${parti.name})', (WidgetTester tester) async {
        final p = t.admin.finance.pai;
        final _Remboursements port = _Remboursements(
          attente: Completer<String>(),
          issues: <Object>[parti],
        );
        expect(await fermer(tester, port), (
          '${p.rembEnvoyeTitre}. ${p.rembEnvoyePhrase}',
          NatureAvis.reussite,
        ));
        expect(port.envois, <String>['d1']);
      });
    }

    testWidgets('refuse par le prestataire', (WidgetTester tester) async {
      final p = t.admin.finance.pai;
      final _Remboursements port = _Remboursements(
        attente: Completer<String>(),
        issues: const <Object>[IssueRemboursement.refuse],
      );
      expect(await fermer(tester, port), (
        '${p.rembRefuseTitre}. ${p.rembRefusePhrase}',
        NatureAvis.echec,
      ));
      expect(port.envois, <String>['d1']);
    });

    testWidgets('refuse par la base : rien n’est enregistre, rien ne part', (
      WidgetTester tester,
    ) async {
      final _Remboursements port = _Remboursements(
        attente: Completer<String>(),
      );
      expect(
        await fermer(
          tester,
          port,
          refus: const RefusRemboursement(MotifRefusRemboursement.autre),
        ),
        (t.remboursement.direction.manque.panne, NatureAvis.echec),
      );
      expect(port.envois, isEmpty);
    });

    testWidgets('la fonction n’existe pas : rien n’a pu partir, et c’est dit', (
      WidgetTester tester,
    ) async {
      final _Remboursements port = _Remboursements(
        attente: Completer<String>(),
      );
      expect(
        await fermer(tester, port, refus: const CapaciteIndisponible('essai')),
        (t.remboursement.direction.manque.panne, NatureAvis.echec),
      );
      expect(port.envois, isEmpty);
    });

    for (final (String cas, bool aLaConfirmation) in <(String, bool)>[
      ('a la confirmation', true),
      ('a l’envoi', false),
    ]) {
      testWidgets('non confirme, coupe $cas : dit ou regarder, sans promettre '
          'de reprise', (WidgetTester tester) async {
        final _Remboursements port = _Remboursements(
          attente: Completer<String>(),
          issues: <Object>[Exception('coupure')],
        );
        final (String? dit, NatureAvis nature) = await fermer(
          tester,
          port,
          refus: aLaConfirmation ? Exception('coupure') : null,
        );
        expect(
          dit,
          t.admin.finance.pai.rembInconnuFerme(
            montant: _argent(4654),
            prenom: 'Bilal',
          ),
        );
        expect(nature, NatureAvis.echec);
        expect(port.envois, hasLength(aLaConfirmation ? 0 : 1));
      });
    }
  });

  // La base note « refuse » aussi quand la reponse du prestataire s'est perdue ;
  // et la meme cle y rend la meme demande, deja close : « Reessayer » ne ferait
  // rien.
  testWidgets('un envoi note comme refuse : ce qu on sait, et « Fermer » seul', (
    WidgetTester tester,
  ) async {
    final p = t.admin.finance.pai;
    final ServeurDirection serveur = _baseDAvant()
      ..suites = <EnvoiServeur>[EnvoiServeur.refuse, EnvoiServeur.envoye];
    await _monter(tester, _hote(_Port(), remboursements: source(serveur)));
    await _ouvrirFeuille(tester);
    await tester.tap(find.byKey(FeuilleRemboursement.cleConfirmer));
    await tester.pumpAndSettle();
    await _oui(tester);
    expect(find.byKey(FeuilleRemboursement.cleNonConfirme), findsOneWidget);
    expect(find.text(p.rembRefuseTitre), findsOneWidget);
    expect(find.text(p.rembRefusePhrase), findsOneWidget);
    expect(find.byKey(FeuilleRemboursement.cleConfirmer), findsNothing);
    expect(find.text(p.reessayer), findsNothing);
    await tester.tap(find.text(p.fermer));
    await tester.pumpAndSettle();
    // Rouverte, la feuille relit les paiements et tire une autre cle : c'est un
    // autre remboursement, que la direction confirme a son tour.
    await _ouvrirFeuille(tester);
    expect(find.byKey(FeuilleRemboursement.cleNonConfirme), findsNothing);
    await tester.tap(find.byKey(FeuilleRemboursement.cleConfirmer));
    await tester.pumpAndSettle();
    await _oui(tester);
    expect(find.byKey(FeuilleRemboursement.cleEnvoye), findsOneWidget);
    expect(<Object?>{
      for (final Map<String, dynamic> x in serveur.recus(
        'remboursement_confirmer',
      ))
        x['p_cle'],
    }, hasLength(2));
  });

  group('la base d’avant refuse de rendre : rien ne part, et c’est dit', () {
    final m = t.remboursement.direction.manque;
    final p = t.admin.finance.pai;
    final Finder bouton = find.byKey(FeuilleRemboursement.cleConfirmer);

    /// La direction dit oui, et le serveur refuse [code] ; la relecture rend
    /// alors [ensuite], ou ce qu'elle rendait.
    Future<ServeurDirection> refuser(
      WidgetTester tester,
      String code, {
      List<Object?>? ensuite,
      bool relectureCoupee = false,
    }) async {
      final ServeurDirection serveur = _baseDAvant();
      await _monter(tester, _hote(_Port(), remboursements: source(serveur)));
      await _ouvrirFeuille(tester);
      await tester.tap(bouton);
      await tester.pumpAndSettle();
      serveur.echecConfirmation = refusBase(code);
      if (ensuite != null) serveur.paiementsDAvant = ensuite;
      if (relectureCoupee) serveur.echecPaiements = Exception('coupe');
      await _oui(tester);
      expect(serveur.envois, isEmpty);
      // Le serveur a repondu : rien n'est « peut-etre » parti.
      expect(find.text(p.rembErreur), findsNothing);
      expect(find.text(p.reessayer), findsNothing);
      return serveur;
    }

    testWidgets('la somme a change : la nouvelle se lit, et se confirme', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await refuser(
        tester,
        '22023',
        ensuite: <Object?>[paiementDAvant(rendu: 2654)],
      );
      expect(find.text(m.sommeChangee), findsOneWidget);
      expect(find.text(p.rembConfirmer(montant: _argent(2000))), findsWidgets);
      serveur.echecConfirmation = null;
      await tester.tap(bouton);
      await tester.pumpAndSettle();
      expect(
        find.text(p.rembQuestion(montant: _argent(2000), prenom: 'Bilal')),
        findsWidgets,
      );
      await _oui(tester);
      expect(serveur.recus('remboursement_confirmer').last['p_montant'], 2000);
      expect(serveur.envois, <String>['r-avant']);
      expect(find.byKey(FeuilleRemboursement.cleEnvoye), findsOneWidget);
      expect(find.text(m.sommeChangee), findsNothing);
    });

    testWidgets('il ne reste rien : dit, aucun « Rembourser 0 »', (
      WidgetTester tester,
    ) async {
      await refuser(
        tester,
        '22023',
        ensuite: <Object?>[paiementDAvant(rendu: 5500)],
      );
      expect(find.text(m.plusRien), findsOneWidget);
      expect(bouton, findsNothing);
      expect(find.text(p.fermer), findsOneWidget);
      // Rendu, ou retenu par la banque : cette base ne le dit pas.
      expect(find.text(p.rembDejaRendu), findsNothing);
    });

    testWidgets('la somme n’a pas change : rien n’est enregistre', (
      WidgetTester tester,
    ) async {
      await refuser(tester, '22023');
      expect(find.text(m.panne), findsOneWidget);
      expect(find.text(p.rembConfirmer(montant: _argent(4654))), findsWidgets);
    });

    testWidgets('la relecture est coupee : rien n’est enregistre', (
      WidgetTester tester,
    ) async {
      await refuser(tester, '22023', relectureCoupee: true);
      expect(find.text(m.panne), findsOneWidget);
      expect(bouton, findsOneWidget);
    });

    testWidgets('un compte qui n’en a plus le droit : dit, sans bouton', (
      WidgetTester tester,
    ) async {
      await refuser(tester, '42501');
      expect(find.text(m.acces), findsOneWidget);
      expect(bouton, findsNothing);
      expect(find.text(p.fermer), findsOneWidget);
    });
  });

  testWidgets('une coupure pendant la confirmation : la meme cle repart', (
    WidgetTester tester,
  ) async {
    final p = t.admin.finance.pai;
    final ServeurDirection serveur = _baseDAvant()
      ..echecConfirmation = TimeoutException('sans reponse');
    await _monter(tester, _hote(_Port(), remboursements: source(serveur)));
    await _ouvrirFeuille(tester);
    final Finder bouton = find.byKey(FeuilleRemboursement.cleConfirmer);
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    await _oui(tester);
    expect(find.text(p.rembErreur), findsOneWidget);
    expect(find.text(p.reessayer), findsOneWidget);
    expect(serveur.envois, isEmpty);
    serveur.echecConfirmation = null;
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    await _oui(tester);
    final List<Map<String, dynamic>> recus = serveur.recus(
      'remboursement_confirmer',
    );
    expect(recus, hasLength(2));
    expect(recus.last, recus.first);
    expect(serveur.envois, <String>['r-avant']);
  });

  // La base revenue en arriere garde `p_tout` et les demandes, mais les ferme :
  // la direction rend encore, par le geste d'avant.
  testWidgets('une base remise comme avant : le geste d’avant, en entier', (
    WidgetTester tester,
  ) async {
    final ServeurDirection serveur = _baseDAvant()..remise = true;
    await _monter(tester, _hote(_Port(), remboursements: source(serveur)));
    expect(find.byKey(PaiementsBloc.cleMenuEleve('e2')), findsOneWidget);
    await _ouvrirFeuille(tester);
    for (final RaisonRemboursement x in RaisonRemboursement.values) {
      expect(find.byKey(FeuilleRemboursement.cleRaison(x)), findsNothing);
    }
    await tester.tap(find.byKey(FeuilleRemboursement.cleConfirmer));
    await tester.pumpAndSettle();
    expect(serveur.recus('remboursement_confirmer'), isEmpty);
    await _oui(tester);
    expect(serveur.recus('remboursement_confirmer').single['p_montant'], 4654);
    expect(serveur.envois, <String>['r-avant']);
    expect(find.byKey(FeuilleRemboursement.cleEnvoye), findsOneWidget);
  });

  group('rien a rendre sur une base d’avant : dit, et « Fermer » seul', () {
    for (final (String cas, List<Object?> paiements, String Function() dit)
        in <(String, List<Object?>, String Function())>[
          ('aucun paiement', <Object?>[], () => t.admin.finance.pai.rembAucun),
          (
            'le contrat ne prevoit rien',
            <Object?>[
              paiementDAvant(seances: 0, propose: 0, regle: 'hors_delai'),
            ],
            () => t.admin.finance.pai.rembAucun,
          ),
          (
            'deja rendu, ou conteste aupres de la banque',
            <Object?>[paiementDAvant(rendu: 5500)],
            () => t.admin.finance.pai.rembRienMaintenant,
          ),
        ]) {
      testWidgets(cas, (WidgetTester tester) async {
        final p = t.admin.finance.pai;
        final ServeurDirection serveur = _baseDAvant(paiements);
        await _monter(tester, _hote(_Port(), remboursements: source(serveur)));
        await _ouvrirFeuille(tester);
        expect(
          find.descendant(
            of: find.byKey(FeuilleRemboursement.cleVide),
            matching: find.text(dit()),
          ),
          findsOneWidget,
        );
        expect(find.byKey(FeuilleRemboursement.cleConfirmer), findsNothing);
        expect(find.text(p.rembDejaRendu), findsNothing);
        expect(find.text(p.fermer), findsOneWidget);
      });
    }
  });

  // Sans seance suivie, la base donne un prix de seance nul : « 0 x 0 $ » dirait
  // qu'une seance ne coute rien.
  for (final (int seances, String Function() dit) in <(int, String Function())>[
    (0, () => '0'),
    (2, () => t.admin.finance.pai.rembFois(n: 2, prix: _argent(423))),
  ]) {
    testWidgets('$seances seance suivie : la ligne le dit, sans prix nul', (
      WidgetTester tester,
    ) async {
      final p = t.admin.finance.pai;
      final ServeurDirection serveur = _baseDAvant(<Object?>[
        paiementDAvant(seances: seances),
      ]);
      await _monter(tester, _hote(_Port(), remboursements: source(serveur)));
      await _ouvrirFeuille(tester);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text(p.rembSeances),
            matching: find.byType(LigneCleValeur),
          ),
          matching: find.text(dit()),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(_argent(0)), findsNothing);
    });
  }

  testWidgets('plusieurs paiements sur une base d’avant : tous se montrent, le '
      'plus recent d’abord choisi', (WidgetTester tester) async {
    final ServeurDirection serveur = _baseDAvant(<Object?>[
      for (int i = 1; i <= 6; i++)
        paiementDAvant(
          commande: 'c$i',
          payeLe: '2026-${(13 - i).toString().padLeft(2, '0')}-02T09:00:00Z',
        ),
    ]);
    await _monter(tester, _hote(_Port(), remboursements: source(serveur)));
    await _ouvrirFeuille(tester);
    for (int i = 1; i <= 6; i++) {
      expect(find.byKey(FeuilleRemboursement.clePaiement('c$i')), findsOne);
    }
    expect(find.byKey(FeuilleRemboursement.clePlusAnciens), findsNothing);
    for (final RaisonRemboursement x in RaisonRemboursement.values) {
      expect(find.byKey(FeuilleRemboursement.cleRaison(x)), findsNothing);
    }
    // Ouvrir et lire n'a rien ecrit.
    expect(serveur.recus('remboursement_confirmer'), isEmpty);
    expect(serveur.envois, isEmpty);
  });

  testWidgets('sans « Oui, rembourser », aucun appel au serveur : Annuler '
      '(focus par defaut), Echap, clic a cote', (WidgetTester tester) async {
    final _Remboursements port = _Remboursements();
    await _monter(tester, _hote(_Port(), remboursements: port));
    await _ouvrirFeuille(tester);
    final p = t.admin.finance.pai;
    final Finder bouton = find.byKey(FeuilleRemboursement.cleConfirmer);

    // La question dit le montant et le prenom reels, puis la phrase.
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(
      find.text(
        p.rembQuestion(
          montant: formaterMontant(const Montant(4654, 'USD')),
          prenom: 'Bilal',
        ),
      ),
      findsWidgets,
    );
    expect(find.text(p.rembSansRetour), findsOneWidget);
    // « Annuler » a le focus des l'ouverture.
    final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
    expect(focus, isNotNull);
    expect(
      find.descendant(
        of: find.byWidget(focus!.widget),
        matching: find.text(t.commun.annuler),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(t.commun.annuler).last);
    await tester.pumpAndSettle();

    await tester.tap(bouton);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await tester.tap(bouton);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(find.text(p.rembOui), findsNothing);
    expect(port.cles, isEmpty);
    expect(port.envois, isEmpty);
  });

  // Ce que l'argent a deja paye : la phrase suit ce que rend le serveur,
  // jamais une supposition de l'ecran.
  for (final (String cas, Map<String, dynamic> detail, String Function() dit)
      in <(String, Map<String, dynamic>, String Function())>[
        (
          'paye pour une demande de creneau',
          <String, dynamic>{'regle': 'garantie', 'pour_une_demande': true},
          () => t.admin.finance.pai.rembRegleGarantie,
        ),
        (
          'aucun mois encore paye',
          <String, dynamic>{'regle': 'garantie', 'pour_une_demande': false},
          () => t.admin.finance.pai.rembRegleInutilise,
        ),
        (
          'le serveur ne dit pas encore lequel des deux',
          <String, dynamic>{'regle': 'garantie'},
          () => t.admin.finance.pai.rembReglePasServi,
        ),
        (
          'apres le delai, argent pas encore utilise',
          <String, dynamic>{
            'regle': 'prepaiement',
            'mois_commences': 0,
            'inutilise_mineur': 5500,
          },
          () => t.admin.finance.pai.rembRegleInutilise,
        ),
        (
          'formule payee d avance, un mois commence',
          <String, dynamic>{
            'regle': 'prepaiement',
            'mois_commences': 1,
            'inutilise_mineur': 5500,
          },
          () => t.admin.finance.pai.rembReglePrepaiement,
        ),
        (
          'formule payee d avance, rien d autre',
          <String, dynamic>{'regle': 'prepaiement', 'mois_commences': 1},
          () => t.admin.finance.pai.rembReglePrepaiement,
        ),
      ]) {
    testWidgets('la regle dit vrai : $cas', (WidgetTester tester) async {
      final PaiementRemboursable x = paiementRemboursableJson(<String, dynamic>{
        'commande_id': 'c1',
        'reference': 'RA-REC-1',
        'paye_le': '2026-11-01T09:00:00Z',
        'devise': 'USD',
        'paye_mineur': 11000,
        'montant_propose_mineur': 5500,
        'detail': <String, dynamic>{'prix_mensuel_mineur': 5500, ...detail},
      });
      await _monter(
        tester,
        _hote(_Port(), remboursements: _Remboursements(paiement: x)),
      );
      await _ouvrirFeuille(tester);
      final p = t.admin.finance.pai;
      expect(find.text(dit()), findsOneWidget);
      // Une seule phrase de regle a la fois.
      final List<String> regles = <String>[
        p.rembRegleGarantie,
        p.rembRegleInutilise,
        p.rembReglePasServi,
        p.rembReglePrepaiement,
      ];
      expect(
        regles.where((String r) => find.text(r).evaluate().isNotEmpty),
        hasLength(1),
      );
      // « Mois commences : 0 x 55 $ » ne dit rien d'un argent pas encore
      // utilise ; la ligne reste pour une vraie formule.
      expect(
        find.text(p.rembMois),
        detail['mois_commences'] == 1 ? findsOneWidget : findsNothing,
      );
    });
  }

  test('adaptateur : decode le paiement et le detail du serveur ; envoie la '
      'demande', () async {
    final List<(String, Map<String, dynamic>?)> rpc =
        <(String, Map<String, dynamic>?)>[];
    final List<Map<String, dynamic>> corps = <Map<String, dynamic>>[];
    final RemboursementsDirectionSupabase a =
        RemboursementsDirectionSupabase.avecAppels(
          (String f, Map<String, dynamic>? params) async {
            rpc.add((f, params));
            return switch (f) {
              'remboursement_eleves_remboursables' => <Object>['e2'],
              'remboursement_paiements_eleve' => <Object>[
                <String, dynamic>{
                  'commande_id': 'c1',
                  'reference': 'RA-REC-1',
                  'paye_le': '2026-11-01T09:00:00Z',
                  'devise': 'USD',
                  'paye_mineur': 5500,
                  'montant_propose_mineur': 4654,
                  'detail': <String, dynamic>{
                    'regle': 'delai',
                    'seances_suivies': 2,
                    'prix_seance_mineur': 423,
                    'delai_jours': 7,
                    'deja_rendu_mineur': 0,
                    'en_cours_mineur': 0,
                  },
                },
              ],
              'remboursement_confirmer' => 'd1',
              _ => null,
            };
          },
          (Map<String, dynamic> c) async {
            corps.add(c);
            return <String, dynamic>{'etat': 'envoyee'};
          },
        );
    expect(await a.elevesRemboursables(), <String>{'e2'});
    final PaiementRemboursable x = (await a.paiements('e2')).single;
    expect(x.propose, const Montant(4654, 'USD'));
    expect(x.regle, RegleRemboursement.delai);
    expect(x.prixSeance, const Montant(423, 'USD'));
    expect(x.dejaRendu, isNull);
    expect(
      await a.confirmer(
        commandeId: 'c1',
        profilId: 'e2',
        montant: const Montant(4654, 'USD'),
        cle: 'k',
      ),
      'd1',
    );
    expect(rpc.last.$2, <String, dynamic>{
      'p_commande': 'c1',
      'p_profil': 'e2',
      'p_montant': 4654,
      'p_cle': 'k',
    });
    expect(await a.envoyer('d1'), IssueRemboursement.envoye);
    expect(corps.single, <String, dynamic>{'demandeId': 'd1'});
  });

  group('la reponse de la fonction d’envoi : son corps, puis son code', () {
    const Map<String, dynamic> incertain = <String, dynamic>{
      'error': 'remboursement a verifier',
      'demandeId': 'envoi-1',
      'etat': 'incertain',
    };
    Map<String, dynamic> lire(int statut, Object? corps) =>
        lireEchecEnvoi(FunctionException(status: statut, details: corps));
    final Matcher doute = throwsA(isA<FunctionException>());

    test('seul le refus du prestataire est un refus', () {
      for (final int statut in <int>[502, 504]) {
        expect(
          lire(statut, <String, dynamic>{
            'error': 'remboursement refuse par le prestataire',
          }),
          <String, dynamic>{'etat': 'echec'},
        );
      }
    });

    test('« incertain » et « a verifier » restent un doute, quel que soit le '
        'code', () {
      for (final int statut in <int>[502, 503, 504]) {
        expect(() => lire(statut, incertain), doute, reason: '$statut');
        expect(
          () => lire(statut, <String, dynamic>{
            'error': 'remboursement a verifier',
          }),
          doute,
          reason: '$statut, parti sans etre note',
        );
        expect(
          () => lire(statut, <String, dynamic>{'etat': 'incertain'}),
          doute,
          reason: '$statut, etat seul',
        );
      }
    });

    test('un corps que l’application ne connait pas n’est jamais un refus', () {
      for (final Object? corps in <Object?>[
        null,
        '',
        '<html>Gateway</html>',
        <String, dynamic>{'error': 'autre chose'},
        <Object?>['x'],
      ]) {
        for (final int statut in <int>[400, 409, 502, 504]) {
          expect(() => lire(statut, corps), doute, reason: '$statut $corps');
        }
      }
    });

    test('la fonction absente ou sans sa cle : indisponible', () {
      final Matcher indisponible = throwsA(isA<CapaciteIndisponible>());
      expect(
        () =>
            lire(503, <String, dynamic>{'error': 'remboursement indisponible'}),
        indisponible,
      );
      expect(() => lire(404, ''), indisponible);
    });
  });

  group('adaptateur, remboursements avec une raison', () {
    test('tous les paiements sont demandes, notes a la main compris', () async {
      final ServeurDirection serveur = ServeurDirection();
      final RemboursementsDirectionSupabase a = source(serveur);
      expect(await a.elevesRemboursables(), <String>{eleveRembourse});
      final List<PaiementRemboursable> lus = await a.paiements('e2');
      expect(serveur.recus('remboursement_eleves_remboursables'), <Object>[
        <String, dynamic>{'p_tout': true},
      ]);
      expect(serveur.recus('remboursement_paiements_eleve'), <Object>[
        <String, dynamic>{'p_profil': 'e2', 'p_tout': true},
      ]);
      expect(lus, hasLength(2));
      // Hors delai par carte : rien de conseille, mais tout reste a rendre.
      expect(lus.first.parCarte, isTrue);
      expect(lus.first.paiementId, '168');
      expect(lus.first.propose.mineur, 0);
      expect(lus.first.reste, const Montant(5500, 'USD'));
      expect(lus.first.remboursable, isTrue);
      expect(lus.last.parCarte, isFalse);
      expect(lus.last.commandeId, isNull);
      expect(lus.last.paiementId, '322');
      expect(lus.last.reste, const Montant(9000, 'USD'));
      expect(lus.last.dejaRendu, const Montant(2000, 'USD'));
    });

    test('la base d’avant : la lecture d’avant, une seule fois', () async {
      final ServeurDirection serveur = ServeurDirection()..baseDAvant = true;
      final RemboursementsDirectionSupabase a = source(serveur);
      expect(await a.elevesRemboursables(), <String>{eleveRembourse});
      final List<PaiementRemboursable> lus = await a.paiements('e2');
      expect(serveur.recus('remboursement_paiements_eleve'), <Object>[
        <String, dynamic>{'p_profil': 'e2', 'p_tout': true},
        <String, dynamic>{'p_profil': 'e2'},
      ]);
      expect(lus, hasLength(1));
      expect(lus.single.reste, isNull);
    });

    test('un refus de lecture remonte : jamais une liste vide', () async {
      final RemboursementsDirectionSupabase a =
          RemboursementsDirectionSupabase.avecAppels(
            (String _, Map<String, dynamic>? _) async =>
                throw const PostgrestException(message: 'acces', code: '42501'),
            (Map<String, dynamic> _) async => null,
          );
      await expectLater(
        a.elevesRemboursables(),
        throwsA(isA<PostgrestException>()),
      );
    });

    test('rendre : la raison, les mots et la cle partent tels quels', () async {
      final ServeurDirection serveur = ServeurDirection();
      final DemandeValidation d = await source(serveur).rendre(
        paiementId: '166',
        raison: RaisonRemboursement.academieArrete,
        cle: 'k1',
        montant: const Montant(4654, 'USD'),
        mot: 'Classe fermee.',
        resteEnClasse: false,
      );
      expect(serveur.recus('remboursement_rendre').single, <String, dynamic>{
        'p_paiement': 166,
        'p_montant': 4654,
        'p_raison': 'academie_arrete',
        'p_mot': 'Classe fermee.',
        'p_reste_en_classe': false,
        'p_reference': null,
        'p_cle': 'k1',
      });
      expect(d.remboursement!.aEnvoyer, isTrue);
      expect(d.remboursement!.envoiId, 'envoi-1');
      expect(d.remboursement!.origine, OrigineRemboursement.direction);
    });

    test('un refus du serveur est type, avec son detail', () async {
      final ServeurDirection serveur = ServeurDirection()
        ..echecDecision = refusBase('RB006', '4654');
      await expectLater(
        source(serveur).decider(
          demandeId: demandeDirection(annulation)['id'] as String,
          accepter: true,
          cle: 'k1',
          montant: const Montant(4000, 'USD'),
        ),
        throwsA(
          isA<RefusRemboursement>()
              .having(
                (RefusRemboursement e) => e.motif,
                'motif',
                MotifRefusRemboursement.sommeTropBasse,
              )
              .having((RefusRemboursement e) => e.mineur, 'mineur', 4654),
        ),
      );
    });
  });
}
