// H22 (directeur, 18/12/2026 : « Pour chaque personne, par défaut, il ne peut
// payer qu'un seul mois. On ne peut pas accumuler »). Par defaut, le serveur ne
// propose qu'un choix par profil ; l'ecran le montre tel quel, sur de vrais
// JSON du serveur, pour les trois etats :
//   - un profil qui doit quelque chose (novembre au prorata et decembre) : une
//     seule ligne vraie, « 75,90 $ : ce qui est du (novembre et decembre) » ;
//   - un profil qui ne doit rien : « 55 $ pour un mois (janvier) » ;
//   - un profil avant le debut de ses cours : « 55 $ pour un mois ».
// Ni « moins » ni « plus » ; la case seule decide. Le detail (prix, remise de
// famille, prorata) reste a portee, replie sous « Voir le detail » (regle 7).
// « Payer pour plusieurs profils » reste : un seul paiement, un mois chacun.
// A 412 et 1280 de large, en francais et en arabe, rien ne deborde.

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
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/suivi_paiement.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

const String _mariam = DonneesFinanceDemo.mariamId;
const String _ibrahim = DonneesFinanceDemo.ibrahimId;
const String _aicha = DonneesFinanceDemo.aichaId;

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

Future<void> _monter(
  WidgetTester tester, {
  required PortRechargeFoyer port,
  Size taille = const Size(412, 2600),
  double echelle = 1,
  TextDirection direction = TextDirection.ltr,
}) async {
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
  List<Map<String, Object?>> lignes = const <Map<String, Object?>>[],
  List<Map<String, Object?>> non = const <Map<String, Object?>>[],
}) => <String, Object?>{
  'nbMois': nb,
  'formule': formule,
  'montant': _montant(montant),
  'dette': _montant(dette),
  'avance': _montant(avance),
  'moisCouverts': couverts,
  'lignes': lignes,
  'nonAppliquees': non,
};

Map<String, Object?> _enveloppe(
  String id,
  String prenom,
  String etat,
  int dette,
  Map<String, Object?> option, {
  List<Object?> moisDus = const <Object?>[],
  int rang = 1,
}) => <String, Object?>{
  'id': id,
  'prenom': prenom,
  'cleAvatar': null,
  'solde': _montant(0),
  'etat': etat,
  'rang': rang,
  'tarif': _montant(5500),
  'montantSuggere': dette > 0 ? _montant(dette) : null,
  'montantsProposes': <Object?>[option['montant']],
  'formules': <Object?>[
    <String, Object?>{
      'montant': option['montant'],
      'formule': option['formule'],
    },
  ],
  'dette': <String, Object?>{
    'total': _montant(dette),
    'solde': _montant(0),
    'mois': moisDus,
  },
  'options': <Object?>[option],
};

Map<String, Object?> _moisDu(
  String mois,
  int montant,
  List<Map<String, Object?>> lignes, {
  Map<String, Object?>? prorata,
}) => <String, Object?>{
  'mois': mois,
  'montant': _montant(montant),
  'apercu': false,
  'lignes': lignes,
  'prorata': prorata,
};

/// Le reglage a 1 (par defaut) : un choix par profil.
/// Mariam (2e inscrite, 8 %) doit novembre au prorata (25,30 $) et decembre
/// (50,60 $) : 75,90 $, ce qui est du seul. Ibrahim, a jour, paie janvier.
/// Aicha, avant le debut de ses cours, paie un mois sans date.
List<BeneficiaireRecharge> _profils() => <BeneficiaireRecharge>[
  beneficiaireRechargeJson(
    _enveloppe(
      _mariam,
      'Mariam',
      'en_classe',
      7590,
      _option(nb: 0, formule: 'libre', montant: 7590, dette: 7590, avance: 0),
      rang: 2,
      moisDus: <Object?>[
        _moisDu(
          '2026-11-01',
          2530,
          <Map<String, Object?>>[
            <String, Object?>{
              'nature': 'tarif',
              'montant': _montant(5500),
              'rang': null,
            },
            <String, Object?>{
              'nature': 'remise_rang',
              'montant': _montant(-440),
              'rang': 2,
            },
            <String, Object?>{
              'nature': 'prorata',
              'montant': _montant(-2530),
              'rang': null,
            },
          ],
          prorata: <String, Object?>{
            'entreeLe': '2026-11-14',
            'seancesRestantes': 6,
            'seancesDuMois': 12,
          },
        ),
        _moisDu('2026-12-01', 5060, <Map<String, Object?>>[
          <String, Object?>{
            'nature': 'tarif',
            'montant': _montant(5500),
            'rang': null,
          },
          <String, Object?>{
            'nature': 'remise_rang',
            'montant': _montant(-440),
            'rang': 2,
          },
        ]),
      ],
    ),
  ),
  beneficiaireRechargeJson(
    _enveloppe(
      _ibrahim,
      'Ibrahim',
      'en_classe',
      0,
      _option(
        nb: 1,
        formule: 'avance',
        montant: 5500,
        dette: 0,
        avance: 5500,
        couverts: <String, Object?>{
          'debut': '2027-01-01',
          'fin': '2027-01-01',
          'nbMois': 1,
        },
        lignes: <Map<String, Object?>>[
          <String, Object?>{
            'code': 'prix',
            'montant': _montant(5500),
            'nbMois': 1,
          },
        ],
        non: <Map<String, Object?>>[
          <String, Object?>{
            'type': 'remise_famille',
            'code': 'premier_inscrit',
          },
        ],
      ),
    ),
  ),
  beneficiaireRechargeJson(
    _enveloppe(
      _aicha,
      'Aicha',
      'avant_premier_mois',
      0,
      _option(
        nb: 1,
        formule: 'mois',
        montant: 5500,
        dette: 0,
        avance: 5500,
        lignes: <Map<String, Object?>>[
          <String, Object?>{
            'code': 'prix',
            'montant': _montant(5500),
            'nbMois': 1,
          },
        ],
      ),
    ),
  ),
];

/// Un port qui rend ces profils et garde les choix envoyes.
class _PortUnMois implements PortRechargeFoyer {
  final List<List<MontantRecharge>> envois = <List<MontantRecharge>>[];

  @override
  Future<List<BeneficiaireRecharge>> beneficiaires() async => _profils();

  @override
  Future<RecapitulatifRecharge> verifierMontants(
    List<MontantRecharge> choix,
  ) async {
    envois.add(choix);
    return DonneesFinanceDemo.recapitulatifDe(_profils(), choix);
  }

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

String _m(int mineur) => sansAncre(formaterMontant(Montant(mineur, 'USD')));

Future<void> _taper(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f);
  await stabiliser(tester);
}

Finder _texte(String morceau) =>
    find.textContaining(morceau, findRichText: true);

void _aucunMoinsNiPlus() {
  for (final String id in <String>[_mariam, _ibrahim, _aicha]) {
    expect(find.byKey(RechargeFoyerPage.moinsDe(id)), findsNothing);
    expect(find.byKey(RechargeFoyerPage.plusDe(id)), findsNothing);
  }
}

void main() {
  testWidgets(
    'un profil qui doit : une seule ligne vraie, ce qui est du et ses mois ; '
    'le detail replie',
    (WidgetTester tester) async {
      final _PortUnMois port = _PortUnMois();
      await _monter(tester, port: port);
      _aucunMoinsNiPlus();
      await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(_mariam)));
      _aucunMoinsNiPlus();
      expect(
        find.descendant(
          of: find.byKey(RechargeFoyerPage.montantDe(_mariam)),
          matching: find.text(
            '${_m(7590)}\u00a0: ce qui est dû (novembre et décembre)',
          ),
        ),
        findsOneWidget,
      );
      // La case seule retient ce qui est du : le serveur le recoit.
      expect(port.envois.last.single.beneficiaireId, _mariam);
      expect(port.envois.last.single.nbMois, 0);
      expect(port.envois.last.single.montant, const Montant(7590, 'USD'));
      // Le detail est replie : le prorata n'est pas dit tant qu'on ne l'ouvre pas.
      expect(_texte('Au prorata des séances du mois'), findsNothing);
      expect(find.text('Voir le détail'), findsOneWidget);
      await _taper(tester, find.byKey(RechargeFoyerPage.detailLienDe(_mariam)));
      expect(find.byKey(RechargeFoyerPage.detailDe(_mariam)), findsOneWidget);
      expect(_texte('Au prorata des séances du mois'), findsOneWidget);
      expect(_texte('Début le 14 novembre'), findsOneWidget);
      expect(_texte('Remise de famille, deuxième inscrit'), findsWidgets);
      expect(find.text('Masquer le détail'), findsOneWidget);
      await _taper(tester, find.byKey(RechargeFoyerPage.detailLienDe(_mariam)));
      expect(_texte('Au prorata des séances du mois'), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('un profil a jour : un mois, le suivant, dit avec son nom', (
    WidgetTester tester,
  ) async {
    final _PortUnMois port = _PortUnMois();
    await _monter(tester, port: port);
    await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(_ibrahim)));
    _aucunMoinsNiPlus();
    expect(_texte('${_m(5500)} pour un mois (janvier)'), findsOneWidget);
    expect(port.envois.last.single.nbMois, 1);
    expect(port.envois.last.single.montant, const Montant(5500, 'USD'));
    // Rien n'annonce une remise de paiement d'avance impossible.
    expect(_texte('paiement d\'avance'), findsNothing);
  });

  testWidgets('avant le debut des cours : un mois, sans date, et pourquoi', (
    WidgetTester tester,
  ) async {
    final _PortUnMois port = _PortUnMois();
    await _monter(tester, port: port);
    await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(_aicha)));
    _aucunMoinsNiPlus();
    expect(
      find.descendant(
        of: find.byKey(RechargeFoyerPage.montantDe(_aicha)),
        matching: find.text('${_m(5500)} pour un mois'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(RechargeFoyerPage.avantPremierMoisDe(_aicha)),
      findsOneWidget,
    );
    expect(port.envois.last.single.nbMois, 1);
    await _taper(tester, find.byKey(RechargeFoyerPage.detailLienDe(_aicha)));
    expect(_texte('Il sera compté dès le début de vos cours'), findsOneWidget);
  });

  testWidgets(
    'payer pour plusieurs profils reste : un seul paiement, un mois chacun',
    (WidgetTester tester) async {
      final _PortUnMois port = _PortUnMois();
      await _monter(tester, port: port);
      for (final String id in <String>[_mariam, _ibrahim, _aicha]) {
        await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(id)));
      }
      _aucunMoinsNiPlus();
      final List<MontantRecharge> choix = port.envois.last;
      expect(choix.length, 3);
      expect(
        <int?>[for (final MontantRecharge c in choix) c.nbMois],
        <int?>[0, 1, 1],
      );
      // Decocher retire le profil ; recocher le reprend, avec le meme montant.
      await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(_ibrahim)));
      expect(port.envois.last.length, 2);
      await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(_ibrahim)));
      expect(port.envois.last.length, 3);
      verifierUnSeulBoutonPlein(tester);
    },
  );

  for (final Size taille in <Size>[
    const Size(412, 2600),
    const Size(1280, 1800),
  ]) {
    testWidgets(
      '${taille.width.toInt()} : les trois lignes se lisent, rien ne deborde',
      (WidgetTester tester) async {
        await _monter(tester, port: _PortUnMois(), taille: taille);
        for (final String id in <String>[_mariam, _ibrahim, _aicha]) {
          await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(id)));
        }
        await _taper(
          tester,
          find.byKey(RechargeFoyerPage.detailLienDe(_mariam)),
        );
        if (taille.width >= 1280) {
          final Size explication = tester.getSize(
            find.byKey(RechargeFoyerPage.explicationDe(_mariam)),
          );
          expect(explication.width, lessThan(taille.width / 2));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('320 px, texte x2 : la ligne passe a la ligne sans deborder', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: _PortUnMois(),
      taille: const Size(320, 3600),
      echelle: 2,
    );
    await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(_mariam)));
    await _taper(tester, find.byKey(RechargeFoyerPage.detailLienDe(_mariam)));
    expect(tester.takeException(), isNull);
  });

  group('arabe', () {
    setUp(() => LocaleSettings.setLocale(AppLocale.ar));
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    testWidgets('ar 412 : la ligne du choix unique, de droite a gauche', (
      WidgetTester tester,
    ) async {
      await _monter(tester, port: _PortUnMois(), direction: TextDirection.rtl);
      await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(_mariam)));
      _aucunMoinsNiPlus();
      expect(_texte('المبلغ المستحق'), findsWidgets);
      expect(_texte('نوفمبر'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
  // Captures R3 (docs/current/captures/E2E/h22-un-mois/), polices du depot :
  //   CAPTURE_DIR=docs/current/captures/E2E/h22-un-mois flutter test \
  //     test/features/foyer/recharge_un_mois_test.dart
  group('captures R3', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    Future<void> troisEtats(
      WidgetTester tester,
      Size taille, {
      TextDirection direction = TextDirection.ltr,
      bool detail = false,
    }) async {
      masquerRubanDebug();
      await _monter(
        tester,
        port: _PortUnMois(),
        taille: taille,
        direction: direction,
      );
      for (final String id in <String>[_mariam, _ibrahim, _aicha]) {
        await _taper(tester, find.byKey(RechargeFoyerPage.caseDe(id)));
      }
      if (detail) {
        await _taper(
          tester,
          find.byKey(RechargeFoyerPage.detailLienDe(_mariam)),
        );
      }
      await tester.pumpAndSettle();
      // La page defile : on revient en haut pour la capture.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await tester.pumpAndSettle();
    }

    for (final (String nom, Size taille, bool detail) in <(String, Size, bool)>[
      ('h22_paiement_trois_etats_fr_412', const Size(412, 2300), false),
      ('h22_paiement_detail_ouvert_fr_412', const Size(412, 2700), true),
      ('h22_paiement_trois_etats_fr_1280', const Size(1280, 1500), false),
      ('h22_paiement_detail_ouvert_fr_1280', const Size(1280, 1700), true),
    ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await troisEtats(tester, taille, detail: detail);
        debugPrint('PNG ${await capturerVue(tester, nom)}');
      });
    }

    group('arabe', () {
      setUp(() => LocaleSettings.setLocale(AppLocale.ar));
      tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      for (final (String nom, Size taille) in <(String, Size)>[
        ('h22_paiement_trois_etats_ar_412', const Size(412, 2300)),
        ('h22_paiement_trois_etats_ar_1280', const Size(1280, 1500)),
      ]) {
        testWidgets(nom, (WidgetTester tester) async {
          await troisEtats(tester, taille, direction: TextDirection.rtl);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    });

    // Captures H24 : le rang de famille en toutes lettres (« deuxième
    // inscrit »), detail ouvert, a 390, 1280 et 1440, en francais et en arabe :
    //   CAPTURE_DIR=docs/current/captures/E2E/h24-petits-defauts flutter test \
    //     --no-pub test/features/foyer/recharge_un_mois_test.dart \
    //     --plain-name h24
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      group('h24 ${langue.languageCode}', () {
        setUp(() => LocaleSettings.setLocale(langue));
        tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        for (final double largeur in <double>[390, 1280, 1440]) {
          final String nom =
              'h24_rang_famille_${langue.languageCode}_${largeur.toInt()}';
          testWidgets(nom, (WidgetTester tester) async {
            await troisEtats(
              tester,
              Size(largeur, largeur < 600 ? 2700 : 1700),
              direction: langue == AppLocale.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              detail: true,
            );
            expect(
              _texte(
                langue == AppLocale.ar
                    ? 'المسجَّل الثاني'
                    : 'Remise de famille, deuxième inscrit',
              ),
              findsWidgets,
            );
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturerVue(tester, nom)}');
          });
        }
      });
    }
  });
}
