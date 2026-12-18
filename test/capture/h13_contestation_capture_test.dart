// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « Il faut
// eviter que le prof se plaigne qu'il a enseigne, mais qu'il n'a pas ete
// paye. Ou bien, il faut eviter aussi qu'il soit paye alors qu'il n'a pas bien
// enseigne ») : captures R3 des trois cotes du geste, vraies polices, donnees
// de demonstration seulement.
//
//   * l'enseignant, « Mes revenus » : « Je conteste... » et sa date limite,
//     une contestation decidee, une seance signalee (paie en attente), puis
//     la feuille de contestation ouverte ;
//   * la direction, paie des enseignants : la file « Seances a decider » avec
//     une contestation (entrees et sorties mesurees) et un signalement, puis
//     la decision ;
//   * la direction, releve d'un enseignant : « Retenir la paie de cette
//     seance », la feuille ouverte, puis une seance retenue.
//
// Rangees dans `docs/current/captures/E2E/h13-paie-juste/`. Sautees sans
// CAPTURE_DIR :
//
//   CAPTURE_DIR=$PWD/docs/current/captures/E2E/h13-paie-juste \
//     flutter test test/capture/h13_contestation_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_examens_paie.dart';
import 'package:rewayah_academy/core/capacites/port_obligations_payables.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/comptable/modeles_comptable.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/admin_finance/examen_paie_decision.dart';
import 'package:rewayah_academy/features/admin_finance/finance_page.dart' show OngletFinance;
import 'package:rewayah_academy/features/admin_finance/seances_paie_a_decider.dart';
import 'package:rewayah_academy/features/comptable/paiements/detail_paiement_page.dart';
import 'package:rewayah_academy/features/comptable/paiements/retenue_seance_paie.dart';
import 'package:rewayah_academy/features/revenus_enseignant/contestation_paie.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';

import '../features/admin_finance/reserve_delegation/support_direction.dart';
import '../features/comptable/paiements/support_paiements.dart';
import '../support/demo/comptable/paiements_demo.dart';
import '../support/demo/comptable/socle_comptable_demo.dart';
import '../support/demo/demo_finance_page.dart';
import '../support/demo/finance_demo.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

// ---------------------------------------------------------------- enseignant

RevenusEnseignant _mois() {
  final RevenusEnseignant b = DonneesFinanceDemo.revenus();
  final RevenusClasse c = b.classes.first;
  RevenusSeance seance(
    String id,
    int jour,
    int montant,
    ExamenSeanceEnseignant examen, {
    AttenteVersement? attente,
  }) => RevenusSeance(
    seanceId: id,
    debut: DateTime(2026, 12, jour, 18),
    classeId: c.classeId,
    classe: c.classe,
    type: c.type,
    minutes: 60,
    minutesPayees: 30,
    minutesConnectees: 30,
    montant: _usd(montant),
    attente: attente,
    minutesPreuveRequises: 15,
    duree: attente == null
        ? const DureePayee(
            cas: CasDureePayee.partiel,
            payees: 30,
            mesurees: 30,
            fenetre: 60,
            due: 45,
          )
        : null,
    examen: examen,
    eleves: <RevenusEleveSeance>[
      RevenusEleveSeance(
        eleveId: 'e-$id',
        prenom: 'Lina',
        present: true,
        montant: _usd(montant),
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
      seance(
        'c-ouverte',
        3,
        95,
        ExamenSeanceEnseignant(
          peutContester: true,
          contesterJusquAu: DateTime(2027, 1, 30),
        ),
      ),
      seance(
        'c-decidee',
        4,
        190,
        ExamenSeanceEnseignant(
          contestation: SuiviExamenPaie(
            statut: StatutExamenPaie.montantFixe,
            ouvertLe: DateTime.utc(2026, 12, 5, 9),
            phrase:
                "La salle s'est coupée à 18 h 30, j'ai fini la séance "
                'au téléphone avec les élèves.',
            decision: DecisionExamenPaie(
              statut: StatutExamenPaie.montantFixe,
              phrase:
                  'Les parents confirment la fin de la séance : elle est '
                  'payée en entier.',
              le: DateTime.utc(2026, 12, 7, 10),
              montant: _usd(190),
            ),
          ),
        ),
      ),
      seance(
        'c-signalee',
        5,
        0,
        ExamenSeanceEnseignant(
          signalement: SuiviExamenPaie(
            statut: StatutExamenPaie.ouvert,
            ouvertLe: DateTime.utc(2026, 12, 6, 9),
            origine: OrigineExamenPaie.famille,
          ),
        ),
        attente: AttenteVersement.signalee,
      ),
    ],
  );
}

class _Revenus implements PortRevenusEnseignant {
  _Revenus(this.r);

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

class _Examens implements PortExamensPaie {
  const _Examens();

  @override
  Future<ExamenSeanceEnseignant> contester({
    required String seanceId,
    required String phrase,
  }) async => const ExamenSeanceEnseignant();

  @override
  Future<void> retenirCours({
    required String seanceId,
    required String enseignantId,
    required OrigineExamenPaie origine,
    required String note,
  }) async {}

  @override
  Future<SeancePaie> decider({
    required String examenId,
    required int? montantMineur,
    required String phrase,
  }) async => throw const CapaciteIndisponible('CAPTURE');
}

Future<void> _monterRevenus(
  WidgetTester tester,
  Size taille,
  ThemeMode theme,
) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      RevenusEnseignantPage(onRetour: () {}),
      themeMode: theme,
      surcharges: <Override>[
        sansPersonneConnectee(),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portRevenusEnseignantProvider.overrideWithValue(_Revenus(_mois())),
        portExamensPaieProvider.overrideWithValue(const _Examens()),
      ],
    ),
  );
  await stabiliser(tester);
  final Finder ligne = find.byKey(
    ValueKey<String>('revenus-classe-${_mois().seances.first.classeId}'),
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
  final BuildContext lien = tester.element(
    find.byKey(ExamenSeanceRevenus.cleContester('c-ouverte')),
  );
  await tester.runAsync(() => Scrollable.ensureVisible(lien, alignment: 0.3));
  await stabiliser(tester);
}

// ----------------------------------------------------------------- direction

ExamenPaie _contestation() => ExamenPaie(
  id: 'x1',
  nature: NatureExamenPaie.contestation,
  origine: OrigineExamenPaie.enseignant,
  enseignantId: 'p1',
  enseignant: 'Enseignant Demo',
  phrase:
      "La salle s'est coupée à 18 h 30, j'ai fini la séance au téléphone "
      'avec les élèves.',
  ouvertLe: DateTime.utc(2026, 12, 5, 9),
  ouvertPar: 'Enseignant Demo',
  statut: StatutExamenPaie.ouvert,
  devise: 'USD',
  montantActuel: _usd(95),
  minutesMesurees: 30,
  presences: <PassageSalle>[
    PassageSalle(entree: true, le: DateTime.utc(2026, 12, 4, 15, 58)),
    PassageSalle(entree: false, le: DateTime.utc(2026, 12, 4, 16, 30)),
  ],
);

ExamenPaie _signalement() => ExamenPaie(
  id: 'x2',
  nature: NatureExamenPaie.signalement,
  origine: OrigineExamenPaie.famille,
  enseignantId: 'p2',
  enseignant: 'Enseignante Demo',
  phrase: 'La mère dit que la séance a duré dix minutes.',
  ouvertLe: DateTime.utc(2026, 12, 6, 9),
  ouvertPar: 'Direction Demo',
  statut: StatutExamenPaie.ouvert,
  devise: 'USD',
  montantActuel: _usd(250),
  minutesMesurees: 11,
  presences: <PassageSalle>[
    PassageSalle(entree: true, le: DateTime.utc(2026, 12, 5, 16, 1)),
    PassageSalle(entree: false, le: DateTime.utc(2026, 12, 5, 16, 12)),
  ],
);

class _File implements PortReglagesPaie {
  final List<SeancePaie> seances = <SeancePaie>[
    SeancePaie(
      seanceId: 's1',
      debut: DateTime.utc(2026, 12, 4, 16),
      etat: EtatSeancePaie.payee,
      devise: 'USD',
      classe: 'An-Nour',
      enseignant: 'Enseignant Demo',
      montant: _usd(95),
      payeeLe: DateTime.utc(2026, 12, 4, 18),
      montantMax: _usd(10000),
      examens: <ExamenPaie>[_contestation()],
    ),
    SeancePaie(
      seanceId: 's2',
      debut: DateTime.utc(2026, 12, 5, 16),
      etat: EtatSeancePaie.payee,
      devise: 'USD',
      classe: 'Al-Fajr',
      enseignant: 'Enseignante Demo',
      montant: _usd(250),
      payeeLe: DateTime.utc(2026, 12, 5, 18),
      montantMax: _usd(10000),
      examens: <ExamenPaie>[_signalement()],
    ),
  ];

  @override
  Future<SeancesPaieADecider> seancesADecider() async => SeancesPaieADecider(
    peutDecider: true,
    seances: List<SeancePaie>.of(seances),
  );

  @override
  Future<ReglagesPaie> lire() async => ReglagesPaie(
    moisCourant: DateTime(2026, 12),
    devise: 'USD',
    minimumEnVigueur: _usd(2000),
    minimumDepuis: DateTime(2026, 12),
    minimumsAVenir: const <MinimumAVenir>[],
  );

  @override
  Future<ReglagesPointSeance> lirePointSeance() async =>
      const ReglagesPointSeance(
        modifiableHeures: 24,
        aSuiviParSemaine: 1,
        tientLieuDeCahier: true,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(const CapaciteIndisponible('CAPTURE'));
}

/// Le releve de demonstration, dont la premiere seance porte l'examen.
class _ReleveAvecExamen implements PortObligationsPayables {
  _ReleveAvecExamen(this.examen);

  final ExamenLigneReleve examen;
  final ObligationsPayablesDemo _base = ObligationsPayablesDemo(
    EtatDemoPaiements(),
  );

  @override
  Future<ObligationPayable> detail(String obligationId) async {
    final ObligationPayable o = await _base.detail(obligationId);
    return ObligationPayable(
      id: o.id,
      version: o.version,
      periode: o.periode,
      beneficiaire: o.beneficiaire,
      montant: o.montant,
      etat: o.etat,
      echeance: o.echeance,
      lignes: <LigneCalcul>[
        for (final (int i, LigneCalcul l) in o.lignes.indexed)
          i == 0
              ? LigneCalcul(
                  id: l.id,
                  libelle: l.libelle,
                  montant: l.montant,
                  source: l.source,
                  auteur: l.auteur,
                  validation: l.validation,
                  date: l.date ?? DateTime.utc(2026, 10, 14, 16),
                  route: l.route,
                  correction: l.correction,
                  examen: examen,
                )
              : l,
      ],
      destination: o.destination,
      preuve: o.preuve,
      prestatairePrevu: o.prestatairePrevu,
      permissions: o.permissions,
      classes: o.classes,
      remplacement: o.remplacement,
      pointsManquants: o.pointsManquants,
    );
  }

  @override
  Future<List<ObligationPayable>> liste(FiltreObligations filtre) =>
      _base.liste(filtre);

  @override
  Future<SignalementEcart> signalerEcart({
    required String obligationId,
    required String ligneId,
    required String motif,
    required String cleIdempotence,
  }) => _base.signalerEcart(
    obligationId: obligationId,
    ligneId: ligneId,
    motif: motif,
    cleIdempotence: cleIdempotence,
  );

  @override
  Future<List<EntreeJournal>> journal(String obligationId) =>
      _base.journal(obligationId);
}

Future<void> _monterRouteur(
  WidgetTester tester,
  GoRouter routeur,
  List<Override> surcharges,
  AppLocale langue,
) async {
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...sessionDirection(),
        ...surcharges,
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

Future<void> _monterPaie(WidgetTester tester, AppLocale langue) =>
    _monterRouteur(
      tester,
      GoRouter(
        initialLocation: adresseDemoFinance(OngletFinance.paie),
        routes: routesDemoFinance('staging'),
      ),
      <Override>[
        portObligationsPayablesProvider.overrideWithValue(
          ObligationsPayablesDemo(EtatDemoPaiements()),
        ),
        portReglagesPaieProvider.overrideWithValue(_File()),
        portExamensPaieProvider.overrideWithValue(const _Examens()),
      ],
      langue,
    );

Future<void> _monterReleve(
  WidgetTester tester,
  AppLocale langue,
  ExamenLigneReleve examen,
) => _monterRouteur(
  tester,
  GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext _, GoRouterState _) => const DetailPaiementPage(
          obligationId: SocleComptableDemo.obligationDiallo,
        ),
      ),
    ],
  ),
  <Override>[
    portObligationsPayablesProvider.overrideWithValue(
      _ReleveAvecExamen(examen),
    ),
    portExamensPaieProvider.overrideWithValue(const _Examens()),
  ],
  langue,
);

Future<void> _montrer(WidgetTester tester, Finder cible) async {
  await tester.runAsync(
    () => Scrollable.ensureVisible(tester.element(cible), alignment: 0.3),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Capture : H13 PR 2, contestation et signalement', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    // L'enseignant : la seance et la feuille.
    for (final (AppLocale, Size, ThemeMode, String) cas
        in <(AppLocale, Size, ThemeMode, String)>[
          (AppLocale.fr, const Size(390, 844), ThemeMode.light, 'clair'),
          (AppLocale.fr, const Size(1280, 800), ThemeMode.light, 'clair'),
          (AppLocale.fr, const Size(1440, 900), ThemeMode.light, 'clair'),
          (AppLocale.ar, const Size(1440, 900), ThemeMode.dark, 'sombre'),
          (AppLocale.en, const Size(1280, 800), ThemeMode.light, 'clair'),
        ]) {
      final String suffixe =
          '${cas.$1.languageCode}_${cas.$2.width.toInt()}x'
          '${cas.$2.height.toInt()}_${cas.$4}';
      testWidgets('enseignant $suffixe', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(cas.$1));
        await _monterRevenus(tester, cas.$2, cas.$3);
        expect(
          find.byKey(ExamenSeanceRevenus.cleContestation('c-decidee')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h13_contester_seance_$suffixe')}',
        );

        if (cas.$1 == AppLocale.en) return;
        await tester.tap(
          find.byKey(ExamenSeanceRevenus.cleContester('c-ouverte')),
        );
        await stabiliser(tester);
        await tester.enterText(
          find.descendant(
            of: find.byKey(FeuilleContestationPaie.clePhrase),
            matching: find.byType(EditableText),
          ),
          cas.$1 == AppLocale.ar
              ? 'انقطعت القاعة، وأكملت الحصة مع الطلاب.'
              : "La salle s'est coupée, j'ai fini la séance avec les élèves.",
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h13_contester_feuille_$suffixe')}',
        );
      });
    }

    // La direction : la file, puis la decision d'une contestation.
    for (final (AppLocale, Size) cas in <(AppLocale, Size)>[
      (AppLocale.fr, const Size(1280, 1100)),
      (AppLocale.fr, const Size(1440, 1100)),
      (AppLocale.ar, const Size(1440, 1100)),
      (AppLocale.fr, const Size(390, 1500)),
    ]) {
      final String suffixe = '${cas.$1.languageCode}_${cas.$2.width.toInt()}';
      testWidgets('direction file $suffixe', (WidgetTester tester) async {
        fixerVueCapture(tester, cas.$2, 1);
        await _monterPaie(tester, cas.$1);
        await tester.tap(find.byKey(BlocSeancesPaieADecider.cleOuvrir));
        await tester.pumpAndSettle();
        expect(find.byKey(ExamensSeancePaie.cleExaminer('x1')), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturerVue(tester, 'h13_file_$suffixe')}');

        await _montrer(tester, find.byKey(ExamensSeancePaie.cleExaminer('x1')));
        await tester.tap(find.byKey(ExamensSeancePaie.cleExaminer('x1')));
        await tester.pumpAndSettle();
        expect(find.byKey(VueDecisionExamenPaie.cleConfirmer), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturerVue(tester, 'h13_decision_$suffixe')}');
      });
    }

    // La direction : le releve d'un enseignant.
    for (final (AppLocale, Size) cas in <(AppLocale, Size)>[
      (AppLocale.fr, const Size(1280, 1000)),
      (AppLocale.fr, const Size(1440, 1000)),
      (AppLocale.ar, const Size(1440, 1000)),
    ]) {
      final String suffixe = '${cas.$1.languageCode}_${cas.$2.width.toInt()}';
      testWidgets('releve retenir $suffixe', (WidgetTester tester) async {
        fixerVueCapture(tester, cas.$2, 1);
        await _monterReleve(
          tester,
          cas.$1,
          const ExamenLigneReleve(peutRetenir: true),
        );
        await _montrer(tester, find.byType(ExamenLigneReleveVue).first);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h13_releve_retenir_$suffixe')}',
        );

        await tester.tap(
          find
              .descendant(
                of: find.byType(ExamenLigneReleveVue).first,
                matching: find.byType(Pressable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(FeuilleRetenueSeancePaie.cleConfirmer),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h13_releve_feuille_$suffixe')}',
        );
      });
    }

    testWidgets('releve seance retenue fr_1280', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(1280, 1000), 1);
      await _monterReleve(
        tester,
        AppLocale.fr,
        ExamenLigneReleve(
          signalement: SuiviExamenPaie(
            statut: StatutExamenPaie.ouvert,
            ouvertLe: DateTime.utc(2026, 12, 6, 9),
            origine: OrigineExamenPaie.famille,
            ouvertPar: 'Direction Demo',
          ),
        ),
      );
      await _montrer(tester, find.byType(ExamenLigneReleveVue).first);
      expect(tester.takeException(), isNull);
      debugPrint(
        'PNG ${await capturerVue(tester, 'h13_releve_retenue_fr_1280')}',
      );
    });
  });
}
