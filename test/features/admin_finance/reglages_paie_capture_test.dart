// Captures de recette de REGLAGES-PAIE (11/12/2026) : la paie des
// enseignants de la direction avec le minimum de versement des remplacements
// en tete, la feuille qui le fixe, et le detail d'un enseignant avec sa part
// des remplacements et une seance corrigee (PAIE-SUITE). Donnees de
// demonstration seulement. 390, 1280 et 1440, clair.
//
// Saute sans CAPTURE_DIR (la CI ne l'execute jamais, rien n'est ecrit) :
//
//   CAPTURE_DIR=docs/current/captures/E2E/REGLAGES-PAIE \
//     flutter test test/features/admin_finance/reglages_paie_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_obligations_payables.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/comptable/modeles_comptable.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_finance/finance_page.dart';
import 'package:rewayah_academy/features/admin_finance/reglages_paie.dart';
import 'package:rewayah_academy/features/comptable/paiements/detail_paiement_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/comptable/paiements_demo.dart';
import '../../support/demo/demo_finance_page.dart';
import '../comptable/paiements/support_paiements.dart';
import 'reserve_delegation/support_direction.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

class _Reglages implements PortReglagesPaie {
  const _Reglages();

  @override
  Future<ReglagesPaie> lire() async => ReglagesPaie(
    moisCourant: DateTime(2026, 12),
    devise: 'USD',
    minimumEnVigueur: _usd(2000),
    minimumDepuis: DateTime(2026, 12),
    minimumsAVenir: <MinimumAVenir>[
      MinimumAVenir(moisEffet: DateTime(2027, 2), montant: _usd(3000)),
    ],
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

  // H1-SUITE : la file des seances a decider n'est pas l'objet de ce test.
  @override
  Future<SeancesPaieADecider> seancesADecider() =>
      Future<SeancesPaieADecider>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) => Future<SeancePaie>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) =>
      Future<SeancePaie>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) =>
      Future<SeancePaie>.error(const CapaciteIndisponible('H1-SUITE'));

  @override
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) => Future<SommeARemettre>.error(const CapaciteIndisponible('H1-SUITE'));
}

ObligationPayable _avec(ObligationPayable o, PartRemplacement? r) =>
    ObligationPayable(
      id: o.id,
      version: o.version,
      periode: o.periode,
      beneficiaire: o.beneficiaire,
      montant: o.montant,
      etat: o.etat,
      echeance: o.echeance,
      lignes: <LigneCalcul>[
        for (final (int i, LigneCalcul l) in o.lignes.indexed)
          i == 0 && r != null
              ? LigneCalcul(
                  id: l.id,
                  libelle: l.libelle,
                  montant: _usd(468),
                  source: l.source,
                  date: l.date,
                  correction: CorrectionPaie(
                    ancien: _usd(398),
                    nouveau: _usd(468),
                    ecart: _usd(70),
                    motif: 'correction : guide en vigueur au 01/12/2026',
                  ),
                )
              : l,
      ],
      destination: o.destination,
      preuve: o.preuve,
      prestatairePrevu: o.prestatairePrevu,
      permissions: o.permissions,
      classes: o.classes,
      remplacement: r,
      pointsManquants: o.pointsManquants,
    );

const PartRemplacement _retenu = PartRemplacement(
  gainsMois: Montant(190, 'USD'),
  reportEntrant: Montant(0, 'USD'),
  minimum: Montant(2000, 'USD'),
  verse: Montant(0, 'USD'),
  retenu: Montant(190, 'USD'),
);

const PartRemplacement _libere = PartRemplacement(
  gainsMois: Montant(760, 'USD'),
  reportEntrant: Montant(1330, 'USD'),
  minimum: Montant(2000, 'USD'),
  verse: Montant(2090, 'USD'),
  retenu: Montant(0, 'USD'),
);

/// La demonstration, avec des remplacements sur les deux premieres lignes.
class _Obligations implements PortObligationsPayables {
  _Obligations(this._demo);

  final PortObligationsPayables _demo;

  PartRemplacement? _part(int i) => switch (i) {
    0 => _retenu,
    1 => _libere,
    _ => null,
  };

  @override
  Future<List<ObligationPayable>> liste(FiltreObligations filtre) async {
    final List<ObligationPayable> l = await _demo.liste(filtre);
    return <ObligationPayable>[
      for (final (int i, ObligationPayable o) in l.indexed) _avec(o, _part(i)),
    ];
  }

  @override
  Future<ObligationPayable> detail(String obligationId) async =>
      _avec(await _demo.detail(obligationId), _retenu);

  @override
  Future<SignalementEcart> signalerEcart({
    required String obligationId,
    required String ligneId,
    required String motif,
    required String cleIdempotence,
  }) => _demo.signalerEcart(
    obligationId: obligationId,
    ligneId: ligneId,
    motif: motif,
    cleIdempotence: cleIdempotence,
  );

  @override
  Future<List<EntreeJournal>> journal(String obligationId) =>
      _demo.journal(obligationId);
}

List<Override> _surcharges() => <Override>[
  ...sessionDirection(),
  portObligationsPayablesProvider.overrideWithValue(
    _Obligations(ObligationsPayablesDemo(EtatDemoPaiements())),
  ),
  portReglagesPaieProvider.overrideWithValue(const _Reglages()),
  ...surchargesCommunes(montantsAffiches: true),
];

MaterialApp _app({GoRouter? routeur, Widget? accueil}) {
  final ThemeData clair = AppTheme.pour(
    InterfaceMode.standard,
    Brightness.light,
  );
  if (routeur != null) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: clair,
      locale: AppLocale.fr.flutterLocale,
      supportedLocales: AppLocaleUtils.supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: routeur,
    );
  }
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: clair,
    locale: AppLocale.fr.flutterLocale,
    supportedLocales: AppLocaleUtils.supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: accueil,
  );
}

Future<void> _monterPaie(WidgetTester tester) async {
  final GoRouter routeur = GoRouter(
    initialLocation: adresseDemoFinance(OngletFinance.paie),
    routes: routesDemoFinance('staging'),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: _surcharges(),
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: _app(routeur: routeur),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group(
    'Capture : reglages de la paie (REGLAGES-PAIE)',
    skip: sautSansCapture,
    () {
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
          expect(find.byType(BlocReglagesPaie), findsOneWidget);
          debugPrint('PNG ${await capturer(tester, 'paie_$nom')}');
        });

        testWidgets('feuille $nom', (WidgetTester tester) async {
          fixerVueCapture(tester, Size(vue.width, 900), 1);
          await _monterPaie(tester);
          await tester.tap(find.byKey(BlocReglagesPaie.cleChanger));
          await tester.pumpAndSettle();
          expect(find.byType(FeuilleMinimumRemplacement), findsOneWidget);
          debugPrint('PNG ${await capturer(tester, 'feuille_$nom')}');
        });

        testWidgets('point $nom', (WidgetTester tester) async {
          fixerVueCapture(tester, Size(vue.width, 1000), 1);
          await _monterPaie(tester);
          await tester.tap(find.byKey(BlocReglagesPaie.cleChangerPoint));
          await tester.pumpAndSettle();
          expect(find.byType(FeuillePointSeance), findsOneWidget);
          debugPrint('PNG ${await capturer(tester, 'point_$nom')}');
        });

        testWidgets('detail $nom', (WidgetTester tester) async {
          fixerVueCapture(
            tester,
            Size(vue.width, vue.width < 600 ? 2600 : 1500),
            1,
          );
          await tester.pumpWidget(
            ProviderScope(
              overrides: _surcharges(),
              child: TranslationProvider(
                child: RepaintBoundary(
                  key: cadreCapture,
                  child: _app(
                    accueil: DetailPaiementPage.direction(
                      obligationId: PaiementsDemo.obligationRecalculee,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          debugPrint('PNG ${await capturer(tester, 'detail_$nom')}');
        });
      }
    },
  );
}
