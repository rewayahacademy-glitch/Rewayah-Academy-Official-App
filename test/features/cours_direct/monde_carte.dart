// La carte « Cours en direct » montee sur ports fictifs, pour les tests et les
// captures. Aucune personne reelle.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/billet_salle.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/tc_observation/port_visite_observation.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/cours_direct/carte_cours_direct.dart';
import 'package:rewayah_academy/features/cours_direct/feuille_remplacer.dart';

import '../../support/gestion_eleves/faux_placement.dart';
import '../admin_planning/session_direction.dart';
import 'faux_cours.dart';

typedef MondeCarte = ({
  FauxCoursDirect port,
  FausseVisite visite,
  FauxPlacement placement,
  List<BilletSalle> salles,
});

Future<void> laisserCarte(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<MondeCarte> monterCarte(
  WidgetTester tester, {
  FauxCoursDirect? port,
  FausseVisite? visite,
  AppRole role = AppRole.admin,
  Size taille = const Size(1280, 2400),
  double echelle = 1,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final MondeCarte monde = (
    port: port ?? FauxCoursDirect(cours: <CoursDirect>[coursFictif()]),
    visite: visite ?? FausseVisite(),
    placement: FauxPlacement(),
    salles: <BilletSalle>[],
  );
  final GoRouter routeur = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext _, GoRouterState _) => const Scaffold(
          body: SingleChildScrollView(child: SectionCoursDirect()),
        ),
      ),
      GoRoute(
        path: Routes.salle,
        builder: (BuildContext _, GoRouterState etat) {
          monde.salles.add(etat.extra! as BilletSalle);
          return const SizedBox.shrink();
        },
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portCoursDirectProvider.overrideWithValue(monde.port),
        portVisiteObservationProvider.overrideWithValue(monde.visite),
        portRemplacementsDirectionProvider.overrideWithValue(FauxReprise()),
        portPlacementProvider.overrideWithValue(monde.placement),
        capacitesDirectionProvider.overrideWith(
          (Ref _) => const CapacitesDirection(superAdministrateur: true),
        ),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        sessionProvider.overrideWith(() => SessionPlanning(role)),
      ],
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: LocaleSettings.currentLocale.flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(echelle)),
            child: enfant!,
          ),
          routerConfig: routeur,
        ),
      ),
    ),
  );
  await laisserCarte(tester);
  return monde;
}

Future<void> appuyerCarte(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.tap(cible);
  await laisserCarte(tester);
}

/// C'est fait : la feuille s'est fermee et l'avis en haut dit [phrase].
Future<void> ditEnHaut(WidgetTester tester, String phrase) async {
  await laisserCarte(tester);
  expect(find.byType(FeuilleRemplacer), findsNothing);
  expect(
    ProviderScope.containerOf(tester.element(find.byType(SectionCoursDirect)))
        .read(avisEphemereProvider),
    phrase,
  );
  await tester.pump(const Duration(seconds: 7));
}

/// La portee se choisit dans un menu quand ses trois mots ne tiennent pas en
/// segments (la police de test est large).
Future<void> choisirPortee(WidgetTester tester, String libelle) async {
  if (find.text(libelle).evaluate().isEmpty) {
    await appuyerCarte(tester, cleCarte('remplacer-portee'));
  }
  await appuyerCarte(tester, find.text(libelle).last);
}

Finder cleCarte(String cle) => find.byKey(ValueKey<String>(cle));

Future<void> ouvrirFeuille(WidgetTester tester) =>
    appuyerCarte(tester, cleCarte('cours-direct-remplacer'));

Future<void> confirmerFeuille(WidgetTester tester, String libelle) =>
    appuyerCarte(tester, find.text(libelle).last);
