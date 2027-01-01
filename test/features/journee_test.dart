import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/absence_remplacement.dart';
import 'package:rewayah_academy/core/enseignant/cta_seance.dart';
import 'package:rewayah_academy/core/enseignant/eleves_a_savoir.dart'
    show jeSuisEnSalleProvider;
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/port_remplacements.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/matching/service_matching.dart';
import 'package:rewayah_academy/core/presence/retard_en_direct.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/priere/pause_prevue.dart';
import 'package:rewayah_academy/core/priere/service_priere.dart';
import 'package:rewayah_academy/core/push/port_push.dart' show EtatInstallation;
import 'package:rewayah_academy/core/regles/service_regles.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/billet_salle.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/concierge_seance.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/emplacement_entree.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/carte_groupee.dart'
    show FiletCarte;
import 'package:rewayah_academy/core/widgets/halo_lumiere.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/core/widgets/pastille_etat_seance.dart';
import 'package:rewayah_academy/core/widgets/point_rappel.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider;
import 'package:rewayah_academy/features/bienvenue_enseignant/carte_bienvenue_equipe.dart';
import 'package:rewayah_academy/features/com_communaute/entree_communaute.dart';
import 'package:rewayah_academy/features/installer/installer_page.dart'
    show LienInstallerApplication;
import 'package:rewayah_academy/features/journee/journee_page.dart';

import '../capture/outil_capture.dart'
    show
        capturer,
        capturerVue,
        chargerPolicesDuDepot,
        fixerVueCapture,
        hoteCapture,
        masquerRubanDebug,
        sautSansCapture;
import '../support/aucun_mot_coupe.dart';
import '../support/demo/communications/com_communaute_demo.dart';
import '../support/demo/enseignant_demo.dart';
import '../support/garde_interface.dart';
import '../support/garde_lumiere.dart';
import '../support/harnais.dart';
import '../support/hors_ligne_une_fois.dart';
import '../support/relecture_ratee.dart';
import 'installer/fausse_installation.dart';

const String _monId = 't1';

/// Le « maintenant » des tests : lundi 28 septembre 2026, 16 h.
final DateTime _m = DateTime(2026, 9, 28, 16);

const SessionState _sessionEnseignant = SessionState(
  resolue: true,
  role: AppRole.teacher,
  profileId: _monId,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

PresenceParticipant _presence({
  required EtatPresence etat,
  String profilId = 'e1',
  String prenom = 'Maryam',
}) => PresenceParticipant(
  profilId: profilId,
  role: 'student',
  prenom: prenom,
  identifiantImmuable: 'STUD-XX-000003',
  etat: etat,
  consolide: false,
);

FauxServiceRegles _reglesAvecPause(int minutes) =>
    FauxServiceRegles()
      ..parProfil[_monId] = <RegleProfil>[
        RegleProfil(
          cle: CleRegle.pauseEntreCours,
          valeurEffective: minutes,
          valeurPlateforme: 30,
        ),
      ];

/// LUMIERE 3 : la reponse de `retard_en_direct` pour toute seance.
Override _pasEntres(List<EleveEnRetard>? rendu) =>
    retardEnDirectProvider.overrideWith(
      (Ref _, String _) => Stream<List<EleveEnRetard>?>.value(rendu),
    );

List<Override> _surcharges({
  FauxServiceEnseignant? enseignant,
  FauxServiceRegles? regles,
  FauxServicePriere? priere,
  FauxServicePresence? presence,
  FauxServiceReseau? reseau,
  DateTime? maintenant,
  DateTime Function()? horloge,
  Duration? ecartServeur = Duration.zero,
}) => <Override>[
  // L'heure du serveur decide de T-5 ; par defaut, la meme que celle de
  // l'appareil. `null` : pas d'heure du serveur.
  ancreServeurMesureeProvider.overrideWith(
    (Ref _) async => ecartServeur == null
        ? null
        : AncreServeur(
            serveurUtc: DateTime.utc(2026).add(ecartServeur),
            appareil: DateTime.utc(2026),
          ),
  ),
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(_sessionEnseignant),
  ),
  serviceEnseignantProvider.overrideWithValue(
    enseignant ??
        (FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()),
  ),
  serviceMatchingProvider.overrideWithValue(FauxServiceMatching()),
  serviceReglesProvider.overrideWithValue(regles ?? FauxServiceRegles()),
  servicePriereProvider.overrideWithValue(priere ?? FauxServicePriere()),
  servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
  servicePresenceProvider.overrideWithValue(presence ?? FauxServicePresence()),
  serviceReseauProvider.overrideWithValue(reseau ?? FauxServiceReseau()),
  maintenantJourneeProvider.overrideWithValue(
    horloge ?? () => maintenant ?? _m,
  ),
];

/// La page dans le vrai theme clair ou sombre, a une echelle de texte donnee.
Widget _hoteCarte({
  required Brightness luminosite,
  required double echelleTexte,
  required List<Override> surcharges,
  TextDirection? direction,
}) => ProviderScope(
  overrides: surcharges,
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
      themeMode: luminosite == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (BuildContext context, Widget? app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(echelleTexte)),
        child: direction == null
            ? app!
            : Directionality(textDirection: direction, child: app!),
      ),
      home: const JourneePage(),
    ),
  ),
);

void _fenetre(WidgetTester tester, Size taille) {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

SeanceEnseignant _anNour({StatutSeance statut = StatutSeance.planifiee}) =>
    seanceDeTest(
      id: 'an-nour',
      debut: DateTime(2026, 9, 28, 17, 30),
      statut: statut,
      nbParticipants: 4,
      groupeId: 'g-an-nour',
      groupeLibelle: 'An-Nour',
    );

LigneATerminer _cahier(String id, String classe, int jour) => LigneATerminer(
  seanceId: id,
  debut: DateTime(2026, 9, jour, 17),
  groupeId: 'g-$id',
  classe: classe,
);

List<RouteBase> _routes() => <RouteBase>[
  GoRoute(
    path: Routes.enseignantJournee,
    builder: (BuildContext _, GoRouterState _) => const JourneePage(),
  ),
  GoRoute(
    path: Routes.salle,
    builder: (BuildContext _, GoRouterState etat) {
      final BilletSalle? billet = etat.extra as BilletSalle?;
      return Text(
        'salle:${billet?.sessionId}:${billet?.preparation}:${billet?.groupeId}',
      );
    },
  ),
  GoRoute(
    path: '/enseignant/groupe/:groupeId',
    builder: (BuildContext _, GoRouterState etat) =>
        Text('groupe:${etat.pathParameters['groupeId']}'),
  ),
  GoRoute(
    path: '/enseignant/seance/:seanceId/point',
    builder: (BuildContext _, GoRouterState etat) =>
        Text('point:${etat.pathParameters['seanceId']}'),
  ),
];

/// Le concierge qui cree la seance du cours du moment.
class _ConciergeQuiCree implements PortConcierge {
  final List<String> appels = <String>[];

  @override
  Future<String?> seanceARejoindre(String groupeId) async {
    appels.add(groupeId);
    return 'seance-creee';
  }
}

/// Un service dont seule la lecture des cahiers en retard echoue.
class _EnseignantRetardsEnEchec extends FauxServiceEnseignant {
  @override
  Future<PageATerminer> aTerminer({String? curseur}) async =>
      throw StateError('cahiers en retard indisponibles');
}

/// Un service dont seule la lecture des horaires de priere echoue.
class _PriereEnEchec extends FauxServicePriere {
  @override
  Future<PausePrevue?> pausePrevue(String seanceId) async =>
      throw StateError('horaires de priere indisponibles');
}

Future<void> _ouvrir(
  WidgetTester tester, {
  FauxServiceEnseignant? enseignant,
  FauxServiceRegles? regles,
  FauxServicePriere? priere,
  FauxServicePresence? presence,
  FauxServiceReseau? reseau,
  DateTime? maintenant,
  Size taille = const Size(390, 2400),
  bool avis = false,
  List<Override> autres = const <Override>[],
}) async {
  _fenetre(tester, taille);
  await tester.pumpWidget(
    hote(
      const JourneePage(),
      surcharges: <Override>[
        ..._surcharges(
          enseignant: enseignant,
          regles: regles,
          priere: priere,
          presence: presence,
          reseau: reseau,
          maintenant: maintenant,
        ),
        ...autres,
      ],
      avis: avis,
    ),
  );
  await tester.pumpAndSettle();
}

/// Une journee avec une seance : la pause de priere se lit pour une seance du
/// jour, donc l'echec de sa lecture ne se voit que s'il y en a une.
T _avecUneSeance<T extends FauxServiceEnseignant>(T enseignant) => enseignant
  ..groupesRendus = DonneesEnseignantDemo.groupes()
  ..seancesRendues = <SeanceEnseignant>[
    seanceDeTest(
      debut: DateTime(2026, 9, 28, 9),
      duree: const Duration(hours: 1),
      groupeId: 'g1',
      groupeLibelle: 'An-Nour',
      nbParticipants: 4,
    ),
  ];

void main() {
  group('SALLE-3-ACCUEIL : la carte « Bienvenue dans l\'equipe »', () {
    testWidgets('sans Classe, elle est en tete de la Journee', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, enseignant: FauxServiceEnseignant());
      expect(find.byKey(CarteBienvenueEquipe.cle), findsOneWidget);
      expect(find.text(t.enseignant.bienvenue.equipe.titre), findsOneWidget);
    });

    testWidgets('avec une Classe, elle n\'y est pas', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes(),
      );
      expect(find.byKey(CarteBienvenueEquipe.cle), findsNothing);
    });
  });

  // Le lien « Installer l'application sur ce telephone », une ligne discrete
  // sous les alertes de tete, cachee dans l'application installee et sur
  // ordinateur.
  group('H14-C : le lien d installation de l enseignant', () {
    Finder lien() => find.byKey(LienInstallerApplication.cle);

    testWidgets('iPhone dans Safari : sous les alertes, avant la journee', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant(),
        autres: <Override>[appareil()],
      );
      expect(lien(), findsOneWidget);
      expect(find.text(t.installer.lien), findsOneWidget);
      expect(
        tester.getTopLeft(lien()).dy,
        lessThan(tester.getTopLeft(find.byKey(CarteBienvenueEquipe.cle)).dy),
      );
    });

    testWidgets('ouverte depuis l ecran d accueil : rien', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant(),
        autres: <Override>[appareil(lu: EtatInstallation.ouverte)],
      );
      expect(find.byKey(CarteBienvenueEquipe.cle), findsOneWidget);
      expect(lien(), findsNothing);
    });

    testWidgets('sur ordinateur : rien', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant(),
        taille: const Size(1440, 900),
        autres: <Override>[
          appareil(lu: EtatInstallation.proposable, mobile: false),
        ],
      );
      expect(find.byKey(CarteBienvenueEquipe.cle), findsOneWidget);
      expect(lien(), findsNothing);
    });
  });

  group('ELV-2-BIS captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    for (final Size taille in <Size>[
      const Size(390, 1600),
      const Size(1280, 1000),
      const Size(1440, 1000),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom =
            'enseignant_annulee_${taille.width.toInt()}_${langue.languageCode}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          final SeanceEnseignant base = _anNour(statut: StatutSeance.annulee);
          await tester.pumpWidget(
            hoteCapture(
              const JourneePage(),
              surcharges: _surcharges(
                enseignant: FauxServiceEnseignant()
                  ..groupesRendus = DonneesEnseignantDemo.groupes()
                  ..seancesRendues = <SeanceEnseignant>[
                    SeanceEnseignant(
                      id: base.id,
                      debut: base.debut,
                      fin: base.fin,
                      statut: base.statut,
                      nbParticipants: base.nbParticipants,
                      cahierDepose: base.cahierDepose,
                      groupeId: base.groupeId,
                      groupeLibelle: base.groupeLibelle,
                      motifAnnulation: const MotifAnnulation(
                        code: CodeMotifAnnulation.classeFermee,
                        texte:
                            'Les élèves de cette classe rejoignent la classe '
                            'du mardi à 18 h, avec le même enseignant, dès '
                            'la semaine prochaine. Les familles ont reçu un '
                            'message avec le nouvel horaire et le lien de '
                            'la nouvelle classe.',
                      ),
                    ),
                  ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('journee-cours-annule-motif')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }
  });

  // L'absence du titulaire, la verite avant et apres le geste. Apres un
  // rechargement, la carte lit l'etat que le serveur a ecrit sur la seance
  // (`absence_etat`) ; avant le geste, la phrase sous « Signaler mon absence »
  // dit ce qui va vraiment se passer.
  group('H25 : l absence, la verite avant et apres le geste', () {
    Future<void> monter(
      WidgetTester tester, {
      EtatAbsence? absenceServeur,
      LectureSuiteAbsence? lecture,
      bool attendre = true,
      bool feuille = false,
      DateTime? maintenant,
    }) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        _hoteCarte(
          luminosite: Brightness.light,
          echelleTexte: 1,
          surcharges: <Override>[
            ..._surcharges(
              maintenant: maintenant,
              enseignant: FauxServiceEnseignant()
                ..groupesRendus = DonneesEnseignantDemo.groupes()
                ..seancesRendues = <SeanceEnseignant>[
                  _anNourAbsence(absenceServeur),
                ],
            ),
            declarationAbsenceProvider.overrideWithValue(
              const _DeclarationSansReponse(),
            ),
            if (lecture != null)
              lectureSuiteAbsenceProvider.overrideWithValue(lecture),
          ],
        ),
      );
      if (attendre) await tester.pumpAndSettle();
      if (!feuille) return;
      // La suite se lit dans la feuille, avant de declarer.
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(
        find.byKey(const ValueKey<String>('journee-declarer-absence')),
      );
      if (attendre) await tester.pumpAndSettle();
    }

    final Finder declarer = find.byKey(
      const ValueKey<String>('journee-declarer-absence'),
    );
    final Finder contexte = find.byKey(
      const ValueKey<String>('journee-absence-contexte'),
    );
    final Finder contexteSansEleve = find.byKey(
      const ValueKey<String>('journee-absence-contexte-sans-eleve'),
    );
    final Finder lecture = find.byKey(
      const ValueKey<String>('journee-absence-contexte-lecture'),
    );
    final Finder echec = find.byKey(
      const ValueKey<String>('journee-absence-contexte-echec'),
    );
    final Finder reessayer = find.byKey(
      const ValueKey<String>('journee-absence-contexte-reessayer'),
    );

    for (final (EtatAbsence? etat, bool donne) in <(EtatAbsence?, bool)>[
      (null, true),
      (EtatAbsence.demandeAnnulee, true),
      (EtatAbsence.remplacantConfirme, false),
    ]) {
      testWidgets('la journee finie ($etat) : cours donne, $donne', (
        WidgetTester tester,
      ) async {
        await monter(
          tester,
          absenceServeur: etat,
          maintenant: _anNour().fin.add(const Duration(minutes: 30)),
        );
        expect(
          find.text(t.enseignant.journee.journeeTermineeUn),
          donne ? findsOneWidget : findsNothing,
        );
        expect(find.textContaining('donnés aujourd'), findsNothing);
      });
    }

    for (final (String nom, bool report) in <(String, bool)>[
      ('reportee', true),
      ('non tenue', false),
    ]) {
      testWidgets('une seance $nom se dit et ne compte pas dans les cours '
          'donnes', (WidgetTester tester) async {
        _fenetre(tester, const Size(390, 2400));
        final SeanceEnseignant s = _anNour(
          statut: StatutSeance.enseignantAbsent,
        );
        await tester.pumpWidget(
          _hoteCarte(
            luminosite: Brightness.light,
            echelleTexte: 1,
            surcharges: <Override>[
              ..._surcharges(
                maintenant: s.fin.add(const Duration(minutes: 30)),
                enseignant: FauxServiceEnseignant()
                  ..groupesRendus = DonneesEnseignantDemo.groupes()
                  ..seancesRendues = <SeanceEnseignant>[s],
              ),
              mesSeancesReporteesProvider.overrideWith(
                (Ref _) async => <SeanceReportee>[
                  if (report)
                    SeanceReportee(
                      id: 'r1',
                      seanceId: s.id,
                      classe: 'An-Nour',
                      debut: s.debut,
                      fin: s.fin,
                      fuseau: 'Asia/Riyadh',
                      enseignant: '',
                    ),
                ],
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(t.enseignant.journee.journeeTermineeUn), findsNothing);
        expect(
          find.text(t.snt.regles.nonTenue),
          report ? findsNothing : findsOneWidget,
        );
        if (report) {
          expect(find.text(t.snt.salle.reporteeTitre), findsWidgets);
        }
      });
    }

    testWidgets('apres un rechargement, la carte garde « sans remplacement »', (
      WidgetTester tester,
    ) async {
      await monter(tester, absenceServeur: EtatAbsence.sansEleve);
      expect(
        find.text(t.enseignant.journee.absence.etats.sansEleve),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey<String>('journee-absence-sans-eleve')),
        findsOneWidget,
      );
      // L'absence est deja ecrite : plus de geste, plus de phrase d'avant.
      expect(declarer, findsNothing);
      expect(contexte, findsNothing);
      expect(contexteSansEleve, findsNothing);
      expect(find.text("Recherche d'un remplaçant"), findsNothing);
    });

    testWidgets('apres un rechargement, « Absence enregistree » reste', (
      WidgetTester tester,
    ) async {
      await monter(tester, absenceServeur: EtatAbsence.enregistree);
      expect(
        find.text(t.enseignant.journee.absence.etats.enregistree),
        findsWidgets,
      );
      expect(declarer, findsNothing);
      expect(
        find.byKey(const ValueKey<String>('journee-absence-sans-eleve')),
        findsNothing,
      );
    });

    testWidgets('avant le geste, sans eleve : aucune recherche promise', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        lecture: const _LectureSansEleve(true),
        feuille: true,
      );
      expect(declarer, findsOneWidget);
      expect(contexteSansEleve, findsOneWidget);
      expect(
        find.text(t.enseignant.journee.absence.ouvrirContexteSansEleve),
        findsOneWidget,
      );
      expect(contexte, findsNothing);
      expect(
        find.text(t.enseignant.journee.absence.ouvrirContexte),
        findsNothing,
      );
    });

    testWidgets('avant le geste, des eleves peuvent entrer : la recherche', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        lecture: const _LectureSansEleve(false),
        feuille: true,
      );
      expect(declarer, findsOneWidget);
      expect(
        find.text(t.enseignant.journee.absence.ouvrirContexte),
        findsOneWidget,
      );
      expect(contexteSansEleve, findsNothing);
    });

    testWidgets('avant le geste, alertes de la classe eteintes : aucune '
        'recherche promise, une nouvelle date', (WidgetTester tester) async {
      await monter(
        tester,
        lecture: const _LectureSansRecherche(),
        feuille: true,
      );
      expect(declarer, findsOneWidget);
      expect(
        find.text(
          'Aucun remplaçant ne sera recherché. '
          "L'académie fixera une nouvelle date.",
        ),
        findsOneWidget,
      );
      expect(contexte, findsNothing);
      expect(contexteSansEleve, findsNothing);
    });

    testWidgets('pendant la lecture, aucune suite dite', (
      WidgetTester tester,
    ) async {
      final Completer<bool?> reponse = Completer<bool?>();
      await monter(
        tester,
        lecture: _LectureSansEleve.attendue(reponse.future),
        attendre: false,
        feuille: true,
      );
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(declarer, findsOneWidget);
      expect(contexte, findsNothing);
      expect(contexteSansEleve, findsNothing);
      // L'attente se voit pendant la lecture.
      expect(lecture, findsOneWidget);
      reponse.complete(true);
      await tester.pumpAndSettle();
      expect(contexteSansEleve, findsOneWidget);
      expect(lecture, findsNothing);
    });

    // Avant H27, une lecture sans reponse disait « Un remplacant sera recherche
    // », faux pour une seance sans eleve.
    testWidgets('le serveur ne repond pas : une phrase vraie et Reessayer', (
      WidgetTester tester,
    ) async {
      final _LectureSuccessive port = _LectureSuccessive(<Object?>[
        null,
        StateError('reseau'),
        true,
      ]);
      await monter(tester, lecture: port, feuille: true);
      expect(contexte, findsNothing);
      expect(contexteSansEleve, findsNothing);
      expect(echec, findsOneWidget);
      expect(
        find.text(t.enseignant.journee.absence.ouvrirContexteEchec),
        findsOneWidget,
      );
      expect(reessayer, findsOneWidget);
      expect(declarer, findsOneWidget);
      // Une lecture en erreur dit la meme chose.
      await tester.tap(reessayer);
      await tester.pumpAndSettle();
      expect(port.lectures, 2);
      expect(echec, findsOneWidget);
      expect(contexte, findsNothing);
      // La lecture suivante aboutit : la vraie suite, sans « Reessayer ».
      await tester.tap(reessayer);
      await tester.pumpAndSettle();
      expect(port.lectures, 3);
      expect(contexteSansEleve, findsOneWidget);
      expect(echec, findsNothing);
      expect(reessayer, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Reessayer montre son attente pendant la relance', (
      WidgetTester tester,
    ) async {
      final Completer<bool?> relance = Completer<bool?>();
      final _LectureSuccessive port = _LectureSuccessive(<Object?>[
        null,
        relance.future,
      ]);
      await monter(tester, lecture: port, feuille: true);
      await tester.tap(reessayer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(LienFleche.cleAttente), findsOneWidget);
      expect(contexte, findsNothing);
      relance.complete(false);
      await tester.pumpAndSettle();
      expect(contexte, findsOneWidget);
      expect(find.byKey(LienFleche.cleAttente), findsNothing);
    });

    testWidgets('demonstration, sans lecture : la phrase d avant', (
      WidgetTester tester,
    ) async {
      await monter(tester, feuille: true);
      expect(contexte, findsOneWidget);
      expect(echec, findsNothing);
      expect(lecture, findsNothing);
    });

    test('la vue porte l etat de l absence, mot pour mot', () {
      SeanceEnseignant lu(Object? etat) =>
          SeanceEnseignant.depuisJson(<String, dynamic>{
            'session_id': 's-h25',
            'started_at': '2026-12-20T16:00:00Z',
            'ended_at': '2026-12-20T16:45:00Z',
            'status': 'planned',
            'nb_participants': 2,
            'cahier_depose': false,
            'absence_etat': etat,
          });
      expect(lu('sans_eleve').absence, EtatAbsence.sansEleve);
      expect(lu('enregistree').absence, EtatAbsence.enregistree);
      expect(lu('remplacant_confirme').absence, EtatAbsence.remplacantConfirme);
      expect(lu(null).absence, isNull);
      expect(lu('inconnu').absence, isNull);
    });
  });

  // Absence non annoncee : l'accueil du collegue dit qu'un remplacement se
  // prepare, sous les offres ouvertes ; un collegue deja pret n'y laisse rien.
  group('le remplacement qui se prepare, des l accueil du collegue', () {
    final Finder bandeau = find.byKey(
      const ValueKey<String>('journee-bandeau-urgent'),
    );
    const String phrase =
        'Remplacement en préparation\u00a0: lundi 28 septembre 18:00';
    List<Override> tableau(List<EtatOffreCommune> etats) => <Override>[
      ..._surcharges(),
      offresCommunesProvider.overrideWith(
        (Ref _) => Stream<List<OffreCommune>>.value(<OffreCommune>[
          for (final EtatOffreCommune e in etats)
            OffreCommune(
              offre: OffreRemplacement(
                seanceId: 'remp-${e.name}',
                classe: e == EtatOffreCommune.ouverte ? 'Al-Fatiha' : 'An-Nour',
                debut: DateTime(2026, 9, 28, 18),
                fin: DateTime(2026, 9, 28, 19),
                nbEleves: 5,
              ),
              etat: e,
            ),
        ]),
      ),
    ];

    for (final (List<EtatOffreCommune> etats, bool dite, bool present)
        in <(List<EtatOffreCommune>, bool, bool)>[
          (<EtatOffreCommune>[EtatOffreCommune.preparation], true, true),
          (
            <EtatOffreCommune>[
              EtatOffreCommune.preparation,
              EtatOffreCommune.ouverte,
            ],
            true,
            true,
          ),
          (<EtatOffreCommune>[EtatOffreCommune.ouverte], false, true),
          (
            <EtatOffreCommune>[EtatOffreCommune.pretParUnCollegue],
            false,
            false,
          ),
        ]) {
      testWidgets('$etats', (WidgetTester tester) async {
        _fenetre(tester, const Size(390, 2400));
        await tester.pumpWidget(
          _hoteCarte(
            luminosite: Brightness.light,
            echelleTexte: 1,
            surcharges: tableau(etats),
          ),
        );
        await tester.pumpAndSettle();
        expect(bandeau, present ? findsOneWidget : findsNothing);
        final Finder ligne = find.descendant(
          of: bandeau,
          matching: find.text(phrase),
        );
        expect(ligne, dite ? findsOneWidget : findsNothing);
        if (etats.length == 2) {
          expect(
            tester.getTopLeft(find.text('Al-Fatiha')).dy,
            lessThan(tester.getTopLeft(ligne).dy),
          );
        }
      });
    }

    group('captures', skip: sautSansCapture, () {
      setUpAll(chargerPolicesDuDepot);
      for (final (String l, Size taille, double densite, ThemeMode mode)
          in <(String, Size, double, ThemeMode)>[
            ('390', const Size(390, 844), 2, ThemeMode.light),
            ('390_sombre', const Size(390, 844), 2, ThemeMode.dark),
            ('1280', const Size(1280, 800), 1, ThemeMode.light),
            ('1440', const Size(1440, 900), 1, ThemeMode.light),
          ]) {
        testWidgets(l, (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(
            hoteCapture(
              const JourneePage(),
              surcharges: tableau(<EtatOffreCommune>[
                EtatOffreCommune.ouverte,
                EtatOffreCommune.preparation,
              ]),
              themeMode: mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, 'accueil_preparation_$l')}');
        });
      }
    });
  });

  group('H25 captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    for (final (String cas, EtatAbsence? absence, LectureSuiteAbsence? lecture)
        in <(String, EtatAbsence?, LectureSuiteAbsence?)>[
          ('avant-geste-sans-eleve', null, const _LectureSansEleve(true)),
          ('apres-rechargement-sans-eleve', EtatAbsence.sansEleve, null),
        ]) {
      for (final Size taille in <Size>[
        const Size(1280, 1000),
        const Size(1440, 1000),
      ]) {
        for (final AppLocale langue in <AppLocale>[
          AppLocale.fr,
          AppLocale.ar,
        ]) {
          final String nom =
              'journee_${cas}_${taille.width.toInt()}_${langue.languageCode}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            fixerVueCapture(tester, taille, 1);
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              hoteCapture(
                const JourneePage(),
                surcharges: <Override>[
                  ..._surcharges(
                    enseignant: FauxServiceEnseignant()
                      ..groupesRendus = DonneesEnseignantDemo.groupes()
                      ..seancesRendues = <SeanceEnseignant>[
                        _anNourAbsence(absence),
                      ],
                  ),
                  declarationAbsenceProvider.overrideWithValue(
                    const _DeclarationSansReponse(),
                  ),
                  if (lecture != null)
                    lectureSuiteAbsenceProvider.overrideWithValue(lecture),
                ],
              ),
            );
            await tester.pumpAndSettle();
            expect(
              find.byKey(
                ValueKey<String>(
                  absence == null
                      ? 'journee-absence-contexte-sans-eleve'
                      : 'journee-absence-sans-eleve',
                ),
              ),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturer(tester, nom)}');
          });
        }
      }
    }
  });

  group('H27 captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    for (final Size taille in <Size>[
      const Size(1280, 1000),
      const Size(1440, 1000),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom =
            'journee_avant-geste-echec_${taille.width.toInt()}_${langue.languageCode}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            hoteCapture(
              const JourneePage(),
              surcharges: <Override>[
                ..._surcharges(
                  enseignant: FauxServiceEnseignant()
                    ..groupesRendus = DonneesEnseignantDemo.groupes()
                    ..seancesRendues = <SeanceEnseignant>[_anNourAbsence(null)],
                ),
                declarationAbsenceProvider.overrideWithValue(
                  const _DeclarationSansReponse(),
                ),
                lectureSuiteAbsenceProvider.overrideWithValue(
                  const _LectureSansEleve(null),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('journee-absence-contexte-echec'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey<String>('journee-absence-contexte-reessayer'),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }
  });

  group('captures H14-C', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String nom, Size taille, Override lu)
        in <(String, Size, Override)>[
          ('07-enseignant-390-iphone', const Size(390, 844), appareil()),
          // 1280 : un iPad a l'horizontale (Safari).
          ('07-enseignant-1280-ipad', const Size(1280, 900), appareil()),
          (
            '08-enseignant-1440-ordinateur',
            const Size(1440, 900),
            appareil(lu: EtatInstallation.proposable, mobile: false),
          ),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            const JourneePage(),
            surcharges: <Override>[
              ..._surcharges(
                enseignant: _avecUneSeance(FauxServiceEnseignant()),
              ),
              lu,
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, nom)}');
      });
    }
  });

  group('ANNUL-VIS-1 : le cours annule du jour', () {
    testWidgets('pastille, horaire barre, pourquoi, surface enfoncee', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            _anNour(statut: StatutSeance.annulee),
          ],
      );
      final Finder carte = find.byKey(
        const ValueKey<String>('journee-cours-annule'),
      );
      expect(carte, findsOneWidget);
      expect(
        find.descendant(of: carte, matching: find.text(t.etat.seanceAnnulee)),
        findsOneWidget,
      );
      final TexteHeureSeance heure = tester.widget<TexteHeureSeance>(
        find.descendant(of: carte, matching: find.byType(TexteHeureSeance)),
      );
      expect(heure.annulee, isTrue);
      final Text texte = tester.widget<Text>(
        find.descendant(of: carte, matching: find.text(heure.heure)),
      );
      expect(texte.style!.decoration, TextDecoration.lineThrough);
      expect(
        find.descendant(
          of: carte,
          matching: find.text(t.etat.motifNonCommunique),
        ),
        findsOneWidget,
      );
      expect(tester.widget<AppCard>(carte).surface, isNotNull);
    });

    // Le motif ecrit sur la seance (H18-BIS) se lit sous « Annulée » ; un motif
    // long se resume, « Lire la suite ».
    testWidgets('ELV-2-BIS : le motif de la direction, resume puis « Lire '
        'la suite »', (WidgetTester tester) async {
      final SeanceEnseignant base = _anNour(statut: StatutSeance.annulee);
      final String long = List<String>.filled(
        12,
        'La classe change de jour et d heure pour la nouvelle annee.',
      ).join(' ');
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            SeanceEnseignant(
              id: base.id,
              debut: base.debut,
              fin: base.fin,
              statut: base.statut,
              nbParticipants: base.nbParticipants,
              cahierDepose: base.cahierDepose,
              groupeId: base.groupeId,
              groupeLibelle: base.groupeLibelle,
              motifAnnulation: MotifAnnulation(texte: long),
            ),
          ],
      );
      final Finder motif = find.byKey(
        const ValueKey<String>('journee-cours-annule-motif'),
      );
      expect(motif, findsOneWidget);
      expect(
        find.descendant(of: motif, matching: find.text(isolerSens(long))),
        findsOneWidget,
      );
      expect(find.text(t.etat.motifNonCommunique), findsNothing);
      expect(
        find.descendant(
          of: motif,
          matching: find.text(t.commun.texteLong.lireLaSuite),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ELV-2-BIS : un code connu se traduit (acces suspendu)', (
      WidgetTester tester,
    ) async {
      final SeanceEnseignant base = _anNour(statut: StatutSeance.annulee);
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            SeanceEnseignant(
              id: base.id,
              debut: base.debut,
              fin: base.fin,
              statut: base.statut,
              nbParticipants: base.nbParticipants,
              cahierDepose: base.cahierDepose,
              groupeId: base.groupeId,
              groupeLibelle: base.groupeLibelle,
              motifAnnulation: const MotifAnnulation(
                code: CodeMotifAnnulation.accesSuspendu,
              ),
            ),
          ],
      );
      expect(find.text(t.etat.motifs.accesSuspenduEnseignant), findsOneWidget);
      expect(find.text(t.etat.motifNonCommunique), findsNothing);
    });

    // Le prochain rendez-vous d'abord, tenu ou non (regle de l'accueil de
    // l'eleve) ; jamais sous « Ma journee » et les revenus.
    for (final (String quoi, int heure, bool avant) in <(String, int, bool)>[
      ('avant le prochain cours : au-dessus de sa carte', 19, true),
      ('apres le prochain cours : juste dessous', 16, false),
    ]) {
      testWidgets('un cours annule $quoi', (WidgetTester tester) async {
        final DateTime debut = DateTime(2026, 9, 28, heure);
        await _ouvrir(
          tester,
          enseignant: FauxServiceEnseignant()
            ..groupesRendus = DonneesEnseignantDemo.groupes()
            ..seancesRendues = <SeanceEnseignant>[
              _anNour(statut: StatutSeance.annulee),
              seanceDeTest(
                id: 'autre',
                debut: debut,
                groupeId: 'g-autre',
                groupeLibelle: 'Al-Kawthar',
              ),
            ],
        );
        double y(String cle) =>
            tester.getTopLeft(find.byKey(ValueKey<String>(cle))).dy;
        final double annule = y('journee-cours-annule');
        expect(annule < y('journee-carte-classe'), avant);
        expect(annule, lessThan(y('journee-ma-journee')));
      });
    }

    // La carte nomme sa Classe et y mene.
    testWidgets('nomme la Classe, « Voir la Classe » y mene', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[
                _anNour(statut: StatutSeance.annulee),
              ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Finder carte = find.byKey(
        const ValueKey<String>('journee-cours-annule'),
      );
      expect(
        find.descendant(of: carte, matching: find.text('An-Nour')),
        findsOneWidget,
      );
      final Finder lien = find.descendant(
        of: carte,
        matching: find.text(t.enseignant.journee.voirClasse),
      );
      expect(lien, findsOneWidget);
      await tester.ensureVisible(lien);
      await tester.tap(lien);
      await tester.pumpAndSettle();
      expect(find.text('groupe:g-an-nour'), findsOneWidget);
    });
  });

  group('SALLE-CORR-3 : captures du cours annule', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille, double texte, double densite)
        in <(String, Size, double, double)>[
          ('320_x2', const Size(320, 1400), 2, 2),
          ('390', const Size(390, 1400), 1, 3),
          ('1440', const Size(1440, 1100), 1, 1),
        ]) {
      for (final (String m, ThemeMode mode) in <(String, ThemeMode)>[
        ('clair', ThemeMode.light),
        ('sombre', ThemeMode.dark),
      ]) {
        testWidgets('journee_annule_${l}_$m', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(
            hoteCapture(
              const JourneePage(),
              surcharges: _surcharges(
                enseignant: FauxServiceEnseignant()
                  ..groupesRendus = DonneesEnseignantDemo.groupes()
                  ..seancesRendues = <SeanceEnseignant>[
                    _anNour(statut: StatutSeance.annulee),
                  ],
              ),
              themeMode: mode,
              echelleTexte: texte,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('journee-cours-annule')),
          );
          await tester.pumpAndSettle();
          debugPrint(
            'PNG ${await capturer(tester, 'salle_corr3_journee_annule_${l}_$m')}',
          );
        });
      }
    }
  });

  // Une offre de remplacement ouverte (rouge, la seule qui tourne) et un cahier
  // a remplir (orange, lueur fixe sous l'arbitre de la coque ; ici sans coque,
  // chacune tourne puis se fixe).
  group('LUMIERE-ACCUEILS 3 : captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille, double densite)
        in <(String, Size, double)>[
          ('390', const Size(390, 1600), 3),
          ('1440', const Size(1440, 1100), 1),
        ]) {
      for (final (String m, ThemeMode mode) in <(String, ThemeMode)>[
        ('clair', ThemeMode.light),
        ('sombre', ThemeMode.dark),
      ]) {
        testWidgets('lumiere_aujourdhui_${l}_$m', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(
            hoteCapture(
              const JourneePage(),
              surcharges: <Override>[
                ..._surcharges(
                  maintenant: DateTime(2026, 9, 28, 18, 40),
                  enseignant: FauxServiceEnseignant()
                    ..groupesRendus = DonneesEnseignantDemo.groupes()
                    ..seancesRendues = <SeanceEnseignant>[
                      _anNour(statut: StatutSeance.terminee),
                    ]
                    ..parSeanceRendu = <String>{'an-nour'}
                    ..aTerminerRendu = <LigneATerminer>[
                      LigneATerminer(
                        seanceId: 'an-nour',
                        debut: DateTime(2026, 9, 28, 17, 30),
                        groupeId: 'g-an-nour',
                        classe: 'An-Nour',
                      ),
                    ],
                ),
                offresCommunesProvider.overrideWith(
                  (Ref _) => Stream<List<OffreCommune>>.value(<OffreCommune>[
                    OffreCommune(
                      offre: OffreRemplacement(
                        seanceId: 'remp-1',
                        classe: 'Al-Muzzammil',
                        debut: DateTime(2026, 9, 29, 18),
                        fin: DateTime(2026, 9, 29, 19),
                        nbEleves: 5,
                      ),
                      etat: EtatOffreCommune.ouverte,
                    ),
                  ]),
                ),
              ],
              themeMode: mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, 'lumiere_aujourdhui_${l}_$m')}',
          );
        });
      }
    }
  });

  // LUMIERE 3 (captures R3) : une seance en direct, un eleve pas encore entre
  // au-dela du seuil (`retard_en_direct`) : rouge autour des Alertes utiles, la
  // ligne la nomme. Une eleve : la phrase est neutre, sans accord, parce que le
  // genre n'est pas servi ici.
  group('LUMIERE 3 : captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille, double densite)
        in <(String, Size, double)>[
          ('390', const Size(390, 1600), 3),
          ('1440', const Size(1440, 1100), 1),
        ]) {
      for (final (String m, ThemeMode mode) in <(String, ThemeMode)>[
        ('clair', ThemeMode.light),
        ('sombre', ThemeMode.dark),
      ]) {
        testWidgets('lumiere_absents_${l}_$m', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(
            hoteCapture(
              const JourneePage(),
              surcharges: <Override>[
                ..._surcharges(
                  maintenant: DateTime(2026, 9, 28, 17, 40),
                  enseignant: FauxServiceEnseignant()
                    ..groupesRendus = DonneesEnseignantDemo.groupes()
                    ..seancesRendues = <SeanceEnseignant>[
                      _anNour(statut: StatutSeance.enCours),
                    ],
                  presence: FauxServicePresence(
                    lignes: <PresenceParticipant>[
                      _presence(etat: EtatPresence.presente, prenom: 'Yusuf'),
                      _presence(
                        etat: EtatPresence.enAttente,
                        profilId: 'e2',
                        prenom: 'Maryam',
                      ),
                    ],
                  ),
                ),
                _pasEntres(const <EleveEnRetard>[
                  EleveEnRetard(eleveId: 'e2', retardSecondes: 420),
                ]),
              ],
              themeMode: mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.text(t.enseignant.journee.pasEncoreRejoint(eleve: 'Maryam')),
            findsOneWidget,
          );
          debugPrint(
            'PNG ${await capturer(tester, 'lumiere_absents_${l}_$m')}',
          );
        });
      }
    }
  });

  group('ENS-02 : les etats de l ecran', () {
    testWidgets('chargement : un squelette, puis le contenu', (
      WidgetTester tester,
    ) async {
      final FauxServiceEnseignant enseignant = FauxServiceEnseignant()
        ..groupesRendus = DonneesEnseignantDemo.groupes()
        ..delai = const Duration(milliseconds: 40);
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hote(
          const JourneePage(),
          surcharges: _surcharges(enseignant: enseignant),
        ),
      );
      await tester.pump();
      expect(find.byType(Skeleton), findsWidgets);
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
    });

    testWidgets('titre « Aujourd hui » et la date du jour', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester);
      expect(find.text(t.enseignant.journee.titre), findsWidgets);
      // Sans fuseau de profil lu (aucun serveur ici), la date dit que les
      // heures sont celles de l'appareil.
      expect(
        find.text('Lundi 28 septembre · ${t.tuteur.accueil.heureAppareil}'),
        findsOneWidget,
      );
    });

    testWidgets('vide : aucune seance, ni A terminer ni Alertes', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester);
      expect(find.text(t.enseignant.journee.aucuneSeance), findsOneWidget);
      expect(find.text(t.enseignant.journee.rienAujourdhui), findsOneWidget);
      expect(find.text(t.enseignant.journee.aTerminer), findsNothing);
      expect(find.text(t.enseignant.journee.alertesUtiles), findsNothing);
    });

    testWidgets('une relecture en panne garde la journee, un refus la '
        'remplace', (WidgetTester tester) async {
      final FauxServiceEnseignant enseignant = _avecUneSeance(
        FauxServiceEnseignant(),
      );
      await _ouvrir(tester, enseignant: enseignant, avis: true);
      await panneGardeRefusRemplace(
        tester,
        page: find.byType(JourneePage),
        contenu: find.textContaining('An-Nour'),
        erreur: find.text(t.enseignant.journee.erreur),
        casser: (Object? e) => enseignant.erreurLecture = e,
        relire: (ProviderContainer c) =>
            c.invalidate(seancesEnseignantProvider),
      );
    });

    testWidgets('erreur : une phrase, et de quoi relire', (
      WidgetTester tester,
    ) async {
      final FauxServiceEnseignant enseignant = FauxServiceEnseignant()
        ..groupesRendus = DonneesEnseignantDemo.groupes()
        ..erreurLecture = StateError('vue absente');
      await _ouvrir(tester, enseignant: enseignant);
      expect(find.text(t.enseignant.journee.erreur), findsOneWidget);

      final int avant = enseignant.lecturesSeances;
      enseignant.erreurLecture = null;
      await tester.tap(find.text(t.commun.reessayer).first);
      await tester.pumpAndSettle();
      expect(enseignant.lecturesSeances, greaterThan(avant));
    });

    testWidgets('retires : eleves en attente et cours individuel', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            seanceDeTest(debut: DateTime(2026, 9, 28, 17, 30)),
          ],
      );
      expect(find.text(t.enseignant.journee.enAttenteTitre), findsNothing);
      expect(find.text(t.enseignant.journee.coursIndividuel), findsNothing);
      // Une seance sans nom de Classe dit « Classe », rien d'autre : la carte,
      // et la ligne de « Ma journee » a l'identique (meme source).
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('journee-carte-classe')),
            )
            .data,
        t.enseignant.journee.classe,
      );
      expect(find.text(t.enseignant.journee.classe), findsNWidgets(2));
    });
  });

  // Le texte de l'echec partiel dit exactement ce qui a echoue.
  group('LIB-ERR-1 : echec partiel de la journee', () {
    final Finder message = find.byKey(
      const ValueKey<String>('journee-erreur-partielle'),
    );

    testWidgets('seul ce qui reste a terminer echoue : le texte le nomme, '
        'pas les prieres', (WidgetTester tester) async {
      await _ouvrir(tester, enseignant: _EnseignantRetardsEnEchec());
      expect(message, findsOneWidget);
      expect(
        tester.widget<Text>(message).data,
        t.enseignant.journee.erreurPartielleATerminer,
      );
      expect(tester.widget<Text>(message).data, contains('reste à terminer'));
      expect(tester.widget<Text>(message).data, isNot(contains('prière')));
      expect(tester.widget<Text>(message).data, isNot(contains('pauses')));
      expect(
        find.byKey(
          const ValueKey<String>('journee-erreur-partielle-reessayer'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('seuls les horaires de priere echouent : le texte les nomme, '
        'pas ce qui reste a terminer', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        enseignant: _avecUneSeance(FauxServiceEnseignant()),
        priere: _PriereEnEchec(),
        maintenant: DateTime(2026, 9, 28, 8),
      );
      expect(message, findsOneWidget);
      expect(
        tester.widget<Text>(message).data,
        t.enseignant.journee.erreurPartielle,
      );
      expect(tester.widget<Text>(message).data, contains('prière'));
      expect(
        tester.widget<Text>(message).data,
        isNot(contains('reste à terminer')),
      );
    });

    testWidgets('priere et reste a terminer echouent : le texte dit les deux', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: _avecUneSeance(_EnseignantRetardsEnEchec()),
        priere: _PriereEnEchec(),
        maintenant: DateTime(2026, 9, 28, 8),
      );
      expect(
        tester.widget<Text>(message).data,
        t.enseignant.journee.erreurPartiellePlusieurs,
      );
      expect(tester.widget<Text>(message).data, contains('prière'));
      expect(tester.widget<Text>(message).data, contains('reste à terminer'));
    });

    testWidgets('tout est lu : aucun message d echec', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester);
      expect(message, findsNothing);
    });
  });

  group('ENS-02 : la carte « Prochaine seance » (E11, E12)', () {
    testWidgets('peu de donnees : nom, heure, duree, eleves', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[_anNour()],
      );
      expect(find.text(t.enseignant.journee.prochaineSeance), findsOneWidget);
      // Le nom sur la carte ; « Ma journee » le dit a l'identique (meme source).
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('journee-carte-classe')),
            )
            .data,
        'An-Nour',
      );
      expect(find.text('An-Nour'), findsNWidgets(2));
      expect(
        find.text(t.enseignant.journee.plage(debut: '17:30', fin: '18:15')),
        findsWidgets,
      );
      expect(find.text(t.enseignant.journee.effectif(nombre: 4)), findsWidgets);
    });

    testWidgets('avant la fenetre : le contexte, puis Preparer la seance', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[_anNour()],
      );
      expect(find.text(t.enseignant.journee.preparerSeance), findsOneWidget);
      expect(find.text("Préparer l'entrée"), findsNothing);
    });

    testWidgets('fenetre ouverte : Rejoindre la salle (CTA-FIN-1)', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 17, 25),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[_anNour()],
      );
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
      expect(find.text("Préparer l'entrée"), findsNothing);
      expect(find.text(t.enseignant.journee.preparerSeance), findsNothing);
    });

    testWidgets('le bouton mene a la Classe', (WidgetTester tester) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[_anNour()],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.enseignant.journee.preparerSeance));
      await tester.pumpAndSettle();
      expect(find.text('groupe:g-an-nour'), findsOneWidget);
    });

    testWidgets('hors ligne : la ligne d etat et Reessayer, sans bouton', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        reseau: FauxServiceReseau(horsLigneRendu: true),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[_anNour()],
      );
      expect(find.text(t.classe.entree.horsLigne), findsOneWidget);
      expect(find.text(t.enseignant.journee.preparerSeance), findsNothing);
    });
  });

  group('E11 : emplacementJournee, sans fork d EmplacementEntree', () {
    EmplacementEntree ligne(EtatEntree etat) => EmplacementEntree(
      role: RoleEntree.enseignant,
      etat: etat,
      forme: FormeEntree.ligne,
      libelle: 'contexte',
      annonce: 'annonce',
    );

    EmplacementEntree pour(
      EtatEntree etat,
      EtatCtaSeance cta, {
      EtatAbsence? absence,
    }) => emplacementJournee(
      ligne(etat),
      nomClasse: 'An-Nour',
      cta: cta,
      absence: absence,
    );

    test(
      'avant l heure : Preparer la seance, la ligne devient le contexte',
      () {
        final EmplacementEntree e = pour(
          EtatEntree.aVenir,
          EtatCtaSeance.preparer,
        );
        expect(e.estBouton, isTrue);
        expect(e.libelle, t.enseignant.journee.preparerSeance);
        expect(e.detail, 'contexte');
        expect(e.annonce, 'annonce');
      },
    );

    test(
      'pendant le creneau : Rejoindre la salle, jamais Preparer l entree',
      () {
        for (final EtatEntree etat in <EtatEntree>[
          EtatEntree.fenetreOuverte,
          EtatEntree.attente,
          EtatEntree.enDirect,
        ]) {
          final EmplacementEntree e = pour(etat, EtatCtaSeance.rejoindre);
          expect(e.estBouton, isTrue);
          expect(e.libelle, t.enseignant.journee.rejoindreSalle);
          expect(e.libelle, isNot("Préparer l'entrée"));
          expect(e.libelleLecteur, contains('An-Nour'));
        }
      },
    );

    test('C1-FENETRE : de T-20 a T-5, « Essayer la camera et le micro »', () {
      final EmplacementEntree e = emplacementJournee(
        ligne(EtatEntree.fenetreOuverte),
        nomClasse: 'An-Nour',
        cta: EtatCtaSeance.rejoindre,
        essaiSeulement: true,
      );
      expect(e.estBouton, isTrue);
      expect(e.libelle, t.avantSalle.essayerBouton);
      expect(e.libelleLecteur, t.avantSalle.essayerLecteur(classe: 'An-Nour'));
      expect(e.essaiSeulement, isTrue);
      // L'essai ne vaut que pour « Rejoindre » : le point reste le point.
      expect(
        emplacementJournee(
          ligne(EtatEntree.terminee),
          nomClasse: 'An-Nour',
          cta: EtatCtaSeance.remplirPoint,
          essaiSeulement: true,
        ).libelle,
        t.pointSeance.ecrire,
      );
    });

    test(
      'point confirme sans reseau : il partira seul, rien n est reclame',
      () {
        final EmplacementEntree e = emplacementJournee(
          ligne(EtatEntree.terminee),
          nomClasse: 'An-Nour',
          cta: EtatCtaSeance.remplirPoint,
          pointEnRoute: true,
        );
        expect(e.libelle, t.pointSeance.voir);
        expect(e.detail, t.pointSeance.enRouteLigne);
      },
    );

    test(
      'temps ecoule, rien d ecrit : Ecrire le point, et la paie l attend',
      () {
        final EmplacementEntree e = pour(
          EtatEntree.terminee,
          EtatCtaSeance.remplirPoint,
        );
        expect(e.estBouton, isTrue);
        expect(e.libelle, t.pointSeance.ecrire);
        expect(e.detail, t.pointSeance.paieAttend);
        expect(e.libelleLecteur, contains('An-Nour'));
      },
    );

    test('point envoye : une ligne seule, le lien est rendu par la carte', () {
      final EmplacementEntree e = pour(
        EtatEntree.terminee,
        EtatCtaSeance.voirPoint,
      );
      expect(e.estBouton, isFalse);
    });

    test('annulee : Voir la Classe', () {
      expect(
        pour(EtatEntree.annulee, EtatCtaSeance.voirClasse).libelle,
        t.enseignant.journee.voirClasse,
      );
    });

    test('absence declaree : Voir la Classe, sauf demande annulee', () {
      for (final EtatAbsence absence in EtatAbsence.values) {
        final EmplacementEntree e = pour(
          EtatEntree.aVenir,
          EtatCtaSeance.preparer,
          absence: absence,
        );
        expect(
          e.libelle,
          absence == EtatAbsence.demandeAnnulee
              ? t.enseignant.journee.preparerSeance
              : t.enseignant.journee.voirClasse,
        );
      }
    });

    test('jamais de bouton grise : chaque etat porte un libelle plein', () {
      for (final EtatCtaSeance cta in EtatCtaSeance.values) {
        final EmplacementEntree e = pour(EtatEntree.aVenir, cta);
        expect(e.libelle, isNotEmpty);
        expect(e.reessayer, isFalse);
      }
    });

    test('preparation et reessai restent tels quels (jamais grise)', () {
      final EmplacementEntree prep = ligne(EtatEntree.preparation);
      expect(
        emplacementJournee(
          prep,
          nomClasse: 'x',
          cta: EtatCtaSeance.remplirPoint,
        ),
        same(prep),
      );
      const EmplacementEntree reessai = EmplacementEntree(
        role: RoleEntree.enseignant,
        etat: EtatEntree.indisponible,
        forme: FormeEntree.ligne,
        libelle: 'hors ligne',
        annonce: 'hors ligne',
        reessayer: true,
      );
      expect(
        emplacementJournee(
          reessai,
          nomClasse: 'x',
          cta: EtatCtaSeance.remplirPoint,
        ),
        same(reessai),
      );
    });
  });

  group('CTA-FIN-1 : le bouton de la carte selon le moment', () {
    // La seance An-Nour : 17 h 30 a 18 h 15 ; la salle ouvre a 17 h 20.
    Future<void> carte(
      WidgetTester tester,
      DateTime maintenant, {
      StatutSeance statut = StatutSeance.planifiee,
      bool depose = false,
      Size taille = const Size(390, 2400),
      double texte = 1,
      Brightness theme = Brightness.light,
      bool? enSalle,
    }) async {
      _fenetre(tester, taille);
      await tester.pumpWidget(
        _hoteCarte(
          luminosite: theme,
          echelleTexte: texte,
          surcharges: <Override>[
            ..._surcharges(
              maintenant: maintenant,
              enseignant: FauxServiceEnseignant()
                ..groupesRendus = DonneesEnseignantDemo.groupes()
                ..seancesRendues = <SeanceEnseignant>[
                  seanceDeTest(
                    id: 'an-nour',
                    debut: DateTime(2026, 9, 28, 17, 30),
                    statut: statut,
                    nbParticipants: 4,
                    cahierDepose: depose,
                    groupeId: 'g-an-nour',
                    groupeLibelle: 'An-Nour',
                  ),
                ],
            ),
            jeSuisEnSalleProvider.overrideWith(
              (Ref _, String _) async => enSalle,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    final Finder pastille = find.text(t.etat.enDirect);

    // « En direct » et « Séance en direct » : seulement si le serveur le dit
    // dans la salle (cet appareil ou un autre). Il est sorti, un eleve seul est
    // la, ou la lecture echoue : la seance est « commencée », et on peut
    // (r)entrer.
    for (final (String, bool?, bool) cas in const <(String, bool?, bool)>[
      ('dans la salle, sur cet appareil ou un autre', true, true),
      ('pas dans la salle : il vient de sortir', false, false),
      ('lecture impossible', null, false),
    ]) {
      testWidgets('« En direct », ${cas.$1} : ${cas.$3 ? 'oui' : 'non'}', (
        WidgetTester tester,
      ) async {
        await carte(
          tester,
          DateTime(2026, 9, 28, 17, 40),
          statut: StatutSeance.enCours,
          enSalle: cas.$2,
        );
        expect(pastille, cas.$3 ? findsOneWidget : findsNothing);
        expect(
          find.text(t.enseignant.journee.coursEnCours),
          cas.$3 ? findsOneWidget : findsNothing,
        );
        expect(
          find.text(t.enseignant.journee.seanceCommencee),
          cas.$3 ? findsNothing : findsOneWidget,
        );
        expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
      });
    }

    testWidgets('en retard : ni « En direct » ni « Séance en direct »', (
      WidgetTester tester,
    ) async {
      await carte(tester, DateTime(2026, 9, 28, 17, 40), enSalle: false);
      expect(pastille, findsNothing);
      expect(find.text(t.enseignant.journee.coursEnCours), findsNothing);
      expect(find.text(t.enseignant.journee.seanceCommencee), findsOneWidget);
    });

    testWidgets('avant l heure : Preparer la seance, sans pastille', (
      WidgetTester tester,
    ) async {
      await carte(tester, DateTime(2026, 9, 28, 16));
      expect(find.text(t.enseignant.journee.preparerSeance), findsOneWidget);
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsNothing);
      expect(pastille, findsNothing);
      expect(find.textContaining('Reste'), findsNothing);
    });

    testWidgets('pendant le creneau : Rejoindre la salle et En direct', (
      WidgetTester tester,
    ) async {
      await carte(
        tester,
        DateTime(2026, 9, 28, 17, 40),
        statut: StatutSeance.enCours,
        enSalle: true,
      );
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
      expect(find.text(t.enseignant.journee.preparerSeance), findsNothing);
      expect(find.text("Préparer l'entrée"), findsNothing);
      expect(pastille, findsOneWidget);
      // Le temps restant jusqu'a la fin prevue (17:30 + 45 min).
      expect(
        find.textContaining(
          LibellesGroupe.tempsRestant(const Duration(minutes: 35)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('FN-027 : le temps restant avance avec la minute', (
      WidgetTester tester,
    ) async {
      await carte(
        tester,
        DateTime(2026, 9, 28, 18, 14),
        statut: StatutSeance.enCours,
      );
      expect(
        find.textContaining(
          LibellesGroupe.tempsRestant(const Duration(minutes: 1)),
        ),
        findsOneWidget,
      );
    });

    // Un cours qui deborde garde « Rejoindre » dans le delai apres la fin
    // prevue ; passe ce delai, plus de bouton d'acces (voir le test suivant).
    testWidgets(
      'un cours qui deborde garde Rejoindre la salle (dans le delai)',
      (WidgetTester tester) async {
        await carte(
          tester,
          DateTime(2026, 9, 28, 18, 25),
          statut: StatutSeance.enCours,
          enSalle: true,
        );
        expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
        expect(find.text(t.pointSeance.ecrire), findsNothing);
        expect(pastille, findsOneWidget);
        // Au-dela de la fin prevue, jamais un nombre negatif.
        expect(
          find.textContaining(t.classe.entree.tempsEcoule),
          findsOneWidget,
        );
        expect(find.textContaining('Reste'), findsNothing);
      },
    );

    testWidgets(
      'S08 : apres fin + delai, statut encore en cours : plus de Rejoindre',
      (WidgetTester tester) async {
        await carte(
          tester,
          DateTime(2026, 9, 28, 18, 50),
          statut: StatutSeance.enCours,
        );
        expect(find.text(t.enseignant.journee.rejoindreSalle), findsNothing);
        expect(find.text(t.pointSeance.ecrire), findsOneWidget);
      },
    );

    testWidgets('temps ecoule, cahier non depose : Remplir le cahier', (
      WidgetTester tester,
    ) async {
      await carte(
        tester,
        DateTime(2026, 9, 28, 18, 40),
        statut: StatutSeance.terminee,
      );
      expect(find.text(t.pointSeance.ecrire), findsOneWidget);
      expect(find.text(t.pointSeance.paieAttend), findsOneWidget);
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsNothing);
      expect(pastille, findsNothing);
    });

    // Lot salle 3 : entree directe, sans preparation.
    testWidgets('Rejoindre la salle entre directement dans la salle', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            maintenant: DateTime(2026, 9, 28, 17, 40),
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[
                _anNour(statut: StatutSeance.enCours),
              ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.enseignant.journee.rejoindreSalle));
      await tester.pumpAndSettle();
      expect(find.text('salle:an-nour:false:g-an-nour'), findsOneWidget);
    });

    // Defaut du 30/10/2026 : une Classe nee pendant son creneau n'a pas de
    // seance en base ; le cours du moment (horloge du serveur) est la carte,
    // en direct, et « Rejoindre » passe par le concierge qui la cree.
    testWidgets('cours sans seance : en direct, le concierge cree la seance', (
      WidgetTester tester,
    ) async {
      final _ConciergeQuiCree concierge = _ConciergeQuiCree();
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: <Override>[
            ..._surcharges(
              maintenant: DateTime(2026, 9, 28, 17, 40),
              enseignant: FauxServiceEnseignant()
                ..groupesRendus = DonneesEnseignantDemo.groupes()
                ..seancesRendues = avecCoursSansSeance(
                  const <SeanceEnseignant>[],
                  <Map<String, dynamic>>[
                    <String, dynamic>{
                      'groupe_id': 'g-garcons',
                      'groupe_libelle': 'Garcons',
                      'nb_membres': 3,
                      'session_id': null,
                      'debut_utc': DateTime(
                        2026,
                        9,
                        28,
                        17,
                        30,
                      ).toUtc().toIso8601String(),
                      'fin_prevue_utc': DateTime(
                        2026,
                        9,
                        28,
                        19,
                      ).toUtc().toIso8601String(),
                    },
                  ],
                ),
            ),
            portConciergeProvider.overrideWithValue(concierge),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('journee-carte-classe')),
        findsOneWidget,
      );
      expect(find.text('Garcons'), findsWidgets);
      expect(find.text(t.enseignant.journee.seanceCommencee), findsWidgets);
      // Aucune absence a declarer : la seance n'existe pas encore.
      expect(
        find.byKey(const ValueKey<String>('journee-declarer-absence')),
        findsNothing,
      );
      await tester.tap(find.text(t.enseignant.journee.rejoindreSalle));
      await tester.pumpAndSettle();
      expect(concierge.appels, <String>['g-garcons']);
      expect(find.text('salle:seance-creee:false:g-garcons'), findsOneWidget);
    });

    testWidgets('Ecrire le point ouvre le point de la seance', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            maintenant: DateTime(2026, 9, 28, 18, 40),
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[
                _anNour(statut: StatutSeance.terminee),
              ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.pointSeance.ecrire));
      await tester.pumpAndSettle();
      expect(find.text('point:an-nour'), findsOneWidget);
    });

    testWidgets('point envoye : le voir en lien, sans bouton plein', (
      WidgetTester tester,
    ) async {
      await carte(
        tester,
        DateTime(2026, 9, 28, 18, 40),
        statut: StatutSeance.terminee,
        depose: true,
      );
      final Finder lien = find.byKey(
        const ValueKey<String>('journee-voir-point'),
      );
      expect(lien, findsOneWidget);
      expect(find.text(t.pointSeance.voir), findsOneWidget);
      expect(find.text(t.pointSeance.ecrire), findsNothing);
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsNothing);
      expect(find.byType(ActionPrincipale), findsNothing);
    });

    testWidgets('Voir le point ouvre le point de la seance', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            maintenant: DateTime(2026, 9, 28, 18, 40),
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[
                seanceDeTest(
                  id: 'an-nour',
                  debut: DateTime(2026, 9, 28, 17, 30),
                  statut: StatutSeance.terminee,
                  cahierDepose: true,
                  groupeId: 'g-an-nour',
                  groupeLibelle: 'An-Nour',
                ),
              ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('journee-voir-point')),
      );
      await tester.pumpAndSettle();
      expect(find.text('point:an-nour'), findsOneWidget);
    });

    testWidgets('l etat se rafraichit a la minute : la salle ouvre', (
      WidgetTester tester,
    ) async {
      // La salle ouvre vingt minutes avant (17:30), comme le serveur.
      DateTime maintenant = DateTime(2026, 9, 28, 17, 9);
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hote(
          const JourneePage(),
          surcharges: _surcharges(
            horloge: () => maintenant,
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[_anNour()],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.enseignant.journee.preparerSeance), findsOneWidget);
      maintenant = DateTime(2026, 9, 28, 17, 11);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      // La salle de l'enseignant s'ouvre a T-20, jamais « Essayer ».
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
      expect(find.text(t.avantSalle.essayerBouton), findsNothing);
      expect(find.text(t.enseignant.journee.preparerSeance), findsNothing);
    });

    // De T-20 a T-5, « Rejoindre la salle », avec ou sans heure du serveur,
    // sans recharger.
    for (final Duration? ecart in <Duration?>[
      const Duration(minutes: -3),
      null,
    ]) {
      testWidgets('SALLE-20-ENSEIGNANT : T-15, T-6 et T-4, « Rejoindre la '
          'salle », jamais « Essayer » (ecart serveur $ecart)', (
        WidgetTester tester,
      ) async {
        final DateTime debut = _anNour().debut;
        DateTime appareil = debut.subtract(const Duration(minutes: 15));
        _fenetre(tester, const Size(390, 2400));
        await tester.pumpWidget(
          hote(
            const JourneePage(),
            surcharges: _surcharges(
              horloge: () => appareil,
              ecartServeur: ecart,
              enseignant: FauxServiceEnseignant()
                ..groupesRendus = DonneesEnseignantDemo.groupes()
                ..seancesRendues = <SeanceEnseignant>[_anNour()],
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final Duration avant in <Duration>[
          const Duration(minutes: 15),
          const Duration(minutes: 6),
          const Duration(minutes: 4),
        ]) {
          appareil = debut.subtract(avant);
          await tester.pump(const Duration(minutes: 1));
          await tester.pump();
          expect(
            find.text(t.enseignant.journee.rejoindreSalle),
            findsOneWidget,
          );
          expect(find.text(t.avantSalle.essayerBouton), findsNothing);
        }
      });
    }

    // Relecture de #1165 (M3) : sans l'enseignant, pas de cours. L'heure du
    // serveur decide du bouton ; sans elle, celle de l'appareil.
    for (final (String cas, Duration ecart, bool lue, bool bouton)
        in const <(String, Duration, bool, bool)>[
          ('en retard d une heure', Duration(hours: 1), true, true),
          ('en avance de trois heures', Duration(hours: -3), true, true),
          ('en retard, serveur muet', Duration(hours: 1), false, false),
          ('a l heure, serveur muet', Duration.zero, false, true),
        ]) {
      testWidgets('telephone $cas, deux minutes avant le cours : « Rejoindre '
          'la salle » ${bouton ? 'est la' : 'attend l heure de l appareil'}', (
        WidgetTester tester,
      ) async {
        final DateTime debut = _anNour().debut;
        final DateTime serveur = debut.subtract(const Duration(minutes: 2));
        _fenetre(tester, const Size(390, 2400));
        await tester.pumpWidget(
          hote(
            const JourneePage(),
            surcharges: _surcharges(
              horloge: () => serveur.subtract(ecart),
              ecartServeur: lue ? ecart : null,
              enseignant: FauxServiceEnseignant()
                ..groupesRendus = DonneesEnseignantDemo.groupes()
                ..seancesRendues = <SeanceEnseignant>[_anNour()],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(t.enseignant.journee.rejoindreSalle),
          bouton ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('pas de bouton a T-21, le bouton a T-20 pile : le minuteur '
        'vise la bascule, pas la minute suivante', (WidgetTester tester) async {
      // Mes classes. Cours a 17:30 (_anNour), salle ouverte a 17:10. Monte a
      // 17:09:20 : l'ancien battement d'une minute, non aligne, ne voyait 17:10
      // qu'a 17:10:20.
      final DateTime ouverture = _anNour().debut.subtract(
        const Duration(minutes: 20),
      );
      DateTime maintenant = ouverture.subtract(const Duration(minutes: 21));
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hote(
          const JourneePage(),
          surcharges: _surcharges(
            horloge: () => maintenant,
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[_anNour()],
          ),
        ),
      );
      await tester.pumpAndSettle();
      // T-21 : rien.
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsNothing);
      // 17:09:20, la minute suivante : toujours rien.
      maintenant = ouverture.subtract(const Duration(seconds: 40));
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsNothing);
      // 40 s plus tard, T-20 pile : le bouton.
      maintenant = ouverture;
      await tester.pump(const Duration(seconds: 40));
      await tester.pump();
      expect(find.text(t.enseignant.journee.rejoindreSalle), findsOneWidget);
    });

    final List<(String, Size, double, Brightness)>
    vues = <(String, Size, double, Brightness)>[
      ('320 px, texte x1, clair', const Size(320, 2400), 1, Brightness.light),
      ('320 px, texte x2, clair', const Size(320, 2400), 2, Brightness.light),
      ('320 px, texte x2, sombre', const Size(320, 2400), 2, Brightness.dark),
      ('1440 px, texte x1, clair', const Size(1440, 1000), 1, Brightness.light),
      ('1440 px, texte x2, sombre', const Size(1440, 1000), 2, Brightness.dark),
    ];
    final List<(String, DateTime, StatutSeance, String)> moments =
        <(String, DateTime, StatutSeance, String)>[
          (
            'avant l heure',
            DateTime(2026, 9, 28, 16),
            StatutSeance.planifiee,
            t.enseignant.journee.preparerSeance,
          ),
          (
            'pendant le creneau',
            DateTime(2026, 9, 28, 17, 40),
            StatutSeance.enCours,
            t.enseignant.journee.rejoindreSalle,
          ),
          (
            'temps ecoule',
            DateTime(2026, 9, 28, 18, 40),
            StatutSeance.terminee,
            t.pointSeance.ecrire,
          ),
        ];
    for (final (String, Size, double, Brightness) vue in vues) {
      for (final (String, DateTime, StatutSeance, String) moment in moments) {
        testWidgets(
          'le bouton reste centre et dans l ecran, ${moment.$1} : ${vue.$1}',
          (WidgetTester tester) async {
            await carte(
              tester,
              moment.$2,
              statut: moment.$3,
              taille: vue.$2,
              texte: vue.$3,
              theme: vue.$4,
            );
            verifierBoutonCentre(
              tester,
              find.byType(ActionPrincipale).first,
              moment.$4,
            );
            final Object? exception = tester.takeException();
            expect(
              exception,
              isNull,
              reason: exception is FlutterError
                  ? exception.toStringDeep()
                  : '$exception',
            );
          },
        );
      }
    }
  });

  group('ENS-02 : Ma journee', () {
    testWidgets('cours, pause et prieres dans la meme colonne', (
      WidgetTester tester,
    ) async {
      final FauxServiceEnseignant enseignant = FauxServiceEnseignant()
        ..groupesRendus = DonneesEnseignantDemo.groupes()
        ..seancesRendues = <SeanceEnseignant>[
          seanceDeTest(
            debut: DateTime(2026, 9, 28, 9),
            duree: const Duration(hours: 1),
            groupeId: 'g1',
            groupeLibelle: 'An-Nour',
            nbParticipants: 4,
          ),
          seanceDeTest(
            id: 's2',
            debut: DateTime(2026, 9, 28, 10, 30),
            duree: const Duration(hours: 1),
            groupeId: 'g2',
            groupeLibelle: 'Al-Badr',
            nbParticipants: 3,
          ),
        ];
      // La pause de priere que le serveur a placee dans la seance du milieu de
      // matinee : la colonne la lit, elle ne la calcule plus.
      final FauxServicePriere priere = FauxServicePriere()
        ..pauses['s2'] = PausePrevue(
          seanceId: 's2',
          debut: DateTime(2026, 9, 28, 11),
          duree: const Duration(minutes: 10),
          priere: Priere.dhuhr,
        );
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 8),
        enseignant: enseignant,
        priere: priere,
        regles: _reglesAvecPause(30),
      );

      expect(find.text(t.enseignant.journee.maJournee), findsOneWidget);
      expect(
        // Le nom de la Classe seul, comme la carte.
        find.text('Al-Badr'),
        findsWidgets,
      );
      expect(find.text(t.enseignant.journee.lignePause), findsOneWidget);
      expect(find.text(t.priere.pauseDePriere), findsOneWidget);
    });
  });

  group('ENS-02 : A terminer (K-45)', () {
    testWidgets('trois seances au plus, une phrase qui aide, le point', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..aTerminerRendu = <LigneATerminer>[
            _cahier('a', 'Al-Badr', 26),
            _cahier('b', 'An-Nour', 24),
            _cahier('c', 'Al-Fatiha', 23),
            _cahier('d', 'Al-Ikhlas', 22),
          ],
      );
      expect(find.text(t.enseignant.journee.aTerminer), findsOneWidget);
      expect(find.text(t.pointSeance.aTerminerAide), findsOneWidget);
      expect(find.byType(PointRappel), findsOneWidget);
      // Le plus ancien d'abord (Q9) : Al-Badr, le plus recent, attend « Voir tout ».
      expect(
        find.byKey(const ValueKey<String>('a-terminer-point-d')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('a-terminer-point-c')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('a-terminer-point-a')),
        findsNothing,
      );
    });

    testWidgets('la ligne mene au point de la seance', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..aTerminerRendu = <LigneATerminer>[_cahier('a', 'Al-Badr', 26)],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('a-terminer-point-a')),
      );
      await tester.pumpAndSettle();
      expect(find.text('point:a'), findsOneWidget);
    });

    testWidgets('le point pulse quelques secondes, puis reste fixe', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hote(
          const JourneePage(),
          surcharges: _surcharges(
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..aTerminerRendu = <LigneATerminer>[_cahier('a', 'Al-Badr', 26)],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(const ValueKey<String>('point-rappel-halo')), findsOne);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('point-rappel-halo')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey<String>('point-rappel')), findsOne);
    });

    testWidgets('mouvement reduit : le point est fixe d emblee', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        hote(
          const JourneePage(),
          surcharges: _surcharges(
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..aTerminerRendu = <LigneATerminer>[_cahier('a', 'Al-Badr', 26)],
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.byKey(const ValueKey<String>('point-rappel-halo')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey<String>('point-rappel')), findsOne);
    });
  });

  group('ENS-02 : Alertes utiles', () {
    testWidgets('une absence pendant le cours se dit avec un prenom', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 17, 40),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            _anNour(statut: StatutSeance.enCours),
          ],
        presence: FauxServicePresence(
          lignes: <PresenceParticipant>[
            _presence(etat: EtatPresence.presente, prenom: 'Yusuf'),
            _presence(
              etat: EtatPresence.absente,
              profilId: 'e2',
              prenom: 'Maryam',
            ),
          ],
        ),
      );
      expect(find.text(t.enseignant.journee.alertesUtiles), findsOneWidget);
      expect(
        find.text(t.enseignant.journee.pasEncoreRejoint(eleve: 'Maryam')),
        findsOneWidget,
      );
    });

    testWidgets('une seance reportee n attend plus personne', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 18, 5),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            _anNour(statut: StatutSeance.enseignantAbsent),
          ],
        presence: FauxServicePresence(
          lignes: <PresenceParticipant>[
            _presence(
              etat: EtatPresence.absente,
              profilId: 'e2',
              prenom: 'Maryam',
            ),
          ],
        ),
        autres: <Override>[
          _pasEntres(const <EleveEnRetard>[
            EleveEnRetard(eleveId: 'e2', retardSecondes: 2100),
          ]),
        ],
      );
      expect(
        find.text(t.enseignant.journee.pasEncoreRejoint(eleve: 'Maryam')),
        findsNothing,
      );
    });

    // LUMIERE 3 : un eleve pas encore entre, seuil depasse, rendu par
    // `retard_en_direct` : la ligne le nomme, la carte prend la lumiere rouge.
    testWidgets('un eleve pas encore entre : nomme, et lumiere rouge', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 17, 40),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            _anNour(statut: StatutSeance.enCours),
          ],
        presence: FauxServicePresence(
          lignes: <PresenceParticipant>[
            _presence(etat: EtatPresence.presente, prenom: 'Yusuf'),
            _presence(
              etat: EtatPresence.enAttente,
              profilId: 'e2',
              prenom: 'Maryam',
            ),
          ],
        ),
        autres: <Override>[
          _pasEntres(const <EleveEnRetard>[
            EleveEnRetard(eleveId: 'e2', retardSecondes: 420),
          ]),
        ],
      );
      expect(
        find.text(t.enseignant.journee.pasEncoreRejoint(eleve: 'Maryam')),
        findsOneWidget,
      );
      expect(
        find.text(t.enseignant.journee.pasEncoreRejoint(eleve: 'Yusuf')),
        findsNothing,
      );
      expect(
        tester
            .widgetList<HaloLumiere>(find.byType(HaloLumiere))
            .where(
              (HaloLumiere h) =>
                  h.forme == FormeHalo.rectangle &&
                  h.nature == NatureHalo.urgent,
            ),
        hasLength(1),
      );
    });

    // La grande carte le nomme : l'alerte ne repete pas, la lumiere rouge est
    // sur la carte.
    testWidgets('un eleve attendu que la carte nomme : une seule fois', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 17, 40),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            _anNour(statut: StatutSeance.enCours),
          ],
        presence: FauxServicePresence(
          lignes: <PresenceParticipant>[
            _presence(etat: EtatPresence.presente, prenom: 'Yusuf'),
            _presence(
              etat: EtatPresence.enAttente,
              profilId: 'e2',
              prenom: 'Maryam',
            ),
            _presence(
              etat: EtatPresence.absente,
              profilId: 'e3',
              prenom: 'Zayd',
            ),
          ],
        ),
        autres: <Override>[
          _pasEntres(const <EleveEnRetard>[
            EleveEnRetard(eleveId: 'e2', retardSecondes: 420),
          ]),
          rosterSeanceProvider.overrideWith(
            (Ref _, String _) async => const <MembreSeance>[
              MembreSeance(
                studentId: 'e1',
                identifiantImmuable: 'A',
                prenom: 'Yusuf',
              ),
              MembreSeance(
                studentId: 'e2',
                identifiantImmuable: 'B',
                prenom: 'Maryam',
              ),
              MembreSeance(
                studentId: 'e3',
                identifiantImmuable: 'C',
                prenom: 'Zayd',
              ),
            ],
          ),
        ],
      );
      expect(find.text(t.presence.enAttente), findsNWidgets(2));
      for (final String prenom in <String>['Maryam', 'Zayd']) {
        expect(
          find.text(t.enseignant.journee.pasEncoreRejoint(eleve: prenom)),
          findsNothing,
        );
      }
      expect(find.text(t.enseignant.journee.alertesUtiles), findsNothing);
      expect(
        tester
            .widgetList<HaloLumiere>(find.byType(HaloLumiere))
            .where(
              (HaloLumiere h) =>
                  h.forme == FormeHalo.rectangle &&
                  h.nature == NatureHalo.urgent,
            ),
        hasLength(1),
      );
      verifierLumieresEntieres(tester);
    });

    testWidgets('un eleve pas encore entre : lumiere jamais coupee', (
      WidgetTester tester,
    ) async {
      for (final double largeur in <double>[320, 390]) {
        for (final double echelle in <double>[1, 2]) {
          tester.platformDispatcher.textScaleFactorTestValue = echelle;
          await _ouvrir(
            tester,
            taille: Size(largeur, 2400),
            maintenant: DateTime(2026, 9, 28, 17, 40),
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[
                _anNour(statut: StatutSeance.enCours),
              ],
            presence: FauxServicePresence(
              lignes: <PresenceParticipant>[
                _presence(
                  etat: EtatPresence.enAttente,
                  profilId: 'e2',
                  prenom: 'Maryam',
                ),
              ],
            ),
            autres: <Override>[
              _pasEntres(const <EleveEnRetard>[
                EleveEnRetard(eleveId: 'e2', retardSecondes: 420),
              ]),
            ],
          );
          verifierLumieresEntieres(tester);
        }
      }
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    testWidgets('lecture illisible ou liste vide : ni ligne ni lumiere', (
      WidgetTester tester,
    ) async {
      for (final List<EleveEnRetard>? rendu in <List<EleveEnRetard>?>[
        null,
        const <EleveEnRetard>[],
      ]) {
        await _ouvrir(
          tester,
          maintenant: DateTime(2026, 9, 28, 17, 40),
          enseignant: FauxServiceEnseignant()
            ..groupesRendus = DonneesEnseignantDemo.groupes()
            ..seancesRendues = <SeanceEnseignant>[
              _anNour(statut: StatutSeance.enCours),
            ],
          presence: FauxServicePresence(
            lignes: <PresenceParticipant>[
              _presence(
                etat: EtatPresence.enAttente,
                profilId: 'e2',
                prenom: 'Maryam',
              ),
            ],
          ),
          autres: <Override>[_pasEntres(rendu)],
        );
        expect(
          find.text(t.enseignant.journee.pasEncoreRejoint(eleve: 'Maryam')),
          findsNothing,
        );
        expect(
          tester
              .widgetList<HaloLumiere>(find.byType(HaloLumiere))
              .where((HaloLumiere h) => h.forme == FormeHalo.rectangle),
          isEmpty,
        );
      }
    });

    testWidgets('une presence inconnue n est pas une alerte', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 17, 40),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            _anNour(statut: StatutSeance.enCours),
          ],
      );
      expect(find.text(t.enseignant.journee.alertesUtiles), findsNothing);
    });
  });

  group('ENS-02 : une ou deux colonnes', () {
    Future<void> journeeComplete(WidgetTester tester, Size taille) => _ouvrir(
      tester,
      taille: taille,
      enseignant: FauxServiceEnseignant()
        ..groupesRendus = DonneesEnseignantDemo.groupes()
        ..seancesRendues = <SeanceEnseignant>[_anNour()]
        ..aTerminerRendu = <LigneATerminer>[_cahier('a', 'Al-Badr', 26)],
    );

    // Ma journee a droite de la carte, A terminer (rang 4) sous la carte, dans
    // la meme colonne.
    testWidgets('bureau : Ma journee a droite, A terminer sous la carte', (
      WidgetTester tester,
    ) async {
      await journeeComplete(tester, const Size(1440, 1000));
      final Offset carte = tester.getTopLeft(
        find.byKey(const ValueKey<String>('journee-carte-classe')),
      );
      final double xJournee = tester
          .getTopLeft(find.text(t.enseignant.journee.maJournee))
          .dx;
      final Offset cahiers = tester.getTopLeft(
        find.text(t.enseignant.journee.aTerminer),
      );
      expect(xJournee, greaterThan(carte.dx + 300));
      expect(cahiers.dx, lessThan(carte.dx + 300));
      expect(cahiers.dy, greaterThan(carte.dy));
      expect(tester.takeException(), isNull);
    });

    // Sur mobile, la pile (seance, A terminer) passe avant le volet d'appui (Ma
    // journee, Alertes utiles).
    testWidgets('mobile : une colonne, A terminer avant Ma journee', (
      WidgetTester tester,
    ) async {
      await journeeComplete(tester, const Size(390, 2400));
      final double yJournee = tester
          .getTopLeft(find.text(t.enseignant.journee.maJournee))
          .dy;
      final double yCahiers = tester
          .getTopLeft(find.text(t.enseignant.journee.aTerminer))
          .dy;
      expect(yCahiers, lessThan(yJournee));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a 200 % de texte sur mobile, rien ne deborde', (
      WidgetTester tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await journeeComplete(tester, const Size(390, 2400));
      expect(tester.takeException(), isNull);
    });
  });

  group('BENTO-2b/2c : « A terminer » ne coupe aucun mot', () {
    // Les mesures de texte n'ont de sens qu'avec les vraies polices.
    setUpAll(chargerPolicesDuDepot);

    // BENTO-2c (M1 de BENTO-2b-R) : avec 4 cahiers, « Voir tout » s'affiche
    // et ne laissait au titre que ~160 px a 320 x2 (« termi/ner »,
    // « Obligatoi/re »). On mesure tout le bloc (la `Column` de
    // « A terminer », qui existait deja avant le correctif), pas seulement
    // l'en-tete.
    final List<LigneATerminer> quatre = <LigneATerminer>[
      _cahier('a', 'Al-Badr', 26),
      _cahier('b', 'As-Salam', 25),
      _cahier('c', 'Al-Fatiha', 23),
      _cahier('d', 'Al-Ikhlas', 22),
    ];
    for (final int nombre in const <int>[2, 4]) {
      // Les points de fin de seance, et les cahiers d'un cours sans present.
      for (final (double, double, bool) cas in const <(double, double, bool)>[
        (320, 1, false),
        (320, 2, false),
        (390, 2, false),
        (768, 1, false),
        (768, 2, false),
        (320, 1, true),
        (320, 2, true),
        (390, 2, true),
        (768, 2, true),
      ]) {
        for (final TextDirection sens in TextDirection.values) {
          testWidgets('$nombre ${cas.$3 ? 'points' : 'cahiers'}, '
              '${cas.$1.toInt()} px, '
              'texte x${cas.$2.toInt()}, ${sens.name}', (
            WidgetTester tester,
          ) async {
            _fenetre(tester, Size(cas.$1, 3000));
            await tester.pumpWidget(
              _hoteCarte(
                luminosite: Brightness.light,
                echelleTexte: cas.$2,
                direction: sens,
                surcharges: _surcharges(
                  enseignant: FauxServiceEnseignant()
                    ..groupesRendus = DonneesEnseignantDemo.groupes()
                    ..seancesRendues = <SeanceEnseignant>[_anNour()]
                    ..aTerminerRendu = quatre.take(nombre).toList(),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final Finder titre = find.text(t.enseignant.journee.aTerminer);
            expect(titre, findsOneWidget);
            final Finder voirTout = find.byKey(
              const ValueKey<String>('journee-a-terminer-voir-tout'),
            );
            expect(voirTout, nombre > 3 ? findsOneWidget : findsNothing);
            final Finder bloc = find
                .ancestor(of: titre, matching: find.byType(Column))
                .first;
            expect(bloc, findsOneWidget);
            // Le bloc contient bien ce qu'on mesure : titre, pastille,
            // lignes de cahier et, avec 4 cahiers, « Voir tout ».
            expect(
              find.descendant(
                of: bloc,
                matching: find.text(t.enseignant.cahier.obligatoire),
              ),
              findsOneWidget,
            );
            if (nombre > 3) {
              expect(
                find.descendant(of: bloc, matching: voirTout),
                findsOneWidget,
              );
            }
            verifierAucunMotCoupe(tester, bloc);
            // « Voir tout » ne sort pas du bloc et reste une cible entiere.
            if (nombre > 3) {
              final Rect rBloc = tester.getRect(bloc);
              final Rect rLien = tester.getRect(voirTout);
              expect(rLien.left, greaterThanOrEqualTo(rBloc.left - 0.5));
              expect(rLien.right, lessThanOrEqualTo(rBloc.right + 0.5));
            }
          });
        }
      }
    }
  });

  // COM-F-b (QUESTIONS Q2, 02_DEC-10, K-42) : la ligne « Communaute
  // enseignants » a son emplacement dans « Ma journee », toujours rendu ;
  // jamais un cinquieme bloc, jamais dans « Alertes utiles ».
  group('COM-F-b : l emplacement Communaute, quatre blocs au plus', () {
    // L'entree est dans la carte de « Ma journee » ; le bloc est la colonne
    // portant la cle `journee-ma-journee`.
    Finder colonneDe(Finder entree) => find.ancestor(
      of: entree,
      matching: find.byKey(const ValueKey<String>('journee-ma-journee')),
    );

    void verifier(WidgetTester tester) {
      final Finder entree = find.byType(EntreeCommunaute);
      expect(entree, findsOneWidget);
      // La page n'a plus de grille ; ses blocs sont la carte, « Ma journee », «
      // A terminer » et « Alertes utiles » (K-42).
      expect(find.byType(EntreeCommunaute), findsOneWidget);
      // Le plus proche parent est la colonne de « Ma journee ».
      expect(
        find.descendant(
          of: colonneDe(entree),
          matching: find.text(t.enseignant.journee.maJournee),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: colonneDe(entree),
          matching: find.text(t.enseignant.journee.alertesUtiles),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    }

    testWidgets('les quatre blocs rendus : toujours quatre, pas cinq', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        maintenant: DateTime(2026, 9, 28, 17, 40),
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[
            _anNour(statut: StatutSeance.enCours),
          ]
          ..aTerminerRendu = <LigneATerminer>[_cahier('a', 'Al-Badr', 26)],
        presence: FauxServicePresence(
          lignes: <PresenceParticipant>[
            _presence(etat: EtatPresence.absente, prenom: 'Maryam'),
          ],
        ),
      );
      // Les quatre blocs sont bien la, sans quoi « quatre au plus » ne
      // prouverait rien.
      expect(find.text(t.enseignant.journee.aTerminer), findsOneWidget);
      expect(find.text(t.enseignant.journee.alertesUtiles), findsOneWidget);
      expect(find.text(t.enseignant.journee.maJournee), findsOneWidget);
      verifier(tester);
    });

    testWidgets(
      'journee vide : l emplacement reste pose (bloc toujours rendu)',
      (WidgetTester tester) async {
        await _ouvrir(tester);
        expect(find.text(t.enseignant.journee.alertesUtiles), findsNothing);
        verifier(tester);
      },
    );

    testWidgets('R-27, production : Communaute fermee, la ligne n est pas '
        'rendue', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[_anNour()],
      );
      final Finder entree = find.byType(EntreeCommunaute);
      expect(entree, findsOneWidget);
      expect(find.byKey(EntreeCommunaute.cleLien), findsNothing);
      expect(find.text(t.com.socle.lexique.communaute), findsNothing);
      expect(tester.getSize(entree).height, 0);
    });

    testWidgets('remplie par COM-COMU (Communaute ouverte, demonstration) : '
        'l ecart du socle, puis la ligne', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        enseignant: FauxServiceEnseignant()
          ..groupesRendus = DonneesEnseignantDemo.groupes()
          ..seancesRendues = <SeanceEnseignant>[_anNour()],
        autres: surchargesCommunauteDemo(SituationDemoCommunaute.nominal),
      );
      final Finder entree = find.byType(EntreeCommunaute);
      expect(tester.getSize(entree).height, greaterThan(0));
      expect(
        find.descendant(
          of: entree,
          matching: find.byKey(EntreeCommunaute.cleLien),
        ),
        findsOneWidget,
      );
      final EntreeCommunaute widget = tester.widget<EntreeCommunaute>(entree);
      // Le filet de la carte (separateur) precede la ligne.
      expect(widget.ecartAvant, isNotNull);
      expect(
        find.descendant(of: entree, matching: find.byType(FiletCarte)),
        findsOneWidget,
      );
    });
  });

  // EA-HL-DOUBLE-1e : l'echec partiel ne redit pas le reseau sous le
  // bandeau (ni « connexion », ni « reseau », sans exception pour
  // « connexion instable »), dit une cause probable sans l'affirmer, que les
  // seances affichees sont a jour, et EXACTEMENT ce qui a echoue : ce qui
  // reste a terminer seul, les prieres et pauses seules, ou tout (repris de
  // LIB-LOT3-2, revue adverse du 1e).
  group('Echec partiel : exact et sans redire le reseau (EA-HL-DOUBLE-1e)', () {
    for (final (String, bool, bool, String Function()) cas
        in <(String, bool, bool, String Function())>[
          (
            'prieres et pauses',
            true,
            false,
            () => t.enseignant.journee.erreurPartielle,
          ),
          (
            'reste a terminer seul',
            false,
            true,
            () => t.enseignant.journee.erreurPartielleATerminer,
          ),
          (
            'tout',
            true,
            true,
            () => t.enseignant.journee.erreurPartiellePlusieurs,
          ),
        ]) {
      for (final bool horsLigne in <bool>[true, false]) {
        testWidgets('${cas.$1}, ${horsLigne ? 'hors ligne' : 'en ligne'}', (
          WidgetTester tester,
        ) async {
          await _ouvrir(
            tester,
            priere: cas.$2 ? _PriereEnPanne() : null,
            reseau: FauxServiceReseau(horsLigneRendu: horsLigne),
            enseignant:
                (cas.$3 ? _CahiersEnPanne() : FauxServiceEnseignant()
                    ..groupesRendus = DonneesEnseignantDemo.groupes())
                  ..seancesRendues = <SeanceEnseignant>[_anNour()],
          );
          final Finder phrase = find.byKey(
            const ValueKey<String>('journee-erreur-partielle'),
          );
          expect(phrase, findsOneWidget);
          final String texte = tester.widget<Text>(phrase).data!;
          expect(texte, cas.$4());
          // Ce qui n'a pas echoue n'est pas nomme.
          expect(texte.contains('prière'), cas.$2, reason: texte);
          expect(texte.contains('reste à terminer'), cas.$3, reason: texte);
          expect(
            RegExp(
              'connexion|réseau|internet|service',
              caseSensitive: false,
            ).hasMatch(texte),
            isFalse,
            reason: texte,
          );
          expect(motifHorsLigne.hasMatch(texte), isFalse, reason: texte);
          expect(texte, contains('il est possible que la demande'));
          if (horsLigne) {
            expectHorsLigneUneFois();
          } else {
            expect(signauxHorsLigne(), findsNothing);
          }
        });
      }
    }
  });

  // Sautees sans CAPTURE_DIR.
  group('Capture EA-HL-DOUBLE-1e', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String, Size, Brightness, double, TextDirection, bool) cas
        in <(String, Size, Brightness, double, TextDirection, bool)>[
          (
            '390_clair',
            const Size(390, 1400),
            Brightness.light,
            1,
            TextDirection.ltr,
            true,
          ),
          (
            '390_sombre',
            const Size(390, 1400),
            Brightness.dark,
            1,
            TextDirection.ltr,
            true,
          ),
          (
            '320x2_clair',
            const Size(320, 2600),
            Brightness.light,
            2,
            TextDirection.ltr,
            true,
          ),
          (
            '320x2_rtl_clair',
            const Size(320, 2600),
            Brightness.light,
            2,
            TextDirection.rtl,
            true,
          ),
          (
            '1440_clair',
            const Size(1440, 1000),
            Brightness.light,
            1,
            TextDirection.ltr,
            true,
          ),
          (
            '390_en_ligne_clair',
            const Size(390, 1400),
            Brightness.light,
            1,
            TextDirection.ltr,
            false,
          ),
        ]) {
      testWidgets(cas.$1, (WidgetTester tester) async {
        _fenetre(tester, cas.$2);
        await tester.pumpWidget(
          _hoteCarte(
            luminosite: cas.$3,
            echelleTexte: cas.$4,
            direction: cas.$5,
            surcharges: _surcharges(
              priere: _PriereEnPanne(),
              reseau: FauxServiceReseau(horsLigneRendu: cas.$6),
              enseignant: FauxServiceEnseignant()
                ..groupesRendus = DonneesEnseignantDemo.groupes()
                ..seancesRendues = <SeanceEnseignant>[_anNour()],
            ),
          ),
        );
        for (int i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        expect(find.text(t.enseignant.journee.erreurPartielle), findsOneWidget);
        if (cas.$6) {
          expectHorsLigneUneFois();
        }
        verifierAucunMotCoupe(tester, find.byType(MaterialApp));
        debugPrint(
          'PNG ${await capturerVue(tester, 'ea_hl_double1e_journee_partielle_${cas.$1}')}',
        );
      });
    }

    // Les cas « cahiers seuls » et « tout » (revue adverse du 1e), hors
    // ligne sous le bandeau, a 390 et a 320 texte x2 en LTR et RTL.
    for (final (String, bool) panne in <(String, bool)>[
      ('cahiers', false),
      ('tout', true),
    ]) {
      for (final (String, Size, double, TextDirection) cas
          in <(String, Size, double, TextDirection)>[
            ('390_clair', const Size(390, 1400), 1, TextDirection.ltr),
            ('320x2_clair', const Size(320, 2600), 2, TextDirection.ltr),
            ('320x2_rtl_clair', const Size(320, 2600), 2, TextDirection.rtl),
          ]) {
        testWidgets('${panne.$1} ${cas.$1}', (WidgetTester tester) async {
          _fenetre(tester, cas.$2);
          await tester.pumpWidget(
            _hoteCarte(
              luminosite: Brightness.light,
              echelleTexte: cas.$3,
              direction: cas.$4,
              surcharges: _surcharges(
                priere: panne.$2 ? _PriereEnPanne() : null,
                reseau: FauxServiceReseau(horsLigneRendu: true),
                enseignant: _CahiersEnPanne()
                  ..seancesRendues = <SeanceEnseignant>[_anNour()],
              ),
            ),
          );
          for (int i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          expect(
            find.text(
              panne.$2
                  ? t.enseignant.journee.erreurPartiellePlusieurs
                  : t.enseignant.journee.erreurPartielleATerminer,
            ),
            findsOneWidget,
          );
          expectHorsLigneUneFois();
          verifierAucunMotCoupe(tester, find.byType(MaterialApp));
          debugPrint(
            'PNG ${await capturerVue(tester, 'ea_hl_double1e_journee_partielle_${panne.$1}_${cas.$1}')}',
          );
        });
      }
    }
  });

  group('Captures creneaux 30/10 : la Journee', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    testWidgets('(2) jeudi 10:00 : la seance du jeudi, une seule fois', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 1400));
      await tester.pumpWidget(
        hote(
          const JourneePage(),
          surcharges: _surcharges(
            maintenant: DateTime(2026, 10, 29, 10),
            enseignant: FauxServiceEnseignant()
              ..groupesRendus = DonneesEnseignantDemo.groupes()
              ..seancesRendues = <SeanceEnseignant>[
                seanceDeTest(
                  id: 'lundi',
                  debut: DateTime(2026, 11, 2, 18),
                  nbParticipants: 4,
                  groupeId: 'g-creneaux',
                  groupeLibelle: 'Al-Fatiha',
                ),
                seanceDeTest(
                  id: 'jeudi',
                  debut: DateTime(2026, 10, 29, 18),
                  nbParticipants: 4,
                  groupeId: 'g-creneaux',
                  groupeLibelle: 'Al-Fatiha',
                ),
              ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Constat du 30/10 : la meme seance du jeudi parait deux fois, dans
      // « Prochaine seance » et dans « Ma journee » ; le lundi, jamais.
      expect(find.text('Al-Fatiha'), findsOneWidget);
      expect(find.text('Classe Al-Fatiha'), findsOneWidget);
      expect(find.textContaining('18:00'), findsNWidgets(2));
      expect(
        find.textContaining(RegExp(r'8\sh\s00'), findRichText: true),
        findsOneWidget,
      );
      await capturerVue(tester, '2-journee');
    });
  });

  group('LUMIERE-ACCUEILS 3 : les lumieres de l\'Aujourd\'hui', () {
    testWidgets('cahier a remplir : orange autour de « A terminer »', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            maintenant: DateTime(2026, 9, 28, 18, 40),
            enseignant: FauxServiceEnseignant()
              ..seancesRendues = <SeanceEnseignant>[
                _anNour(statut: StatutSeance.terminee),
              ]
              ..parSeanceRendu = <String>{'an-nour'}
              ..aTerminerRendu = <LigneATerminer>[
                LigneATerminer(
                  seanceId: 'an-nour',
                  debut: DateTime(2026, 9, 28, 17, 30),
                  groupeId: 'g-an-nour',
                  classe: 'An-Nour',
                ),
              ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Iterable<HaloLumiere> halos = tester.widgetList<HaloLumiere>(
        find.byType(HaloLumiere),
      );
      expect(
        halos.where((HaloLumiere h) => h.nature == NatureHalo.aPreparer),
        hasLength(1),
      );
    });

    // La carte « A terminer » allumee n'est coupee ni par les bords ni par un
    // parent, a 320 et 390, texte x1 et x2.
    testWidgets('LUMIERE-DOUCE : la lumiere n est jamais coupee', (
      WidgetTester tester,
    ) async {
      for (final double largeur in <double>[320, 390]) {
        for (final double echelle in <double>[1, 2]) {
          _fenetre(tester, Size(largeur, 2400));
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: Size(largeur, 2400),
                textScaler: TextScaler.linear(echelle),
              ),
              child: hoteRoutant(
                depart: Routes.enseignantJournee,
                routes: _routes(),
                surcharges: _surcharges(
                  maintenant: DateTime(2026, 9, 28, 18, 40),
                  enseignant: FauxServiceEnseignant()
                    ..seancesRendues = <SeanceEnseignant>[
                      _anNour(statut: StatutSeance.terminee),
                    ]
                    ..parSeanceRendu = <String>{'an-nour'}
                    ..aTerminerRendu = <LigneATerminer>[
                      LigneATerminer(
                        seanceId: 'an-nour',
                        debut: DateTime(2026, 9, 28, 17, 30),
                        groupeId: 'g-an-nour',
                        classe: 'An-Nour',
                      ),
                    ],
                ),
              ),
            ),
          );
          // Les lectures arrivent, puis la lumiere tourne.
          for (int i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          verifierLumieresEntieres(tester);
          await tester.pumpAndSettle();
          verifierLumieresEntieres(tester);
        }
      }
    });

    testWidgets('rien a signaler : aucune lumiere d\'ecran', (
      WidgetTester tester,
    ) async {
      _fenetre(tester, const Size(390, 2400));
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.enseignantJournee,
          routes: _routes(),
          surcharges: _surcharges(
            maintenant: DateTime(2026, 9, 28, 18, 40),
            enseignant: FauxServiceEnseignant()
              ..seancesRendues = <SeanceEnseignant>[
                _anNour(statut: StatutSeance.terminee),
              ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<HaloLumiere>(find.byType(HaloLumiere))
            .where((HaloLumiere h) => h.forme == FormeHalo.rectangle),
        isEmpty,
      );
    });
  });

  // Captures R3 de T-20 a T-5, fr et ar : le bouton « Rejoindre la salle » de
  // l'enseignant.
  group('SALLE-20-ENSEIGNANT : captures R3', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      // L'arabe se charge a la demande : hors du temps simule du test.
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final String l = '${taille.width.toInt()}x${taille.height.toInt()}';
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String code = langue.languageCode;
        testWidgets('journee $l $code : T-15, « Rejoindre la salle »', (
          WidgetTester tester,
        ) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          fixerVueCapture(tester, taille, 1);
          final DateTime debut = _anNour().debut;
          await tester.pumpWidget(
            hoteCapture(
              const JourneePage(),
              surcharges: _surcharges(
                horloge: () => debut.subtract(const Duration(minutes: 15)),
                enseignant: FauxServiceEnseignant()
                  ..groupesRendus = DonneesEnseignantDemo.groupes()
                  ..seancesRendues = <SeanceEnseignant>[_anNour()],
              ),
            ),
          );
          await tester.pumpAndSettle();
          final Finder rejoindre = find.text(
            t.enseignant.journee.rejoindreSalle,
          );
          expect(rejoindre, findsOneWidget);
          expect(find.text(t.avantSalle.essayerBouton), findsNothing);
          await tester.ensureVisible(rejoindre);
          await tester.pumpAndSettle();
          debugPrint(
            'PNG ${await capturer(tester, 'salle20_journee_${code}_${l}_t15_rejoindre')}',
          );
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}

/// Les horaires de priere ne se lisent pas : l'echec partiel de la Journee.
class _PriereEnPanne extends FauxServicePriere {
  @override
  Future<PausePrevue?> pausePrevue(String seanceId) async =>
      throw StateError('lecture des pauses impossible');
}

/// Les cahiers de transmission en retard ne se lisent pas : l'echec
/// partiel « cahiers » de la Journee.
class _CahiersEnPanne extends FauxServiceEnseignant {
  @override
  Future<PageATerminer> aTerminer({String? curseur}) async =>
      throw StateError('lecture des cahiers en retard impossible');
}

/// La seance d'An-Nour, avec l'etat d'absence que la vue porte.
SeanceEnseignant _anNourAbsence(EtatAbsence? absence) {
  final SeanceEnseignant base = _anNour();
  return SeanceEnseignant(
    id: base.id,
    debut: base.debut,
    fin: base.fin,
    statut: base.statut,
    nbParticipants: base.nbParticipants,
    cahierDepose: base.cahierDepose,
    groupeId: base.groupeId,
    groupeLibelle: base.groupeLibelle,
    absence: absence,
  );
}

/// Une declaration qui ne repond jamais d'un etat (le geste n'est pas touche
/// ici ; sa presence fait seulement paraitre « Signaler mon absence »).
class _DeclarationSansReponse implements DeclarationAbsence {
  const _DeclarationSansReponse();

  @override
  Future<EtatAbsence?> declarer(String seanceId) async => null;
}

/// Sans eleve, ou la recherche ; `null` : le serveur ne le dit pas.
SuiteDeMonAbsence? _suite(bool? sansEleve) => switch (sansEleve) {
  null => null,
  true => SuiteDeMonAbsence.sansEleve,
  false => SuiteDeMonAbsence.recherche,
};

/// Les alertes de la classe sont eteintes : personne ne cherche.
class _LectureSansRecherche implements LectureSuiteAbsence {
  const _LectureSansRecherche();

  @override
  Future<SuiteDeMonAbsence?> suite(String seanceId) async =>
      SuiteDeMonAbsence.depuisSql('sans_recherche');
}

/// Ce que le serveur dit avant le geste (un eleve peut-il entrer ?).
class _LectureSansEleve implements LectureSuiteAbsence {
  const _LectureSansEleve(this._rendu) : _attendue = null;

  const _LectureSansEleve.attendue(Future<bool?> reponse)
    : _rendu = null,
      _attendue = reponse;

  final bool? _rendu;
  final Future<bool?>? _attendue;

  @override
  Future<SuiteDeMonAbsence?> suite(String seanceId) async =>
      _suite(await (_attendue ?? Future<bool?>.value(_rendu)));
}

/// Des lectures successives (une valeur, une erreur ou une attente par
/// lecture), pour « Reessayer ».
class _LectureSuccessive implements LectureSuiteAbsence {
  _LectureSuccessive(this._reponses);

  final List<Object?> _reponses;
  int lectures = 0;

  @override
  Future<SuiteDeMonAbsence?> suite(String seanceId) async {
    final Object? r = _reponses[lectures.clamp(0, _reponses.length - 1)];
    lectures++;
    if (r is Error) throw r;
    if (r is Future<bool?>) return _suite(await r);
    return _suite(r as bool?);
  }
}
