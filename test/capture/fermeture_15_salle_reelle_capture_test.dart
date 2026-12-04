// Captures de recette FERMETURE-15, arbitrage du 04/12 a 04:35 (point 4) :
// la vraie page `/salle` (`SallePage`, faux moteur, controleur de session de
// l'application), au telephone (412) :
//   ile_cinq             l'enseignant a quitte la page de la salle, l'appel
//                        tenu : l'ile de la salle reduite dit « La salle
//                        ferme dans 5 minutes » ;
//   hors_ligne_fin_ens,
//   hors_ligne_fin_eleve le reseau tombe a coupure - 30 s : la salle se
//                        quitte d'elle-meme a la coupure + 5 s, et l'ecran de
//                        fin de chaque role s'affiche sans reseau.
//
// **Captures de test, pas de la vraie application** : faux moteur, horloge
// figee a l'instant de la scene. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/signal_rappel.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/fin_seance_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/barre_seance_en_direct.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart'
    show heureServeurConnueProvider;

import '../support/harnais.dart' show FauxMoteurFermeture, FauxMoteurSalle;
import '../support/salle_chrono.dart';
import 'outil_capture.dart';

class _Cloche implements JoueurCloche {
  @override
  Future<bool> sonner() async => true;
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
final DateTime _coupure = _fin.add(const Duration(minutes: 15));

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

/// Monte la vraie page de la salle a [depart] ; rend le moteur, le routeur
/// et un setter de l'horloge.
Future<(FauxMoteurSalle, GoRouter, void Function(DateTime))> _monter(
  WidgetTester tester,
  String role,
  DateTime depart, {
  FauxMoteurSalle? moteurFourni,
}) async {
  fixerVueCapture(tester, const Size(412, 915), 3);
  DateTime maintenant = depart;
  final FauxMoteurSalle moteur = moteurFourni ?? FauxMoteurSalle();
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
            const ColoredBox(color: Color(0xFFF4F2F7)),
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
    RepaintBoundary(
      key: cadreCapture,
      child: ProviderScope(
        overrides: surcharges,
        child: TranslationProvider(
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            routerConfig: routeur,
            builder: (BuildContext _, Widget? app) =>
                BarreSeanceEnDirect(routeur: routeur, child: app!),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.byType(SallePage), findsOneWidget);
  return (moteur, routeur, (DateTime d) => maintenant = d);
}

void main() {
  group('Capture : FERMETURE-15, la vraie salle', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.en]) {
      testWidgets('fermeture15_ile_cinq_412_${langue.name}', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final (
          _,
          GoRouter routeur,
          void Function(DateTime) regler,
        ) = await _monter(
          tester,
          'teacher',
          _coupure.subtract(const Duration(minutes: 6)),
        );
        // L'enseignant passe sur une autre page, l'appel tenu.
        routeur.go(Routes.eleve);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(SallePage), findsNothing);
        expect(find.byKey(BarreSeanceEnDirect.cleIle), findsOneWidget);
        // Coupure - 5 min : l'avertissement, dans l'ile.
        regler(_coupure.subtract(const Duration(minutes: 5)));
        await tester.pump(const Duration(minutes: 1));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byKey(BarreSeanceEnDirect.cleFin), findsOneWidget);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(tester, 'fermeture15_ile_cinq_412_${langue.name}')}',
        );
        await tester.pumpWidget(const SizedBox());
      });
    }

    for (final (String role, String nom) in <(String, String)>[
      ('teacher', 'ens'),
      ('student', 'eleve'),
    ]) {
      testWidgets('fermeture15_hors_ligne_fin_${nom}_412_fr', (
        WidgetTester tester,
      ) async {
        // Arbitrage du 04/12, 05:20 (c) : le faux moteur sait dire la salle
        // fermee, comme le moteur LiveKit.
        final FauxMoteurFermeture moteur = FauxMoteurFermeture();
        final (_, GoRouter _, void Function(DateTime) regler) = await _monter(
          tester,
          role,
          _coupure.subtract(const Duration(seconds: 30)),
          moteurFourni: moteur,
        );
        moteur.poser(EtatSalle.connecte);
        await tester.pump();
        // Le reseau tombe : le moteur se reconnecte, sans fin.
        moteur.poser(EtatSalle.reconnexion);
        await tester.pump();
        final int departsAvant = moteur.departs;
        regler(_coupure.add(margeCoupureLocale));
        await tester.pump(const Duration(seconds: 30) + margeCoupureLocale);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        // Une seule sortie : la sortie locale ; le « quitter » qui suit est
        // la liberation du micro par le controleur de l'appel apres `echec`.
        expect(moteur.fermeturesLocales, 1);
        expect(moteur.departs, departsAvant + 1);
        expect(find.byKey(CoucheFinSeance.cleCoupure), findsNothing);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturer(tester, 'fermeture15_hors_ligne_fin_${nom}_412_fr')}',
        );
        await tester.pumpWidget(const SizedBox());
      });
    }
  });
}
