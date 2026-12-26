// Les avis de paiement (relance, acces suspendu, paiement a verifier) portent
// tous l'adresse de la famille, `/tuteur/foyer/recharge`. L'eleve adulte inscrit
// « pour moi » arrive sur la recharge de SON espace : par une alerte du
// telephone (le routeur ouvre l'adresse), a froid, et par la cloche, sans
// « Ouvrir dans l'espace de la famille ». Le parent, lui, reste chez lui.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_mes_finances.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/adresse_selon_espace.dart';
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/atterrissage_adulte.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/bandeau_a_verifier.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart'
    show RechargeFoyerPage;
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/cloche/contenu_cloche.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import '../features/accueil_adulte/support_accueil_adulte_route.dart';
import '../features/foyer/support_serveur_paiement.dart';
import '../features/notifications/support_cloche.dart';
import '../support/demo/finance_demo.dart';
import '../support/harnais.dart' show FauxServiceReseau;
import 'support_routeur.dart' show lieu, stabiliser;

const String _avis = Routes.tuteurFoyerRecharge;

final FinancesProfil _moi = DonneesFinanceDemo.financesAdulte(
  profilId: 'p-guardian',
  prenom: 'Karim',
);

/// Le serveur de la personne : son seul profil.
ServeurPaiement _serveur({bool aVerifier = true}) =>
    ServeurPaiement(<ProfilServeur>[
      ProfilServeur(
        _moi.profilId,
        _moi.prenom,
        du: aVerifier ? 0 : 5500,
        aVerifier: aVerifier ? aVerifierJson() : null,
      ),
    ]);

const SessionState _session = SessionState(
  resolue: true,
  role: AppRole.guardian,
  profileId: 'p-guardian',
  householdId: 'h1',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
  eleveAutonome: true,
);

String? _decision(String adresse, {required bool adulte}) => deciderRedirection(
  session: _session,
  cheminDemande: Uri.parse(adresse).path,
  cheminComplet: adresse,
  maintenant: DateTime.utc(2026, 12, 25),
  atterrissageAdulte: adulte,
);

Future<GoRouter> _monter(
  WidgetTester tester, {
  required String depart,
  Future<UsageTitulaire?> Function()? usage,
  ServeurPaiement? serveur,
  List<NotificationTuteur> avis = const <NotificationTuteur>[],
}) => monterAccueilAdulteReel(
  tester,
  taille: const Size(390, 2400),
  depart: depart,
  surcharges: <Override>[
    ...surchargesAccueilAdulte(),
    usageTitulaireProvider.overrideWith(
      (Ref _, String _) => (usage ?? () async => UsageTitulaire.moi)(),
    ),
    portMesFinancesProvider.overrideWithValue(MesFinancesDemo(_moi)),
    portRechargeFoyerProvider.overrideWithValue((serveur ?? _serveur()).port),
    portNotificationsProvider.overrideWithValue(FauxNotifsCloche(avis)),
    sourceAnnoncesClocheProvider.overrideWithValue(
      FausseSourceAnnonces(const <AnnonceCloche>[]),
    ),
    horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
  ],
);

/// La cloche seule, devant [source] : ce que son avis de paiement ouvre.
Future<List<String>> _clocheSeule(
  WidgetTester tester,
  SourceSession source, {
  Future<UsageTitulaire?> Function()? usage,
  String destination = _avis,
}) async {
  final List<String> ouverts = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        sourceSessionProvider.overrideWithValue(source),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portCapaciteEleveProvider.overrideWithValue(
          const PortCapaciteEleveFactice(autonomes: <String>{'p-guardian'}),
        ),
        usageTitulaireProvider.overrideWith(
          (Ref _, String _) => (usage ?? () async => UsageTitulaire.moi)(),
        ),
        portNotificationsProvider.overrideWithValue(
          FauxNotifsCloche(<NotificationTuteur>[
            NotificationTuteur(
              id: 'n1',
              titre: 'Avis de paiement',
              date: instantCloche.subtract(const Duration(minutes: 5)),
              destination: destination,
              lue: false,
              evenement: 'paiement_a_verifier',
            ),
          ]),
        ),
        sourceAnnoncesClocheProvider.overrideWithValue(
          FausseSourceAnnonces(const <AnnonceCloche>[]),
        ),
        horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ContenuCloche(
                forme: FormeCloche.page,
                naviguer: ouverts.add,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  await tester.tap(find.text('Avis de paiement'));
  await stabiliser(tester);
  expect(tester.takeException(), isNull);
  return ouverts;
}

class _Source implements SourceSession {
  _Source(this.flux);

  final Stream<SessionState> flux;

  @override
  Stream<SessionState> etats() => flux;

  @override
  Future<void> rafraichir() async {}
}

String _chemin(GoRouter r) => Uri.parse(lieu(r)).path;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('la decision', () {
    test('l adresse nue d un avis mene l eleve adulte a sa recharge', () {
      expect(_decision(_avis, adulte: true), Routes.eleveFinancesRecharge);
      expect(destinationNotificationAutorisee(_avis), isTrue);
    });

    test('le parent garde la sienne, et une recharge choisie ne bouge pas', () {
      expect(_decision(_avis, adulte: false), isNull);
      expect(_decision('$_avis?profils=a', adulte: true), isNull);
      expect(_decision('$_avis/result?commande=c1', adulte: true), isNull);
      expect(_decision(Routes.tuteurFoyer, adulte: true), isNull);
    });
  });

  testWidgets('une alerte du telephone ouvre sa page de paiement, qui dit ce '
      'qui se verifie', (WidgetTester tester) async {
    final GoRouter routeur = await _monter(tester, depart: _avis);
    expect(_chemin(routeur), Routes.eleveFinancesRecharge);
    expect(find.byType(RechargeFoyerPage), findsOneWidget);
    expect(texte('RWY-TEST-7'), findsOneWidget);
    expect(find.textContaining(RegExp('^Payer')), findsNothing);
  });

  testWidgets(
    'a froid : l usage se lit apres la page, elle rejoint son espace',
    (WidgetTester tester) async {
      final Completer<UsageTitulaire?> usage = Completer<UsageTitulaire?>();
      final GoRouter routeur = await _monter(
        tester,
        depart: _avis,
        usage: () => usage.future,
      );
      expect(_chemin(routeur), _avis);
      usage.complete(UsageTitulaire.moi);
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.eleveFinancesRecharge);
    },
  );

  testWidgets('un parent qui suit aussi des cours reste chez sa famille', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      depart: _avis,
      usage: () async => UsageTitulaire.famille,
    );
    expect(_chemin(routeur), _avis);
  });

  for (final String evenement in <String>[
    'paiement_a_verifier',
    'paiement_relance',
  ]) {
    testWidgets('la cloche, $evenement : un toucher ouvre sa recharge, sans '
        'parler de l espace de la famille', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(
        tester,
        depart: Routes.eleveAdulte,
        avis: <NotificationTuteur>[
          NotificationTuteur(
            id: 'n1',
            titre: 'Avis de paiement',
            date: instantCloche.subtract(const Duration(minutes: 5)),
            destination: _avis,
            lue: false,
            evenement: evenement,
          ),
        ],
      );
      expect(_chemin(routeur), Routes.eleveAdulte);
      await ouvrirLaCloche(tester);
      expect(find.text(t.nav.espaces.ouvrir.famille), findsNothing);
      await tester.tap(find.text('Avis de paiement'));
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.eleveFinancesRecharge);
      expect(find.byType(ContenuCloche), findsNothing);
      expect(find.byType(RechargeFoyerPage), findsOneWidget);
    });
  }

  group('la cloche garde l adresse d avant, sans erreur', () {
    testWidgets('la session se lit encore', (WidgetTester tester) async {
      final StreamController<SessionState> muet =
          StreamController<SessionState>();
      addTearDown(muet.close);
      expect(await _clocheSeule(tester, _Source(muet.stream)), <String>[_avis]);
    });

    testWidgets('la lecture de la session echoue', (WidgetTester tester) async {
      expect(
        await _clocheSeule(
          tester,
          _Source(Stream<SessionState>.error(StateError('panne'))),
        ),
        <String>[_avis],
      );
    });

    testWidgets('l usage se lit encore, puis sa page', (
      WidgetTester tester,
    ) async {
      final Completer<UsageTitulaire?> usage = Completer<UsageTitulaire?>();
      final List<String> ouverts = await _clocheSeule(
        tester,
        _Source(Stream<SessionState>.value(_session)),
        usage: () => usage.future,
      );
      expect(ouverts, <String>[_avis]);
      usage.complete(UsageTitulaire.moi);
      await stabiliser(tester);
      await tester.tap(find.text('Avis de paiement'));
      await stabiliser(tester);
      expect(ouverts, <String>[_avis, Routes.eleveFinancesRecharge]);
    });

    testWidgets('la lecture de l usage echoue', (WidgetTester tester) async {
      expect(
        await _clocheSeule(
          tester,
          _Source(Stream<SessionState>.value(_session)),
          usage: () async => throw StateError('panne'),
        ),
        <String>[_avis],
      );
    });

    test('un avis sans rapport avec un paiement ne lit pas la session', () {
      expect(
        adresseSelonEspace(
          Routes.tuteurFoyer,
          eleveAdulte: () => fail('session lue'),
        ),
        Routes.tuteurFoyer,
      );
    });
  });

  group('ses ecrans, dans son espace', () {
    testWidgets('finances : la carte, « À vérifier », aucun « Recharger »', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        depart: Routes.eleveFinances,
      );
      expect(_chemin(routeur), Routes.eleveFinances);
      expect(find.byType(BandeauAVerifier), findsOneWidget);
      expect(find.byType(PastilleAVerifier), findsOneWidget);
      expect(find.byKey(FinancesElevePage.rechargerKey), findsNothing);
    });

    testWidgets('base d aujourd hui : finances et paiement comme avant', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        depart: Routes.eleveFinances,
        serveur: _serveur(aVerifier: false),
      );
      expect(find.byType(PastilleAVerifier), findsNothing);
      final Finder recharger = find.byKey(FinancesElevePage.rechargerKey);
      expect(recharger, findsOneWidget);
      await tester.ensureVisible(recharger);
      await tester.tap(recharger);
      await stabiliser(tester);
      expect(_chemin(routeur), Routes.eleveFinancesRecharge);
      expect(find.byType(BandeauAVerifier), findsNothing);
      expect(find.byType(RechargeFoyerPage), findsOneWidget);
    });
  });
}
