// L'accueil de l'eleve adulte, atteint depuis la VRAIE coquille adulte en
// tapant la VRAIE destination « Accueil » (K-07), puis ses etats.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderOrFamily;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart'
    show parcoursFoyerProvider;
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/reseau/etat_sans_donnees.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart';
import 'package:rewayah_academy/core/tc_parcours/port_travail_a_venir.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/grille_bento.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/acces_finance/acces_finance.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/accueil_adulte/historique_seances_adulte_page.dart';
import 'package:rewayah_academy/features/cartes_eleve/carte_rendez_vous.dart';
import 'package:rewayah_academy/features/foyer/photo_eleve.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/carte_session.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/emplacements_groupe.dart';

import '../../capture/outil_capture.dart'
    show
        capturer,
        chargerPolicesDuDepot,
        fixerVueCapture,
        hoteCapture,
        sautSansCapture;
import '../../router/support_routeur.dart';
import '../../support/annonces.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/demo/adulte_demo.dart';
import '../../support/demo/classe_demo.dart';
import '../../support/demo/demo_adulte_page.dart';
import '../../support/demo/demo_classe_page.dart'
    show EcranPreparationEleveDemo, routesDemoClasse, surchargesEleveDemo;
import '../../support/destination_nav.dart';
import '../../support/harnais.dart';
import '../../support/hors_ligne_une_fois.dart';

/// Aucune action avant le prochain cours.
class _AucunTravail implements PortTravailAVenir {
  const _AucunTravail();

  @override
  Future<List<SlotAction>> avantProchainCours({
    required String groupeId,
    String? studentId,
  }) async => const <SlotAction>[];
}

/// Un adulte connecte, pour l'etat sans Classe.
class _AdulteConnecte extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.guardian,
    profileId: 'adulte-soi',
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}

void main() {
  Widget app({required Widget child, List<Override> overrides = const []}) =>
      ProviderScope(
        overrides: overrides,
        child: TranslationProvider(
          child: MaterialApp(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: AppLocale.fr.flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: child,
          ),
        ),
      );

  Future<void> monterCoquille(
    WidgetTester tester,
    String depart, {
    double echelle = 1,
    TextDirection? direction,
    List<Override> surcharges = const <Override>[],
  }) async {
    final GoRouter routeur = GoRouter(
      initialLocation: depart,
      routes: routesDemoAdulte('dev'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: surcharges,
        child: TranslationProvider(
          child: MaterialApp.router(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: AppLocale.fr.flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            // Sans echelle ni sens demandes, l'application reste telle quelle.
            builder: echelle == 1 && direction == null
                ? null
                : (BuildContext c, Widget? app) => MediaQuery(
                    data: MediaQuery.of(c)
                        .copyWith(textScaler: TextScaler.linear(echelle)),
                    child: Directionality(
                      textDirection: direction ?? TextDirection.ltr,
                      child: app!,
                    ),
                  ),
            routerConfig: routeur,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void taille(WidgetTester tester, Size s) {
    tester.view.physicalSize = s;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('la destination Accueil de la coquille ouvre le vrai accueil', (
    WidgetTester tester,
  ) async {
    taille(tester, const Size(390, 844));
    // Depart d'une autre destination : Ma classe.
    await monterCoquille(tester, adresseDemoAdulte(EcranDemoAdulte.maClasse));
    expect(find.byType(AccueilAdultePage), findsNothing);

    await tester.tap(destinationNav(t.adulte.nav.accueil));
    await tester.pumpAndSettle();

    expect(tester.widget<NavShell>(find.byType(NavShell)).indexActif, 0);
    expect(find.byType(AccueilAdultePage), findsOneWidget);
    expect(
      find.text(t.adulte.accueil.salutation(prenom: 'Mamadou')),
      findsOneWidget,
    );
    // L'heure du cours en grand ouvre la carte (cartes, 24/12/2026).
    expect(find.byKey(EnTeteRendezVous.heureKey), findsOneWidget);
    expect(find.byType(CarteSession), findsOneWidget);
    // Avant le prochain cours : trois actions au plus, celles des donnees.
    expect(find.byType(EmplacementAvantProchainCours), findsOneWidget);
    for (final a in DonneesClasseDemo.actions) {
      expect(find.text(a.libelle), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.byType(BlocBibliotheque),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(DonneesAdulteDemo.ligneParcours), findsOneWidget);
    // K-42 point 4 : chaque seance passee, sa date puis une seule ligne ; la
    // Classe et l'enseignant ne sont pas repetes.
    final Finder dernieres = find.byKey(
      const ValueKey<String>('accueil-adulte-dernieres'),
    );
    for (final SeancePasseeAdulte s in DonneesAdulteDemo.dernieresSeances()) {
      expect(
        find.descendant(of: dernieres, matching: find.text(s.dateRendue)),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(
        of: dernieres,
        matching: find.text(DonneesClasseDemo.classe),
      ),
      findsNothing,
    );
    // Une seule absence porte une pastille ; une presence n'en porte pas.
    expect(
      find.widgetWithText(StatusPill, t.adulte.accueil.absence),
      findsOneWidget,
    );
    expect(find.text(t.adulte.accueil.ressources), findsOneWidget);
  });

  for (final bool remplacee in <bool>[true, false]) {
    for (final EcranDemoAdulte ecran in <EcranDemoAdulte>[
      EcranDemoAdulte.accueil,
      EcranDemoAdulte.maClasse,
    ]) {
      testWidgets('${ecran.name} : le remplacant du jour, dit sur la seance '
          '($remplacee)', (WidgetTester tester) async {
        taille(tester, const Size(390, 2400));
        await monterCoquille(
          tester,
          adresseDemoAdulte(ecran),
          surcharges: <Override>[
            seancesProvider.overrideWith(
              (Ref _) async => <Seance>[
                Seance.depuisJson(<String, dynamic>{
                  'session_id': 'demo-seance-an-nour',
                  'started_at': '2026-09-28T18:00:00+00:00',
                  'ended_at': '2026-09-28T19:30:00+00:00',
                  'status': 'planned',
                  'teacher_id': 'p1',
                  'teacher_first_name': 'Idris',
                  if (remplacee) ...<String, dynamic>{
                    'remplacant_id': 'p2',
                    'remplacant_first_name': 'Salim',
                    'remplacant_titre': 'sayyid',
                  },
                }),
              ],
            ),
          ],
        );
        expect(
          find.text(
            t.classe.enseignantEnClasse.seanceRemplacee(nomme: 'Sayyid Salim'),
          ),
          remplacee ? findsOneWidget : findsNothing,
        );
      });
    }
  }

  // Mesure avec les vraies polices du depot : la police de test par defaut
  // donne a chaque glyphe la largeur d'un carre.
  group('polices du depot', () {
    setUpAll(chargerPolicesDuDepot);

    testWidgets('390 : la salutation tient sur une ligne, sans photo', (
      WidgetTester tester,
    ) async {
      taille(tester, const Size(390, 844));
      await monterCoquille(tester, adresseDemoAdulte(EcranDemoAdulte.accueil));
      final Finder titre = find.text(
        t.adulte.accueil.salutation(prenom: 'Mamadou'),
      );
      final double police = tester.widget<Text>(titre).style!.fontSize!;
      expect(tester.getSize(titre).height, lessThan(police * 2));
      expect(find.byType(PhotoEleve), findsNothing);
    });
  });

  testWidgets('bureau : seance et « Avant » cote a cote, a la meme hauteur', (
    WidgetTester tester,
  ) async {
    taille(tester, const Size(1440, 1000));
    await monterCoquille(tester, adresseDemoAdulte(EcranDemoAdulte.accueil));
    final Offset seance = tester.getTopLeft(
      find.byKey(const ValueKey<String>('accueil-adulte-prochaine-seance')),
    );
    final Offset avant = tester.getTopLeft(
      find.byType(EmplacementAvantProchainCours),
    );
    expect(avant.dx, greaterThan(seance.dx));
    expect(avant.dy, moreOrLessEquals(seance.dy));
  });

  testWidgets('porte ouverte : le bouton de l\'emplacement mene a la '
      'preparation', (WidgetTester tester) async {
    taille(tester, const Size(390, 844));
    final GoRouter routeur = GoRouter(
      initialLocation: adresseDemoAdulte(
        EcranDemoAdulte.accueil,
        seance: EtatDemoClasse.fenetreOuverte,
      ),
      routes: <RouteBase>[
        ...routesDemoAdulte('dev'),
        ...routesDemoClasse('dev'),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: TranslationProvider(
          child: MaterialApp.router(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: AppLocale.fr.flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: routeur,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Finder bouton = find.descendant(
      of: find.byType(EmplacementEntreeVue),
      matching: find.byType(ActionPrincipale),
    );
    expect(bouton, findsOneWidget);
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(find.byType(EcranPreparationEleveDemo), findsOneWidget);
    expect(find.byType(AccueilAdultePage), findsNothing);
  });

  Future<void> monterPorteOuverte(
    WidgetTester tester,
    PortMonAcces acces,
  ) async {
    taille(tester, const Size(390, 1200));
    final GoRouter routeur = GoRouter(
      initialLocation: adresseDemoAdulte(
        EcranDemoAdulte.accueil,
        seance: EtatDemoClasse.fenetreOuverte,
      ),
      routes: <RouteBase>[
        ...routesDemoAdulte('dev'),
        ...routesDemoClasse('dev'),
      ],
    );
    addTearDown(routeur.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          // L'acces est relu par personne connectee : la session la nomme.
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(sessionActive(AppRole.student)),
          ),
          portMonAccesProvider.overrideWithValue(acces),
        ],
        child: TranslationProvider(
          child: MaterialApp.router(
            theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
            locale: AppLocale.fr.flutterLocale,
            supportedLocales: AppLocaleUtils.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: routeur,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Finder boutonEntree() => find.descendant(
    of: find.byType(EmplacementEntreeVue),
    matching: find.byType(ActionPrincipale),
  );

  AccesBeneficiaire accesAdulte({required bool ouvert}) => AccesBeneficiaire(
    eleveId: 'adulte-autonome',
    prenom: 'Mamadou',
    etatAffiche: EtatAccesAffiche.sansEcheance,
    seancesPayantesOuvertes: ouvert,
  );

  testWidgets('porte ouverte, acces ferme : Rejoindre retire, la copie de '
      'l\'adulte, aucune cause inventee', (WidgetTester tester) async {
    await monterPorteOuverte(tester, _MonAcces(accesAdulte(ouvert: false)));
    await tester.pumpAndSettle();
    expect(find.byType(CarteSession), findsOneWidget);
    expect(boutonEntree(), findsNothing);
    expect(find.byKey(BandeauAccesAdulte.cle), findsOneWidget);
    expect(find.text(t.argent.acces.adulteSeancesFermees), findsOneWidget);
    expect(find.textContaining('manque'), findsNothing);
  });

  testWidgets('porte ouverte, acces en lecture : Rejoindre present, jamais '
      'grise, l appui dit d attendre, puis entre (BOUTONS-GRISES-1)', (
    WidgetTester tester,
  ) async {
    final List<String> annonces = ecouterAnnonces(tester);
    final Completer<AccesBeneficiaire?> reponse =
        Completer<AccesBeneficiaire?>();
    await monterPorteOuverte(tester, _MonAcces.attente(reponse.future));
    await tester.pump(const Duration(milliseconds: 100));
    expect(boutonEntree(), findsOneWidget);
    expect(tester.widget<ActionPrincipale>(boutonEntree()).onPress, isNotNull);
    await tester.ensureVisible(boutonEntree());
    await tester.tap(boutonEntree());
    await tester.pump();
    expect(find.text(t.tc.groupe.carte.entreeSePrepare), findsOneWidget);
    expect(annonces, <String>[t.tc.groupe.carte.entreeSePrepare]);
    reponse.complete(accesAdulte(ouvert: true));
    await tester.pumpAndSettle();
    expect(tester.widget<ActionPrincipale>(boutonEntree()).onPress, isNotNull);
    // L'acces lu, la phrase d'attente s'efface.
    expect(find.text(t.tc.groupe.carte.entreeSePrepare), findsNothing);
    expect(find.byKey(BandeauAccesAdulte.cle), findsNothing);
  });

  testWidgets('vue du second adulte : jamais la Classe du titulaire, '
      'l\'accueil est indisponible (EA-BR-13, EA-5)', (
    WidgetTester tester,
  ) async {
    taille(tester, const Size(390, 844));
    await monterCoquille(
      tester,
      adresseDemoAdulte(
        EcranDemoAdulte.accueil,
        vue: VueDemoAdulte.secondAdulte,
      ),
    );
    expect(find.byType(AccueilAdultePage), findsOneWidget);
    expect(
      find.text(t.adulte.accueil.salutation(prenom: 'Mamadou')),
      findsNothing,
    );
    expect(find.byType(CarteSession), findsNothing);
    expect(find.text(DonneesAdulteDemo.ligneParcours), findsNothing);
  });

  testWidgets(
    'hors ligne : la ligne d\'etat de l\'emplacement, pas de bouton',
    (WidgetTester tester) async {
      taille(tester, const Size(390, 844));
      await monterCoquille(
        tester,
        adresseDemoAdulte(
          EcranDemoAdulte.accueil,
          seance: EtatDemoClasse.horsLigne,
        ),
      );
      expect(find.text(t.classe.entree.horsLigne), findsOneWidget);
      expect(find.text(t.classe.entree.rejoindre), findsNothing);
      // Avec donnees, le bandeau seul dit « hors ligne ».
      expectAvecDonnees();
    },
  );

  bool estHorsLigne(Widget w) =>
      w is EtatSysteme && w.nature == NatureEtat.horsLigne;

  testWidgets('reseau coupe (revue EA-R M5) : depuis la liste de la vraie '
      'route, l\'Accueil dit « hors ligne », la cloche reste', (
    WidgetTester tester,
  ) async {
    taille(tester, const Size(390, 844));
    await monterCoquille(tester, Routes.demoAdulte);
    final Finder lien = find.byKey(const ValueKey<String>('lien-reseau-coupe'));
    expect(find.text(t.adulte.demo.reseauCoupe), findsOneWidget);
    await tester.ensureVisible(lien);
    await tester.tap(lien);
    await tester.pumpAndSettle();

    expect(find.byType(AccueilAdultePage), findsOneWidget);
    expect(find.byWidgetPredicate(estHorsLigne), findsOneWidget);
    // Le bandeau dit le reseau, le bloc dit ce qui manque.
    expectSansDonnees(t.adulte.accueil.sansDonnees);
    expect(find.text(t.commun.etats.echecServeur.titre), findsNothing);
    expect(find.byType(CarteSession), findsNothing);
    expect(find.byType(ClocheNotifications), findsOneWidget);
  });

  testWidgets('sans « reseau=coupe » : l\'Accueil est inchange, aucun etat '
      'hors ligne', (WidgetTester tester) async {
    taille(tester, const Size(390, 844));
    await monterCoquille(tester, adresseDemoAdulte(EcranDemoAdulte.accueil));
    expect(
      adresseDemoAdulte(EcranDemoAdulte.accueil),
      isNot(contains('reseau')),
    );
    expect(find.byWidgetPredicate(estHorsLigne), findsNothing);
    expect(
      find.text(t.adulte.accueil.salutation(prenom: 'Mamadou')),
      findsOneWidget,
    );
    expect(find.byType(CarteSession), findsOneWidget);
  });

  testWidgets('hors ligne, Accueil deja lu puis relu en echec : il reste '
      'affiche, le bandeau seul le dit (EA-HL-DOUBLE-1)', (
    WidgetTester tester,
  ) async {
    int lectures = 0;
    final AccueilAdulteVM vue = DonneesAdulteDemo.accueil(
      GenreTitulaireDemo.homme,
      VueDemoAdulte.titulaire,
    )!;
    await tester.pumpWidget(
      app(
        overrides: <Override>[
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
          accueilAdulteProvider.overrideWith((Ref _) {
            lectures++;
            return lectures == 1
                ? Future<AccueilAdulteVM>.value(vue)
                : Future<AccueilAdulteVM>.error(StateError('reseau'));
          }),
        ],
        child: const AccueilAdultePage(),
      ),
    );
    await tester.pumpAndSettle();
    final ProviderContainer conteneur = ProviderScope.containerOf(
      tester.element(find.byType(AccueilAdultePage)),
    )..invalidate(accueilAdulteProvider);
    await tester.pumpAndSettle();
    expect(lectures, greaterThanOrEqualTo(2));
    // Le chemin vise est bien parcouru : un echec qui garde sa valeur, pas une
    // relecture encore en cours.
    final AsyncValue<AccueilAdulteVM> etat = conteneur.read(
      accueilAdulteProvider,
    );
    expect(etat.hasError && etat.hasValue && !etat.isLoading, isTrue);
    expect(find.text(t.adulte.accueil.echec), findsNothing);
    expect(
      find.text(t.adulte.accueil.salutation(prenom: vue.prenom)),
      findsOneWidget,
    );
    expect(find.byWidgetPredicate(estHorsLigne), findsNothing);
    expect(find.text(t.commun.etats.echecServeur.titre), findsNothing);
    expectAvecDonnees();
  });

  testWidgets('hors ligne, Historique deja lu puis relu en echec : il reste '
      'affiche, le bandeau seul le dit', (WidgetTester tester) async {
    int lectures = 0;
    await tester.pumpWidget(
      app(
        overrides: <Override>[
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
          historiqueSeancesAdulteProvider.overrideWith((Ref _) {
            lectures++;
            return lectures == 1
                ? Future<List<SeancePasseeAdulte>>.value(
                    DonneesAdulteDemo.historiqueSeances(),
                  )
                : Future<List<SeancePasseeAdulte>>.error(StateError('reseau'));
          }),
        ],
        child: HistoriqueSeancesAdultePage(onRetour: () {}),
      ),
    );
    await tester.pumpAndSettle();
    final ProviderContainer conteneur = ProviderScope.containerOf(
      tester.element(find.byType(HistoriqueSeancesAdultePage)),
    )..invalidate(historiqueSeancesAdulteProvider);
    await tester.pumpAndSettle();
    final AsyncValue<List<SeancePasseeAdulte>> etat = conteneur.read(
      historiqueSeancesAdulteProvider,
    );
    expect(etat.hasError && etat.hasValue && !etat.isLoading, isTrue);
    expect(
      find.byKey(const ValueKey<String>('historique-adulte-seances')),
      findsOneWidget,
    );
    expect(find.text(t.adulte.historique.echec), findsNothing);
    expectAvecDonnees();
  });

  testWidgets('hors ligne et capacite absente : reste indisponible', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      app(
        overrides: <Override>[
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
        ],
        child: const AccueilAdultePage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.commun.etats.indisponible.titre), findsOneWidget);
    expect(find.byWidgetPredicate(estHorsLigne), findsNothing);
  });

  // Le squelette a la forme de la grille Bento, plus l'ancienne pile en
  // colonnes.
  testWidgets('chargement : le squelette en grille Bento', (
    WidgetTester tester,
  ) async {
    final Completer<AccueilAdulteVM> jamais = Completer<AccueilAdulteVM>();
    await tester.pumpWidget(
      app(
        overrides: <Override>[
          accueilAdulteProvider.overrideWith((Ref _) => jamais.future),
        ],
        child: AccueilAdultePage(onNotifications: () {}),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(SqueletteAccueilAdulte), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SqueletteAccueilAdulte),
        matching: find.byType(GrilleBento),
      ),
      findsOneWidget,
    );
    expect(find.byType(SqueletteCarteSession), findsNothing);
    // L'en-tete garde sa place : la cloche est deja posee.
    expect(find.byType(ClocheNotifications), findsOneWidget);
    expect(find.byType(CarteSession), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // Monte seul dans une place de largeur donnee : a texte x1 la bascule est a 2
  // x 360 + 16 = 736 px ; a texte x2, a 2 x 720 + 16 = 1456 px. A 1120 px et
  // texte x2 (la grille a 1440 px d'ecran), chaque moitie offrirait 552 px :
  // sans le facteur d'echelle les deux premieres grandes tuiles resteraient
  // cote a cote. A texte 0,85, le seuil ne descend pas sous 736 : sans le
  // plancher max(1, ...), il tomberait a 2 x 306 + 16 = 628 et 735 px passerait
  // cote a cote.
  group('squelette : bascule cote a cote (BENTO-3d)', () {
    for (final TextDirection sens in TextDirection.values) {
      for (final (double, double, bool) cas in const <(double, double, bool)>[
        (735, 1, false),
        (736, 1, true),
        (735, 0.85, false),
        (1120, 2, false),
        (1455, 2, false),
        (1456, 2, true),
      ]) {
        testWidgets('${cas.$1.toInt()} px, texte x${cas.$2}, '
            '${sens.name} : les deux premieres grandes tuiles '
            '${cas.$3 ? 'cote a cote' : 'empilees, en pleine largeur'}', (
          WidgetTester tester,
        ) async {
          taille(tester, Size(cas.$1 + 100, 3000));
          await tester.pumpWidget(
            app(
              child: Builder(
                builder: (BuildContext c) => MediaQuery(
                  data: MediaQuery.of(c)
                      .copyWith(textScaler: TextScaler.linear(cas.$2)),
                  child: Directionality(
                    textDirection: sens,
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: SizedBox(
                        width: cas.$1,
                        child: const SqueletteAccueilAdulte(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
          // Contexte : la grille a quatre colonnes (pas la pile d'une
          // colonne), et le seuil vaut bien 736 a texte x1.
          expect(GrilleBento.colonnesPour(cas.$1, cas.$2), 4);
          expect(largeurMinCarteClasse * 2 + GrilleBento.ecart, 736);
          final Finder blocs = find.descendant(
            of: find.byType(SqueletteAccueilAdulte),
            matching: find.byType(Skeleton),
          );
          expect(blocs, findsNWidgets(5));
          final Rect s = tester.getRect(blocs.at(0));
          final Rect a = tester.getRect(blocs.at(1));
          final Rect p = tester.getRect(blocs.at(2));
          if (cas.$3) {
            expect(a.top, moreOrLessEquals(s.top, epsilon: 1));
            expect(
              sens == TextDirection.ltr ? a.left >= s.right : a.right <= s.left,
              isTrue,
              reason: 'la seconde a cote de la premiere, dans le sens',
            );
            final double moitie = (cas.$1 - GrilleBento.ecart) / 2;
            expect(s.width, moreOrLessEquals(moitie, epsilon: 1));
            expect(a.width, moreOrLessEquals(moitie, epsilon: 1));
          } else {
            expect(a.top, greaterThan(s.bottom), reason: 'empilees');
            expect(s.width, moreOrLessEquals(cas.$1, epsilon: 1));
            expect(a.width, moreOrLessEquals(cas.$1, epsilon: 1));
          }
          expect(p.top, greaterThan(math.max(s.bottom, a.bottom)));
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  });

  testWidgets('erreur : « Reessayer », et rien d\'invente', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      app(
        overrides: <Override>[
          accueilAdulteProvider.overrideWith(
            (Ref _) => Future<AccueilAdulteVM>.error(StateError('reseau')),
          ),
        ],
        child: const AccueilAdultePage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.commun.reessayer), findsWidgets);
    expect(find.byType(CarteSession), findsNothing);
  });

  testWidgets('sans source serveur : indisponible, sans « Reessayer »', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(app(child: const AccueilAdultePage()));
    await tester.pumpAndSettle();
    expect(find.text(t.commun.etats.indisponible.titre), findsOneWidget);
    expect(find.text(t.commun.reessayer), findsNothing);
    expect(find.byType(CarteSession), findsNothing);
  });

  testWidgets('vide : aucune classe, un etat subi sans bouton', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      app(
        overrides: <Override>[
          // Sans Classe, l'accueil lit la session et le parcours ; sans
          // parcours a l'etape « horaire a choisir », l'etat subi.
          sessionProvider.overrideWith(_AdulteConnecte.new),
          parcoursFoyerProvider.overrideWith(
            (Ref _) async => const <ParcoursApprenant>[],
          ),
          accueilAdulteProvider.overrideWith(
            (Ref _) async => const AccueilAdulteVM(prenom: 'Mamadou'),
          ),
        ],
        child: const AccueilAdultePage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.adulte.accueil.aucuneClasse), findsOneWidget);
    expect(find.byType(CarteSession), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('accueil-adulte-dernieres')),
      findsNothing,
    );
  });

  group('BENTO-3 : grille Bento', () {
    testWidgets('vrai routeur : depuis /demo/adulte, le lien Accueil tape '
        'ouvre l\'accueil sur la grille Bento', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late GoRouter routeur;
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...surchargesRouteur(
              FausseSourceSession(sessionActive(AppRole.guardian)),
            ),
          ],
          child: TranslationProvider(
            child: Consumer(
              builder: (BuildContext _, WidgetRef ref, Widget? _) {
                routeur = ref.read(routeurProvider);
                return MaterialApp.router(
                  theme: AppTheme.pour(
                    InterfaceMode.standard,
                    Brightness.light,
                  ),
                  routerConfig: routeur,
                );
              },
            ),
          ),
        ),
      );
      await stabiliser(tester);
      routeur.go(Routes.demoAdulte);
      await tester.pumpAndSettle();
      expect(find.byType(AccueilAdultePage), findsNothing);
      final Finder lien = find.byKey(
        const ValueKey<String>('lien-ecran-accueil'),
      );
      await tester.ensureVisible(lien);
      await tester.pumpAndSettle();
      await tester.tap(lien);
      await tester.pumpAndSettle();
      expect(find.byType(AccueilAdultePage), findsOneWidget);
      expect(find.byKey(AccueilAdultePage.corpsKey), findsOneWidget);
      expect(find.byType(CarteSession), findsOneWidget);
    });

    Rect rect(WidgetTester tester, Finder f) => tester.getRect(f.first);
    final Finder seance = find.byKey(
      const ValueKey<String>('accueil-adulte-prochaine-seance'),
    );
    final Finder avant = find.byType(EmplacementAvantProchainCours);
    final Finder parcours = find.byKey(
      const ValueKey<String>('accueil-adulte-parcours'),
    );
    final Finder dernieres = find.byKey(
      const ValueKey<String>('accueil-adulte-dernieres'),
    );
    final Finder ressources = find.byType(BlocBibliotheque);

    for (final double largeur in const <double>[390, 768]) {
      testWidgets('${largeur.toInt()} px : une seule colonne, dans l\'ordre '
          'de l\'accueil', (WidgetTester tester) async {
        taille(tester, Size(largeur, 3000));
        await monterCoquille(
          tester,
          adresseDemoAdulte(EcranDemoAdulte.accueil),
        );
        final List<Rect> r = <Rect>[
          for (final Finder f in <Finder>[
            seance,
            avant,
            parcours,
            dernieres,
            ressources,
          ])
            rect(tester, f),
        ];
        // Une seule colonne sous le seuil des deux colonnes.
        expect(find.byKey(AccueilAdultePage.corpsKey), findsOneWidget);
        for (int i = 1; i < r.length; i++) {
          // Chaque tuile sous la precedente, avec au moins l'ecart de 16.
          expect(r[i].top, greaterThanOrEqualTo(r[i - 1].bottom));
        }
      });
    }

    for (final TextDirection sens in TextDirection.values) {
      testWidgets('1440 px, ${sens.name} : la Classe a gauche (seance, '
          'parcours, dernieres seances), « Avant » et les ressources a '
          'droite (L9)', (WidgetTester tester) async {
        taille(tester, const Size(1440, 3000));
        await monterCoquille(
          tester,
          adresseDemoAdulte(EcranDemoAdulte.accueil),
          direction: sens,
        );
        final bool ltr = sens == TextDirection.ltr;
        bool apres(Rect a, Rect b) =>
            ltr ? b.left >= a.right : b.right <= a.left;
        final Rect s = rect(tester, seance);
        final Rect a = rect(tester, avant);
        final Rect p = rect(tester, parcours);
        final Rect d = rect(tester, dernieres);
        final Rect b = rect(tester, ressources);
        expect(find.byKey(AccueilAdultePage.corpsKey), findsOneWidget);
        expect(apres(s, a), isTrue, reason: '« Avant » apres la seance');
        // Les deux colonnes partent du meme haut (le titre de « Avant » a son
        // propre air de 25 px sous celui de la seance).
        expect((a.top - s.top).abs(), lessThan(32));
        // Colonne de gauche : seance, parcours, dernieres seances.
        expect(p.top, greaterThan(s.bottom));
        expect(d.top, greaterThan(p.bottom));
        expect(p.left, greaterThanOrEqualTo(s.left - 1));
        // Colonne de droite : « Avant », puis les ressources.
        expect(b.top, greaterThan(a.bottom));
        expect(apres(p, b), isTrue, reason: 'ressources dans la 2e colonne');
        expect(apres(d, b), isTrue);
        // La colonne de droite garde de quoi lire sa liste.
        expect(a.width, greaterThanOrEqualTo(300));
      });
    }

    // A 1440 px, texte x2, la grille fait 1120 px : chaque moitie offrirait
    // (1120 - 16) / 2 = 552 px, moins que 360 x 2 = 720. Seance et « Avant »
    // s'empilent ; sans le facteur d'echelle, ils resteraient cote a cote et le
    // controle « aucun mot coupe » ne le verrait pas.
    group('polices du depot (BENTO-3c)', () {
      setUpAll(chargerPolicesDuDepot);

      // La bascule en deux colonnes a texte x1. La colonne de droite (deux
      // cinquiemes de la place, moins l'ecart de 16) exige 300 px : (largeur -
      // 16) x 2/5 >= 300, soit 766 px de corps, donc 894 px d'ecran (le corps
      // fait l'ecran moins 128 px : rail et gouttieres). Un pixel de moins et
      // tout s'empile.
      for (final (double, bool) cas in const <(double, bool)>[
        (893, false),
        (894, true),
      ]) {
        testWidgets('${cas.$1.toInt()} px, texte x1 : seance et « Avant » '
            '${cas.$2 ? 'cote a cote' : 'empiles'} (corps de '
            '${cas.$1.toInt() - 128} px)', (WidgetTester tester) async {
          taille(tester, Size(cas.$1, 3000));
          await monterCoquille(
            tester,
            adresseDemoAdulte(EcranDemoAdulte.accueil),
          );
          expect(
            tester.getSize(find.byKey(AccueilAdultePage.corpsKey)).width,
            cas.$1 - 128,
          );
          final Rect s = rect(tester, seance);
          final Rect a = rect(tester, avant);
          final Rect p = rect(tester, parcours);
          if (cas.$2) {
            expect(a.left, greaterThanOrEqualTo(s.right));
            expect(a.top, moreOrLessEquals(s.top, epsilon: 1));
            expect(a.width, greaterThanOrEqualTo(300));
          } else {
            expect(a.top, greaterThan(s.bottom));
            expect(a.left, moreOrLessEquals(s.left, epsilon: 1));
            // « Avant » seul dans sa bande, en pleine largeur.
            expect(a.width, moreOrLessEquals(cas.$1 - 128, epsilon: 1));
          }
          // Le parcours est toujours sous la seance.
          expect(p.top, greaterThan(s.bottom));
        });
      }

      for (final TextDirection sens in TextDirection.values) {
        testWidgets('1440 px, texte x2, ${sens.name} : seance puis « Avant » '
            'empiles, chacun en pleine largeur', (WidgetTester tester) async {
          taille(tester, const Size(1440, 4000));
          await monterCoquille(
            tester,
            adresseDemoAdulte(EcranDemoAdulte.accueil),
            echelle: 2,
            direction: sens,
          );
          expect(tester.takeException(), isNull);
          final Rect corps = tester.getRect(
            find.byKey(AccueilAdultePage.corpsKey),
          );
          expect(corps.width, 1120);
          final Rect s = rect(tester, seance);
          final Rect a = rect(tester, avant);
          expect(a.top, greaterThan(s.bottom), reason: '« Avant » dessous');
          expect(a.width, moreOrLessEquals(corps.width, epsilon: 1));
        });
      }
    });

    // Tuiles absentes : la Classe de demonstration, sans « Avant le prochain
    // cours », avec ou sans parcours et seances passees.
    Future<void> monterSans(
      WidgetTester tester, {
      required bool parcoursEtDernieres,
    }) async {
      taille(tester, const Size(1440, 3000));
      await tester.pumpWidget(
        app(
          overrides: <Override>[
            ...surchargesEleveDemo(
              EtatDemoClasse.aVenir,
              travail: const _AucunTravail(),
            ),
            accueilAdulteProvider.overrideWith(
              (Ref _) async => AccueilAdulteVM(
                prenom: 'Mamadou',
                groupeId: DonneesClasseDemo.groupeId,
                ligneParcours: parcoursEtDernieres
                    ? DonneesAdulteDemo.ligneParcours
                    : null,
                dernieresSeances: parcoursEtDernieres
                    ? DonneesAdulteDemo.dernieresSeances()
                    : const <SeancePasseeAdulte>[],
              ),
            ),
          ],
          child: const AccueilAdultePage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EmplacementAvantProchainCours), findsNothing);
      expect(find.byType(CarteSession), findsOneWidget);
    }

    testWidgets('1440 px sans « Avant » : la Classe a gauche, les ressources '
        'seules a droite (L9)', (WidgetTester tester) async {
      await monterSans(tester, parcoursEtDernieres: true);
      expect(find.byKey(AccueilAdultePage.corpsKey), findsOneWidget);
      final Rect s = rect(tester, find.byType(CarteSession));
      final Rect p = rect(tester, parcours);
      final Rect d = rect(tester, dernieres);
      final Rect b = rect(tester, ressources);
      expect(p.top, greaterThan(s.bottom));
      expect(d.top, greaterThan(p.bottom));
      // Les ressources sont la seule carte de la colonne de droite, en haut.
      expect(b.left, greaterThanOrEqualTo(d.right));
      expect(b.top, moreOrLessEquals(rect(tester, seance).top, epsilon: 1));
    });

    testWidgets('seance et ressources seules : les deux colonnes, rien '
        'd\'autre a afficher', (WidgetTester tester) async {
      await monterSans(tester, parcoursEtDernieres: false);
      expect(find.byKey(AccueilAdultePage.corpsKey), findsOneWidget);
      expect(find.byType(GrilleBento), findsNothing);
      expect(
        rect(tester, ressources).left,
        greaterThanOrEqualTo(rect(tester, seance).right),
      );
    });

    group('aucun mot coupe', () {
      // Les mesures de texte n'ont de sens qu'avec les vraies polices.
      setUpAll(chargerPolicesDuDepot);

      for (final (double, double) cas in const <(double, double)>[
        (320, 2),
        (768, 1),
        (768, 2),
        (1440, 1),
        (1440, 2),
      ]) {
        for (final TextDirection sens in TextDirection.values) {
          testWidgets('${cas.$1.toInt()} px, texte x${cas.$2.toInt()}, '
              '${sens.name}', (WidgetTester tester) async {
            taille(tester, Size(cas.$1, 4000));
            await monterCoquille(
              tester,
              adresseDemoAdulte(EcranDemoAdulte.accueil),
              echelle: cas.$2,
              direction: sens,
            );
            expect(tester.takeException(), isNull);
            expect(find.byKey(AccueilAdultePage.corpsKey), findsOneWidget);
            verifierAucunMotCoupe(
              tester,
              find.byKey(AccueilAdultePage.corpsKey),
            );
          });
        }
      }
    });
  });
  // Captures de preuve de l'Historique hors ligne, sans donnees et avec donnees
  // deja lues puis relues en echec ; clair, sombre, 1440 et texte x2 (l'Accueil
  // est capture par test/capture/ea_hl_double1_capture_test.dart). Sautees sans
  // CAPTURE_DIR.
  group('Capture EA-HL-DOUBLE-1', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    Future<void> capturerPage(
      WidgetTester tester,
      String nom, {
      required Widget page,
      required Override lecture,
      required ProviderOrFamily fournisseur,
      required bool relire,
      Size taille = const Size(390, 844),
      ThemeMode mode = ThemeMode.light,
      double echelle = 1,
      InterfaceMode interface = InterfaceMode.standard,
    }) async {
      fixerVueCapture(tester, taille, 1);
      await tester.pumpWidget(
        hoteCapture(
          page,
          surcharges: <Override>[
            horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
            lecture,
          ],
          themeMode: mode,
          echelleTexte: echelle,
          interfaceMode: interface,
        ),
      );
      await stabiliser(tester);
      if (relire) {
        ProviderScope.containerOf(tester.element(find.byType(page.runtimeType)))
            .invalidate(fournisseur);
        await stabiliser(tester);
      }
      expect(tester.takeException(), isNull);
      if (relire) {
        expectAvecDonnees();
      } else {
        expect(find.byType(EtatSansDonnees), findsOneWidget);
        expectHorsLigneUneFois();
      }
      debugPrint('PNG ${await capturer(tester, 'ea_hl_double1_$nom')}');
    }

    Override historique({required bool dabord}) {
      int lectures = 0;
      return historiqueSeancesAdulteProvider.overrideWith((Ref _) {
        lectures++;
        return dabord && lectures == 1
            ? Future<List<SeancePasseeAdulte>>.value(
                DonneesAdulteDemo.historiqueSeances(),
              )
            : Future<List<SeancePasseeAdulte>>.error(StateError('reseau'));
      });
    }

    for (final (String, Size, ThemeMode, double) cas
        in <(String, Size, ThemeMode, double)>[
          ('390_clair', const Size(390, 844), ThemeMode.light, 1),
          ('390_sombre', const Size(390, 844), ThemeMode.dark, 1),
          ('320x2_clair', const Size(320, 900), ThemeMode.light, 2),
        ]) {
      testWidgets('historique sans donnees ${cas.$1}', (
        WidgetTester tester,
      ) async {
        await capturerPage(
          tester,
          'historique_sans_donnees_${cas.$1}',
          page: HistoriqueSeancesAdultePage(onRetour: () {}),
          lecture: historique(dabord: false),
          fournisseur: historiqueSeancesAdulteProvider,
          relire: false,
          taille: cas.$2,
          mode: cas.$3,
          echelle: cas.$4,
        );
      });
    }
    for (final (String, Size) cas in <(String, Size)>[
      ('390_clair', const Size(390, 844)),
      ('1440_clair', const Size(1440, 900)),
    ]) {
      testWidgets('historique avec donnees ${cas.$1}', (
        WidgetTester tester,
      ) async {
        await capturerPage(
          tester,
          'historique_avec_donnees_${cas.$1}',
          page: HistoriqueSeancesAdultePage(onRetour: () {}),
          lecture: historique(dabord: true),
          fournisseur: historiqueSeancesAdulteProvider,
          relire: true,
          taille: cas.$2,
        );
      });
    }
  });

  group('Echec en ligne : cause probable non affirmee (EA-HL-DOUBLE-1e)', () {
    final List<(String, Widget, Override, String Function())> pages =
        <(String, Widget, Override, String Function())>[
          (
            'accueil',
            const AccueilAdultePage(),
            accueilAdulteProvider.overrideWith(
              (Ref _) => Future<AccueilAdulteVM>.error(StateError('lecture')),
            ),
            () => t.adulte.accueil.echec,
          ),
          (
            'historique',
            HistoriqueSeancesAdultePage(onRetour: () {}),
            historiqueSeancesAdulteProvider.overrideWith(
              (Ref _) =>
                  Future<List<SeancePasseeAdulte>>.error(StateError('lecture')),
            ),
            () => t.adulte.historique.echec,
          ),
        ];
    for (final (String, Widget, Override, String Function()) cas in pages) {
      testWidgets(cas.$1, (WidgetTester tester) async {
        await tester.pumpWidget(
          app(
            overrides: <Override>[
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(false),
              ),
              cas.$3,
            ],
            child: cas.$2,
          ),
        );
        await tester.pumpAndSettle();
        final String texte = cas.$4();
        expect(find.text(texte), findsOneWidget);
        expect(texte, isNot(contains('serveur')));
        expect(texte, isNot(contains('pas répondu')));
        expect(
          texte,
          contains(
            "il est possible que la demande ne soit pas parvenue jusqu'à Rewayah",
          ),
        );
        expect(find.text(t.commun.reessayer), findsWidgets);
      });
    }

    group('Capture EA-HL-DOUBLE-1e', skip: sautSansCapture, () {
      setUpAll(chargerPolicesDuDepot);
      for (final (String, Widget, Override, String Function()) page in pages) {
        for (final (String, Size, double, TextDirection) cas
            in <(String, Size, double, TextDirection)>[
              ('390_clair', const Size(390, 844), 1, TextDirection.ltr),
              ('320x2_clair', const Size(320, 900), 2, TextDirection.ltr),
              ('320x2_rtl_clair', const Size(320, 900), 2, TextDirection.rtl),
            ]) {
          testWidgets('${page.$1} ${cas.$1}', (WidgetTester tester) async {
            fixerVueCapture(tester, cas.$2, 1);
            await tester.pumpWidget(
              hoteCapture(
                Directionality(textDirection: cas.$4, child: page.$2),
                surcharges: <Override>[
                  horsLigneProvider.overrideWith(
                    (Ref _) => Stream<bool>.value(false),
                  ),
                  page.$3,
                ],
                echelleTexte: cas.$3,
              ),
            );
            await stabiliser(tester);
            expect(tester.takeException(), isNull);
            expect(find.text(page.$4()), findsOneWidget);
            verifierAucunMotCoupe(tester, find.byType(MaterialApp));
            debugPrint(
              'PNG ${await capturer(tester, 'ea_hl_double1e_adulte_${page.$1}_echec_${cas.$1}')}',
            );
          });
        }
      }
    });
  });
}

/// L'acces de l'adulte connecte, borne a sa session.
class _MonAcces implements PortMonAcces {
  _MonAcces(AccesBeneficiaire acces)
    : _lecture = Future<AccesBeneficiaire?>.value(acces);

  _MonAcces.attente(this._lecture);

  final Future<AccesBeneficiaire?> _lecture;

  @override
  Future<AccesBeneficiaire?> monAcces() => _lecture;
}
