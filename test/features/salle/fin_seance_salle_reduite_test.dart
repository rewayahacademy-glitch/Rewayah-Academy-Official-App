// FERMETURE-15, revue finale du 04/12 (point 1) : la fin de la seance vit
// avec l'appel. La vraie page `/salle` (`SallePage`, faux moteur, controleur
// de session de l'application) qu'on quitte deux minutes avant la fin, l'appel
// tenu (salle reduite, l'ile « Seance toujours en direct » au-dessus de la
// page) : la cloche sonne a la fin prevue, l'ile dit le compte a rebours, et
// la salle se quitte d'elle-meme a la coupure + 5 s.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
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
import '../../support/harnais.dart' show FauxMoteurSalle;
import '../../support/salle_chrono.dart';

class _Cloche implements JoueurCloche {
  int sonneries = 0;

  @override
  Future<bool> sonner() async {
    sonneries++;
    return true;
  }
}

class _Gestes implements PortGestesSalle {
  @override
  Future<void> appliquer(
    String seanceId,
    String eleveId,
    GesteSalle geste,
  ) async {}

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
