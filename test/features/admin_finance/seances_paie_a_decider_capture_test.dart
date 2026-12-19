// Captures de recette de H1-SUITE E2 (18/12/2026) : la paie des enseignants
// de la direction avec « Seances a decider » en tete (avant les reglages), la
// feuille de la file (cause, mesures, tarif d'aujourd'hui a titre
// d'information), la decision « Fixer le montant » (rien de prerempli), puis
// la verite ecrite sur la seance. Donnees de demonstration seulement. 390,
// 1280 et 1440, clair, francais.
//
// Saute sans CAPTURE_DIR (la CI ne l'execute jamais, rien n'est ecrit) :
//
//   CAPTURE_DIR=docs/current/captures/E2E/h1-suite \
//     flutter test test/features/admin_finance/seances_paie_a_decider_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_obligations_payables.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_finance/finance_page.dart';
import 'package:rewayah_academy/features/admin_finance/reglages_paie.dart';
import 'package:rewayah_academy/features/admin_finance/seances_paie_a_decider.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/comptable/paiements_demo.dart';
import '../../support/demo/demo_finance_page.dart';
import '../comptable/paiements/support_paiements.dart';
import 'reserve_delegation/support_direction.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// Les reglages de la paie (inchanges) et la file des seances a decider.
class _Paie implements PortReglagesPaie {
  _Paie();

  final List<SeancePaie> _file = <SeancePaie>[
    SeancePaie(
      seanceId: 's1',
      debut: DateTime.utc(2026, 10, 24, 16),
      etat: EtatSeancePaie.enFile,
      devise: 'USD',
      classe: 'An-Nour',
      enseignant: 'Enseignante Demo',
      cause: CauseSeancePaie.politiqueSansTaux,
      geste: GesteSeancePaie.fixerMontant,
      enseignantMinutes: 50,
      elevesPresents: 2,
      elevesInscrits: 3,
      tarifAujourdhui: TarifAujourdhui(
        politique: 'v2.3.0',
        montant: _usd(317),
        taux: _usd(190),
        presents: 2,
        minutes: 50,
      ),
      montantMax: _usd(10000),
    ),
    SeancePaie(
      seanceId: 's2',
      debut: DateTime.utc(2026, 10, 31, 16),
      etat: EtatSeancePaie.enFile,
      devise: 'USD',
      classe: 'Al-Fajr',
      adulte: true,
      enseignant: 'Enseignant Demo',
      cause: CauseSeancePaie.politiqueSansTaux,
      geste: GesteSeancePaie.fixerMontant,
      enseignantMinutes: 43,
      elevesPresents: 1,
      elevesInscrits: 2,
      tarifAujourdhui: TarifAujourdhui(
        politique: 'v2.3.0',
        montant: _usd(113),
        taux: _usd(157),
        presents: 1,
        minutes: 43,
      ),
      montantMax: _usd(10000),
    ),
    SeancePaie(
      seanceId: 's5',
      debut: DateTime.utc(2026, 11, 14, 16),
      etat: EtatSeancePaie.enFile,
      devise: 'USD',
      classe: 'Ar-Rahma',
      enseignant: 'Enseignante Demo',
      cause: CauseSeancePaie.dureeNonMesuree,
      geste: GesteSeancePaie.retenirDuree,
      elevesPresents: 1,
      elevesInscrits: 1,
      fenetreMinutes: 60,
      montantDuree: _usd(199),
    ),
  ];

  @override
  Future<SeancesPaieADecider> seancesADecider() async => SeancesPaieADecider(
    peutDecider: true,
    seances: List<SeancePaie>.of(_file),
  );

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) async {
    final SeancePaie s = _file.firstWhere(
      (SeancePaie x) => x.seanceId == seanceId,
    );
    _file.remove(s);
    final DateTime le = DateTime.utc(2026, 12, 18, 9, 30);
    return SeancePaie(
      seanceId: s.seanceId,
      debut: s.debut,
      etat: EtatSeancePaie.payee,
      devise: s.devise,
      classe: s.classe,
      enseignant: s.enseignant,
      decision: DecisionSeancePaie(
        montant: _usd(montantMineur),
        motif: motif,
        par: 'Direction Demo',
        le: le,
      ),
      montant: _usd(montantMineur),
      traiteLe: le,
      traitePar: 'Direction Demo',
    );
  }

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) =>
      throw UnimplementedError();

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) =>
      throw UnimplementedError();

  @override
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) => throw UnimplementedError();

  @override
  Future<ReglagesPaie> lire() async => ReglagesPaie(
    moisCourant: DateTime(2026, 12),
    devise: 'USD',
    minimumEnVigueur: _usd(2000),
    minimumDepuis: DateTime(2026, 12),
    minimumsAVenir: const <MinimumAVenir>[],
  );

  @override
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  }) async {}

  @override
  Future<ReglagesPointSeance> lirePointSeance() async =>
      const ReglagesPointSeance(
        modifiableHeures: 24,
        aSuiviParSemaine: 1,
        tientLieuDeCahier: true,
      );

  @override
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance r) async =>
      r;
}

Future<void> _monterPaie(WidgetTester tester) async {
  final GoRouter routeur = GoRouter(
    initialLocation: adresseDemoFinance(OngletFinance.paie),
    routes: routesDemoFinance('staging'),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...sessionDirection(),
        portObligationsPayablesProvider.overrideWithValue(
          ObligationsPayablesDemo(EtatDemoPaiements()),
        ),
        portReglagesPaieProvider.overrideWithValue(_Paie()),
        ...surchargesCommunes(montantsAffiches: true),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: AppLocale.fr.flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: routeur,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Capture : seances a decider (H1-SUITE E2)', skip: sautSansCapture, () {
    setUpAll(() async {
      final List<String> familles = await chargerPolicesDuDepot();
      debugPrint('FAMILLES chargees : ${familles.join(', ')}');
    });

    const List<(String, Size)> vues = <(String, Size)>[
      ('390', Size(390, 1500)),
      ('1280', Size(1280, 800)),
      ('1440', Size(1440, 900)),
    ];

    for (final (String nom, Size vue) in vues) {
      testWidgets('paie $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, vue, 1);
        await _monterPaie(tester);
        expect(find.byType(BlocSeancesPaieADecider), findsOneWidget);
        expect(find.byType(BlocReglagesPaie), findsOneWidget);
        debugPrint('PNG ${await capturer(tester, 'e2_paie_$nom')}');
      });

      testWidgets('file et decision $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, Size(vue.width, 1100), 1);
        await _monterPaie(tester);
        await tester.tap(find.byKey(BlocSeancesPaieADecider.cleOuvrir));
        await tester.pumpAndSettle();
        expect(find.byType(FeuilleSeancesPaie), findsOneWidget);
        debugPrint('PNG ${await capturer(tester, 'e2_file_$nom')}');

        await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('s1')));
        await tester.pumpAndSettle();
        debugPrint('PNG ${await capturer(tester, 'e2_decision_$nom')}');

        await tester.enterText(
          find.descendant(
            of: find.byKey(FeuilleSeancesPaie.cleMontant),
            matching: find.byType(EditableText),
          ),
          '2,50',
        );
        await tester.enterText(
          find.descendant(
            of: find.byKey(FeuilleSeancesPaie.cleMotif),
            matching: find.byType(EditableText),
          ),
          'Ancienne politique, séance tenue',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
        await tester.pumpAndSettle();
        expect(find.byKey(FeuilleSeancesPaie.cleVerite('s1')), findsOneWidget);
        debugPrint('PNG ${await capturer(tester, 'e2_verite_$nom')}');
      });
    }
  });
}
