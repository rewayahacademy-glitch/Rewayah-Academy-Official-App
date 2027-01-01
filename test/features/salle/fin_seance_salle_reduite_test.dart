// La vraie page `/salle` (`SallePage`, faux moteur, controleur de session de
// l'application) qu'on quitte deux minutes avant la fin, l'appel tenu (salle
// reduite, l'ile « Seance toujours en direct » au-dessus de la page) : la
// cloche sonne a la fin prevue, l'ile dit le compte a rebours, et la salle se
// quitte d'elle-meme a la coupure + 5 s.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/signal_rappel.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/barre_seance_en_direct.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show ChronoSalle, heureServeurConnueProvider;

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart'
    show FauxMoteurFermeture, FauxMoteurSalle, FauxServicePresence;
import '../../support/salle_chrono.dart';

class _Cloche implements JoueurCloche {
  _Cloche({this.refus = 0});

  /// Le nombre de premiers sons refuses par l'appareil.
  int refus;
  int sonneries = 0;

  @override
  Future<bool> sonner() async {
    sonneries++;
    if (refus > 0) {
      refus--;
      return false;
    }
    return true;
  }
}

/// Monte la vraie page `/salle` pour [role] a l'heure lue par [horloge],
/// puis la quitte en gardant l'appel (salle reduite).
Future<FauxMoteurSalle> _reduire(
  WidgetTester tester, {
  required String role,
  required DateTime Function() horloge,
  required _Cloche cloche,
  // La couche des avis de l'application, et la presence des eleves.
  bool avis = false,
  bool venu = true,
  String? sur,
}) async {
  fixerVueCapture(tester, const Size(390, 844), avis ? 1 : 2);
  final FauxMoteurSalle moteur = avis
      ? FauxMoteurFermeture()
      : FauxMoteurSalle();
  final GoRouter routeur = GoRouter(
    initialLocation: Routes.salle,
    routes: <RouteBase>[
      GoRoute(
        path: Routes.salle,
        builder: (BuildContext _, GoRouterState _) =>
            const SallePage(seanceId: 's1'),
      ),
      GoRoute(
        path: Routes.eleve,
        builder: (BuildContext _, GoRouterState _) => const SizedBox.expand(),
      ),
      GoRoute(
        path: Routes.pointSeancePour(':id'),
        builder: (BuildContext _, GoRouterState etat) =>
            Scaffold(body: Text('cahier de ${etat.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: surchargesSalleChrono(
        role,
        moteur,
        moderer: role == 'teacher',
        acces: _acces(role),
        // Heure fixe du debut du chrono : sans elle, le debut suivait l'heure
        // reelle de la machine (moins 52 min) et tombait a « :42 » une minute
        // par heure, ce que les tests du compte a rebours interdisent de lire.
        maintenant: DateTime.utc(2026, 12, 18, 6),
        horloge: horloge,
        autres: <Override>[
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
          signalRappelProvider.overrideWithValue(() {}),
          signalChronoProvider.overrideWithValue(() {}),
          portGestesSalleProvider.overrideWithValue(_Gestes()),
          heureServeurConnueProvider.overrideWithValue(true),
          joueurClocheProvider.overrideWithValue(cloche),
          memoireClochesProvider.overrideWithValue(
            MemoireClochesAppareil(
              lire: (String _) => null,
              ecrire: (String _, String _) {},
            ),
          ),
        ],
      ),
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          routerConfig: routeur,
          builder: (BuildContext _, Widget? app) {
            final Widget page = BarreSeanceEnDirect(
              routeur: routeur,
              child: app!,
            );
            return avis
                ? Overlay.wrap(
                    child: CoucheAvis(
                      avis: const <Widget>[BandeauAvisEphemere()],
                      child: page,
                    ),
                  )
                : page;
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  routeur.go(sur ?? Routes.eleve);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  expect(find.byType(SallePage), findsNothing);
  expect(find.byKey(BarreSeanceEnDirect.cleIle), findsOneWidget);
  if (!venu) {
    (ProviderScope.containerOf(
          tester.element(find.byType(BarreSeanceEnDirect)),
        ).read(servicePresenceProvider) as FauxServicePresence).lignes =
        const <PresenceParticipant>[];
  }
  return moteur;
}

/// Tous les libelles et valeurs semantiques sous [noeud].
List<String> _lu(SemanticsNode noeud) {
  final List<String> lus = <String>[
    if (noeud.label.isNotEmpty) noeud.label,
    if (noeud.value.isNotEmpty) noeud.value,
  ];
  noeud.visitChildren((SemanticsNode n) {
    lus.addAll(_lu(n));
    return true;
  });
  return lus;
}

/// Le noeud semantique de la region vivante de l'ile.
SemanticsNode _regionIle(WidgetTester tester) {
  SemanticsNode noeud = tester.getSemantics(
    find.byKey(BarreSeanceEnDirect.cleIle),
  );
  while (!noeud.getSemanticsData().flagsCollection.isLiveRegion) {
    noeud = noeud.parent!;
  }
  return noeud;
}

class _Gestes implements PortGestesSalle {
  @override
  Future<bool> appliquer(
    String seanceId,
    String eleveId,
    GesteSalle geste,
  ) async => true;

  @override
  Future<IssueRecitation> faireReciter(String seanceId, String eleveId) async =>
      IssueRecitation.ouverte;

  @override
  Future<void> terminerRecitation(String seanceId, {String? eleveId}) async {}

  @override
  Future<void> readmettre(String seanceId, String eleveId) async {}

  @override
  Future<List<EleveSorti>> sortis(String seanceId) async =>
      const <EleveSorti>[];
}

final DateTime _fin = DateTime.utc(2026, 12, 3, 18);
final DateTime _coupure = _fin.add(const Duration(minutes: 3));

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
    peutModerer: role == 'teacher',
  ),
  expireLe: _coupure,
  finPrevueUtc: _fin,
  coupureUtc: _coupure,
);

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final String role in <String>['student', 'teacher']) {
    testWidgets('$role : page de la salle quittee a fin - 2 min, appel tenu : '
        'la cloche sonne a la fin, l\'ile dit le compte a rebours, la salle '
        'se quitte a la coupure + 5 s', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(390, 844), 2);
      DateTime maintenant = _fin.subtract(const Duration(minutes: 2));
      final FauxMoteurSalle moteur = FauxMoteurSalle();
      final _Cloche cloche = _Cloche();
      final GoRouter routeur = GoRouter(
        initialLocation: Routes.salle,
        routes: <RouteBase>[
          GoRoute(
            path: Routes.salle,
            builder: (BuildContext _, GoRouterState _) =>
                const SallePage(seanceId: 's1'),
          ),
          GoRoute(
            path: Routes.eleve,
            builder: (BuildContext _, GoRouterState _) =>
                const SizedBox.expand(),
          ),
        ],
      );
      addTearDown(routeur.dispose);
      final List<Override> surcharges = surchargesSalleChrono(
        role,
        moteur,
        moderer: role == 'teacher',
        acces: _acces(role),
        horloge: () => maintenant,
        autres: <Override>[
          signalRappelProvider.overrideWithValue(() {}),
          signalChronoProvider.overrideWithValue(() {}),
          portGestesSalleProvider.overrideWithValue(_Gestes()),
          heureServeurConnueProvider.overrideWithValue(true),
          joueurClocheProvider.overrideWithValue(cloche),
          memoireClochesProvider.overrideWithValue(
            MemoireClochesAppareil(
              lire: (String _) => null,
              ecrire: (String _, String _) {},
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: surcharges,
          child: TranslationProvider(
            child: MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              routerConfig: routeur,
              builder: (BuildContext _, Widget? app) =>
                  BarreSeanceEnDirect(routeur: routeur, child: app!),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SallePage), findsOneWidget);
      expect(cloche.sonneries, 0);

      // L'enseignant passe sur une autre page, l'eleve revient en arriere :
      // l'appel continue, la page de la salle est demontee.
      routeur.go(Routes.eleve);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SallePage), findsNothing);
      expect(find.byKey(BarreSeanceEnDirect.cleIle), findsOneWidget);
      final int departsAvant = moteur.departs;

      // La fin prevue : la cloche sonne, sans la page.
      maintenant = _fin;
      await tester.pump(const Duration(minutes: 2));
      await tester.pump();
      expect(cloche.sonneries, 1);

      // La derniere minute : l'ile dit le compte a rebours, a sa place.
      maintenant = _coupure.subtract(const Duration(seconds: 42));
      await tester.pump(const Duration(minutes: 2, seconds: 18));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(BarreSeanceEnDirect.cleFin), findsOneWidget);
      expect(
        find.text(
          LibellesGroupe.insecable(t.salle.finSeance.compteTitre(n: 42)),
        ),
        findsOneWidget,
      );
      expect(moteur.departs, departsAvant);

      // La coupure + 5 s, l'heure du serveur connue : la salle se quitte.
      maintenant = _coupure.add(margeCoupureLocale);
      await tester.pump(const Duration(seconds: 47));
      await tester.pump();
      expect(moteur.departs, departsAvant + 1);
      expect(cloche.sonneries, 1);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (String role, bool venu) in const <(String, bool)>[
    ('teacher', true),
    ('teacher', false),
    ('student', true),
  ]) {
    testWidgets('CAHIER-FIABLE, $role${venu ? '' : ', personne n est venu'} : '
        'le cours finit pendant qu il est sur une autre page', (
      WidgetTester tester,
    ) async {
      DateTime maintenant = _coupure.subtract(const Duration(seconds: 3));
      await _reduire(
        tester,
        role: role,
        horloge: () => maintenant,
        cloche: _Cloche(),
        avis: true,
        venu: venu,
      );
      expect(find.text(t.pointSeance.finAilleurs), findsNothing);
      maintenant = _coupure.add(margeCoupureLocale);
      await tester.pump(const Duration(seconds: 8));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      // On ne l'arrache pas a sa page.
      expect(find.textContaining('cahier de'), findsNothing);
      final Finder avis = find.text(t.pointSeance.finAilleurs);
      if (role == 'student' || !venu) {
        expect(avis, findsNothing);
        await tester.pumpWidget(const SizedBox());
        return;
      }
      expect(avis, findsOneWidget);
      if (dossierCapture != null) {
        await capturerVue(tester, 'fin-ailleurs-390');
      }
      // Un avis court passe devant, puis il revient ; le temps ne l'emporte
      // pas.
      ProviderScope.containerOf(tester.element(find.byType(CoucheAvis)))
          .read(avisEphemereProvider.notifier)
          .dire('Un message');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(avis, findsNothing);
      await tester.pump(AppMouvement.retourLocalMaintien);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(minutes: 10));
      expect(avis, findsOneWidget);
      await tester.tap(find.byKey(BandeauAvisEphemere.cleAnnuler));
      await tester.pumpAndSettle();
      expect(find.text('cahier de s1'), findsOneWidget);
      expect(avis, findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('le point est deja ouvert quand le cours finit : aucun avis ne '
      'couvre la page qu il propose d ouvrir', (WidgetTester tester) async {
    DateTime maintenant = _coupure.subtract(const Duration(seconds: 3));
    await _reduire(
      tester,
      role: 'teacher',
      horloge: () => maintenant,
      cloche: _Cloche(),
      avis: true,
      sur: Routes.pointSeancePour('s1'),
    );
    maintenant = _coupure.add(margeCoupureLocale);
    await tester.pump(const Duration(seconds: 8));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('cahier de s1'), findsOneWidget);
    expect(find.text(t.pointSeance.finAilleurs), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('second passage (2) : salle reduite, le compte a rebours se dit '
      'une fois (libelle fixe), les secondes ne sont pas relues', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantique = tester.ensureSemantics();
    DateTime maintenant = _coupure.subtract(const Duration(seconds: 50));
    await _reduire(
      tester,
      role: 'student',
      horloge: () => maintenant,
      cloche: _Cloche(),
    );
    maintenant = _coupure.subtract(const Duration(seconds: 42));
    await tester.pump(const Duration(seconds: 8));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(BarreSeanceEnDirect.cleFin), findsOneWidget);
    expect(
      find.bySemanticsLabel(t.salle.finSeance.compteSemantique),
      findsOneWidget,
    );
    final List<String> avant = _lu(_regionIle(tester));
    expect(avant, contains(t.salle.finSeance.compteSemantique));
    expect(avant.where((String l) => l.contains('42')), isEmpty);
    // Une seconde plus tard : le texte a l'ecran change, ce que lit la
    // region vivante non.
    maintenant = maintenant.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(
      find.text(LibellesGroupe.insecable(t.salle.finSeance.compteTitre(n: 41))),
      findsOneWidget,
    );
    expect(_lu(_regionIle(tester)), avant);
    semantique.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('second passage (6) : repliee par la personne pendant le compte '
      'a rebours, l\'ile reste repliee chaque seconde ; elle se deplie au '
      'changement suivant (la coupure)', (WidgetTester tester) async {
    DateTime maintenant = _coupure.subtract(const Duration(seconds: 50));
    await _reduire(
      tester,
      role: 'student',
      horloge: () => maintenant,
      cloche: _Cloche(),
    );
    maintenant = _coupure.subtract(const Duration(seconds: 42));
    await tester.pump(const Duration(seconds: 8));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(BarreSeanceEnDirect.cleDetail), findsOneWidget);
    await tester.tap(find.byKey(BarreSeanceEnDirect.cleChevron));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(BarreSeanceEnDirect.cleDetail), findsNothing);
    for (int i = 0; i < 5; i++) {
      maintenant = maintenant.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(BarreSeanceEnDirect.cleDetail), findsNothing);
    // La coupure : un autre affichage, l'ile se deplie pour le dire.
    maintenant = _coupure.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 38));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(BarreSeanceEnDirect.cleDetail), findsOneWidget);
    expect(find.text(t.salle.finSeance.coupureTitre), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'second passage (7) : salle reduite, le son de la cloche refuse : '
    '« Entendre la cloche » la joue',
    (WidgetTester tester) async {
      DateTime maintenant = _fin.subtract(const Duration(seconds: 20));
      final _Cloche cloche = _Cloche(refus: 1);
      await _reduire(
        tester,
        role: 'student',
        horloge: () => maintenant,
        cloche: cloche,
      );
      maintenant = _fin;
      await tester.pump(const Duration(seconds: 19));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(cloche.sonneries, 1);
      expect(find.text(t.salle.finSeance.finieTitre), findsOneWidget);
      expect(find.byKey(BarreSeanceEnDirect.cleEntendreCloche), findsOneWidget);
      await tester.tap(find.byKey(BarreSeanceEnDirect.cleEntendreCloche));
      await tester.pump();
      await tester.pump();
      expect(cloche.sonneries, 2);
      expect(find.byKey(BarreSeanceEnDirect.cleEntendreCloche), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('revue adverse finale (3) : salle reduite, le depassement servi '
      '(3 min) differe du repli de la Classe : le chrono de l\'ile s\'arrete '
      'a coupure_a', (WidgetTester tester) async {
    fixerVueCapture(tester, const Size(390, 844), 2);
    final DateTime maintenant = _fin.subtract(const Duration(minutes: 2));
    final FauxMoteurSalle moteur = FauxMoteurSalle();
    final GoRouter routeur = GoRouter(
      initialLocation: Routes.salle,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.salle,
          builder: (BuildContext _, GoRouterState _) =>
              const SallePage(seanceId: 's1'),
        ),
        GoRoute(
          path: Routes.eleve,
          builder: (BuildContext _, GoRouterState _) => const SizedBox.expand(),
        ),
      ],
    );
    addTearDown(routeur.dispose);
    // Le repli lu (bornes de la Classe) : fin a maintenant + 38 min, sans
    // depassement ; le serveur a servi fin 18 h 00 et coupure 18 h 03.
    final List<Override> surcharges = surchargesSalleChrono(
      'teacher',
      moteur,
      moderer: true,
      maintenant: maintenant,
      acces: _acces('teacher'),
      horloge: () => maintenant,
      autres: <Override>[
        signalRappelProvider.overrideWithValue(() {}),
        signalChronoProvider.overrideWithValue(() {}),
        portGestesSalleProvider.overrideWithValue(_Gestes()),
        heureServeurConnueProvider.overrideWithValue(true),
        joueurClocheProvider.overrideWithValue(_Cloche()),
        memoireClochesProvider.overrideWithValue(
          MemoireClochesAppareil(
            lire: (String _) => null,
            ecrire: (String _, String _) {},
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: surcharges,
        child: TranslationProvider(
          child: MaterialApp.router(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            routerConfig: routeur,
            builder: (BuildContext _, Widget? app) =>
                BarreSeanceEnDirect(routeur: routeur, child: app!),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    routeur.go(Routes.eleve);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SallePage), findsNothing);
    final ChronoSalle chrono = tester.widget<ChronoSalle>(
      find.byKey(BarreSeanceEnDirect.cleChrono),
    );
    expect(chrono.bornes.finPrevueUtc, _fin);
    expect(chrono.bornes.finDepassementUtc, _coupure);
    await tester.pumpWidget(const SizedBox());
  });
}
