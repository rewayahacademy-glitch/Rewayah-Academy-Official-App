// NAV-FAMILLE-ENSEIGNANT (11/12/2026) : les criteres d'acceptation NAV-xx du
// pilote, sur le VRAI routeur (`support_routeur.dart`), tuteur (deux enfants
// de demonstration, A1 et A2) et enseignant. Contrat de navigation §3 et §4 :
// descendre empile, le retour rend la page d'avant (filtres, position,
// enfant choisi), a la racine d'un onglet l'Accueil, a l'Accueil rien.
//
// NAV-07 vit dans `test/features/foyer/fiche_eleve_finances_test.dart`
// (les finances de demonstration) et NAV-11 dans
// `test/features/accueil_famille/une_porte_test.dart` (le titulaire adulte).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/menu_filtre.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/accueil_famille/accueil_famille_page.dart';
import 'package:rewayah_academy/features/appareils/ajouter_enfant_page.dart';
import 'package:rewayah_academy/features/appareils/appairage_page.dart';
import 'package:rewayah_academy/features/classe_tuteur/classe_tuteur_page.dart';
import 'package:rewayah_academy/features/classe_tuteur/contexte_classe.dart'
    show cheminClasse;
import 'package:rewayah_academy/features/classe_tuteur/progression_classe_page.dart';
import 'package:rewayah_academy/features/creneaux/creneaux_page.dart';
import 'package:rewayah_academy/features/enseignant_classes/mes_classes_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_eleve_enseignant.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/nos_enseignants_page.dart';
import 'package:rewayah_academy/features/nos_enseignants/port_nos_enseignants.dart';
import 'package:rewayah_academy/features/nos_enseignants/routes_nos_enseignants.dart';
import 'package:rewayah_academy/features/notifications/non_lues.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';
import 'package:rewayah_academy/features/notifications/notifications_supabase_provider.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';
import 'package:rewayah_academy/features/profil_enseignant/profil_enseignant_page.dart';
import 'package:rewayah_academy/features/revenus_enseignant/entree_revenus.dart';
import 'package:rewayah_academy/features/revenus_enseignant/revenus_enseignant_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/detail_seance_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/donnees_historique.dart'
    show filtresSeancesProvider;
import 'package:rewayah_academy/features/suivi_foyer/suivi_foyer_page.dart';

import '../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../features/historique/support_historique.dart' hide seanceFictive;
import '../fixtures/ped_apres/faux_partage_pedagogique.dart';
import '../fixtures/tuteur/faux_capacites.dart' show FauxNotifications;
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../fixtures/tuteur/faux_seances_famille.dart' as famille;
import '../parcours/faux_service_offres.dart' show apprenantDeTest;
import '../support/cloche.dart';
import '../support/demo/enseignant_demo.dart';
import '../support/harnais.dart';
import '../support/rangee_plus.dart';
import '../support/tarifs_faux.dart';
import 'support_routeur.dart';

const String _a1 = 'foyer-a-eleve-1';
const String _a2 = 'foyer-a-eleve-2';

/// Monte le tuteur (foyer A : A1 et A2) sur le vrai routeur, avec le plan
/// du fil d'Ariane comme `RewayahApp`, l'Historique de demonstration, la
/// prochaine et la derniere seance de A1 et un compte rendu partage.
Future<GoRouter> _famille(
  WidgetTester tester, {
  String depart = Routes.tuteurAccueil,
  Size taille = const Size(390, 844),
  bool classeA2 = true,
  List<NotificationTuteur> notifications = const <NotificationTuteur>[],
  List<Override> extra = const <Override>[],
}) => monterHistorique(
  tester,
  depart: depart,
  taille: taille,
  plan: planFilPour(sessionActive(AppRole.guardian)),
  autres: <Override>[
    portSeancesFamilleProvider.overrideWithValue(
      famille.FauxSeancesFamille(
        seances: <SeanceFamille>[
          famille.seanceFictive(
            seanceId: 's-prochaine',
            debutUtc: famille.instantServeurFige.add(const Duration(hours: 3)),
            heureFoyer: famille.heureRendue('Europe/Paris', 'Paris', '19:00'),
          ),
          famille.seanceFictive(
            seanceId: 's-presente',
            debutUtc: famille.instantServeurFige.subtract(
              const Duration(days: 2),
            ),
            statut: StatutSeance.terminee,
            heureFoyer: famille.heureRendue(
              'Europe/Paris',
              'Paris',
              '18:00',
              date: 'Samedi 19 septembre',
            ),
          ),
        ],
      ),
    ),
    portClassesFoyerProvider.overrideWithValue(
      FauxClassesFoyer(
        classes: <ClasseFoyer>[
          ClasseFoyer(eleveId: _a1, classe: classeFictive()),
          if (classeA2)
            ClasseFoyer(
              eleveId: _a2,
              classe: classeFictive(
                groupeId: 'classe-b',
                libelle: 'Classe fictive B',
              ),
            ),
        ],
      ),
    ),
    portPartagePedagogiquePageProvider(),
    notificationsPagePortProvider.overrideWithValue(
      FauxNotifications(notifications: notifications),
    ),
    ...extra,
  ],
);

/// Une notification fictive qui mene a [destination].
NotificationTuteur _notification(String destination) => NotificationTuteur(
  id: 'n-1',
  titre: 'Notification fictive',
  date: DateTime.utc(2026, 9, 21, 15),
  destination: destination,
  lue: false,
);

/// Le compte rendu partage de A1 pour `s-presente` (lien vers sa classe).
Override portPartagePedagogiquePageProvider() =>
    portPartagePedagogiqueProvider.overrideWithValue(
      FauxPartagePedagogique()
        ..rapports[('s-presente', _a1)] = RapportSim(
          contenu: const CompteRenduFamille(
            etat: EtatCompteRendu.partage,
            travaille: 'Sourate fictive, versets 1 a 10',
            appreciation: 'Appreciation fictive.',
          ),
        ),
    );

String? _choisi(WidgetTester tester) =>
    tester.widget<SelecteurProfils>(find.byType(SelecteurProfils)).selectionId;

Future<void> _retour(WidgetTester tester) async {
  await tester.tap(find.byType(DisqueRetour).last);
  await stabiliser(tester);
}

Future<void> _glisserDuBord(WidgetTester tester, {bool droite = false}) async {
  final double largeur =
      tester.view.physicalSize.width / tester.view.devicePixelRatio;
  await tester.timedDragFrom(
    Offset(droite ? largeur - 4 : 4, 400),
    Offset(droite ? -220 : 220, 0),
    const Duration(milliseconds: 300),
  );
  await stabiliser(tester);
}

Finder _ligneHistorique(String seanceId) =>
    find.byKey(ValueKey<String>('seance-$seanceId-$_a1'));

Future<void> _detailsDerniereSeance(WidgetTester tester) =>
    toucher(tester, find.text(t.tuteur.accueil.detailsSeance));

/// Monte l'enseignant de demonstration (An-Nour, Yusuf et Mariam).
Future<GoRouter> _enseignant(
  WidgetTester tester,
  String depart, {
  List<NotificationTuteur> notifications = const <NotificationTuteur>[],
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
    ..membresRendus = <String, List<MembreSeance>>{
      _groupe: <MembreSeance>[
        membreDeTest(studentId: 'demo-eleve-yusuf', prenom: 'Yusuf'),
        membreDeTest(
          studentId: 'demo-eleve-mariam',
          identifiant: 'RA-0002',
          prenom: 'Mariam',
        ),
      ],
    },
  surcharges: <Override>[
    profilEnseignantProvider.overrideWith(
      (Ref _) async => DonneesEnseignantDemo.profil,
    ),
    notificationsPagePortProvider.overrideWithValue(
      FauxNotifications(notifications: notifications),
    ),
  ],
);

const String _groupe = 'demo-classe-an-nour';

/// LIEN-NOS-ENSEIGNANTS : une vitrine de demonstration (deux places).
class _VitrineFausse implements PortVitrine {
  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async => PageVitrine(
    sujet: SujetVitrine(
      prenom: 'Mariam',
      typePublic: 'enfant',
      fuseau: fuseau ?? 'Europe/Paris',
      modeVoeu: ModeVoeuVitrine.inconnu,
      voeu: const <CreneauVoeu>[],
      prerequis: const <PrerequisVitrine>[],
    ),
    cartes: <CarteVitrine>[
      for (final (String, int) c in <(String, int)>[('k-a', 17), ('k-b', 18)])
        CarteVitrine(
          jeton: c.$1,
          sorte: SorteCarteVitrine.cellule,
          etat: EtatCarteVitrine.place,
          langue: 'francais',
          cote: CoteVitrine.filles,
          nbEnseignants: 12,
          creneaux: <CreneauVitrine>[
            for (final int j in <int>[2, 4, 6])
              CreneauVitrine(jour: j, heure: c.$2, duree: 60),
          ],
        ),
    ],
    suite: SuiteVitrine.autres,
  );

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
  }) async => const ChoixVitrine.reussi();

  @override
  Future<void> renseignerGenre({
    required String eleveId,
    required String genre,
    required String cle,
  }) async {}
}

/// Une liste d'enseignantes de demonstration.
class _ProfsFaux implements PortNosEnseignants {
  @override
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille = taillePageVitrine,
  }) async => PageCurseur<EnseignantVitrine>(
    lignes: const <EnseignantVitrine>[
      EnseignantVitrine(
        id: 'demo-1',
        prenom: 'Aminata',
        initiale: 'D',
        genre: 'female',
        langues: <String>['francais'],
        fuseau: 'Africa/Dakar',
      ),
    ],
    total: 1,
    suivant: null,
    taille: taille,
  );

  @override
  Future<ValeursFiltresVitrine> filtres() async => const ValeursFiltresVitrine(
    total: 1,
    genres: <String>['female', 'male'],
    langues: <String>['francais'],
    fuseaux: <String>['Africa/Dakar'],
  );

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async => null;
}

/// LIEN-NOS-ENSEIGNANTS : le parcours de A2 sur le vrai routeur, jusqu'a la
/// carte `k-a` choisie.
Future<GoRouter> _versCarteChoisie(WidgetTester tester) async {
  final GoRouter routeur = await _famille(
    tester,
    classeA2: false,
    extra: <Override>[
      portVitrineProvider.overrideWithValue(_VitrineFausse()),
      portNosEnseignantsProvider.overrideWithValue(_ProfsFaux()),
      surchargeTarifs(),
      parcoursFoyerProvider.overrideWith(
        (Ref _) async => <ParcoursApprenant>[
          apprenantDeTest(
            eleveId: _a2,
            prenom: 'Élève A2',
            cohorte: 'enfant_6_9',
            langue: 'francais',
            onboardingFaitLe: DateTime(2026, 9, 20),
          ),
        ],
      ),
    ],
  );
  await stabiliser(tester);
  // Le parcours de A2 (profil rempli : il s'ouvre sur le choix du creneau).
  unawaited(routeur.push(Routes.parcoursPour(_a2)));
  await stabiliser(tester);
  for (final int j in <int>[2, 4, 6]) {
    await toucher(tester, find.byKey(ValueKey<String>('vitrine-jour-$j')));
  }
  await toucher(tester, find.text(t.commun.continuer));
  await tester.enterText(
    find.descendant(
      of: find.byKey(ChampHeure.champKey),
      matching: find.byType(TextField),
    ),
    '17',
  );
  await stabiliser(tester);
  await toucher(tester, find.text(t.vitrine.chercher));
  await tester.pump(AppMouvement.vitrineRechercheMin);
  await stabiliser(tester);
  await toucher(tester, find.byKey(const ValueKey<String>('carte-k-a')));
  return routeur;
}

void main() {
  group('Famille', () {
    testWidgets('NAV-01 : Accueil -> detail de la seance de A1 ; la fleche '
        'rend l Accueil, A1 toujours choisi', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(tester);
      expect(_choisi(tester), _a1);
      await _detailsDerniereSeance(tester);
      expect(find.byType(DetailSeancePage), findsOneWidget);
      expect(lieu(routeur), startsWith(Routes.seancePour('s-presente')));
      await _retour(tester);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.tuteurAccueil);
      expect(_choisi(tester), _a1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NAV-02 : le meme parcours, retour par un glissement depuis '
        'le bord de debut', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(tester);
      await _detailsDerniereSeance(tester);
      expect(find.byType(DetailSeancePage), findsOneWidget);
      await _glisserDuBord(tester);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.tuteurAccueil);
      expect(_choisi(tester), _a1);
    });

    testWidgets('NAV-03 : choisir A2 met ?eleve= dans l adresse ; recharger '
        'cette adresse garde A2', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(tester);
      await toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      await stabiliser(tester);
      expect(lieu(routeur), '${Routes.tuteurAccueil}?eleve=$_a2');
      expect(_choisi(tester), _a2);
      // Pas de marche de retour par enfant : l'adresse est remplacee.
      expect(routeur.canPop(), isFalse);

      // Recharger : un routeur neuf, une memoire neuve, la meme adresse.
      await _famille(tester, depart: lieu(routeur));
      await stabiliser(tester);
      expect(_choisi(tester), _a2);
    });

    // H5-H6 (17/12/2026, FAM-6) : le retour ne change jamais d'enfant ;
    // seul le selecteur, qui nomme l'enfant, le fait.
    testWidgets('FAM-6 : a l Accueil (A2), le retour du systeme et le '
        'glissement du bord ne changent ni de page ni d enfant', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: '${Routes.tuteurAccueil}?eleve=$_a2',
      );
      await stabiliser(tester);
      expect(_choisi(tester), _a2);
      await tester.binding.handlePopRoute();
      await stabiliser(tester);
      await _glisserDuBord(tester);
      expect(lieu(routeur), '${Routes.tuteurAccueil}?eleve=$_a2');
      expect(_choisi(tester), _a2);
    }, variant: TargetPlatformVariant.all());

    testWidgets('FAM-6 (navigateur) : revenir a l adresse de l enfant d avant '
        'ne change pas d enfant ; le selecteur, lui, en change', (
      WidgetTester tester,
    ) async {
      RetourFermeFeuille.installer();
      RetourFermeFeuille.gardeContextes = true;
      addTearDown(() {
        RetourFermeFeuille.gardeContextes = false;
        RetourFermeFeuille.desinstaller();
      });
      final GoRouter routeur = await _famille(
        tester,
        depart: '${Routes.tuteurAccueil}?eleve=$_a1',
      );
      await stabiliser(tester);
      Finder profil(String nom) => find.descendant(
        of: find.byType(SelecteurProfils),
        matching: find.text(nom),
      );
      await toucher(tester, profil('Élève A2'));
      await stabiliser(tester);
      expect(_choisi(tester), _a2);
      expect(
        await tester.binding.handlePushRoute(
          '${Routes.tuteurAccueil}?eleve=$_a1',
        ),
        isTrue,
      );
      await stabiliser(tester);
      expect(lieu(routeur), '${Routes.tuteurAccueil}?eleve=$_a2');
      expect(_choisi(tester), _a2);

      await toucher(tester, profil('Élève A1'));
      await stabiliser(tester);
      expect(_choisi(tester), _a1);
    });

    testWidgets('NAV-04 : Accueil (A2) -> Finances -> retour : l Accueil, A2 '
        'choisi', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: '${Routes.tuteurAccueil}?eleve=$_a2',
      );
      await stabiliser(tester);
      expect(_choisi(tester), _a2);
      await toucher(tester, find.byKey(AccueilFamillePage.financesKey));
      expect(find.byType(FinancesElevePage), findsOneWidget);
      expect(lieu(routeur), Routes.ficheEleveSousPage(_a2, 'finances'));
      await _retour(tester);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      expect(lieu(routeur), '${Routes.tuteurAccueil}?eleve=$_a2');
      expect(_choisi(tester), _a2);
    });

    // H19-F (S1-07, directeur 18/12/2026 : « ratisser large ») : l'enfant
    // choisi a un seul detenteur ; l'onglet Accueil ne defait plus le choix
    // fait dans Suivi, et l'adresse de chaque page le dit.
    testWidgets('H19-F S1-07 : A2 choisi dans Suivi reste choisi au retour sur '
        'l Accueil (ouvert sur A1), puis dans Suivi ; les adresses le disent', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: '${Routes.tuteurAccueil}?eleve=$_a1',
      );
      await stabiliser(tester);
      expect(_choisi(tester), _a1);
      await toucherDestination(tester, t.nav.tuteur.suivi);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(_choisi(tester), _a1);
      expect(lieu(routeur), '${Routes.tuteurSuivi}?eleve=$_a1');
      await toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      await stabiliser(tester);
      expect(_choisi(tester), _a2);
      expect(lieu(routeur), '${Routes.tuteurSuivi}?eleve=$_a2');
      // Pas de marche de retour par enfant.
      expect(routeur.canPop(), isFalse);

      await toucherDestination(tester, t.nav.tuteur.accueil);
      await stabiliser(tester);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      expect(_choisi(tester), _a2);
      expect(lieu(routeur), '${Routes.tuteurAccueil}?eleve=$_a2');

      await toucherDestination(tester, t.nav.tuteur.suivi);
      await stabiliser(tester);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(_choisi(tester), _a2);
      expect(lieu(routeur), '${Routes.tuteurSuivi}?eleve=$_a2');
    });

    // H19-F (S1-08) : la demande de l'adresse est relue a chaque ouverture.
    testWidgets('H19-F S1-08 : Suivi deja ouvert sur A1 ; « Historique » de la '
        'Classe de A2 montre A2 et sa classe', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurSuivi,
      );
      await stabiliser(tester);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(_choisi(tester), _a1);
      await toucherDestination(tester, t.nav.tuteur.accueil);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      // La Classe de A2, posee sur l'Accueil (une notification, un lien).
      unawaited(routeur.push(cheminClasse('classe-b', _a2)));
      await stabiliser(tester);
      expect(find.byType(ClasseTuteurPage), findsOneWidget);
      await toucher(tester, find.text(t.classe.historique));
      await stabiliser(tester);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(_choisi(tester), _a2);
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byType(SuiviFoyerPage)),
      );
      expect(conteneur.read(filtresSeancesProvider).classeId, 'classe-b');
      expect(routeur.state.uri.path, Routes.tuteurSuivi);
      expect(routeur.state.uri.queryParameters['eleve'], _a2);
    });

    testWidgets('NAV-05 : Historique filtre et defile -> une seance -> '
        'retour : memes filtres, meme position', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurSuivi,
        taille: const Size(390, 600),
      );
      await ouvrirMenuFiltre(
        tester,
        find.byWidgetPredicate(
          (Widget w) =>
              w is MenuFiltre && w.libelle == t.historique.filtres.periode,
        ),
      );
      await tester.tap(find.text(t.historique.filtres.septJours).last);
      await stabiliser(tester);
      await fermerPlus(tester);
      expect(_ligneHistorique('s-non-tenue'), findsNothing);
      final Finder cible = _ligneHistorique('s-coupure');
      await tester.ensureVisible(cible);
      await stabiliser(tester);
      final ScrollableState page = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SuiviFoyerPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final double avant = page.position.pixels;
      expect(avant, greaterThan(0), reason: 'la liste a defile');
      await tester.tap(cible);
      await stabiliser(tester);
      expect(find.byType(DetailSeancePage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.tuteurSuivi);
      final ScrollableState apres = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SuiviFoyerPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect((apres.position.pixels - avant).abs(), lessThanOrEqualTo(72));
      expect(_ligneHistorique('s-non-tenue'), findsNothing);
      expect(_ligneHistorique('s-coupure'), findsOneWidget);
    });

    testWidgets('NAV-06 : Historique -> compte rendu -> sa classe ; retour, '
        'compte rendu ; retour, Historique', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurSuivi,
        taille: const Size(390, 1800),
      );
      await toucher(tester, _ligneHistorique('s-presente'));
      expect(find.byType(DetailSeancePage), findsOneWidget);
      // « Voir la progression » : la page de la classe de l'enfant.
      await toucher(
        tester,
        find.text(t.historique.compteRendu.voirProgression),
      );
      expect(find.byType(ProgressionClassePage), findsOneWidget);
      expect(lieu(routeur), contains('eleve=$_a1'));
      await _retour(tester);
      expect(find.byType(DetailSeancePage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.tuteurSuivi);
    });

    testWidgets('NAV-08 : la cloche depuis l Accueil puis depuis l '
        'Historique : le retour rend la page d ou l on vient', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _famille(tester);
      await tester.tap(find.byType(ClocheCoquille).first);
      await toucherVoirTout(tester);
      expect(find.byType(NotificationsPage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.tuteurAccueil);

      await toucherDestination(tester, t.nav.tuteur.suivi);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      await tester.tap(find.byType(ClocheCoquille).first);
      await toucherVoirTout(tester);
      expect(find.byType(NotificationsPage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.tuteurSuivi);
    });

    testWidgets('NAV-09 : chaque onglet garde sa pile (Suivi -> '
        'seance, Accueil, Historique : la seance)', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurSuivi,
      );
      await toucher(tester, _ligneHistorique('s-presente'));
      expect(find.byType(DetailSeancePage), findsOneWidget);
      await toucherDestination(tester, t.nav.tuteur.accueil);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      await toucherDestination(tester, t.nav.tuteur.suivi);
      expect(find.byType(DetailSeancePage), findsOneWidget);
      expect(lieu(routeur), startsWith(Routes.seancePour('s-presente')));
    });

    testWidgets('NAV-10 : racine du Foyer, retour systeme -> Compte (son '
        'parent) ; a l Accueil, retour -> rien', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurFoyer,
      );
      expect(find.byType(FoyerPage), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await stabiliser(tester);
      expect(lieu(routeur), Routes.tuteurCompte);
      routeur.go(Routes.tuteurAccueil);
      await stabiliser(tester);
      await tester.binding.handlePopRoute();
      await stabiliser(tester);
      expect(lieu(routeur), Routes.tuteurAccueil);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
    });

    testWidgets('NAV-10 bis : la fleche de la racine du Foyer mene a Compte', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurFoyer,
      );
      await toucher(tester, find.byType(DisqueRetour));
      expect(lieu(routeur), Routes.tuteurCompte);
    });

    group('Feuille du bas', () {
      Future<void> ouvrirFeuille(WidgetTester tester) async {
        unawaited(
          AppBottomSheet.ouvrir<void>(
            tester.element(find.byType(AccueilFamillePage)),
            titre: 'Feuille longue',
            constructeur: (BuildContext _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < 40; i++)
                  SizedBox(height: 72, child: Text('Ligne $i')),
              ],
            ),
          ),
        );
        await stabiliser(tester);
        expect(find.byType(AppBottomSheet), findsOneWidget);
      }

      ScrollableState defilement(WidgetTester tester) =>
          tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(AppBottomSheet),
                  matching: find.byType(Scrollable),
                )
                .first,
          );

      testWidgets('NAV-12 : contenu en haut, glisser vers le bas depuis le '
          'milieu ferme ; contenu au milieu, il defile et la feuille reste', (
        WidgetTester tester,
      ) async {
        await _famille(tester);
        await ouvrirFeuille(tester);
        final ScrollableState etat = defilement(tester);
        etat.position.jumpTo(600);
        await stabiliser(tester);
        await tester.timedDragFrom(
          tester.getRect(find.byType(AppBottomSheet)).center,
          const Offset(0, 300),
          const Duration(milliseconds: 300),
        );
        await stabiliser(tester);
        expect(find.byType(AppBottomSheet), findsOneWidget);
        expect(defilement(tester).position.pixels, lessThan(600));

        defilement(tester).position.jumpTo(0);
        await stabiliser(tester);
        await tester.timedDragFrom(
          tester.getRect(find.byType(AppBottomSheet)).center,
          const Offset(0, 400),
          const Duration(milliseconds: 300),
        );
        await stabiliser(tester);
        expect(find.byType(AppBottomSheet), findsNothing);
        expect(find.byType(AccueilFamillePage), findsOneWidget);
      });

      testWidgets('NAV-13 : retour du navigateur, la feuille se ferme, la '
          'page reste', (WidgetTester tester) async {
        RetourFermeFeuille.installer();
        addTearDown(RetourFermeFeuille.desinstaller);
        final GoRouter routeur = await _famille(tester);
        await ouvrirFeuille(tester);
        await tester.binding.handlePushRoute(Routes.tuteurFoyer);
        await stabiliser(tester);
        expect(find.byType(AppBottomSheet), findsNothing);
        expect(find.byType(AccueilFamillePage), findsOneWidget);
        expect(routeur.state.uri.path, Routes.tuteurAccueil);
      });
    });

    testWidgets('NAV-14 : en arabe, le retour part du bord droit ; le bord '
        'gauche ne fait rien', (WidgetTester tester) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        Routes.tuteurFoyer,
        planFil: planFilPour(sessionActive(AppRole.guardian)),
        direction: TextDirection.rtl,
      );
      await _glisserDuBord(tester);
      expect(lieu(routeur), Routes.tuteurFoyer);
      await _glisserDuBord(tester, droite: true);
      expect(lieu(routeur), Routes.tuteurCompte);
    });

    testWidgets('NAV-15 : glisser dans un carrousel horizontal le fait '
        'defiler, sans retour', (WidgetTester tester) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        Routes.tuteurFoyer,
        planFil: planFilPour(sessionActive(AppRole.guardian)),
      );
      final ScrollController carrousel = ScrollController(
        initialScrollOffset: 300,
      );
      addTearDown(carrousel.dispose);
      // Un carrousel pose dans la page, sous la coquille (le meme chemin de
      // notifications qu'un carrousel d'un ecran), contre le bord de debut.
      final OverlayState couche = tester.state<OverlayState>(
        find
            .descendant(
              of: find.byKey(cleBordRetour),
              matching: find.byType(Overlay),
            )
            .first,
      );
      final OverlayEntry entree = OverlayEntry(
        builder: (BuildContext _) => Positioned(
          left: 0,
          right: 0,
          top: 360,
          height: 80,
          child: ListView(
            controller: carrousel,
            scrollDirection: Axis.horizontal,
            children: <Widget>[
              for (int i = 0; i < 30; i++)
                SizedBox(width: 100, child: Text('Carte $i')),
            ],
          ),
        ),
      );
      couche.insert(entree);
      addTearDown(entree.remove);
      await tester.pump();
      await _glisserDuBord(tester);
      expect(carrousel.offset, lessThan(300), reason: 'le carrousel a defile');
      expect(lieu(routeur), Routes.tuteurFoyer);
    });

    testWidgets('NAV-20 (tuteur) : toucher une notification de la cloche '
        'empile son objet ; le retour rend la page d ou l on a ouvert la '
        'cloche', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurSuivi,
        notifications: <NotificationTuteur>[
          _notification(Routes.ficheElevePour(_a1)),
        ],
      );
      await tester.tap(find.byType(ClocheCoquille).first);
      await stabiliser(tester);
      await toucher(tester, find.text('Notification fictive').last);
      expect(lieu(routeur), Routes.ficheElevePour(_a1));
      await _retour(tester);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.tuteurSuivi);
    });

    testWidgets('NAV-21 : depuis l Accueil, Ajouter un profil, Connecter un '
        'appareil, Choisir un creneau et Finances : le retour rend l '
        'Accueil', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(tester, classeA2: false);
      Future<void> allerRetour(Finder cible, Type page) async {
        await toucher(tester, cible);
        expect(find.byType(page), findsOneWidget, reason: '$page');
        await _retour(tester);
        expect(
          find.byType(AccueilFamillePage),
          findsOneWidget,
          reason: '$page',
        );
        expect(routeur.state.uri.path, Routes.tuteurAccueil, reason: '$page');
      }

      // « Ajouter » de la rangee des profils.
      await tester.tap(
        find
            .descendant(
              of: find.byType(SelecteurProfils),
              matching: find.text(t.commun.selecteurProfils.ajouter),
            )
            .first,
      );
      await stabiliser(tester);
      expect(find.byType(AjouterEnfantPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await stabiliser(tester);
      expect(find.byType(AccueilFamillePage), findsOneWidget);

      await allerRetour(
        find.text(t.tuteur.accueil.connecterAppareil).first,
        AppairagePage,
      );
      await allerRetour(
        find.byKey(AccueilFamillePage.financesKey),
        FinancesElevePage,
      );
      // A2 sans classe : « Voir les horaires » ouvre le choix d'un creneau.
      await toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      await stabiliser(tester);
      await allerRetour(
        find.text(t.parcours.voirHoraires).last,
        ParcoursOffresPage,
      );
      expect(_choisi(tester), _a2);
    });

    testWidgets('NAV-23 : le Foyer est une branche cachee, Compte reste allume '
        'et garde la pile du Foyer', (WidgetTester tester) async {
      final GoRouter routeur = await _famille(
        tester,
        depart: Routes.tuteurFoyer,
      );
      await toucher(tester, find.text('Élève A1').first);
      expect(lieu(routeur), Routes.ficheElevePour(_a1));
      await toucherDestination(tester, t.nav.tuteur.accueil);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
      await toucherDestination(tester, t.nav.tuteur.compte);
      expect(lieu(routeur), Routes.tuteurCompte);
    });

    testWidgets('NAV-26 : une lecture plein ecran (recu, politique) se ferme '
        'en la glissant vers le bas', (WidgetTester tester) async {
      await _famille(tester);
      unawaited(
        AppBottomSheet.ouvrirLecture<void>(
          tester.element(find.byType(AccueilFamillePage)),
          titre: 'Recu fictif',
          libelleFermer: t.commun.fermer,
          constructeur: (BuildContext _) => const Text('Contenu fictif'),
        ),
      );
      await stabiliser(tester);
      expect(find.text('Recu fictif'), findsOneWidget);
      await tester.timedDragFrom(
        const Offset(195, 300),
        const Offset(0, 500),
        const Duration(milliseconds: 300),
      );
      await stabiliser(tester);
      expect(find.text('Recu fictif'), findsNothing);
      expect(find.byType(AccueilFamillePage), findsOneWidget);
    });
    // LIEN-NOS-ENSEIGNANTS : « Nos enseignants » est ouvert depuis le choix
    // d'un creneau (branche Foyer) alors que sa route est sous le Compte : le
    // retour (fleche et retour systeme) rend la meme carte choisie, et la
    // barre ne change pas d'onglet.
    testWidgets('NOS-ENSEIGNANTS : le lien de la carte choisie, retour fleche '
        'et retour systeme', (WidgetTester tester) async {
      final GoRouter routeur = await _versCarteChoisie(tester);
      final String avant = lieu(routeur);
      expect(avant, Routes.parcoursPour(_a2));
      const Key lien = ValueKey<String>('carte-lien-enseignants-k-a');

      Future<void> ouvrirPuisRevenir(Future<void> Function() retour) async {
        await toucher(tester, find.byKey(lien));
        expect(find.byKey(NosEnseignantsPage.clePage), findsOneWidget);
        // Le filtre de genre de la classe est pose.
        expect(find.text(t.nosEnseignants.filtres.femmes), findsWidgets);
        await retour();
        expect(find.byKey(NosEnseignantsPage.clePage), findsNothing);
        expect(lieu(routeur), avant);
        expect(find.byType(ParcoursOffresPage), findsOneWidget);
        expect(find.byKey(lien), findsOneWidget);
        expect(find.text(t.vitrine.placeChoisie), findsOneWidget);
        expect(find.text(t.vitrine.choisir), findsOneWidget);
        // Onglet inchange : le Foyer reste celui de la barre.
        expect(find.byType(NavShell), findsOneWidget);
      }

      await ouvrirPuisRevenir(() => _retour(tester));
      await ouvrirPuisRevenir(() async {
        await tester.binding.handlePopRoute();
        await stabiliser(tester);
      });
    });
  });

  group('Capture : LIEN-NOS-ENSEIGNANTS (vrai routeur)', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    testWidgets('liste ouverte filtree', (WidgetTester tester) async {
      masquerRubanDebug();
      final GoRouter routeur = await _versCarteChoisie(tester);
      debugPrint(
        'PNG ${await capturerVue(tester, 'LIEN-NOS-ENSEIGNANTS/reel_apres_carte_choisie_390x844')}',
      );
      await toucher(
        tester,
        find.byKey(const ValueKey<String>('carte-lien-enseignants-k-a')),
      );
      debugPrint(
        'PNG ${await capturerVue(tester, 'LIEN-NOS-ENSEIGNANTS/liste_ouverte_filtree_390x844')}',
      );
      expect(lieu(routeur), startsWith(RoutesNosEnseignants.listeTuteur));
    });
  });

  group('Enseignant', () {
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1280, 800),
    ]) {
      testWidgets('NAV-16 (${taille.width.toInt()}) : Journee -> Classe -> '
          'eleve ; retour, la Classe ; retour, la Journee', (
        WidgetTester tester,
      ) async {
        final GoRouter routeur = await _enseignant(
          tester,
          Routes.enseignantJournee,
          taille: taille,
        );
        expect(find.byType(JourneePage), findsOneWidget);
        unawaited(routeur.push(Routes.groupePour(_groupe)));
        await stabiliser(tester);
        expect(find.byType(FicheGroupePage), findsOneWidget);
        await toucher(tester, find.text('Yusuf').first);
        expect(find.byType(FicheEleveEnseignant), findsWidgets);
        await tester.binding.handlePopRoute();
        await stabiliser(tester);
        expect(find.byType(FicheEleveEnseignant), findsNothing);
        expect(find.byType(FicheGroupePage), findsOneWidget);
        await tester.binding.handlePopRoute();
        await stabiliser(tester);
        expect(find.byType(JourneePage), findsOneWidget);
        expect(routeur.state.uri.path, Routes.enseignantJournee);
      });
    }

    testWidgets('NAV-17 : Classes -> une Classe -> retour : Classes, a la '
        'meme position', (WidgetTester tester) async {
      final GoRouter routeur = await _enseignant(
        tester,
        Routes.enseignantClasses,
      );
      expect(find.byType(MesClassesPage), findsOneWidget);
      await toucher(tester, find.textContaining('An-Nour').first);
      expect(find.byType(FicheGroupePage), findsOneWidget);
      // H19-G (enseignant S2-9) : la fleche d'en-tete de la fiche.
      await _retour(tester);
      expect(find.byType(MesClassesPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.enseignantClasses);
      expect(find.textContaining('An-Nour'), findsWidgets);
    });

    testWidgets('NAV-18 : Revenus et Disponibilites depuis le Compte, '
        'Revenus depuis la Journee, la cloche depuis la Journee et depuis '
        'Classes : le retour rend la page d ou l on vient', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _enseignant(
        tester,
        Routes.enseignantProfil,
      );
      await toucher(tester, find.byKey(ProfilEnseignantPage.revenusKey));
      expect(find.byType(RevenusEnseignantPage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(ProfilEnseignantPage), findsOneWidget);

      await toucher(tester, find.byKey(ProfilEnseignantPage.disponibilitesKey));
      expect(find.byType(CreneauxPage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(ProfilEnseignantPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.enseignantProfil);

      routeur.go(Routes.enseignantJournee);
      await stabiliser(tester);
      await toucher(tester, find.byKey(EntreeRevenus.cleLien));
      expect(find.byType(RevenusEnseignantPage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(JourneePage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.enseignantJournee);

      await tester.tap(find.byType(ClocheCoquille).first);
      await toucherVoirTout(tester);
      expect(find.byType(NotificationsPage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(JourneePage), findsOneWidget);

      routeur.go(Routes.enseignantClasses);
      await stabiliser(tester);
      await tester.tap(find.byType(ClocheCoquille).first);
      await toucherVoirTout(tester);
      expect(find.byType(NotificationsPage), findsOneWidget);
      await _retour(tester);
      expect(find.byType(MesClassesPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.enseignantClasses);
      expect(find.byKey(NavShell.barreBasseKey), findsOneWidget);
    });

    testWidgets('NAV-20 (enseignant) : toucher une notification de la cloche '
        'empile son objet ; le retour rend la page d ou l on a ouvert la '
        'cloche', (WidgetTester tester) async {
      final GoRouter routeur = await _enseignant(
        tester,
        Routes.enseignantClasses,
        notifications: <NotificationTuteur>[
          _notification(Routes.groupePour(_groupe)),
        ],
      );
      await tester.tap(find.byType(ClocheCoquille).first);
      await stabiliser(tester);
      await toucher(tester, find.text('Notification fictive').last);
      expect(find.byType(FicheGroupePage), findsOneWidget);
      // H19-G (enseignant S2-9) : la fleche d'en-tete de la fiche.
      await _retour(tester);
      expect(find.byType(MesClassesPage), findsOneWidget);
      expect(routeur.state.uri.path, Routes.enseignantClasses);
    });

    testWidgets('NAV-25 (Journee) : les listes de la Journee (alertes, '
        'remplacements, a terminer) empilees ; le retour rend la Journee', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _enseignant(
        tester,
        Routes.enseignantJournee,
      );
      for (final String liste in <String>[
        Routes.enseignantRemplacements,
        Routes.enseignantAlertes,
        Routes.enseignantATerminer,
      ]) {
        unawaited(routeur.push(liste));
        await stabiliser(tester);
        expect(routeur.state.uri.path, liste);
        await _retour(tester);
        expect(find.byType(JourneePage), findsOneWidget, reason: liste);
        expect(routeur.state.uri.path, Routes.enseignantJournee);
      }
    });
  });
}
