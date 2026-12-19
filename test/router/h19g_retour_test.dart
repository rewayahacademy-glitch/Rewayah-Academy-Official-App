// H19-G (19/12/2026) : « le retour recule toujours d'un pas, et revient ou
// l'on etait », sur le VRAI routeur (`support_routeur.dart`), famille, eleve
// et enseignant. Compte rendu :
// `docs/current/HARMONISATION-2026-12-17/H19G-RETOUR.md`. La cause commune
// est prouvee sur un routeur minimal dans
// `test/core/router/h19g_historique_test.dart` ; ici, chaque point du lot sur
// les vraies coquilles et les vraies pages.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart';
import 'package:rewayah_academy/core/router/historique_navigateur.dart'
    as historique;
import 'package:rewayah_academy/core/router/retour_bureau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';
import 'package:rewayah_academy/features/enseignant_classes/mes_classes_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/foyer/fiche_eleve_page.dart'
    show OngletFiche, OngletsFiche;
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';
import 'package:rewayah_academy/features/notifications/notifications_supabase_provider.dart';

import '../features/historique/support_historique.dart'
    show monterHistorique, toucher;
import '../features/notifications/support_cloche.dart'
    show FausseSourceAnnonces, FauxNotifsCloche, instantCloche;
import '../fixtures/candidature/faux_candidatures_direction.dart';
import '../fixtures/tuteur/faux_capacites.dart' show FauxNotifications;
import '../support/demo/enseignant_demo.dart';
import '../support/gestion_eleves/faux_capacites.dart';
import '../support/harnais.dart';
import '../support/navigateur_simule.dart';
import 'support_routeur.dart';

const String _groupe = 'demo-classe-an-nour';
const String _a1 = 'foyer-a-eleve-1';
const String _a2 = 'foyer-a-eleve-2';
const String _bureau = Routes.adminPersonnesCandidatures;

/// L'adresse montree (page empilee comprise).
String _ici(GoRouter r) => Uri.parse(lieu(r)).path;

Future<void> _fleche(WidgetTester tester) async {
  await tester.tap(find.byType(DisqueRetour).last);
  await stabiliser(tester);
}

Future<void> _glisserDuBord(WidgetTester tester) async {
  await tester.timedDragFrom(
    const Offset(4, 400),
    const Offset(220, 0),
    const Duration(milliseconds: 300),
  );
  await stabiliser(tester);
}

/// La destination allumee dans la barre de l'enseignant.
String? _allume(WidgetTester tester) {
  final NavShell barre = tester.widget<NavShell>(find.byType(NavShell));
  final int? i = barre.indexActif;
  return i == null ? null : barre.destinations[i].chemin;
}

/// Monte l'enseignant de demonstration (An-Nour, un cahier en retard).
Future<GoRouter> _enseignant(
  WidgetTester tester,
  String depart, {
  Size taille = const Size(390, 844),
}) => monterRouteur(
  tester,
  depart,
  taille: taille,
  source: FausseSourceSession(sessionActive(AppRole.teacher)),
  planFil: planFilPour(sessionActive(AppRole.teacher)),
  enseignant: FauxServiceEnseignant()
    ..groupesRendus = DonneesEnseignantDemo.groupes()
    ..seancesRendues = DonneesEnseignantDemo.seances(EtatDemoEnseignant.nominal)
    ..retardsRendus = DonneesEnseignantDemo.cahiersEnRetard(
      EtatDemoEnseignant.nominal,
    )
    ..membresRendus = <String, List<MembreSeance>>{
      _groupe: <MembreSeance>[
        membreDeTest(studentId: 'demo-eleve-yusuf', prenom: 'Yusuf'),
      ],
    },
  surcharges: <Override>[
    profilEnseignantProvider.overrideWith(
      (Ref _) async => DonneesEnseignantDemo.profil,
    ),
    notificationsPagePortProvider.overrideWithValue(
      FauxNotifications(notifications: const <NotificationTuteur>[]),
    ),
  ],
);

/// L'enseignant qui a aussi le bureau de la direction (missions), avec la
/// couche des avis du haut, comme `h19e_espaces_test.dart`.
Future<GoRouter> _enseignantAvecBureau(
  WidgetTester tester,
  String depart, {
  Size taille = const Size(390, 844),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(
            const SessionState(
              resolue: true,
              profileId: 'p-teacher',
              role: AppRole.teacher,
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        portClassesFoyerProvider.overrideWithValue(
          const ClassesFoyerIndisponible(),
        ),
        portCapacitesDirectionProvider.overrideWithValue(
          FauxCapacites.valeur(
            const CapacitesDirection(missionCandidatures: true),
          ),
        ),
        portCandidaturesDirectionProvider.overrideWithValue(
          FauxCandidaturesDirection(),
        ),
        portNotificationsProvider.overrideWithValue(
          FauxNotifsCloche(<NotificationTuteur>[]),
        ),
        sourceAnnoncesClocheProvider.overrideWithValue(
          FausseSourceAnnonces(const []),
        ),
        horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.watch(routeurProvider);
            return MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              locale: AppLocale.fr.flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: coucheAvisDeTest,
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart);
  await tester.pumpAndSettle();
  return routeur;
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('Famille et eleve', () {
    testWidgets('S2-01 : dans l espace de l eleve, le glissement depuis le '
        'bord recule d un pas, comme la fleche', (WidgetTester tester) async {
      final GoRouter r = await monterRouteur(
        tester,
        Routes.eleve,
        source: FausseSourceSession(sessionActive(AppRole.student)),
        planFil: planFilPour(sessionActive(AppRole.student)),
      );
      unawaited(r.push<void>(Routes.eleveAide));
      await stabiliser(tester);
      expect(_ici(r), Routes.eleveAide);

      await _glisserDuBord(tester);
      expect(_ici(r), Routes.eleve);
      // A l'accueil, le geste ne fait rien (il ne sort pas de l'application).
      await _glisserDuBord(tester);
      expect(_ici(r), Routes.eleve);
    });

    testWidgets('S2-05 : changer d enfant n ajoute aucun pas a l historique '
        'du navigateur', (WidgetTester tester) async {
      final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
      final GoRouter r = await monterHistorique(
        tester,
        plan: planFilPour(sessionActive(AppRole.guardian)),
      );
      await stabiliser(tester);
      final int entrees = navigateur.entrees.length;
      Finder profil(String nom) => find.descendant(
        of: find.byType(SelecteurProfils),
        matching: find.text(nom),
      );
      await toucher(tester, profil('Élève A2'));
      await stabiliser(tester);
      expect(lieu(r), '${Routes.tuteurAccueil}?eleve=$_a2');
      await toucher(tester, profil('Élève A1'));
      await stabiliser(tester);
      await toucher(tester, profil('Élève A2'));
      await stabiliser(tester);
      // Trois changements d'enfant, aucune entree de plus : un seul retour
      // du navigateur quitte l'Accueil (avant H19-G, un par enfant choisi).
      expect(navigateur.entrees, hasLength(entrees));
      expect(navigateur.courante, '${Routes.tuteurAccueil}?eleve=$_a2');
    });

    testWidgets('S2-04 : les onglets de la fiche d un eleve ne s empilent pas '
        'dans l historique ; la fleche sort de la fiche', (
      WidgetTester tester,
    ) async {
      final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
      Widget fiche(OngletFiche actif) => Scaffold(
        body: Builder(
          builder: (BuildContext contexte) => Column(
            children: <Widget>[
              DisqueRetour(
                onPress: () => retourBureau(contexte, repli: Routes.tuteurFoyer),
              ),
              OngletsFiche(eleveId: _a1, actif: actif),
            ],
          ),
        ),
      );
      final GoRouter r = GoRouter(
        initialLocation: Routes.tuteurFoyer,
        routes: <RouteBase>[
          GoRoute(
            path: Routes.tuteurFoyer,
            builder: (BuildContext _, GoRouterState _) =>
                const Scaffold(body: Text('Foyer')),
          ),
          GoRoute(
            path: Routes.ficheElevePour(_a1),
            builder: (BuildContext _, GoRouterState _) =>
                fiche(OngletFiche.general),
          ),
          GoRoute(
            path: Routes.ficheEleveSousPage(_a1, 'finances'),
            builder: (BuildContext _, GoRouterState _) =>
                fiche(OngletFiche.finances),
          ),
        ],
      );
      addTearDown(r.dispose);
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp.router(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            routerConfig: r,
          ),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(r.push<void>(Routes.ficheElevePour(_a1)));
      await tester.pumpAndSettle();
      final int entrees = navigateur.entrees.length;

      Finder onglet(String libelle) => find.descendant(
        of: find.byKey(OngletsFiche.cle),
        matching: find.text(libelle),
      );
      await tester.tap(onglet(t.ficheEleve.onglets.finances));
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.ficheEleveSousPage(_a1, 'finances'));
      await tester.tap(onglet(t.ficheEleve.onglets.general));
      await tester.pumpAndSettle();
      await tester.tap(onglet(t.ficheEleve.onglets.finances));
      await tester.pumpAndSettle();
      // Trois onglets touches, aucune entree de plus (avant H19-G : une par
      // onglet ; le retour du navigateur les rejouait un a un).
      expect(navigateur.entrees, hasLength(entrees));

      // Un seul retour sort de la fiche, au Foyer.
      await tester.tap(find.byType(DisqueRetour));
      await tester.pumpAndSettle();
      expect(find.text('Foyer'), findsOneWidget);
      expect(navigateur.reculsDemandes, 1);
    });

    testWidgets('S2-15 : sur ordinateur, Echap ferme la page empilee, comme '
        'la fleche ; a l accueil, rien', (WidgetTester tester) async {
      RetourFermeFeuille.installer();
      addTearDown(RetourFermeFeuille.desinstaller);
      final GoRouter r = await monterRouteur(
        tester,
        Routes.tuteurAccueil,
        taille: const Size(1280, 800),
        planFil: planFilPour(sessionActive(AppRole.guardian)),
      );
      unawaited(r.push<void>(Routes.tuteurNotifications));
      await stabiliser(tester);
      expect(_ici(r), Routes.tuteurNotifications);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await stabiliser(tester);
      expect(_ici(r), Routes.tuteurAccueil);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await stabiliser(tester);
      expect(_ici(r), Routes.tuteurAccueil);
    });

    testWidgets('S2-16 : le glissement du bord appelle la fleche de la page '
        'affichee, et mene ou elle mene', (WidgetTester tester) async {
      final GoRouter r = await monterRouteur(
        tester,
        Routes.tuteurFoyer,
        planFil: planFilPour(sessionActive(AppRole.guardian)),
      );
      unawaited(r.push<void>(Routes.tuteurNotifications));
      await stabiliser(tester);
      // La fleche que lisent le bord, Echap et la touche retour est celle
      // que la page montre.
      expect(
        FlecheDePage.affichee(),
        same(tester.widget<DisqueRetour>(find.byType(DisqueRetour).last).onPress),
      );
      await _glisserDuBord(tester);
      expect(_ici(r), Routes.tuteurFoyer);
    });
  });

  group('Enseignant', () {
    testWidgets('S2-1 et S2-2 : le cahier ouvert depuis « A terminer » : la '
        'fleche recule a la liste, sans entree nouvelle ; le retour du '
        'navigateur ne rouvre pas le cahier', (WidgetTester tester) async {
      final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
      final GoRouter r = await _enseignant(tester, Routes.enseignantJournee);
      unawaited(r.push<void>(Routes.enseignantATerminer));
      await stabiliser(tester);
      await toucher(tester, find.textContaining('Al-Badr').first);
      expect(find.byType(CahierPage), findsOneWidget);
      final int entrees = navigateur.entrees.length;
      final int rang = navigateur.rang;

      await _fleche(tester);
      await stabiliser(tester);
      // Avant H19-G : la Journee, par une entree nouvelle.
      expect(_ici(r), Routes.enseignantATerminer);
      expect(find.byType(CahierPage), findsNothing);
      expect(navigateur.reculsDemandes, 1);
      expect(navigateur.entrees, hasLength(entrees));
      expect(navigateur.rang, rang - 1);
    });

    testWidgets('S2-9 : la fiche de la classe a la fleche d en-tete ; sans '
        'page d avant (rechargement), elle mene a Classes', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _enseignant(tester, Routes.groupePour(_groupe));
      expect(find.byType(FicheGroupePage), findsOneWidget);
      // Classes est allume : la fiche lui appartient.
      expect(_allume(tester), Routes.enseignantClasses);
      await _fleche(tester);
      expect(_ici(r), Routes.enseignantClasses);
      expect(find.byType(MesClassesPage), findsOneWidget);
    });

    testWidgets('S2-7 : le glissement du bord, sur une page hors des quatre '
        'onglets (la fiche de la classe)', (WidgetTester tester) async {
      final GoRouter r = await _enseignant(tester, Routes.enseignantJournee);
      unawaited(r.push<void>(Routes.groupePour(_groupe)));
      await stabiliser(tester);
      expect(find.byType(FicheGroupePage), findsOneWidget);
      await _glisserDuBord(tester);
      expect(_ici(r), Routes.enseignantJournee);
    });

    testWidgets('S3-2 : « Mes revenus » ouverte depuis Aujourd hui garde '
        'Aujourd hui allume, et la fleche y ramene', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _enseignant(tester, Routes.enseignantJournee);
      unawaited(r.push<void>(Routes.enseignantRevenusDepuisJournee));
      await stabiliser(tester);
      expect(_ici(r), Routes.enseignantRevenus);
      // Avant H19-G : Profil.
      expect(_allume(tester), Routes.enseignantJournee);
      await _fleche(tester);
      expect(_ici(r), Routes.enseignantJournee);
      expect(_allume(tester), Routes.enseignantJournee);
    });

    testWidgets('S2-6 et S2-7 (bureau) : « Mon compte » s empile sur la page '
        'du bureau ; la fleche et le glissement du bord y ramenent', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await _enseignantAvecBureau(tester, _bureau);
      expect(find.byType(AdminShell), findsOneWidget);
      // L'avis « Vous etes dans le bureau » (H19-E) couvre le haut : il part.
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      tester.widget<AdminShell>(find.byType(AdminShell)).onCompte();
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.compte);
      expect(r.canPop(), isTrue);
      await _fleche(tester);
      await tester.pumpAndSettle();
      // Avant H19-G : la premiere page du bureau, par remplacement.
      expect(_ici(r), _bureau);

      tester.widget<AdminShell>(find.byType(AdminShell)).onCompte();
      await tester.pumpAndSettle();
      expect(_ici(r), Routes.compte);
      await _glisserDuBord(tester);
      await tester.pumpAndSettle();
      expect(_ici(r), _bureau);
    });

    testWidgets('S3-4 : un retour refuse par la garde le dit, et l historique '
        'ne recule plus d un cran a chaque appui', (
      WidgetTester tester,
    ) async {
      final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
      RetourFermeFeuille.installer();
      RetourFermeFeuille.gardeContextes = true;
      RetourFermeFeuille.adresseVenueDAilleurs = (Uri _) => false;
      addTearDown(() {
        RetourFermeFeuille.gardeContextes = false;
        RetourFermeFeuille.adresseVenueDAilleurs =
            historique.adresseVenueDAilleurs;
        RetourFermeFeuille.desinstaller();
      });
      final GoRouter r = await _enseignantAvecBureau(
        tester,
        Routes.enseignantJournee,
      );
      r.go(_bureau);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      final List<String> avant = navigateur.adresses;
      final int rang = navigateur.rang;

      // Le retour du navigateur vers la Journee (un autre espace) : refuse.
      expect(await navigateur.retour(), isTrue);
      await tester.pumpAndSettle();
      expect(_ici(r), _bureau);
      expect(find.text(t.nav.espaces.dans.bureau), findsOneWidget);
      expect(find.text(t.nav.espaces.revenir.enseignant), findsOneWidget);
      // La garde rend sa place a l'historique (un pas en avant) au lieu
      // d'ecrire le bureau sur l'entree de la Journee : rien n'est perdu.
      expect(navigateur.avancesDemandees, 1);
      expect(navigateur.rang, rang);
      expect(navigateur.adresses, avant);

      // Un second appui : le meme refus, au meme endroit.
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(await navigateur.retour(), isTrue);
      await tester.pumpAndSettle();
      expect(_ici(r), _bureau);
      expect(navigateur.rang, rang);
      expect(navigateur.adresses, avant);
      expect(find.text(t.nav.espaces.dans.bureau), findsOneWidget);
    });
  });
}
