// H18 (18/12/2026), captures R3 avec les vraies polices : la tache
// « nouvelle date » de l'enseignant (Aujourd'hui), la phrase de la famille
// (accueil du tuteur), la liste de la direction (planning). 390 en francais ;
// 1280 et 1440 en francais et en arabe. Donnees de demonstration seulement.
//
// Saute sans CAPTURE_DIR (la CI ne l'execute jamais, rien n'est ecrit) :
//
//   CAPTURE_DIR=docs/current/captures/E2E/NOUVELLE-DATE-JAMAIS-SEULE \
//     flutter test --no-pub test/features/h18_captures_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/matching/service_matching.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/priere/service_priere.dart';
import 'package:rewayah_academy/core/regles/service_regles.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_parcours/port_travail_a_venir.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider;
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';

import '../capture/outil_capture.dart';
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../fixtures/tuteur/faux_seances_famille.dart';
import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/demo/enseignant_demo.dart';
import '../support/harnais.dart';
import '../support/listes_par_pages.dart' show pageDe;
import 'admin_planning/session_direction.dart';

// L'Aujourd'hui de l'enseignant : le lundi 28 septembre 2026, 16 h.
final DateTime _m = DateTime(2026, 9, 28, 16);

SeanceReportee _reportee({
  required String id,
  required String classe,
  required DateTime debut,
  DateTime? proposee,
  DateTime? echeance,
  DateTime? relanceLe,
  String enseignant = '',
}) => SeanceReportee(
  id: id,
  seanceId: 's-$id',
  classe: classe,
  debut: debut.toUtc(),
  fin: debut.add(const Duration(hours: 1)).toUtc(),
  fuseau: 'Europe/Paris',
  enseignant: enseignant,
  proposee: proposee?.toUtc(),
  echeance: echeance?.toUtc(),
  relanceLe: relanceLe?.toUtc(),
  preavisHeures: 24,
);

class _Port implements PortSeancesReportees {
  @override
  Future<PageCurseur<SeanceReportee>> lister({String? curseur}) async =>
      pageDe<SeanceReportee>(
        <SeanceReportee>[
          _reportee(
            id: 'd1',
            classe: 'An-Nour',
            debut: DateTime(2026, 9, 27, 18),
            proposee: DateTime(2026, 10, 1, 18),
            echeance: DateTime(2026, 9, 29, 18),
            enseignant: 'Enseignant Demo',
          ),
          _reportee(
            id: 'd2',
            classe: 'Al-Fajr',
            debut: DateTime(2026, 9, 22, 17),
            proposee: DateTime(2026, 10, 2, 17),
            relanceLe: DateTime(2026, 9, 24, 17),
            enseignant: 'Enseignante Demo',
          ),
        ],
        curseur: curseur,
        taille: 3,
      );

  @override
  Future<List<SeanceReportee>> mesReports() async => <SeanceReportee>[
    _reportee(
      id: 'e1',
      classe: 'An-Nour',
      debut: DateTime(2026, 9, 26, 18),
      proposee: DateTime(2026, 10, 3, 18),
      echeance: DateTime(2026, 9, 28, 18),
    ),
    _reportee(
      id: 'e2',
      classe: 'An-Nour',
      debut: DateTime(2026, 9, 24, 18),
      proposee: DateTime(2026, 10, 1, 18),
      echeance: DateTime(2026, 9, 26, 18),
      relanceLe: DateTime(2026, 9, 26, 18),
    ),
  ];

  @override
  Future<List<ReportFamille>> reportsFamille() async => <ReportFamille>[
    ReportFamille(
      id: 'f1',
      classe: 'Classe fictive A',
      debut: DateTime.utc(2026, 9, 17, 16),
      eleves: <String>[FoyersFictifs.a1.id, FoyersFictifs.a2.id],
      nouvelleDebut: DateTime.utc(2026, 9, 24, 16),
      fixeeLe: DateTime.utc(2026, 9, 19, 16),
      fixeePar: AuteurNouvelleDate.enseignant,
    ),
    ReportFamille(
      id: 'f2',
      classe: 'Classe fictive A',
      debut: DateTime.utc(2026, 9, 19, 16),
      eleves: <String>[FoyersFictifs.a1.id, FoyersFictifs.a2.id],
    ),
  ];

  @override
  Future<String> fixer({
    required String reportId,
    required DateTime debut,
  }) async => 's-nouvelle';
}

class _Planning implements PortPlanningDirection {
  @override
  Future<List<SeancePlanning>> semaine(DateTime lundi) async =>
      const <SeancePlanning>[];
}

const SessionState _sessionEnseignant = SessionState(
  resolue: true,
  role: AppRole.teacher,
  profileId: 't1',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

List<Override> _enseignant() => <Override>[
  ancreServeurMesureeProvider.overrideWith(
    (Ref _) async => AncreServeur(
      serveurUtc: DateTime.utc(2026),
      appareil: DateTime.utc(2026),
    ),
  ),
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(_sessionEnseignant),
  ),
  serviceEnseignantProvider.overrideWithValue(
    FauxServiceEnseignant()
      ..groupesRendus = DonneesEnseignantDemo.groupes()
      ..seancesRendues = <SeanceEnseignant>[
        seanceDeTest(
          debut: DateTime(2026, 9, 28, 18),
          duree: const Duration(hours: 1),
          groupeId: 'g1',
          groupeLibelle: 'An-Nour',
          nbParticipants: 4,
        ),
      ],
  ),
  serviceMatchingProvider.overrideWithValue(FauxServiceMatching()),
  serviceReglesProvider.overrideWithValue(FauxServiceRegles()),
  servicePriereProvider.overrideWithValue(FauxServicePriere()),
  servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
  servicePresenceProvider.overrideWithValue(FauxServicePresence()),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  maintenantJourneeProvider.overrideWithValue(() => _m),
  portSeancesReporteesProvider.overrideWithValue(_Port()),
];

List<Override> _direction() => <Override>[
  portPlanningDirectionProvider.overrideWithValue(_Planning()),
  portSeancesReporteesProvider.overrideWithValue(_Port()),
  horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
  sessionProvider.overrideWith(SessionPlanning.new),
  horlogeFormulairesProvider.overrideWithValue(() => _m),
];

const ClasseFoyer _classe = ClasseFoyer(
  eleveId: 'foyer-a-eleve-1',
  classe: GroupSummaryVM(
    groupeId: 'classe-a',
    libelle: 'Classe fictive A',
    couleurJeton: JetonCouleurGroupe(index: 0, codeStable: 'g0'),
    enseignant: EnseignantVM(
      enseignantId: 'enseignant-x',
      titre: TitreEnseignant.sayyid,
      nomAffichage: 'Enseignant X',
    ),
    nombreMembres: 3,
    seuilMax: 6,
    typePublic: TypePublicGroupeVM.enfant,
    actif: true,
  ),
);

class _FauxTravail implements PortTravailAVenir {
  const _FauxTravail();

  @override
  Future<List<SlotAction>> avantProchainCours({
    required String groupeId,
    String? studentId,
  }) async => const <SlotAction>[];
}

Future<void> _monterFamille(WidgetTester tester) async {
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: FauxServiceAppairage()
            ..elevesRendus = FoyersFictifs.foyerA,
        ),
        portSeancesFamilleProvider.overrideWithValue(
          FauxSeancesFamille(
            seances: <SeanceFamille>[
              seanceFictive(
                seanceId: 's1',
                eleveId: FoyersFictifs.a1.id,
                debutUtc: instantServeurFige.add(const Duration(days: 2)),
                duree: const Duration(minutes: 60),
                heureFoyer: heureRendue('Europe/Paris', 'Paris', '18:00'),
              ),
            ],
          ),
        ),
        portClassesFoyerProvider.overrideWithValue(
          FauxClassesFoyer(classes: const <ClasseFoyer>[_classe]),
        ),
        portTravailAVenirProvider.overrideWithValue(const _FauxTravail()),
        portSeancesReporteesProvider.overrideWithValue(_Port()),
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
  routeur.go(Routes.tuteurAccueil);
  await stabiliser(tester);
}

void main() {
  group('captures H18', skip: sautSansCapture, () {
    // L'arabe se charge une fois, en vrai asynchrone : charge dans un test,
    // sous le FakeAsync de testWidgets, il pend.
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    final List<(String, Size, AppLocale)> vues = <(String, Size, AppLocale)>[
      ('fr_390', const Size(390, 1800), AppLocale.fr),
      ('fr_1280', const Size(1280, 1100), AppLocale.fr),
      ('fr_1440', const Size(1440, 1100), AppLocale.fr),
      ('ar_1280', const Size(1280, 1100), AppLocale.ar),
      ('ar_1440', const Size(1440, 1100), AppLocale.ar),
    ];

    for (final (String nom, Size taille, AppLocale langue) in vues) {
      testWidgets('enseignant $nom', (WidgetTester tester) async {
        LocaleSettings.setLocaleSync(langue);
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(const JourneePage(), surcharges: _enseignant()),
        );
        await stabiliser(tester);
        await tester.tap(find.text(t.h18.enseignant.suite(n: 1)));
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(t.h18.enseignant.titre), findsNWidgets(2));
        debugPrint('PNG ${await capturer(tester, 'h18_enseignant_$nom')}');
      });

      testWidgets('famille $nom', (WidgetTester tester) async {
        LocaleSettings.setLocaleSync(langue);
        fixerVueCapture(tester, taille, 1);
        await _monterFamille(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(t.h18.famille.titre), findsOneWidget);
        debugPrint('PNG ${await capturer(tester, 'h18_famille_$nom')}');
      });

      testWidgets('direction $nom', (WidgetTester tester) async {
        LocaleSettings.setLocaleSync(langue);
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            PlanningPage(semaineInitiale: lundiDe(_m)),
            surcharges: _direction(),
          ),
        );
        await stabiliser(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(t.snt.planning.section), findsOneWidget);
        debugPrint('PNG ${await capturer(tester, 'h18_direction_$nom')}');
      });
    }
  });
}
