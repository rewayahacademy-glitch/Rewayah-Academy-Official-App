// Captures de COHERENCE-VISUELLE (directeur, 11/12/2026) : barre de la
// famille et de l'enseignant, choix du profil, selecteur de l'accueil
// famille, fiche enfant, page Classes de l'enseignant ; 390 et 1280, clair et
// sombre, vraies polices. Donnees de demonstration uniquement (foyer fictif
// A, profils « Amina », « Bilal », « Yacine », classes de demonstration de
// l'enseignant) : aucun nom reel, aucun appel au serveur.
//
// Le meme fichier se lance sur la base (avant) et sur la branche (apres) ;
// le groupe « variantes » (teinte de la barre a choisir par le directeur) ne
// se lance que sur la branche.
//
// Saute sans CAPTURE_DIR (test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/lecteur_qr.dart';
import 'package:rewayah_academy/core/appairage/profils_locaux.dart';
import 'package:rewayah_academy/core/cache/secure/stockage_securise.dart';
import 'package:rewayah_academy/core/capacites/port_accents_profils.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/accent_profil.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/eleve_connexion/eleve_connexion_page.dart';

import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/demo/demo_enseignant_page.dart';
import '../support/demo/enseignant_demo.dart' show EcranDemoEnseignant;
import '../support/harnais.dart';
import 'outil_capture.dart';

/// Les couleurs choisies par le tuteur, en demonstration.
final List<Override> _accents = <Override>[
  portAccentsProfilsProvider.overrideWithValue(
    AccentsProfilsEnMemoire(<String, AccentProfil>{
      'p1': AccentProfil.rose,
      'p2': AccentProfil.ciel,
      'foyer-a-eleve-1': AccentProfil.menthe,
      'foyer-a-eleve-2': AccentProfil.peche,
    }),
  ),
];

class _Profils implements ProfilsLocaux {
  @override
  Future<List<ProfilLocal>> lister() async => const <ProfilLocal>[
    ProfilLocal(id: 'p1', prenom: 'Amina', identifiantImmuable: 'i1'),
    ProfilLocal(id: 'p2', prenom: 'Bilal', identifiantImmuable: 'i2'),
    ProfilLocal(id: 'p3', prenom: 'Yacine', identifiantImmuable: 'i3'),
  ];

  @override
  Future<void> enregistrer(ProfilLocal profil) async {}

  @override
  Future<void> oublier(String profilId) async {}
}

/// Le theme, avec, pour une variante, une autre teinte de barre.
ThemeData _theme(Brightness lum, {bool inverse = false}) {
  final ThemeData base = AppTheme.pour(InterfaceMode.standard, lum);
  if (!inverse) return base;
  final AppPalette p = base.extension<AppPalette>()!;
  return base.copyWith(
    extensions: base.extensions.values
        .where((Object e) => e is! AppPalette)
        .followedBy(<AppPalette>[
          p.copyWith(surfaceActionDouce: p.surfaceInverse),
        ]),
  );
}

Widget _cadre({
  required List<Override> surcharges,
  required Brightness lum,
  Widget? accueil,
  GoRouter? routeur,
  GoRouter Function(WidgetRef ref)? routeurDe,
  bool inverse = false,
}) => ProviderScope(
  overrides: surcharges,
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Consumer(
        builder: (BuildContext context, WidgetRef ref, Widget? _) {
          final ThemeData theme = _theme(lum, inverse: inverse);
          final GoRouter? r = routeur ?? routeurDe?.call(ref);
          if (r != null) {
            return MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: theme,
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: r,
            );
          }
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            locale: TranslationProvider.of(context).flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: accueil,
          );
        },
      ),
    ),
  ),
);

Widget _barre(
  AppRole role,
  Brightness lum, {
  bool inverse = false,
  EtatHaloCompte? halo,
}) {
  final List<Destination> d = destinationsPour(
    role: role,
    mode: InterfaceMode.standard,
  );
  return _cadre(
    surcharges: <Override>[sansPersonneConnectee()],
    lum: lum,
    inverse: inverse,
    accueil: NavShell(
      destinations: d,
      indexActif: 0,
      halo: halo,
      onAller: (_) {},
      child: PageShell(titre: d.first.libelle, child: const SizedBox()),
    ),
  );
}

Future<void> _tuteur(WidgetTester tester, String chemin, Brightness lum) async {
  late GoRouter routeur;
  final FauxServiceAppairage appairage = FauxServiceAppairage()
    ..elevesRendus = FoyersFictifs.foyerA;
  await tester.pumpWidget(
    _cadre(
      surcharges: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: appairage,
        ),
        ..._accents,
      ],
      lum: lum,
      routeurDe: (WidgetRef ref) => routeur = ref.read(routeurProvider),
    ),
  );
  await stabiliser(tester);
  routeur.go(chemin);
  await stabiliser(tester);
}

const List<(Size, double, String)> _tailles = <(Size, double, String)>[
  (Size(390, 844), 2, '390'),
  (Size(1280, 800), 1, '1280'),
];

void main() {
  group('Captures COHERENCE-VISUELLE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final Brightness lum in Brightness.values) {
      final String th = lum == Brightness.light ? 'clair' : 'sombre';
      for (final (Size taille, double densite, String l) in _tailles) {
        testWidgets('barre_famille_${l}_$th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(_barre(AppRole.guardian, lum));
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'barre_famille_${l}_$th')}');
        });
        testWidgets('barre_enseignant_${l}_$th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(_barre(AppRole.teacher, lum));
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'barre_enseignant_${l}_$th')}',
          );
        });
        testWidgets('choix_profil_${l}_$th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          final GoRouter routeur = GoRouter(
            initialLocation: Routes.connexionEleve,
            routes: <RouteBase>[
              GoRoute(
                path: Routes.connexionEleve,
                builder: (BuildContext _, GoRouterState _) =>
                    const EleveConnexionPage(),
              ),
            ],
          );
          await tester.pumpWidget(
            _cadre(
              surcharges: <Override>[
                profilsLocauxProvider.overrideWithValue(_Profils()),
                stockageSecuriseProvider.overrideWithValue(
                  FauxStockageSecurise(),
                ),
                serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
                lecteurQrDisponibleProvider.overrideWithValue(true),
                ..._accents,
              ],
              lum: lum,
              routeur: routeur,
            ),
          );
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, 'choix_profil_${l}_$th')}');
        });
        testWidgets('accueil_famille_${l}_$th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await _tuteur(tester, Routes.tuteurAccueil, lum);
          debugPrint(
            'PNG ${await capturer(tester, 'accueil_famille_${l}_$th')}',
          );
        });
        testWidgets('fiche_enfant_${l}_$th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await _tuteur(tester, Routes.ficheElevePour('foyer-a-eleve-1'), lum);
          debugPrint('PNG ${await capturer(tester, 'fiche_enfant_${l}_$th')}');
        });
        testWidgets('classes_enseignant_${l}_$th', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(
            _cadre(
              surcharges: const <Override>[],
              lum: lum,
              accueil: const CoquilleEnseignantDemo(
                ecran: EcranDemoEnseignant.classes,
              ),
            ),
          );
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'classes_enseignant_${l}_$th')}',
          );
        });
      }
    }
  });

  group('Captures COHERENCE-VISUELLE cercle', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final Brightness lum in Brightness.values) {
      final String th = lum == Brightness.light ? 'clair' : 'sombre';
      for (final (Size taille, double densite, String l) in _tailles) {
        for (final String cas in <String>[
          'repos',
          'rejoindre',
          'notification',
        ]) {
          testWidgets('cercle_${cas}_${l}_$th', (WidgetTester tester) async {
            fixerVueCapture(tester, taille, densite);
            final EtatHaloCompte? halo = switch (cas) {
              'rejoindre' => EtatHaloCompte.salle(
                action: t.nav.halo.lire,
                chemin: Routes.tuteurAccueil,
                agir: (BuildContext _) {},
              ),
              'notification' => EtatHaloCompte.nouveau(
                nombre: 2,
                chemin: Routes.tuteurNotifications,
              ),
              _ => null,
            };
            await tester.pumpWidget(
              MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: _barre(AppRole.guardian, lum, halo: halo),
              ),
            );
            await stabiliser(tester);
            debugPrint(
              'PNG ${await capturer(tester, 'cercle_${cas}_${l}_$th')}',
            );
          });
        }
      }
    }
  });

  group('Captures COHERENCE-VISUELLE variantes', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final Brightness lum in Brightness.values) {
      final String th = lum == Brightness.light ? 'clair' : 'sombre';
      for (final (String nom, bool inverse) v in <(String, bool)>[
        ('lavande', false),
        ('inverse', true),
      ]) {
        testWidgets('variante_barre_famille_${v.$1}_390_$th', (
          WidgetTester tester,
        ) async {
          fixerVueCapture(tester, const Size(390, 844), 2);
          await tester.pumpWidget(_barre(AppRole.guardian, lum, inverse: v.$2));
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'variante_barre_famille_${v.$1}_390_$th')}',
          );
        });
      }
    }
  });
}
