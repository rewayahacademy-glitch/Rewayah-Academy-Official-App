// Les donnees d'essai du lot « un mois en pause ne se paie pas » : un foyer de
// quatre eleves, un par situation, et de quoi monter les ecrans du tuteur sur le
// vrai routeur. Rien ne vient de la production ; aucun montant n'est calcule.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/capacites/rpc_finance_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart'
    show horlogeFoyerProvider;

import '../router/support_routeur.dart';
import 'calendrier_pauses_faux.dart' show fileServeur;
import 'demo/finance_demo.dart';
import 'harnais.dart' show FausseSourceSession, FauxServiceAppairage;

/// En pause, rien a payer.
const String enPause = 'eleve-mariam';

/// En pause, avec une dette d'avant.
const String enPauseAvecDette = 'eleve-ibrahim';

/// Le mois est paye, le suivant est en pause et la somme deja payee sert plus
/// tard.
const String pauseAVenir = 'eleve-aicha';

/// Sans pause.
const String sansPause = 'eleve-omar';

Map<String, Object?> _usd(int mineur) => <String, Object?>{
  'mineur': mineur,
  'devise': 'USD',
};

/// La reponse de `bf1_finance_profil` pour un eleve, dans sa forme exacte.
Map<String, Object?> financeServeur({
  required String id,
  required String prenom,
  required String etat,
  Map<String, Object?>? pause,
  bool avecClePause = true,
  int? manque,
  bool paye = false,
  String prochain = '2027-02-01',
}) => <String, Object?>{
  'profilId': id,
  'prenom': prenom,
  'cleAccent': 'accent1',
  'estAdulte': false,
  'cleAvatar': null,
  'classe': 'Al-Noor',
  'age': 11,
  'etat': etat,
  'solde': _usd(0),
  'periode': paye
      ? <String, Object?>{'debut': '2027-01-01', 'fin': '2027-01-31'}
      : null,
  'prochainDebit': <String, Object?>{'date': prochain, 'montant': _usd(5500)},
  'mensualite': _usd(5500),
  'lignesMensualite': <Object?>[
    <String, Object?>{'nature': 'tarif', 'montant': _usd(5500), 'rang': null},
  ],
  'essaisUtilises': null,
  'manque': manque == null ? null : _usd(manque),
  'finConservation': null,
  if (avecClePause) 'pause': pause,
};

const Map<String, Object?> _janvier = <String, Object?>{
  'debut': '2027-01-01',
  'fin': '2027-01-31',
  'reporteAu': null,
};

/// Les finances du foyer. [baseDAvant] : le serveur ne connait pas la pause.
List<FinancesProfil> financesPause({bool baseDAvant = false}) =>
    <FinancesProfil>[
      for (final Map<String, Object?> j in <Map<String, Object?>>[
        financeServeur(
          id: enPause,
          prenom: 'Mariam',
          etat: baseDAvant ? 'manque' : 'pause',
          pause: _janvier,
          manque: baseDAvant ? 5500 : null,
          avecClePause: !baseDAvant,
        ),
        financeServeur(
          id: enPauseAvecDette,
          prenom: 'Ibrahim',
          etat: baseDAvant ? 'manque' : 'pause',
          pause: _janvier,
          manque: 5500,
          avecClePause: !baseDAvant,
        ),
        financeServeur(
          id: pauseAVenir,
          prenom: 'Aicha',
          etat: 'finance',
          paye: true,
          prochain: '2027-04-01',
          pause: const <String, Object?>{
            'debut': '2027-02-01',
            'fin': '2027-02-28',
            'reporteAu': '2027-03-01',
          },
          avecClePause: !baseDAvant,
        ),
        financeServeur(
          id: sansPause,
          prenom: 'Omar',
          etat: 'finance',
          paye: true,
          avecClePause: !baseDAvant,
        ),
      ])
        financesProfilJson(j),
    ];

class _Finances extends PaiementsFoyerFinanceDemo {
  _Finances(this.profils) : super(JeuFoyerFinance.unProfil);

  final List<FinancesProfil> profils;

  @override
  Future<FinancesFoyer> finances() async => FinancesFoyer(
    profils: profils,
    synthese: const SyntheseFoyer(
      totalSoldes: Montant(0, 'USD'),
      aPayerCeMois: Montant(5500, 'USD'),
      profilsFinances: 2,
      profils: 4,
      paiementsDuMois: 2,
    ),
  );
}

/// Ce que `rch_options` propose : le mois payable suivant, ou la dette.
class _Recharge extends RechargeFoyerFinanceDemo {
  _Recharge(this.profils) : super(JeuFoyerFinance.unProfil);

  final List<FinancesProfil> profils;

  @override
  Future<List<BeneficiaireRecharge>> beneficiaires() async =>
      <BeneficiaireRecharge>[
        for (final FinancesProfil p in profils)
          BeneficiaireRecharge(
            id: p.profilId,
            prenom: p.prenom,
            montantsProposes: const <Montant>[Montant(5500, 'USD')],
          ),
      ];
}

class _Acces implements PortAccesFoyer {
  const _Acces(this.profils);

  final List<FinancesProfil> profils;

  @override
  Future<List<AccesBeneficiaire>> acces() async => <AccesBeneficiaire>[
    for (final FinancesProfil p in profils)
      AccesBeneficiaire(
        eleveId: p.profilId,
        prenom: p.prenom,
        etatAffiche: EtatAccesAffiche.sansEcheance,
      ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Monte [route] pour le tuteur de ce foyer, le 12 janvier 2027.
Future<GoRouter> monterFoyerPause(
  WidgetTester tester,
  String route, {
  required Size taille,
  bool baseDAvant = false,
  Key? cadre,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final List<FinancesProfil> profils = financesPause(baseDAvant: baseDAvant);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: FauxServiceAppairage()
            ..elevesRendus = <EleveDuFoyer>[
              for (final FinancesProfil p in profils)
                EleveDuFoyer(
                  id: p.profilId,
                  prenom: p.prenom,
                  identifiantImmuable: 'STUD-${p.profilId}',
                  mode: InterfaceMode.standard,
                  camera: CameraPolicy.allowed,
                ),
            ],
        ),
        horlogeFoyerProvider.overrideWithValue(() => DateTime(2027, 1, 12, 12)),
        portPaiementsFoyerProvider.overrideWithValue(_Finances(profils)),
        portPolitiqueFamilleProvider.overrideWithValue(
          const PolitiqueFamilleDemo(),
        ),
        portRechargeFoyerProvider.overrideWithValue(_Recharge(profils)),
        portAccesFoyerProvider.overrideWithValue(_Acces(profils)),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadre,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(route);
  await stabiliser(tester);
  return routeur;
}

/// `pauses_a_traiter` : une demande sur fevrier 2027 ; [regle] : le serveur dit
/// qu'un mois entier en pause ne se paie pas.
Map<String, Object?> filePauseServeur({
  required bool regle,
  Map<String, Object?> demande = const <String, Object?>{},
}) {
  final Map<String, Object?> f = fileServeur();
  return <String, Object?>{
    ...f,
    'a_traiter': <Object?>[
      <String, Object?>{
        ...(f['a_traiter']! as List<Object?>).first! as Map<String, Object?>,
        ...demande,
      },
    ],
    'regle': <String, Object?>{
      'exception_mois_max': 3,
      if (regle) 'mois_entier_non_paye': true,
    },
  };
}
