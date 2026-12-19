// H16-TER (19/12/2026, decision du pilote) : la somme qui manquait a la
// tresorerie libre pour rembourser une famille, dans « Seances a decider »,
// et son seul geste, « J'ai remis la somme ». Captures R3, vraies polices,
// donnees de demonstration.
//
// 1. La liste : la somme a remettre en tete (la phrase : le remboursement, la
//    famille, le jour, ce qui manquait), puis une seance dont la paie attend
//    l'argent.
// 2. La decision : ce que fait le geste (l'apport du montant exact est ecrit
//    une seule fois dans la tresorerie libre, son solde remonte d'autant, les
//    paies qui attendaient cet argent repartent), un seul bouton plein.
// 3. Apres la reponse du serveur : la verite ecrite sur la ligne (qui, quand,
//    l'apport) ; la seance dont la paie attendait l'argent est payee et sort
//    de la liste.
//
// 1280 et 1440, en francais et en arabe. Sautees sans CAPTURE_DIR (la CI ne
// les execute jamais) :
//
//   CAPTURE_DIR=docs/current/captures/E2E/H16TER \
//     flutter test test/features/admin_finance/h16ter_capture_test.dart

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
import 'package:rewayah_academy/features/admin_finance/seances_paie_a_decider.dart';
import 'package:rewayah_academy/features/admin_finance/somme_a_remettre.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/comptable/paiements_demo.dart';
import '../../support/demo/demo_finance_page.dart';
import '../comptable/paiements/support_paiements.dart';
import 'reserve_delegation/support_direction.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// Un remboursement de 12 $ : il manquait 7 $ a la tresorerie libre.
SommeARemettre _manque() => SommeARemettre(
  id: 41,
  remboursement: _usd(1200),
  manque: _usd(700),
  le: DateTime.utc(2026, 12, 19, 9, 15),
  famille: 'Famille-Demo',
);

/// Une seance dont la paie attend l'argent (la tresorerie libre est sous
/// zero : elle ne couvre plus aucune paie).
SeancePaie _fonds() => SeancePaie(
  seanceId: 'h16ter-s1',
  debut: DateTime.utc(2026, 12, 16, 16),
  etat: EtatSeancePaie.enFile,
  devise: 'USD',
  classe: 'An-Nour',
  enseignant: 'Enseignante Demo',
  cause: CauseSeancePaie.fondsInsuffisants,
  geste: GesteSeancePaie.reprendre,
  enseignantMinutes: 58,
  elevesPresents: 1,
  elevesInscrits: 2,
  montantMax: _usd(10000),
  fonds: FondsSeancePaie(
    du: _usd(190),
    manque: _usd(190),
    depuis: DateTime.utc(2026, 12, 16, 17),
    constateLe: DateTime.utc(2026, 12, 19, 9, 20),
  ),
);

class _Paie implements PortReglagesPaie {
  final List<SommeARemettre> _manques = <SommeARemettre>[_manque()];

  /// Comme le serveur : l'apport de 7 $ couvre la paie de 1,90 $ qui
  /// attendait, ecrite aussitot ; la seance sort de la liste.
  bool _seancePayee = false;

  @override
  Future<SeancesPaieADecider> seancesADecider() async => SeancesPaieADecider(
    peutDecider: true,
    seances: <SeancePaie>[if (!_seancePayee) _fonds()],
    manques: List<SommeARemettre>.of(_manques),
  );

  @override
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) async {
    final SommeARemettre m = _manques.firstWhere(
      (SommeARemettre x) => x.id == ligne,
    );
    _manques.remove(m);
    _seancePayee = true;
    return SommeARemettre(
      id: m.id,
      remboursement: m.remboursement,
      manque: m.manque,
      le: m.le,
      famille: m.famille,
      remise: true,
      remisePar: 'Direction Demo',
      remiseLe: DateTime.utc(2026, 12, 19, 11, 30),
      seancesPayees: 1,
    );
  }

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) =>
      throw UnimplementedError();

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) => throw UnimplementedError();

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) =>
      throw UnimplementedError();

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

Future<void> _monterPaie(
  WidgetTester tester,
  AppLocale langue,
  _Paie paie,
) async {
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
        portReglagesPaieProvider.overrideWithValue(paie),
        ...surchargesCommunes(montantsAffiches: true),
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: langue.flutterLocale,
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
  group('Captures H16-TER', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final (AppLocale, Size) cas in <(AppLocale, Size)>[
      (AppLocale.fr, const Size(1280, 800)),
      (AppLocale.fr, const Size(1440, 900)),
      (AppLocale.ar, const Size(1280, 800)),
      (AppLocale.ar, const Size(1440, 900)),
    ]) {
      final AppLocale langue = cas.$1;
      final Size vue = cas.$2;
      final String suffixe = '${langue.languageCode}_${vue.width.toInt()}';

      testWidgets('liste, decision et verite $suffixe', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(tester, Size(vue.width, 1100), 1);
        await _monterPaie(tester, langue, _Paie());
        await tester.tap(find.byKey(BlocSeancesPaieADecider.cleOuvrir));
        await tester.pumpAndSettle();
        expect(find.byKey(LigneSommeARemettre.cle(41)), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'h16ter_liste_$suffixe')}');

        await tester.tap(find.byKey(LigneSommeARemettre.cleGeste(41)));
        await tester.pumpAndSettle();
        expect(find.byKey(DecisionSommeARemettre.cleConfirmer), findsOneWidget);
        debugPrint('PNG ${await capturer(tester, 'h16ter_decision_$suffixe')}');

        await tester.tap(find.byKey(DecisionSommeARemettre.cleConfirmer));
        await tester.pumpAndSettle();
        expect(find.byKey(LigneSommeARemettre.cleVerite(41)), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'h16ter_remise_$suffixe')}');
      });
    }
  });
}
