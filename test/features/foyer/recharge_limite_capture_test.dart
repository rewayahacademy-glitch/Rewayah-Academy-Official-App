// PAIEMENT-CORRECTIF (28/11/2026, demande du coordinateur) : captures R3 de l'ecran de paiement de la famille
// quand les mois d'avance sont limites ou absents, sur le VRAI routeur, 390 de large, francais et arabe :
//   - bourse qui se termine : « Votre tarif particulier s'arrete en mars... » ;
//   - acces offert : « Votre acces est offert jusqu'en mars... » ;
//   - un creneau choisi, sans classe : « un seul mois avant le debut des cours » ;
//   - ni classe ni creneau : « choisissez d'abord un creneau ».
// Les phrases viennent de ce que le serveur rend (`limite`, `etat`) ; les montants sont ceux de fixtures.
// Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=docs/current/captures/E2E/paiement-correctif flutter test \
//     test/features/foyer/recharge_limite_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/capacites/recharge_foyer_supabase.dart'
    show beneficiaireRechargeJson;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/suivi_paiement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, sautSansCapture;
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

Map<String, Object?> _montant(int mineur) => <String, Object?>{
  'mineur': mineur,
  'devise': 'USD',
};

Map<String, Object?> _option({
  required int nb,
  required String formule,
  required int montant,
  required int dette,
  required int avance,
  Map<String, Object?>? couverts,
}) => <String, Object?>{
  'nbMois': nb,
  'formule': formule,
  'montant': _montant(montant),
  'dette': _montant(dette),
  'avance': _montant(avance),
  'moisCouverts': couverts,
  'lignes': <Object?>[
    <String, Object?>{
      'code': 'prix',
      'montant': _montant(avance),
      'nbMois': nb,
    },
  ],
  'nonAppliquees': <Object?>[],
};

Map<String, Object?> _couverts(String debut, String fin, int n) =>
    <String, Object?>{'debut': debut, 'fin': fin, 'nbMois': n};

Map<String, Object?> _profil(
  String id,
  String prenom,
  String etat,
  List<Map<String, Object?>> options, {
  Map<String, Object?>? limite,
}) => <String, Object?>{
  'id': id,
  'prenom': prenom,
  'cleAvatar': null,
  'solde': _montant(0),
  'etat': etat,
  'rang': 1,
  'tarif': _montant(5500),
  'montantSuggere': null,
  'montantsProposes': <Object?>[
    for (final Map<String, Object?> o in options) o['montant'],
  ],
  'formules': <Object?>[
    for (final Map<String, Object?> o in options)
      <String, Object?>{'montant': o['montant'], 'formule': o['formule']},
  ],
  'dette': <String, Object?>{
    'total': _montant(0),
    'solde': _montant(0),
    'mois': <Object?>[],
  },
  'options': options,
  'limite': limite,
};

/// Quatre profils : bourse qui se termine en mars (2 mois d'avance), acces offert jusqu'en mars (aucun mois
/// d'avance), creneau choisi sans classe (un mois), ni classe ni creneau (rien).
List<BeneficiaireRecharge> _profils() => <BeneficiaireRecharge>[
  beneficiaireRechargeJson(
    _profil(
      'limite-bourse',
      'Nour',
      'en_classe',
      <Map<String, Object?>>[
        _option(
          nb: 1,
          formule: 'avance',
          montant: 3850,
          dette: 0,
          avance: 3850,
          couverts: _couverts('2027-02-01', '2027-02-01', 1),
        ),
        _option(
          nb: 2,
          formule: 'avance',
          montant: 7700,
          dette: 0,
          avance: 7700,
          couverts: _couverts('2027-02-01', '2027-03-01', 2),
        ),
      ],
      limite: <String, Object?>{
        'code': 'bourse_fin',
        'jusquA': '2027-03-01',
        'maxMois': 2,
      },
    ),
  ),
  beneficiaireRechargeJson(
    _profil(
      'limite-offert',
      'Adam',
      'en_classe',
      <Map<String, Object?>>[
        _option(nb: 0, formule: 'libre', montant: 5500, dette: 5500, avance: 0),
      ],
      limite: <String, Object?>{
        'code': 'acces_offert',
        'jusquA': '2027-03-01',
        'maxMois': 0,
      },
    ),
  ),
  beneficiaireRechargeJson(
    _profil(
      'limite-creneau',
      'Hamza',
      'avant_premier_mois',
      <Map<String, Object?>>[
        _option(nb: 1, formule: 'mois', montant: 5500, dette: 0, avance: 5500),
      ],
    ),
  ),
  beneficiaireRechargeJson(
    _profil('limite-aucun', 'Aicha', 'aucun_creneau', <Map<String, Object?>>[]),
  ),
];

class _PortLimite implements PortRechargeFoyer {
  @override
  Future<List<BeneficiaireRecharge>> beneficiaires() async => _profils();

  @override
  Future<RecapitulatifRecharge> verifierMontants(
    List<MontantRecharge> choix,
  ) async => DonneesFinanceDemo.recapitulatifDe(_profils(), choix);

  @override
  Future<RecapitulatifRecharge> verifier(List<ChoixRecharge> choix) =>
      Future<RecapitulatifRecharge>.error(UnimplementedError());

  @override
  Future<String> payer({
    required String recapitulatifId,
    required String cle,
  }) => Future<String>.error(UnimplementedError());

  @override
  Future<SuiviPaiement> suivre(String commandeId) =>
      Future<SuiviPaiement>.error(UnimplementedError());
}

Finder _texte(String morceau) =>
    find.textContaining(morceau, findRichText: true);

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    // La traduction arabe est differee : chargee hors du temps simule.
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });

  group('les phrases du serveur sur la page de paiement', () {
    testWidgets(
      'francais : bourse, acces offert, un seul mois, rien sans creneau',
      (WidgetTester tester) async {
        await _monter(
          tester,
          port: _PortLimite(),
          taille: const Size(390, 1700),
        );
        expect(
          _texte(
            'Votre tarif particulier s\'arrête en mars : vous pouvez payer jusqu\'en mars, pas au-delà.',
          ),
          findsOneWidget,
        );
        expect(
          _texte(
            'Votre accès est offert jusqu\'en mars : rien à payer d\'ici là.',
          ),
          findsOneWidget,
        );
        expect(
          _texte('Avant le début des cours, un seul mois peut être payé.'),
          findsOneWidget,
        );
        expect(_texte('Choisissez d\'abord un créneau'), findsOneWidget);
      },
    );

    testWidgets('arabe : les memes quatre phrases', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        port: _PortLimite(),
        taille: const Size(390, 1700),
        langue: AppLocale.ar,
      );
      expect(_texte('تسعيرك الخاص'), findsOneWidget);
      expect(_texte('الوصول مجاني لك'), findsOneWidget);
      expect(_texte('قبل بدء الحصص، يمكن دفع شهر واحد فقط.'), findsOneWidget);
      expect(_texte('لا يمكن الدفع حاليًا'), findsOneWidget);
    });
  });

  group('captures R3 (390)', skip: sautSansCapture, () {
    for (final (String nom, AppLocale langue) in <(String, AppLocale)>[
      ('paiement_limites_fr_390', AppLocale.fr),
      ('paiement_limites_ar_390', AppLocale.ar),
    ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await _monter(
          tester,
          port: _PortLimite(),
          taille: const Size(390, 1700),
          langue: langue,
        );
        debugPrint('PNG ${await capturerVue(tester, nom)}');
      });
    }
  });
}
