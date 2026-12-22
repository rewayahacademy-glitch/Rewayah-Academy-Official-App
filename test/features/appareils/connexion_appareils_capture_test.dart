// Captures de la connexion des appareils de la famille, sur le VRAI routeur et
// avec les vraies polices : 390x844 et 1440x900, clair, plus le sombre et
// l'arabe pour la feuille du titulaire. Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/lecteur_qr.dart';
import 'package:rewayah_academy/core/appairage/profils_locaux.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/appairage/service_enfant.dart';
import 'package:rewayah_academy/core/appairage/statut_code_appairage.dart';
import 'package:rewayah_academy/core/cache/secure/stockage_securise.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/atterrissage_adulte.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/appareils/appairage_page.dart';
import 'package:rewayah_academy/features/appareils/appareils_page.dart';
import 'package:rewayah_academy/features/connexion/ordre_entree.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/memoire_appareil.dart';

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart' hide stabiliser;
import '../../support/demo/adulte_demo.dart';
import '../../support/harnais.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart'
    show Valeur, accueilDemo, surchargesAccueilAdulte;
import 'faux_appareils.dart';
import 'faux_statut_code.dart';

const EleveDuFoyer _adulte = EleveDuFoyer(
  id: 'p-guardian',
  prenom: 'Bocar',
  identifiantImmuable: 'STUD-TIT-000001',
  mode: InterfaceMode.standard,
  camera: CameraPolicy.forbidden,
);

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await stabiliser(tester);
}

typedef _Etat = ({
  String nom,
  String adresse,
  bool connecte,
  List<EleveDuFoyer> foyer,
  Future<void> Function(WidgetTester tester)? geste,
});

final List<_Etat> _etats = <_Etat>[
  (
    nom: 'a_code_et_cet_appareil',
    adresse: Routes.appairerPour('e1'),
    connecte: true,
    foyer: <EleveDuFoyer>[eleveDeTest()],
    geste: null,
  ),
  (
    nom: 'a_cet_appareil_question',
    adresse: Routes.appairerPour('e1'),
    connecte: true,
    foyer: <EleveDuFoyer>[eleveDeTest()],
    geste: (WidgetTester t) =>
        _taper(t, find.byKey(AppairagePage.cetAppareilKey)),
  ),
  (
    nom: 'a_tablette_neuve',
    adresse: Routes.racine,
    connecte: false,
    foyer: <EleveDuFoyer>[],
    geste: null,
  ),
  (
    nom: 'a_feuille_connexion',
    adresse: adresseConnexionDemandee,
    connecte: false,
    foyer: <EleveDuFoyer>[],
    geste: (WidgetTester w) => _taper(w, find.text(t.connexion.appareilEleve)),
  ),
  (
    nom: 'b_appareils_foyer_adulte_seul',
    adresse: Routes.tuteurFoyerAppareils,
    connecte: true,
    foyer: <EleveDuFoyer>[_adulte],
    geste: null,
  ),
  (
    nom: 'b_appareils_foyer_avec_enfants',
    adresse: Routes.tuteurFoyerAppareils,
    connecte: true,
    foyer: <EleveDuFoyer>[
      _adulte,
      eleveDeTest(),
      eleveDeTest(id: 'e2', prenom: 'Yusuf'),
    ],
    geste: null,
  ),
  (
    nom: 'b_feuille_autre_appareil',
    adresse: Routes.tuteurFoyerAppareils,
    connecte: true,
    foyer: <EleveDuFoyer>[_adulte],
    geste: (WidgetTester t) => _taper(t, find.byKey(AppareilsPage.moiKey)),
  ),
  (
    nom: 'c_compte_connexion_securite',
    adresse: Routes.compteConnexion,
    connecte: true,
    foyer: <EleveDuFoyer>[_adulte],
    geste: null,
  ),
];

Future<void> _monter(
  WidgetTester tester,
  _Etat etat, {
  ThemeMode mode = ThemeMode.light,
}) async {
  final SourceSession source = etat.connecte
      ? FausseSourceSession(sessionActive(AppRole.guardian))
      : FausseSourceSession(const SessionState.deconnecte());
  final FauxServiceAppairage appairage = FauxServiceAppairage()
    ..elevesRendus = etat.foyer
    ..code = CodeAppairage(
      code: 'AB23CD',
      expireA: DateTime.now().add(const Duration(minutes: 10)),
    );
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(source, appairage: appairage),
        ...surchargesAccueilAdulte(
          accueil: Valeur(accueilDemo()),
          historique: Valeur(DonneesAdulteDemo.historiqueSeances()),
        ),
        portCapaciteEleveProvider.overrideWithValue(
          const PortCapaciteEleveFactice(autonomes: <String>{'p-guardian'}),
        ),
        usageTitulaireProvider.overrideWith(
          (_, String _) async => UsageTitulaire.famille,
        ),
        portStatutCodeAppairageProvider.overrideWithValue(FauxStatutCode()),
        profilsLocauxProvider.overrideWithValue(FauxProfilsLocaux()),
        stockageSecuriseProvider.overrideWithValue(FauxStockageSecurise()),
        serviceEnfantProvider.overrideWithValue(FauxEnfantOuverture()),
        lecteurQrDisponibleProvider.overrideWithValue(true),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                darkTheme: AppTheme.pour(
                  InterfaceMode.standard,
                  Brightness.dark,
                ),
                themeMode: mode,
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
  routeur.go(etat.adresse);
  await stabiliser(tester);
  await etat.geste?.call(tester);
}

void main() {
  void oublier() {
    for (final String c in <String>[
      clefCompteConnu,
      clefAppareilEleve,
      clefEspaceEleveIci,
    ]) {
      effacerMemoireAppareil(c);
    }
  }

  group('captures', () {
    setUpAll(chargerPolicesDuDepot);
    setUp(oublier);
    tearDown(() async {
      oublier();
      await LocaleSettings.setLocale(AppLocale.fr);
    });

    for (final _Etat etat in _etats) {
      for (final (String taille, Size vue, double densite)
          in <(String, Size, double)>[
            ('390', const Size(390, 844), 2),
            ('1440', const Size(1440, 900), 1),
          ]) {
        testWidgets('${etat.nom} $taille', (WidgetTester tester) async {
          fixerVueCapture(tester, vue, densite);
          await _monter(tester, etat);
          await capturer(tester, '${etat.nom}_$taille');
          expect(tester.takeException(), isNull);
        });
      }
    }

    final _Etat feuille = _etats.firstWhere(
      (_Etat e) => e.nom == 'b_feuille_autre_appareil',
    );
    testWidgets('feuille du titulaire, sombre 390', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 844), 2);
      await _monter(tester, feuille, mode: ThemeMode.dark);
      await capturer(tester, '${feuille.nom}_sombre_390');
    });
    testWidgets('feuille du titulaire, arabe 390', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      fixerVueCapture(tester, const Size(390, 844), 2);
      await _monter(tester, feuille);
      await capturer(tester, '${feuille.nom}_ar_390');
    });
  }, skip: sautSansCapture);
}
