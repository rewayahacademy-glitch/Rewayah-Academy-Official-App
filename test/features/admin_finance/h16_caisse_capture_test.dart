// H16-CAISSE (directeur, 18/12/2026, Q11 : « le coffre fonds des clients
// engages ne passe jamais sous zero ; ce qui manque est pris sur la tresorerie
// libre ; s'il n'y a pas assez, la paie est refusee avec une phrase vraie a la
// direction ») : captures R3, vraies polices, donnees de demonstration.
//
// 1. La direction : « Seances a decider » avec une seance dont la paie attend
//    l'argent (qui, combien est du, combien manque, depuis quand), la
//    decision « Reessayer la paie », puis l'issue quand l'argent manque
//    toujours (rien n'est verse, le bouton revient pret).
// 2. L'enseignant : la ligne de la seance dans « Mes revenus » (« Due,
//    versement en attente », le montant et depuis quand).
//
// 390 en francais, 1280 et 1440 en francais et en arabe. Sautees sans
// CAPTURE_DIR (la CI ne les execute jamais) :
//
//   CAPTURE_DIR=docs/current/captures/E2E/h16-caisse \
//     flutter test test/features/admin_finance/h16_caisse_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_obligations_payables.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/admin_finance/finance_page.dart';
import 'package:rewayah_academy/features/admin_finance/seances_paie_a_decider.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/comptable/paiements_demo.dart';
import '../../support/demo/demo_finance_page.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';
import '../comptable/paiements/support_paiements.dart';
import 'reserve_delegation/support_direction.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// La seance dont la paie attend l'argent, avec ce qui manque.
SeancePaie _fonds(int manque) => SeancePaie(
  seanceId: 'h16-s1',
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
    manque: _usd(manque),
    depuis: DateTime.utc(2026, 12, 16, 17),
    constateLe: DateTime.utc(2026, 12, 18, 9),
  ),
);

/// La file : la seance qui attend l'argent, et une seance d'une ancienne
/// politique (pour voir les deux causes cote a cote).
class _Paie implements PortReglagesPaie {
  final List<SeancePaie> _file = <SeancePaie>[
    _fonds(80),
    SeancePaie(
      seanceId: 'h16-s2',
      debut: DateTime.utc(2026, 11, 14, 16),
      etat: EtatSeancePaie.enFile,
      devise: 'USD',
      classe: 'Ar-Rahma',
      enseignant: 'Enseignant Demo',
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

  /// L'argent manque toujours au second essai, mais moins.
  @override
  Future<SeancePaie> reprendreSeance(String seanceId) async {
    final SeancePaie ecrite = _fonds(30);
    _file
      ..removeWhere((SeancePaie s) => s.seanceId == seanceId)
      ..insert(0, ecrite);
    return ecrite;
  }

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

Future<void> _monterPaie(WidgetTester tester, AppLocale langue) async {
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

/// Un mois de l'enseignant : une seance payee, puis la seance due dont le
/// versement attend l'argent.
RevenusEnseignant _mois() {
  final RevenusEnseignant b = DonneesFinanceDemo.revenus();
  final RevenusClasse c = b.classes.first;
  RevenusSeance seance(String id, int jour, {bool attend = false}) =>
      RevenusSeance(
        seanceId: id,
        debut: DateTime(2026, 12, jour, 18),
        classeId: c.classeId,
        classe: c.classe,
        type: c.type,
        minutes: 60,
        montant: attend ? null : _usd(190),
        attente: attend ? AttenteVersement.direction : null,
        attenteFonds: attend
            ? AttenteFonds(du: _usd(190), depuis: DateTime(2026, 12, 16, 19))
            : null,
        eleves: <RevenusEleveSeance>[
          RevenusEleveSeance(
            eleveId: 'e1-$id',
            prenom: 'Lina',
            present: true,
            montant: attend ? null : _usd(190),
            presence: PresenceRevenus.presente,
          ),
        ],
      );
  return RevenusEnseignant(
    debut: DateTime(2026, 12),
    fin: DateTime(2026, 12, 31),
    classes: b.classes,
    total: b.total,
    totalEstime: b.totalEstime,
    seances: <RevenusSeance>[
      seance('h16-payee', 9),
      seance('h16-fonds', 16, attend: true),
    ],
  );
}

class _Revenus implements PortRevenusEnseignant {
  const _Revenus(this.r);

  final RevenusEnseignant r;

  @override
  Future<RevenusEnseignant> moisEnCours() async => r;

  @override
  Future<RevenusEnseignant> duMois(DateTime mois) async => r;

  @override
  Future<List<DateTime>> moisDisponibles() =>
      Future<List<DateTime>>.error(const CapaciteIndisponible('FI-BR-11'));

  @override
  Future<List<LigneReleve>> releve() =>
      Future<List<LigneReleve>>.error(const CapaciteIndisponible('FI-BR-11'));
}

Future<void> _monterRevenus(WidgetTester tester, Size taille) async {
  fixerVueCapture(tester, taille, 1);
  final RevenusEnseignant r = _mois();
  await tester.pumpWidget(
    hoteCapture(
      RevenusEnseignantPage(onRetour: () {}),
      surcharges: <Override>[
        sansPersonneConnectee(),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portRevenusEnseignantProvider.overrideWithValue(_Revenus(r)),
      ],
    ),
  );
  await stabiliser(tester);
  final Finder ligne = find.byKey(
    ValueKey<String>('revenus-classe-${r.classes.first.classeId}'),
  );
  await tester.scrollUntilVisible(
    ligne,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(
    find.descendant(of: ligne, matching: find.byType(Pressable)).first,
  );
  await stabiliser(tester);
  final BuildContext attente = tester.element(
    find.byKey(const ValueKey<String>('revenus-attente-h16-fonds')),
  );
  await tester.runAsync(
    () => Scrollable.ensureVisible(attente, alignment: 0.4),
  );
  await stabiliser(tester);
}

void main() {
  group('Captures H16-CAISSE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final (AppLocale, Size) cas in <(AppLocale, Size)>[
      (AppLocale.fr, const Size(390, 1100)),
      (AppLocale.fr, const Size(1280, 800)),
      (AppLocale.fr, const Size(1440, 900)),
      (AppLocale.ar, const Size(1280, 800)),
      (AppLocale.ar, const Size(1440, 900)),
    ]) {
      final AppLocale langue = cas.$1;
      final Size vue = cas.$2;
      final String suffixe = '${langue.languageCode}_${vue.width.toInt()}';

      testWidgets('file, decision et issue $suffixe', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        fixerVueCapture(tester, Size(vue.width, 1100), 1);
        await _monterPaie(tester, langue);
        await tester.tap(find.byKey(BlocSeancesPaieADecider.cleOuvrir));
        await tester.pumpAndSettle();
        expect(find.byType(FeuilleSeancesPaie), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'h16_file_$suffixe')}');

        await tester.tap(find.byKey(FeuilleSeancesPaie.cleGeste('h16-s1')));
        await tester.pumpAndSettle();
        debugPrint('PNG ${await capturer(tester, 'h16_decision_$suffixe')}');

        await tester.tap(find.byKey(FeuilleSeancesPaie.cleConfirmer));
        await tester.pumpAndSettle();
        expect(find.byKey(FeuilleSeancesPaie.cleIssue), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'h16_issue_$suffixe')}');
      });

      testWidgets('ligne de l enseignant $suffixe', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _monterRevenus(tester, vue);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, 'h16_enseignant_$suffixe')}');
      });
    }
  });
}
