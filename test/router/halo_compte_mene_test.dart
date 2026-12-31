// C7-BUGS 3.
//
// Cause prouvee : la coquille des roles (`app_router.dart`) ne savait aller que
// vers un onglet ; l'adresse des notifications (et la destination d'une alerte)
// n'en est pas un, et `onAller` rendait la main sans rien faire. Ce test part
// de la VRAIE coquille, sur le vrai routeur, et touche le vrai cercle : rouge
// avant le correctif, vert apres.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/matching/service_matching.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart'
    show referentielLanguesProvider;
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/priere/service_priere.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/regles/service_regles.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/halo_compte.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart'
    show notificationsTuteurProvider;

import '../support/demo/enseignant_demo.dart';
import '../support/harnais.dart';

List<Override> _surcharges({int nonLues = 1}) => <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(
      const SessionState(
        resolue: true,
        role: AppRole.teacher,
        profileId: 'ens-1',
        householdId: 'h1',
        accountStatus: AccountStatus.active,
        lectureProfil: LectureProfil.presente,
      ),
    ),
  ),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  serviceEnseignantProvider.overrideWithValue(
    FauxServiceEnseignant()
      ..groupesRendus = DonneesEnseignantDemo.groupes()
      ..seancesRendues = DonneesEnseignantDemo.seances(
        EtatDemoEnseignant.nominal,
      ),
  ),
  servicePlanningProvider.overrideWithValue(FauxServicePlanning()),
  referentielLanguesProvider.overrideWith(
    (Ref _) async => DonneesEnseignantDemo.languesCours,
  ),
  serviceMatchingProvider.overrideWithValue(FauxServiceMatching()),
  serviceReglesProvider.overrideWithValue(FauxServiceRegles()),
  servicePriereProvider.overrideWithValue(FauxServicePriere()),
  profilEnseignantProvider.overrideWith(
    (Ref _) async => DonneesEnseignantDemo.profil,
  ),
  // [nonLues] nouveautes non lues : le halo « A lire » s'allume.
  notificationsTuteurProvider.overrideWith(
    (Ref _) async => <NotificationTuteur>[
      for (int i = 1; i <= nonLues; i++)
        NotificationTuteur(
          id: 'n$i',
          titre: 'Nouvelle annonce $i',
          date: DateTime.utc(2026, 12, 1),
          niveau: NiveauAttention.information,
          lue: false,
          gesteEnAttente: false,
          texte: 'Texte',
        ),
    ],
  ),
];

Future<GoRouter> _monter(
  WidgetTester tester,
  Size taille, {
  int nonLues = 1,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: _surcharges(nonLues: nonLues),
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            routeur.go(Routes.enseignantJournee);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

String _chemin(GoRouter routeur) =>
    routeur.routerDelegate.currentConfiguration.uri.path;
// Arbitrage du pilote du 03/12 (C7-BUGS 3) : le halo n'a qu'une destination,
// donc un seul toucher y mene tout droit, quel que soit le nombre de
// nouveautes ; jamais de feuille « En ce moment » d'une seule ligne. Au
// telephone, le cercle de la barre du bas ; sur ordinateur, le pied de la
// colonne et son menu.
void main() {
  // L'avis « La salle est ouverte » se replie dans ce rond : une page hors des
  // onglets (un livre, un jeu, le Compte) doit l'allumer aussi.
  testWidgets('820, hors des onglets : la barre recoit le meme halo', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(tester, const Size(820, 1180));
    EtatHaloCompte? halo() =>
        tester.widget<NavShell>(find.byType(NavShell).last).halo;
    final EtatHaloCompte? surUnOnglet = halo();
    expect(surUnOnglet, isNotNull);
    routeur.go(Routes.compte);
    await tester.pumpAndSettle();
    expect(_chemin(routeur), Routes.compte);
    expect(halo()?.nature, surUnOnglet!.nature);
  });

  for (final int nonLues in <int>[1, 3]) {
    testWidgets('412, $nonLues nouveaute(s) : un seul toucher du cercle au '
        'halo ouvre les notifications, sans feuille', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        const Size(412, 915),
        nonLues: nonLues,
      );
      expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);

      await tester.tap(find.byKey(HaloCompte.pastilleKey));
      await tester.pumpAndSettle();

      expect(find.text(t.nav.halo.enCeMoment), findsNothing);
      expect(_chemin(routeur), Routes.enseignantNotifications);
    });

    testWidgets('1280, $nonLues nouveaute(s) : l entree du halo au menu du '
        'pied mene tout droit aux notifications', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(
        tester,
        const Size(1280, 800),
        nonLues: nonLues,
      );
      expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);

      await tester.tap(find.byKey(NavShell.piedCompteKey));
      await tester.pumpAndSettle();
      final String titre = t.nav.halo.nouveauTitre(n: nonLues, nombre: nonLues);
      await tester.tap(find.text(titre).last);
      await tester.pumpAndSettle();

      expect(find.text(t.nav.halo.enCeMoment), findsNothing);
      expect(_chemin(routeur), Routes.enseignantNotifications);
    });
  }

  // Le cas exact de l'arbitrage, sur le cercle seul.
  testWidgets('EtatHaloCompte.nouveau(nombre: 3) : un seul toucher mene a '
      '/notifications, sans feuille', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final List<String> allers = <String>[];
    final List<Destination> destinations = destinationsPour(
      role: AppRole.guardian,
      mode: InterfaceMode.standard,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[sansPersonneConnectee()],
        child: TranslationProvider(
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            home: NavShell(
              destinations: destinations,
              indexActif: 0,
              onAller: allers.add,
              halo: EtatHaloCompte.nouveau(nombre: 3, chemin: '/notifications'),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(HaloCompte.pastilleKey));
    await tester.pumpAndSettle();

    expect(find.text(t.nav.halo.enCeMoment), findsNothing);
    expect(allers, <String>['/notifications']);
  });
}
