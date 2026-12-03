// C7-BUGS 3 (directeur, 01/12/2026 : « le halo autour du profil quand il
// indique une notification (« A lire ») ne mene nulle part a l'ouverture en
// cliquant dessus »).
//
// Cause prouvee : la coquille des roles (`app_router.dart`) ne savait aller
// que vers un onglet ; l'adresse des notifications (et la destination d'une
// alerte) n'en est pas un, et `onAller` rendait la main sans rien faire.
// Ce test part de la VRAIE coquille, sur le vrai routeur, et touche le vrai
// cercle : rouge avant le correctif, vert apres.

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

// Consigne 34 du pilote (C7-BUGS 3) : une seule nouveaute, le toucher y va
// tout droit ; plusieurs, la feuille « En ce moment » s'ouvre et sa ligne
// « Lire » mene tout droit a la page. Au telephone, le cercle de la barre du
// bas ; sur ordinateur, le pied de la colonne et son menu.
void main() {
  testWidgets('412, une nouveaute : toucher le cercle au halo ouvre tout '
      'droit les notifications', (WidgetTester tester) async {
    final GoRouter routeur = await _monter(tester, const Size(412, 915));
    expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);

    await tester.tap(find.byKey(HaloCompte.pastilleKey));
    await tester.pumpAndSettle();

    expect(find.text(t.nav.halo.enCeMoment), findsNothing);
    expect(_chemin(routeur), Routes.enseignantNotifications);
  });

  testWidgets('412, deux nouveautes : la feuille « En ce moment », puis '
      '« Lire » ouvre les notifications', (WidgetTester tester) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(412, 915),
      nonLues: 2,
    );
    await tester.tap(find.byKey(HaloCompte.pastilleKey));
    await tester.pumpAndSettle();
    expect(find.text(t.nav.halo.enCeMoment), findsOneWidget);
    expect(_chemin(routeur), Routes.enseignantJournee);

    await tester.tap(find.text(t.nav.halo.lire));
    await tester.pumpAndSettle();

    expect(find.text(t.nav.halo.enCeMoment), findsNothing);
    expect(_chemin(routeur), Routes.enseignantNotifications);
  });

  testWidgets('1280, une nouveaute : le pied de la colonne mene tout droit '
      'a ce qui est a lire', (WidgetTester tester) async {
    final GoRouter routeur = await _monter(tester, const Size(1280, 800));
    expect(find.byKey(HaloCompte.pastilleKey), findsOneWidget);

    await tester.tap(find.byKey(NavShell.piedCompteKey));
    await tester.pumpAndSettle();
    final String titre = t.nav.halo.nouveauTitre(n: 1, nombre: 1);
    await tester.tap(find.text(titre).last);
    await tester.pumpAndSettle();

    expect(find.text(t.nav.halo.enCeMoment), findsNothing);
    expect(_chemin(routeur), Routes.enseignantNotifications);
  });

  testWidgets('1280, deux nouveautes : le menu du pied ouvre « En ce '
      'moment », puis « Lire » ouvre les notifications', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(1280, 800),
      nonLues: 2,
    );
    await tester.tap(find.byKey(NavShell.piedCompteKey));
    await tester.pumpAndSettle();
    final String titre = t.nav.halo.nouveauTitre(n: 2, nombre: 2);
    await tester.tap(find.text(titre).last);
    await tester.pumpAndSettle();
    expect(find.text(t.nav.halo.enCeMoment), findsOneWidget);

    await tester.tap(find.text(t.nav.halo.lire));
    await tester.pumpAndSettle();

    expect(find.text(t.nav.halo.enCeMoment), findsNothing);
    expect(_chemin(routeur), Routes.enseignantNotifications);
  });
}
