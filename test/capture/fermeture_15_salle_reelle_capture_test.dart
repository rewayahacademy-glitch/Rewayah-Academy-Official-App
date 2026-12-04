// Captures de recette FERMETURE-15, arbitrage du 04/12 a 04:35 (point 4) :
// la vraie page `/salle` (`SallePage`, faux moteur, controleur de session de
// l'application), au telephone (412) puis (revue adverse finale du 04/12,
// point 7) a 1280 et 1440, en francais, en anglais et en arabe :
//   ile_cinq             l'enseignant a quitte la page de la salle, l'appel
//                        tenu : l'ile de la salle reduite dit « La salle
//                        ferme dans 5 minutes » ;
//   hors_ligne_fin_ens,
//   hors_ligne_fin_eleve le reseau tombe a coupure - 30 s : la salle se
//                        quitte d'elle-meme a la coupure + 5 s, et l'ecran de
//                        fin de chaque role s'affiche sans reseau ;
//   compte_ens_reel      (revue adverse finale, point 5) la derniere minute
//                        chez l'enseignant, dans la vraie salle a 1280 et
//                        1440 : la carte du compte a rebours ne couvre ni le
//                        contenu de la lecon ni un visage.
//
// **Captures de test, pas de la vraie application** : faux moteur, horloge
// figee a l'instant de la scene. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
import 'package:rewayah_academy/features/salle_seance/resultat_seance.dart';

import '../support/harnais.dart' show FauxMoteurFermeture, FauxMoteurSalle;
import '../support/salle_chrono.dart';
import 'fermeture_15_capture_test.dart' show verifierRienSurLaLecon;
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

const List<(Size, double, String)> _cadres = <(Size, double, String)>[
  (Size(412, 915), 3, '412'),
  (Size(1280, 800), 1, '1280'),
  (Size(1440, 900), 1, '1440'),
];

/// Monte la vraie page de la salle a [depart] ; rend le moteur, le routeur
/// et un setter de l'horloge.
Future<(FauxMoteurSalle, GoRouter, void Function(DateTime))> _monter(
  WidgetTester tester,
  String role,
  DateTime depart, {
  FauxMoteurSalle? moteurFourni,
  Size cadre = const Size(412, 915),
  double densite = 3,
}) async {
  fixerVueCapture(tester, cadre, densite);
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
          child: Builder(
            builder: (BuildContext contexte) => MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: TranslationProvider.of(contexte).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: routeur,
              builder: (BuildContext _, Widget? app) =>
                  BarreSeanceEnDirect(routeur: routeur, child: app!),
            ),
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

    for (final (Size cadre, double densite, String largeur) in _cadres) {
      for (final AppLocale langue in <AppLocale>[
        AppLocale.fr,
        AppLocale.en,
        AppLocale.ar,
      ]) {
        final String nom = 'fermeture15_ile_cinq_${largeur}_${langue.name}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final (
            _,
            GoRouter routeur,
            void Function(DateTime) regler,
          ) = await _monter(
            tester,
            'teacher',
            _coupure.subtract(const Duration(minutes: 6)),
            cadre: cadre,
            densite: densite,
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
          debugPrint('PNG ${await capturer(tester, nom)}');
          await tester.pumpWidget(const SizedBox());
        });
      }

      for (final (String role, String nomRole) in <(String, String)>[
        ('teacher', 'ens'),
        ('student', 'eleve'),
      ]) {
        for (final AppLocale langue in <AppLocale>[
          AppLocale.fr,
          AppLocale.ar,
        ]) {
          final String nom =
              'fermeture15_hors_ligne_fin_${nomRole}_${largeur}_${langue.name}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            // Arbitrage du 04/12, 05:20 (c) : le faux moteur sait dire la
            // salle fermee, comme le moteur LiveKit.
            final FauxMoteurFermeture moteur = FauxMoteurFermeture();
            final (
              _,
              GoRouter _,
              void Function(DateTime) regler,
            ) = await _monter(
              tester,
              role,
              _coupure.subtract(const Duration(seconds: 30)),
              moteurFourni: moteur,
              cadre: cadre,
              densite: densite,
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
            // Une seule sortie : la sortie locale ; le « quitter » qui suit
            // est la liberation du micro par le controleur de l'appel apres
            // `echec`.
            expect(moteur.fermeturesLocales, 1);
            expect(moteur.departs, departsAvant + 1);
            expect(find.byKey(CoucheFinSeance.cleCoupure), findsNothing);
            if (role == 'student') {
              // Revue adverse finale (6) : a la coupure, aucune heure n'est
              // dite (jamais celle de la coupure a la place de la fin).
              expect(find.byType(ResultatSeance), findsOneWidget);
              expect(find.textContaining(':15'), findsNothing);
            }
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturer(tester, nom)}');
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }

    // Revue adverse finale (5) : la vraie salle de l'enseignant, sur
    // ordinateur, la derniere minute.
    for (final (Size cadre, double densite, String largeur) in _cadres.skip(
      1,
    )) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom =
            'fermeture15_compte_ens_reel_${largeur}_${langue.name}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          final (
            FauxMoteurSalle moteur,
            GoRouter _,
            void Function(DateTime) regler,
          ) = await _monter(
            tester,
            'teacher',
            _coupure.subtract(const Duration(minutes: 2)),
            cadre: cadre,
            densite: densite,
          );
          moteur.poser(EtatSalle.connecte);
          await tester.pump();
          regler(_coupure.subtract(const Duration(seconds: 42)));
          await tester.pump(const Duration(minutes: 1, seconds: 18));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.byKey(CoucheFinSeance.cleCompteFort), findsOneWidget);
          expect(tester.takeException(), isNull);
          debugPrint('PNG ${await capturer(tester, nom)}');
          verifierRienSurLaLecon(
            tester,
            find.byKey(CoucheFinSeance.cleCompteFort),
          );
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });
}
