// L'ecran « Regler les frais dus ». Une famille endettee dont aucun profil n'a
// de mois d'avance a payer voit une carte (phrase, montant du serveur) et un
// geste ; le geste retient les frais SEULS (aucun profil), le recapitulatif les
// montre comme une ligne a part et « Payer » porte leur total. Quand un profil
// peut payer des mois d'avance, la carte n'existe pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_dette_famille.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/capacites/recharge_foyer_supabase.dart'
    show beneficiaireRechargeJson;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/dette_famille.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/suivi_paiement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart' show capturerVue, chargerPolicesDuDepot, sautSansCapture;
import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';


FauxServiceAppairage _foyer() =>
    FauxServiceAppairage()
      ..elevesRendus = <EleveDuFoyer>[
        for (final FinancesProfil p in DonneesFinanceDemo.profils(
          JeuFoyerFinance.tousFinances,
        ))
          EleveDuFoyer(
            id: p.profilId,
            prenom: p.prenom,
            identifiantImmuable: 'STUD-FI-${p.profilId}',
            mode: InterfaceMode.standard,
            camera: CameraPolicy.allowed,
          ),
      ];

/// Monte l'application du tuteur sur le VRAI routeur, sur la recharge.
Future<void> _monter(
  WidgetTester tester, {
  required PortRechargeFoyer port,
  DetteFamille? dette,
  DetteFamille Function()? lireDette,
  Size taille = const Size(390, 2400),
  double echelle = 1,
  AppLocale langue = AppLocale.fr,
}) async {
  LocaleSettings.setLocaleSync(langue);
  addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final TextDirection direction = langue == AppLocale.ar
      ? TextDirection.rtl
      : TextDirection.ltr;
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: _foyer(),
        ),
        detteFamilleProvider.overrideWith(
          (Ref _) async => lireDette?.call() ?? dette ?? _dette,
        ),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        portPaiementsFoyerProvider.overrideWithValue(
          const PaiementsFoyerFinanceDemo(JeuFoyerFinance.tousFinances),
        ),
        portPolitiquesCommercialesProvider.overrideWithValue(
          const PolitiquesCommercialesDemo(),
        ),
        portPolitiqueFamilleProvider.overrideWithValue(
          const PolitiqueFamilleDemo(),
        ),
        portRechargeFoyerProvider.overrideWithValue(port),
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MediaQuery(
              data: MediaQueryData(
                size: taille,
                textScaler: TextScaler.linear(echelle),
              ),
              child: MaterialApp.router(
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                routerConfig: routeur,
                builder: (BuildContext _, Widget? enfant) =>
                    Directionality(textDirection: direction, child: enfant!),
              ),
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.tuteurFoyerRecharge);
  await stabiliser(tester);
}



final DetteFamille _dette = DetteFamille(
  lignes: <LigneDetteFamille>[
    LigneDetteFamille(
      montant: const Montant(1500, 'USD'),
      motif: MotifDetteFamille.fraisContestationPerdue,
      creeLe: DateTime(2026, 11, 20),
    ),
  ],
  total: const Montant(1500, 'USD'),
);

Map<String, Object?> _montant(int mineur) => <String, Object?>{'mineur': mineur, 'devise': 'USD'};

Map<String, Object?> _profil(String id, String prenom, String etat, List<Map<String, Object?>> options) =>
    <String, Object?>{
      'id': id,
      'prenom': prenom,
      'cleAvatar': null,
      'solde': _montant(0),
      'etat': etat,
      'rang': 1,
      'tarif': _montant(5500),
      'montantSuggere': null,
      'montantsProposes': <Object?>[for (final Map<String, Object?> o in options) o['montant']],
      'formules': <Object?>[
        for (final Map<String, Object?> o in options)
          <String, Object?>{'montant': o['montant'], 'formule': o['formule']},
      ],
      'dette': <String, Object?>{'total': _montant(0), 'solde': _montant(0), 'mois': <Object?>[]},
      'options': options,
    };

Map<String, Object?> _option(int nb, int montant) => <String, Object?>{
  'nbMois': nb,
  'formule': nb == 0 ? 'libre' : 'avance',
  'montant': _montant(montant),
  'dette': _montant(0),
  'avance': _montant(montant),
  'moisCouverts': null,
  'lignes': <Object?>[],
  'nonAppliquees': <Object?>[],
};

/// Sans avance possible : un profil sans classe ni creneau.
List<BeneficiaireRecharge> _sansAvance() => <BeneficiaireRecharge>[
  beneficiaireRechargeJson(_profil('frais-aucun', 'Aicha', 'aucun_creneau', <Map<String, Object?>>[])),
];

/// Avec une avance possible : un profil en classe qui peut payer un mois.
List<BeneficiaireRecharge> _avecAvance() => <BeneficiaireRecharge>[
  beneficiaireRechargeJson(
    _profil('frais-classe', 'Nour', 'en_classe', <Map<String, Object?>>[_option(1, 5500)]),
  ),
];

class _PortFrais implements PortRechargeFoyer {
  _PortFrais(this.liste);

  final List<BeneficiaireRecharge> liste;
  final List<List<MontantRecharge>> envois = <List<MontantRecharge>>[];

  /// Non nul : ce que le serveur repond a la verification, a la place du total.
  Object? refus;

  @override
  Future<List<BeneficiaireRecharge>> beneficiaires() async => liste;

  @override
  Future<RecapitulatifRecharge> verifierMontants(List<MontantRecharge> choix) async {
    envois.add(choix);
    if (refus case final Object e) {
      return Future<RecapitulatifRecharge>.error(e);
    }
    return DonneesFinanceDemo.recapitulatifDe(liste, choix);
  }

  @override
  Future<RecapitulatifRecharge> verifier(List<ChoixRecharge> choix) =>
      Future<RecapitulatifRecharge>.error(UnimplementedError());

  @override
  Future<String> payer({required String recapitulatifId, required String cle}) =>
      Future<String>.error(UnimplementedError());

  @override
  Future<SuiviPaiement> suivre(String commandeId) =>
      Future<SuiviPaiement>.error(UnimplementedError());
}

Finder _texte(String morceau) => find.textContaining(morceau, findRichText: true);

Future<void> _taper(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f);
  await stabiliser(tester);
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    // La traduction arabe est differee : chargee hors du temps simule.
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });

  testWidgets('sans avance possible : la carte, le geste, puis un recapitulatif des frais seuls', (
    WidgetTester tester,
  ) async {
    final _PortFrais port = _PortFrais(_sansAvance());
    await _monter(tester, port: port, taille: const Size(390, 1700));
    expect(find.byKey(RechargeFoyerPage.fraisDusKey), findsOneWidget);
    expect(_texte('Votre famille doit'), findsOneWidget);
    expect(find.byKey(RechargeFoyerPage.fraisDusAnnulerKey), findsNothing);
    await _taper(tester, find.byKey(RechargeFoyerPage.fraisDusReglerKey));
    // Le choix envoye au serveur : les frais seuls, aucun profil.
    expect(port.envois.last.single.detteFamille, isTrue);
    expect(port.envois.last.single.beneficiaireId, isEmpty);
    expect(find.byKey(RechargeFoyerPage.detteFamilleKey), findsOneWidget);
    expect(_texte('Frais dus retenus'), findsOneWidget);
    expect(find.byKey(RechargeFoyerPage.fraisDusAnnulerKey), findsOneWidget);
    // Le geste se retire.
    await _taper(tester, find.byKey(RechargeFoyerPage.fraisDusAnnulerKey));
    expect(find.byKey(RechargeFoyerPage.detteFamilleKey), findsNothing);
    expect(find.byKey(RechargeFoyerPage.fraisDusReglerKey), findsOneWidget);
  });

  testWidgets('frais regles entre-temps par l autre parent : le refus relit la '
      'dette, la carte part, aucun « Payer » ni consigne fausse', (
    WidgetTester tester,
  ) async {
    final _PortFrais port = _PortFrais(_sansAvance());
    DetteFamille dette = _dette;
    await _monter(tester, port: port, lireDette: () => dette);
    port.refus = const PostgrestException(
      message: 'montant non propose',
      code: '22023',
    );
    dette = DetteFamille.aucune;
    await _taper(tester, find.byKey(RechargeFoyerPage.fraisDusReglerKey));

    expect(port.envois, hasLength(1));
    expect(find.byKey(RechargeFoyerPage.fraisDusKey), findsNothing);
    expect(find.byKey(RechargeFoyerPage.payerKey), findsNothing);
    expect(find.text(t.adulte.recharge.raisonMontant), findsNothing);
    expect(find.text(t.adulte.recharge.verificationEchecTitre), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('frais refuses alors que la famille les doit encore : c est dit, '
      'et ils ne repartent que sur « Verifier a nouveau »', (
    WidgetTester tester,
  ) async {
    final _PortFrais port = _PortFrais(_sansAvance());
    await _monter(tester, port: port);
    port.refus = const PostgrestException(
      message: 'dette de famille dans une autre devise',
      code: '22023',
    );
    await _taper(tester, find.byKey(RechargeFoyerPage.fraisDusReglerKey));
    expect(find.text(t.adulte.recharge.refusTitre), findsOneWidget);
    expect(port.envois, hasLength(1));
    await _taper(tester, find.text(t.adulte.recharge.montantChangeAction));
    expect(port.envois, hasLength(2));
    expect(find.text(t.adulte.recharge.refusTitre), findsOneWidget);
  });

  testWidgets('avec une avance possible : aucune carte', (WidgetTester tester) async {
    await _monter(tester, port: _PortFrais(_avecAvance()), taille: const Size(390, 1700));
    expect(find.byKey(RechargeFoyerPage.fraisDusKey), findsNothing);
  });

  testWidgets('sans dette de famille : aucune carte', (WidgetTester tester) async {
    await _monter(
      tester,
      port: _PortFrais(_sansAvance()),
      dette: DetteFamille.aucune,
      taille: const Size(390, 1700),
    );
    expect(find.byKey(RechargeFoyerPage.fraisDusKey), findsNothing);
  });

  group('captures R3 (390)', skip: sautSansCapture, () {
    for (final (String nom, AppLocale langue) in <(String, AppLocale)>[
      ('frais_dus_fr_390', AppLocale.fr),
      ('frais_dus_ar_390', AppLocale.ar),
    ]) {
      testWidgets('$nom : la carte, puis le geste fait', (WidgetTester tester) async {
        await _monter(
          tester,
          port: _PortFrais(_sansAvance()),
          taille: const Size(390, 1500),
          langue: langue,
        );
        debugPrint('PNG ${await capturerVue(tester, '${nom}_1_carte')}');
        await _taper(tester, find.byKey(RechargeFoyerPage.fraisDusReglerKey));
        debugPrint('PNG ${await capturerVue(tester, '${nom}_2_retenus')}');
      });
    }
  });
}
