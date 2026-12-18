// H19-E (18/12/2026) : le passage d'un espace a l'autre, un seul corps pour
// tous les roles (compte rendu `docs/current/HARMONISATION-2026-12-17/
// H19E-ESPACES.md`, §1 la regle). Un test par defaut des rapports H19 :
//   - S1-1 : une alerte du telephone touchee alors que l'application est
//     ouverte dans l'autre espace ouvre sa cible, dans son espace, et le dit ;
//   - S1-2 et famille S1-03 : la cloche et la page Notifications ouvrent une
//     page d'un autre espace par un bouton qui le dit, et l'on en revient ;
//   - S1-3 : apres un rechargement, une page commune ouverte depuis le bureau
//     se rouvre dans le bureau ;
//   - famille S1-01 : le Compte ouvert par « Profil » depuis l'espace eleve de
//     l'adulte reste dans l'espace eleve ;
//   - STU-3 au telephone : l'espace de l'enseignant ecrit son nom en haut, et
//     l'on change d'espace au cercle Compte (« Profil »), pas par l'icone de
//     l'en-tete.
//
// CAPTURE_DIR=docs/current/captures/E2E/h19e-espaces flutter test \
//   test/router/h19e_espaces_test.dart --plain-name 'captures H19-E'

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/historique_navigateur.dart'
    as historique;
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/reprise_salle_natif.dart' as onglet;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/atterrissage_adulte.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/compte/espaces_compte.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/non_lues.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';
import 'package:rewayah_academy/features/profil_enseignant/profil_enseignant_page.dart';

import '../capture/outil_capture.dart'
    show
        cadreCapture,
        capturerVue,
        chargerPolicesDuDepot,
        masquerRubanDebug,
        sautSansCapture;
import '../features/notifications/support_cloche.dart'
    show FausseSourceAnnonces, FauxNotifsCloche, instantCloche;
import '../fixtures/candidature/faux_candidatures_direction.dart';
import '../support/gestion_eleves/faux_capacites.dart';
import '../support/harnais.dart';
import 'support_routeur.dart';

const String _bureau = Routes.adminPersonnesCandidatures;

const SessionState _enseignant = SessionState(
  resolue: true,
  profileId: 'p-teacher',
  role: AppRole.teacher,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

const SessionState _adulte = SessionState(
  resolue: true,
  role: AppRole.guardian,
  profileId: 'p-guardian',
  householdId: 'h1',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
  eleveAutonome: true,
);

/// Une notification de l'equipe dont l'objet vit dans le bureau (comme
/// `dossier_attribue`) ; aucun nom de personne.
NotificationTuteur _versLeBureau() => NotificationTuteur(
  id: 'b1',
  titre: 'Un dossier vous est confié',
  texte: 'Ouvrez-le dans le bureau de la direction.',
  date: instantCloche.subtract(const Duration(minutes: 5)),
  destination: _bureau,
  lue: false,
);

/// Une notification de la famille, lue dans l'espace eleve de l'adulte.
NotificationTuteur _versLaFamille() => NotificationTuteur(
  id: 'f1',
  titre: 'Le paiement de la famille est à jour',
  date: instantCloche.subtract(const Duration(minutes: 5)),
  destination: Routes.tuteurFoyer,
  lue: false,
);

/// L'adresse montree (page empilee comprise).
String _ici(GoRouter r) => lieu(r);

/// Monte l'application sur le vrai routeur, avec la couche des avis du haut
/// (« Vous etes dans ... »), puis va a [depart].
Future<GoRouter> _monter(
  WidgetTester tester,
  String depart, {
  SessionState session = _enseignant,
  Size taille = const Size(390, 844),
  List<NotificationTuteur> notifications = const <NotificationTuteur>[],
  List<Override> autres = const <Override>[],
  AppLocale langue = AppLocale.fr,
  CapacitesDirection capacites = const CapacitesDirection(
    missionCandidatures: true,
  ),
  bool recharge = false,
}) async {
  // Un rechargement : le navigateur rend l'adresse de la page au demarrage,
  // avant que la session soit lue (comme `PlatformDispatcher.defaultRouteName`
  // sur le web).
  if (recharge) {
    tester.platformDispatcher.defaultRouteNameTestValue = depart;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  }
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(FausseSourceSession(session)),
        portClassesFoyerProvider.overrideWithValue(
          const ClassesFoyerIndisponible(),
        ),
        portCapacitesDirectionProvider.overrideWithValue(
          FauxCapacites.valeur(capacites),
        ),
        portCandidaturesDirectionProvider.overrideWithValue(
          FauxCandidaturesDirection(),
        ),
        portNotificationsProvider.overrideWithValue(
          FauxNotifsCloche(<NotificationTuteur>[...notifications]),
        ),
        sourceAnnoncesClocheProvider.overrideWithValue(
          FausseSourceAnnonces(const []),
        ),
        horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
        ...autres,
      ],
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) {
              routeur = ref.watch(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: langue.flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: coucheAvisDeTest,
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  if (!recharge) routeur.go(depart);
  await tester.pumpAndSettle();
  return routeur;
}

/// Les surcharges de l'adulte inscrit « pour moi » (eleve autonome).
List<Override> _surchargesAdulte() => <Override>[
  portCapaciteEleveProvider.overrideWithValue(
    const PortCapaciteEleveFactice(autonomes: <String>{'p-guardian'}),
  ),
  usageTitulaireProvider.overrideWith(
    (Ref _, String _) async => UsageTitulaire.moi,
  ),
];

/// Laisse partir l'avis du haut d'un geste precedent (6 s).
Future<void> _laisserPartirLAvis(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 7));
  await tester.pumpAndSettle();
}

String? _avis(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        .read(avisEphemereProvider);

EspaceTravail? _actif(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        .read(espacesCompteProvider)
        .actif;

/// L'avis du haut dit [message] et porte [revenir].
void _attendreAnnonce(String message, String revenir) {
  expect(find.text(message), findsOneWidget, reason: message);
  expect(find.text(revenir), findsOneWidget, reason: revenir);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  // Le web : la garde des contextes agit (comme `main.dart` sur le web).
  void installerLaGarde() {
    RetourFermeFeuille.installer();
    RetourFermeFeuille.gardeContextes = true;
    addTearDown(() {
      RetourFermeFeuille.gardeContextes = false;
      RetourFermeFeuille.adresseVenueDAilleurs =
          historique.adresseVenueDAilleurs;
      RetourFermeFeuille.desinstaller();
    });
  }

  group('S1-1 : alerte touchee, application ouverte dans l autre espace', () {
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1440, 900),
    ]) {
      testWidgets('dans le bureau, « La seance vous est confiee » ouvre la '
          'journee de l enseignant et le dit (${taille.width.toInt()})', (
        WidgetTester tester,
      ) async {
        installerLaGarde();
        final GoRouter r = await _monter(
          tester,
          Routes.enseignantJournee,
          taille: taille,
        );
        r.go(_bureau);
        await tester.pumpAndSettle();
        expect(find.byType(AdminShell), findsOneWidget);
        await _laisserPartirLAvis(tester);

        // L'alerte touchee : le travailleur du push mene l'onglet a sa cible
        // (/enseignant/journee, migration H17) ; la sonde de l'historique dit
        // que l'adresse vient d'ailleurs.
        RetourFermeFeuille.adresseVenueDAilleurs = (Uri _) => true;
        await tester.binding.handlePushRoute(Routes.enseignantJournee);
        await tester.pumpAndSettle();

        expect(_ici(r), Routes.enseignantJournee);
        expect(find.byType(NavShell), findsOneWidget);
        expect(find.byType(AdminShell), findsNothing);
        expect(_actif(tester), EspaceTravail.enseignement);
        _attendreAnnonce(
          t.nav.espaces.dans.enseignant,
          t.nav.espaces.revenir.bureau,
        );

        // « Revenir au bureau de la direction » ramene a la page quittee.
        await tester.tap(find.text(t.nav.espaces.revenir.bureau));
        await tester.pumpAndSettle();
        expect(_ici(r), _bureau);
        expect(find.byType(AdminShell), findsOneWidget);
      });
    }

    testWidgets('une alerte touchee feuille ouverte ferme la feuille ET ouvre '
        'sa cible', (WidgetTester tester) async {
      installerLaGarde();
      final GoRouter r = await _monter(
        tester,
        Routes.enseignantJournee,
        notifications: <NotificationTuteur>[_versLeBureau()],
      );
      await tester.tap(find.byType(ClocheCoquille).first);
      await tester.pumpAndSettle();
      expect(find.text('Un dossier vous est confié'), findsOneWidget);

      RetourFermeFeuille.adresseVenueDAilleurs = (Uri _) => true;
      await tester.binding.handlePushRoute(_bureau);
      await tester.pumpAndSettle();
      expect(find.text('Un dossier vous est confié'), findsNothing);
      expect(_ici(r), _bureau);
      expect(find.byType(AdminShell), findsOneWidget);
      _attendreAnnonce(
        t.nav.espaces.dans.bureau,
        t.nav.espaces.revenir.enseignant,
      );
    });

    testWidgets('le retour du navigateur ne change toujours pas d espace, et '
        'il le dit au lieu de ne rien faire', (WidgetTester tester) async {
      installerLaGarde();
      RetourFermeFeuille.adresseVenueDAilleurs = (Uri _) => false;
      final GoRouter r = await _monter(tester, Routes.enseignantJournee);
      r.go(_bureau);
      await tester.pumpAndSettle();
      await _laisserPartirLAvis(tester);
      expect(_avis(tester), isNull);

      expect(
        await tester.binding.handlePushRoute(Routes.enseignantJournee),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(_ici(r), _bureau);
      expect(find.byType(AdminShell), findsOneWidget);
      _attendreAnnonce(
        t.nav.espaces.dans.bureau,
        t.nav.espaces.revenir.enseignant,
      );
      // Le geste volontaire de l'avis mene a l'autre espace.
      await tester.tap(find.text(t.nav.espaces.revenir.enseignant));
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.enseignantJournee);
      expect(find.byType(NavShell), findsOneWidget);
    });
  });

  group('S1-2 et famille S1-03 : une notification d un autre espace', () {
    testWidgets('cloche de l enseignant : le bouton dit « Ouvrir dans le '
        'bureau de la direction », ouvre le bureau, et l on en revient', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _monter(
        tester,
        Routes.enseignantJournee,
        notifications: <NotificationTuteur>[_versLeBureau()],
      );
      await tester.tap(find.byType(ClocheCoquille).first);
      await tester.pumpAndSettle();

      // Toucher la ligne ouvre son detail sur place : on ne change pas
      // d'espace sans le bouton qui le dit.
      await tester.tap(find.text('Un dossier vous est confié'));
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.enseignantJournee);
      final Finder ouvrir = find.text(t.nav.espaces.ouvrir.bureau);
      expect(ouvrir, findsOneWidget);

      await tester.tap(ouvrir);
      await tester.pumpAndSettle();
      expect(_ici(r), _bureau);
      expect(find.byType(AdminShell), findsOneWidget);
      // Remplacee, jamais empilee : aucune page de l'enseignant dessous.
      expect(r.canPop(), isFalse);
      _attendreAnnonce(
        t.nav.espaces.dans.bureau,
        t.nav.espaces.revenir.enseignant,
      );

      await tester.tap(find.text(t.nav.espaces.revenir.enseignant));
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.enseignantJournee);
      expect(find.byType(NavShell), findsOneWidget);
    });

    testWidgets('page Notifications de l enseignant : meme bouton, meme '
        'retour', (WidgetTester tester) async {
      final GoRouter r = await _monter(
        tester,
        Routes.enseignantNotifications,
        taille: const Size(1440, 900),
        notifications: <NotificationTuteur>[_versLeBureau()],
      );
      final Finder ouvrir = find.text(t.nav.espaces.ouvrir.bureau);
      expect(ouvrir, findsOneWidget);
      await tester.tap(ouvrir);
      await tester.pumpAndSettle();
      expect(_ici(r), _bureau);
      expect(find.byType(AdminShell), findsOneWidget);
      expect(r.canPop(), isFalse);
      await tester.tap(find.text(t.nav.espaces.revenir.enseignant));
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.enseignantNotifications);
    });

    testWidgets('famille S1-03 : dans l espace eleve de l adulte, une '
        'notification de la famille ouvre l espace de la famille et le dit', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _monter(
        tester,
        Routes.eleveAdulte,
        session: _adulte,
        notifications: <NotificationTuteur>[_versLaFamille()],
        autres: _surchargesAdulte(),
      );
      expect(_ici(r), Routes.eleveAdulte);
      // L'arrivee, renvoyee par le routeur, ne s'annonce pas.
      expect(_avis(tester), isNull);
      await tester.tap(find.byType(ClocheCoquille).first);
      await tester.pumpAndSettle();
      final Finder ouvrir = find.text(t.nav.espaces.ouvrir.famille);
      expect(ouvrir, findsOneWidget);
      await tester.tap(ouvrir);
      await tester.pumpAndSettle();
      expect(Uri.parse(_ici(r)).path, Routes.tuteurFoyer);
      expect(r.canPop(), isFalse);
      _attendreAnnonce(t.nav.espaces.dans.famille, t.nav.espaces.revenir.eleve);
      await tester.tap(find.text(t.nav.espaces.revenir.eleve));
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.eleveAdulte);
    });
  });

  group(
    'S1-3 : rechargement sur une page commune ouverte depuis le bureau',
    () {
      testWidgets(
        'le Compte ouvert depuis le bureau se rouvre dans le bureau',
        (WidgetTester tester) async {
          GoRouter r = await _monter(tester, Routes.enseignantJournee);
          r.go(_bureau);
          await tester.pumpAndSettle();
          r.go(Routes.compte);
          await tester.pumpAndSettle();
          expect(find.byType(AdminShell), findsOneWidget);
          final String? garde = onglet.lireDansOnglet(
            RetourFermeFeuille.cleGarde,
          );
          expect(garde, 'p-teacher|${Routes.admin}');

          // Le rechargement : l'application repart de zero a la meme adresse,
          // l'onglet a garde l'espace (le demontage du test l'efface, la page
          // rechargee non : on le remet).
          await tester.pumpWidget(const SizedBox.shrink());
          onglet.ecrireDansOnglet(RetourFermeFeuille.cleGarde, garde);
          r = await _monter(tester, Routes.compte, recharge: true);
          expect(_ici(r), Routes.compte);
          expect(find.byType(AdminShell), findsOneWidget);
          expect(find.byType(NavShell), findsNothing);
          expect(_actif(tester), EspaceTravail.bureau);
        },
      );

      testWidgets('l espace garde ne passe jamais a une autre personne', (
        WidgetTester tester,
      ) async {
        onglet.ecrireDansOnglet(
          RetourFermeFeuille.cleGarde,
          'p-autre|${Routes.admin}',
        );
        addTearDown(
          () => onglet.ecrireDansOnglet(RetourFermeFeuille.cleGarde, null),
        );
        await _monter(tester, Routes.compte, recharge: true);
        expect(find.byType(NavShell), findsOneWidget);
        expect(find.byType(AdminShell), findsNothing);
      });
    },
  );

  group('famille S1-01 : « Profil » depuis l espace eleve de l adulte', () {
    test('la redirection garde le Compte dans l espace eleve', () {
      String? va(String chemin, {required bool eleve}) => deciderRedirection(
        session: _adulte,
        cheminDemande: chemin,
        maintenant: DateTime.utc(2026, 12, 18, 10),
        espaceEleveOuvert: eleve,
      );
      expect(va(Routes.compte, eleve: true), isNull);
      expect(va(Routes.compte, eleve: false), Routes.tuteurCompte);
      // Les profils du foyer restent ceux de la famille.
      expect(va(Routes.compteProfils, eleve: true), isNot(isNull));
      // La ligne Bibliotheque de ce Compte : la Bibliotheque de l'eleve
      // (Apprendre), jamais l'ancienne liste ; dans l'espace famille, la
      // Bibliotheque du tuteur reste ou elle est.
      expect(va(Routes.tcBibliotheque, eleve: true), Routes.eleveApprendre);
      expect(va(Routes.tcBibliotheque, eleve: false), isNull);
    });

    testWidgets('le Compte s ouvre sous la barre de l eleve, Profil allume, '
        'et le retour reste dans l espace eleve', (WidgetTester tester) async {
      final GoRouter r = await _monter(
        tester,
        Routes.eleveAdulte,
        session: _adulte,
        autres: _surchargesAdulte(),
      );
      expect(_ici(r), Routes.eleveAdulte);
      r.go(Routes.compte);
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.compte);
      final NavShell barre = tester.widget<NavShell>(find.byType(NavShell));
      expect(
        barre.destinations.map((Destination d) => d.chemin),
        contains(Routes.eleve),
      );
      expect(barre.destinations[barre.indexActif!].chemin, Routes.compte);
    });
  });

  group('STU-3 au telephone', () {
    testWidgets('l espace de l enseignant ecrit son nom en haut ; on change '
        'd espace par « Profil », plus par l icone de l en-tete', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _monter(tester, Routes.enseignantJournee);
      expect(
        tester.widget<Text>(find.byKey(NavShell.cleContexteTelephone)).data,
        libelleEspace(EspaceTravail.enseignement),
      );
      expect(find.byKey(RaccourciEspaces.cle), findsNothing);

      r.go(Routes.enseignantProfil);
      await tester.pumpAndSettle();
      expect(find.byType(ProfilEnseignantPage), findsOneWidget);
      final Finder bureau = find.byKey(
        SelecteurEspaces.cleEspace(EspaceTravail.bureau),
      );
      await tester.ensureVisible(bureau);
      await tester.pumpAndSettle();
      await tester.tap(bureau);
      await tester.pumpAndSettle();
      expect(find.byType(AdminShell), findsOneWidget);
      expect(_ici(r), startsWith(Routes.admin));
    });

    testWidgets('un enseignant sans autre espace : rien n est ecrit en haut', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        Routes.enseignantJournee,
        capacites: const CapacitesDirection(),
      );
      expect(find.byType(NavShell), findsOneWidget);
      expect(find.byKey(NavShell.cleContexteTelephone), findsNothing);
      expect(find.byType(SelecteurEspaces), findsNothing);
    });
  });

  group('captures H19-E', () {
    setUpAll(chargerPolicesDuDepot);
    // L'arabe est charge a part (slang) : une fois, hors du temps simule.
    setUpAll(() async {
      await LocaleSettings.setLocale(AppLocale.ar);
      LocaleSettings.setLocaleSync(AppLocale.fr);
    });
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in <Size>[
        const Size(390, 844),
        const Size(1280, 800),
        const Size(1440, 900),
      ]) {
        final String nom = '${langue.languageCode}-${taille.width.toInt()}';
        testWidgets('alerte touchee depuis le bureau, $nom', (
          WidgetTester tester,
        ) async {
          LocaleSettings.setLocaleSync(langue);
          masquerRubanDebug();
          installerLaGarde();
          final GoRouter r = await _monter(
            tester,
            Routes.enseignantJournee,
            taille: taille,
            langue: langue,
          );
          r.go(_bureau);
          await tester.pumpAndSettle();
          await _laisserPartirLAvis(tester);
          RetourFermeFeuille.adresseVenueDAilleurs = (Uri _) => true;
          await tester.binding.handlePushRoute(Routes.enseignantJournee);
          await tester.pumpAndSettle();
          await capturerVue(tester, 'h19e-alerte-touchee-$nom');
        });
        testWidgets('cloche, ouvrir dans le bureau, $nom', (
          WidgetTester tester,
        ) async {
          LocaleSettings.setLocaleSync(langue);
          masquerRubanDebug();
          await _monter(
            tester,
            Routes.enseignantJournee,
            taille: taille,
            langue: langue,
            notifications: <NotificationTuteur>[_versLeBureau()],
          );
          await tester.tap(find.byType(ClocheCoquille).first);
          await tester.pumpAndSettle();
          await capturerVue(tester, 'h19e-cloche-ouvrir-dans-$nom');
        });
        if (taille.width < 600) {
          testWidgets('profil de l enseignant, changer d espace, $nom', (
            WidgetTester tester,
          ) async {
            LocaleSettings.setLocaleSync(langue);
            masquerRubanDebug();
            await _monter(
              tester,
              Routes.enseignantProfil,
              taille: taille,
              langue: langue,
            );
            await capturerVue(tester, 'h19e-profil-espaces-$nom');
          });
        }
      }
    }
  }, skip: sautSansCapture);
}
