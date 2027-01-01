// PAYER-SE-VOIT (directeur, 01/01/2027 : « elle ne voyait pas le paiement,
// c'est hyper caché, beaucoup de manipulations »). De l'accueil au formulaire
// de la carte : deux gestes, le bon eleve, le bon montant ; et le bandeau se
// relit au retour dans l'application. Le vrai routeur, la vraie recharge ; noms
// et montants inventes, Stripe imite.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/paiements_attendus.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/formulaire_stripe.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/fraicheur/lectures_vivantes.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/acces_finance/bandeau_paiement_attendu.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../router/support_routeur.dart' show stabiliser;
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';
import 'support_serveur_paiement.dart';

const String _mariam = DonneesFinanceDemo.mariamId;
const String _frere = 'eleve-frere';

Override _dus(Map<String, int> dus) => paiementsAttendusProvider.overrideWith(
  (Ref _) async => <String, PaiementAttendu>{
    for (final MapEntry<String, int> d in dus.entries)
      d.key: PaiementAttendu(
        eleveId: d.key,
        montant: Montant(d.value, 'USD'),
        mois: <DateTime>[DateTime(2026, 12)],
        ferme: false,
      ),
  },
);

/// L'accueil d'un foyer de deux eleves qui doivent tous les deux.
Future<ServeurPaiement> _accueil(
  WidgetTester tester, {
  Size taille = const Size(390, 844),
  TextDirection direction = TextDirection.ltr,
}) async {
  final ServeurPaiement serveur = ServeurPaiement(<ProfilServeur>[
    ProfilServeur(_mariam, 'Mariam', du: 4000),
    ProfilServeur(_frere, 'Yusuf', du: 5500),
  ], formulaire: true);
  final Paiement app = await monterPaiement(
    tester,
    serveur,
    taille: taille,
    direction: direction,
    surcharges: <Override>[
      _dus(<String, int>{_mariam: 4000, _frere: 5500}),
    ],
  );
  app.routeur.go(Routes.tuteurAccueil);
  await stabiliser(tester);
  return serveur;
}

void main() {
  final Finder payer = find.byKey(BandeauPaiementAttendu.payerKey);
  final Finder payerPage = find.byKey(RechargeFoyerPage.payerKey);

  testWidgets('deux gestes de l accueil a la carte, pour l eleve touche et son '
      'seul montant', (WidgetTester tester) async {
    final ServeurPaiement serveur = await _accueil(tester);
    expect(payer, findsNWidgets(2));

    // Premier geste, sans defiler.
    await tester.tap(payer.first);
    await stabiliser(tester);
    expect(find.byType(RechargeFoyerPage), findsOneWidget);
    expect(serveur.verifications.last, <(String, int)>[(_mariam, 4000)]);

    // Second geste : rien a choisir, le total est deja sur le bouton.
    await toucher(tester, payerPage);
    expect(find.byType(FormulaireStripe), findsOneWidget);
    expect(serveur.paiements, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le second enfant : sa page s ouvre sur lui', (
    WidgetTester tester,
  ) async {
    final ServeurPaiement serveur = await _accueil(
      tester,
      taille: const Size(390, 1600),
    );
    await tester.tap(payer.last);
    await stabiliser(tester);
    expect(serveur.verifications.last, <(String, int)>[(_frere, 5500)]);
  });

  testWidgets('retour dans l application : le bandeau se relit', (
    WidgetTester tester,
  ) async {
    int lectures = 0;
    List<Object?> lignes = <Object?>[];
    await tester.pumpWidget(
      ProviderScope(
        observers: <ProviderObserver>[lecturesVivantes],
        overrides: <Override>[
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(
              const SessionState(resolue: true, profileId: 'p-parent'),
            ),
          ),
          portPaiementsAttendusProvider.overrideWithValue(
            PaiementsAttendusSupabase((String _, Map<String, dynamic>? _) {
              lectures++;
              return Future<Object?>.value(lignes);
            }),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: const RelectureGenerale(
            child: Scaffold(
              body: BandeauPaiementAttendu(eleveId: 'e1', prenom: 'Maryam'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(payer, findsNothing);
    final int avant = lectures;

    Future<void> partirEtRevenir() async {
      for (final AppLifecycleState etat in const <AppLifecycleState>[
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(etat);
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    // L'enseignant est affecte pendant que l'application dort.
    lignes = <Object?>[
      <String, Object?>{
        'eleveId': 'e1',
        'prenom': 'Maryam',
        'montant': <String, Object?>{'mineur': 4000, 'devise': 'USD'},
        'mois': <String>['2027-01-01'],
        'limite': null,
        'ferme': false,
      },
    ];
    await partirEtRevenir();
    expect(lectures, greaterThan(avant));
    expect(payer, findsOneWidget);
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(820, 1180),
      Size(1280, 800),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom =
            '4-page-de-paiement-${langue.languageCode}-'
            '${taille.width.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _accueil(
            tester,
            taille: taille,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await tester.tap(payer.first);
          await stabiliser(tester);
          await capturerVue(tester, nom);
          // Le bouton de la page se voit-il sans defiler ?
          debugPrint(
            '$nom : « Payer » a ${tester.getRect(payerPage).bottom} sur '
            '${taille.height}',
          );
        });
      }
    }
  });
}
