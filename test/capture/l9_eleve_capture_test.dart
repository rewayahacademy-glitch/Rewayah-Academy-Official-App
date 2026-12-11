// L9 (maquettes, espace de l'eleve), captures R3 avant / apres, sur le vrai
// routeur ou sur l'ecran isole. Saute sans CAPTURE_DIR (voir
// `test/capture/LISEZ-MOI.md`).
//
// Quatre ecrans : `choix` (qui apprend aujourd'hui), `pin` (le code),
// `guide` (l'Accueil de l'enfant en Interface guidee), `adulte` (l'Accueil de
// l'adulte en affichage standard). Quatre tailles, clair et sombre.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/accessibilite/port_accueil_accessibilite.dart';
import 'package:rewayah_academy/core/appairage/lecteur_qr.dart';
import 'package:rewayah_academy/core/appairage/profils_locaux.dart';
import 'package:rewayah_academy/core/cache/secure/stockage_securise.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/eleve_connexion/eleve_connexion_page.dart';
import 'package:rewayah_academy/features/eleve_connexion/saisie_code_page.dart';

import '../router/support_routeur.dart' show sessionActive, surchargesRouteur;
import '../support/demo/accessibilite_demo.dart';
import '../support/demo/classe_demo.dart';
import '../support/demo/demo_adulte_page.dart';
import '../support/harnais.dart'
    show FausseSourceSession, FauxServiceReseau, FauxStockageSecurise;
import 'outil_capture.dart';

class _Profils implements ProfilsLocaux {
  @override
  Future<List<ProfilLocal>> lister() async => const <ProfilLocal>[
    ProfilLocal(id: 'p1', prenom: 'Mariam', identifiantImmuable: 'i1'),
    ProfilLocal(id: 'p2', prenom: 'Yusuf', identifiantImmuable: 'i2'),
    ProfilLocal(id: 'p3', prenom: 'Aïcha', identifiantImmuable: 'i3'),
  ];

  @override
  Future<void> enregistrer(ProfilLocal profil) async {}

  @override
  Future<void> oublier(String profilId) async {}
}

const List<(String, Size)> _tailles = <(String, Size)>[
  ('390', Size(390, 844)),
  ('768', Size(768, 1024)),
  ('1280', Size(1280, 800)),
  ('1440', Size(1440, 900)),
];

Widget _hote(GoRouter routeur, ThemeMode theme, InterfaceMode mode) =>
    TranslationProvider(
      child: RepaintBoundary(
        key: cadreCapture,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(mode, Brightness.light),
          darkTheme: AppTheme.pour(mode, Brightness.dark),
          themeMode: theme,
          routerConfig: routeur,
          locale: AppLocale.fr.flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    );

void main() {
  group('Capture : L9 espace de l eleve', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (String nom, Size taille) in _tailles) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String th = theme == ThemeMode.light ? 'clair' : 'sombre';

        testWidgets('choix $nom $th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          final GoRouter routeur = GoRouter(
            initialLocation: Routes.connexionEleve,
            routes: <RouteBase>[
              GoRoute(
                path: Routes.connexionEleve,
                builder: (BuildContext _, GoRouterState _) =>
                    const EleveConnexionPage(),
              ),
              GoRoute(
                path: Routes.connexionEleveCode,
                builder: (BuildContext _, GoRouterState _) =>
                    const SaisieCodePage(),
              ),
            ],
          );
          addTearDown(routeur.dispose);
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                profilsLocauxProvider.overrideWithValue(_Profils()),
                stockageSecuriseProvider.overrideWithValue(
                  FauxStockageSecurise(),
                ),
                serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
                lecteurQrDisponibleProvider.overrideWithValue(true),
              ],
              child: _hote(routeur, theme, InterfaceMode.enfant),
            ),
          );
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'choix-$nom-$th')}');
        });

        testWidgets('pin $nom $th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          final GoRouter routeur = GoRouter(
            initialLocation: Routes.connexionEleve,
            routes: <RouteBase>[
              GoRoute(
                path: Routes.connexionEleve,
                builder: (BuildContext _, GoRouterState _) =>
                    const EleveConnexionPage(),
              ),
              GoRoute(
                path: Routes.connexionEleveCode,
                builder: (BuildContext _, GoRouterState _) =>
                    const SaisieCodePage(),
              ),
            ],
          );
          addTearDown(routeur.dispose);
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                profilsLocauxProvider.overrideWithValue(_Profils()),
                stockageSecuriseProvider.overrideWithValue(
                  FauxStockageSecurise(),
                ),
                serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
                lecteurQrDisponibleProvider.overrideWithValue(true),
              ],
              child: _hote(routeur, theme, InterfaceMode.enfant),
            ),
          );
          await stabiliser(tester);
          await tester.tap(find.text('Mariam'));
          await stabiliser(tester);
          await tester.tap(find.text('1').first);
          await tester.tap(find.text('2').first);
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'pin-$nom-$th')}');
        });

        testWidgets('guide $nom $th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          late GoRouter routeur;
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                ...surchargesRouteur(
                  FausseSourceSession(
                    sessionActive(AppRole.student, mode: InterfaceMode.enfant),
                  ),
                ),
                portAccueilAccessibiliteProvider.overrideWithValue(
                  const PortAccueilAccessibiliteDemo(
                    eleve: EleveDemoAccessibilite.mariam,
                  ),
                ),
              ],
              child: Consumer(
                builder: (BuildContext _, WidgetRef ref, Widget? _) {
                  routeur = ref.read(routeurProvider);
                  return _hote(routeur, theme, InterfaceMode.enfant);
                },
              ),
            ),
          );
          await stabiliser(tester);
          routeur.go(Routes.eleve);
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'guide-$nom-$th')}');
        });

        testWidgets('adulte $nom $th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          final GoRouter routeur = GoRouter(
            initialLocation: adresseDemoAdulte(
              EcranDemoAdulte.accueil,
              seance: EtatDemoClasse.fenetreOuverte,
            ),
            routes: routesDemoAdulte('dev'),
          );
          addTearDown(routeur.dispose);
          await tester.pumpWidget(
            ProviderScope(
              child: _hote(routeur, theme, InterfaceMode.standard),
            ),
          );
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'adulte-$nom-$th')}');
        });
      }
    }
  });
}
