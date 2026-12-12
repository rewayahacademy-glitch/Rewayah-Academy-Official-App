// NAV-FAMILLE-ENSEIGNANT (11/12/2026) : les parcours de retour du tuteur et
// de l'enseignant, sur le VRAI routeur, en captures (390 et 1280), avec les
// vraies polices et des donnees de demonstration (`test/fixtures`).
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien. Mode
// d'emploi : `test/capture/LISEZ-MOI.md`. Chaque parcours verifie aussi ou
// mene le retour : la capture n'est que la preuve visuelle.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/accueil_famille/accueil_famille_page.dart';
import 'package:rewayah_academy/features/classe_tuteur/classe_tuteur_page.dart';
import 'package:rewayah_academy/features/classe_tuteur/progression_classe_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_eleve_enseignant.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/detail_seance_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/suivi_foyer_page.dart';

import '../features/historique/support_historique.dart' show monterHistorique;
import '../fixtures/ped_apres/faux_partage_pedagogique.dart';
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../fixtures/tuteur/faux_seances_famille.dart';
import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/demo/enseignant_demo.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

const String _dossier = 'NAV-FAMILLE-ENSEIGNANT';

/// La Classe de la demonstration enseignant (`enseignant_demo.dart`).
const String _groupe = 'demo-classe-an-nour';

/// Monte l'application sur le vrai routeur, dans le cadre de capture, avec
/// le plan du fil d'Ariane du role (comme `RewayahApp`).
Future<GoRouter> _monter(
  WidgetTester tester,
  AppRole role,
  String depart,
) async {
  if (role == AppRole.guardian) {
    // L'Historique de demonstration (foyer A) et un compte rendu partage,
    // comme les tests NAV-xx, dans le cadre de capture.
    return monterHistorique(
      tester,
      depart: depart,
      taille: null,
      cadre: cadreCapture,
      plan: planFilPour(sessionActive(role)),
      autres: <Override>[
        portSeancesFamilleProvider.overrideWithValue(
          FauxSeancesFamille(
            seances: <SeanceFamille>[
              seanceFictive(
                seanceId: 's1',
                debutUtc: instantServeurFige.add(const Duration(hours: 3)),
                heureFoyer: heureRendue('Europe/Paris', 'Paris', '19:00'),
              ),
              seanceFictive(
                seanceId: 's-presente',
                debutUtc: instantServeurFige.subtract(const Duration(days: 2)),
                statut: StatutSeance.terminee,
                heureFoyer: heureRendue(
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
              ClasseFoyer(eleveId: 'foyer-a-eleve-1', classe: classeFictive()),
              ClasseFoyer(
                eleveId: 'foyer-a-eleve-2',
                classe: classeFictive(
                  groupeId: 'classe-b',
                  libelle: 'Classe fictive B',
                ),
              ),
            ],
          ),
        ),
        portPartagePedagogiqueProvider.overrideWithValue(
          FauxPartagePedagogique()
            ..rapports[('s-presente', 'foyer-a-eleve-1')] = RapportSim(
              contenu: const CompteRenduFamille(
                etat: EtatCompteRendu.partage,
                travaille: 'Sourate fictive, versets 1 a 10',
                appreciation: 'Appreciation fictive.',
                aPreparer: <String>['Reviser les versets 1 a 5'],
              ),
            ),
        ),
      ],
    );
  }
  late GoRouter routeur;
  final FauxServiceAppairage appairage = FauxServiceAppairage()
    ..elevesRendus = FoyersFictifs.foyerA;
  final List<Override> surcharges = <Override>[
    ...surchargesRouteur(
      FausseSourceSession(sessionActive(role)),
      appairage: appairage,
      enseignant: FauxServiceEnseignant()
        ..groupesRendus = DonneesEnseignantDemo.groupes()
        ..seancesRendues = DonneesEnseignantDemo.seances(
          EtatDemoEnseignant.nominal,
        )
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
    ),
    portSeancesFamilleProvider.overrideWithValue(
      FauxSeancesFamille(
        seances: <SeanceFamille>[
          seanceFictive(
            seanceId: 's1',
            debutUtc: instantServeurFige.add(const Duration(hours: 3)),
            heureFoyer: heureRendue('Europe/Paris', 'Paris', '19:00'),
          ),
          seanceFictive(
            seanceId: 's0',
            debutUtc: instantServeurFige.subtract(const Duration(days: 2)),
            statut: StatutSeance.terminee,
            heureFoyer: heureRendue(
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
          ClasseFoyer(eleveId: 'foyer-a-eleve-1', classe: classeFictive()),
          ClasseFoyer(
            eleveId: 'foyer-a-eleve-2',
            classe: classeFictive(
              groupeId: 'classe-b',
              libelle: 'Classe fictive B',
            ),
          ),
        ],
      ),
    ),
  ];
  await tester.pumpWidget(
    ProviderScope(
      overrides: surcharges,
      child: TranslationProvider(
        child: RepaintBoundary(
          key: cadreCapture,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              routeur = ref.read(routeurProvider);
              return MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                locale: TranslationProvider.of(context).flutterLocale,
                supportedLocales: AppLocaleUtils.supportedLocales,
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: (BuildContext _, Widget? app) => ContexteFilAriane(
                  plan: planFilPour(sessionActive(role)),
                  child: app!,
                ),
                routerConfig: routeur,
              );
            },
          ),
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart);
  await stabiliser(tester);
  return routeur;
}

String _adresse(GoRouter routeur) => routeur.state.uri.toString();

Future<void> _photo(WidgetTester tester, String nom, int largeur) async {
  debugPrint('PNG ${await capturer(tester, '$_dossier/${largeur}_$nom')}');
}

Future<void> _retour(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(DisqueRetour).last);
  await stabiliser(tester);
  await tester.tap(find.byType(DisqueRetour).last);
  await stabiliser(tester);
}

void main() {
  group('Capture : NAV-FAMILLE-ENSEIGNANT', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
    });

    testWidgets('garde-fou : les vraies polices sont actives', (
      WidgetTester tester,
    ) async {
      expect(
        largeurSonde('PlusJakartaSans'),
        lessThan(largeurSonde('FamilleInexistante') * 0.6),
      );
    });

    for (final int largeur in <int>[390, 1280]) {
      final Size vue = largeur == 390
          ? const Size(390, 844)
          : const Size(1280, 800);

      testWidgets('$largeur : tuteur choisit un enfant -> sa classe -> '
          'retour', (WidgetTester tester) async {
        fixerVueCapture(tester, vue, 1);
        final GoRouter routeur = await _monter(
          tester,
          AppRole.guardian,
          Routes.tuteurAccueil,
        );
        await _photo(tester, '1a_accueil_enfant1', largeur);
        await tester.tap(
          find.descendant(
            of: find.byType(SelecteurProfils),
            matching: find.text('Élève A2'),
          ),
        );
        await stabiliser(tester);
        await stabiliser(tester);
        expect(
          _adresse(routeur),
          '${Routes.tuteurAccueil}?eleve=foyer-a-eleve-2',
        );
        await _photo(tester, '1b_accueil_enfant2', largeur);
        unawaited(
          routeur.push(
            Routes.classePour('classe-b', eleveId: 'foyer-a-eleve-2'),
          ),
        );
        await stabiliser(tester);
        expect(find.byType(ClasseTuteurPage), findsOneWidget);
        await _photo(tester, '1c_classe_enfant2', largeur);
        await _retour(tester);
        expect(find.byType(AccueilFamillePage), findsOneWidget);
        expect(
          _adresse(routeur),
          '${Routes.tuteurAccueil}?eleve=foyer-a-eleve-2',
        );
        await _photo(tester, '1d_retour_accueil_enfant2', largeur);
      });

      testWidgets('$largeur : accueil -> seance -> retour', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, vue, 1);
        final GoRouter routeur = await _monter(
          tester,
          AppRole.guardian,
          Routes.tuteurAccueil,
        );
        final Finder details = find.text(t.tuteur.accueil.detailsSeance);
        await tester.ensureVisible(details);
        await stabiliser(tester);
        await _photo(tester, '2a_accueil', largeur);
        await tester.tap(details);
        await stabiliser(tester);
        expect(find.byType(DetailSeancePage), findsOneWidget);
        await _photo(tester, '2b_detail_seance', largeur);
        await _retour(tester);
        expect(find.byType(AccueilFamillePage), findsOneWidget);
        expect(routeur.state.uri.path, Routes.tuteurAccueil);
        await _photo(tester, '2c_retour_accueil', largeur);
      });

      testWidgets('$largeur : historique -> compte rendu -> classe -> '
          'retour', (WidgetTester tester) async {
        fixerVueCapture(tester, vue, 1);
        final GoRouter routeur = await _monter(
          tester,
          AppRole.guardian,
          Routes.tuteurSuivi,
        );
        await _photo(tester, '3a_historique', largeur);
        final Finder ligne = find.byKey(
          const ValueKey<String>('seance-s-presente-foyer-a-eleve-1'),
        );
        await tester.ensureVisible(ligne);
        await stabiliser(tester);
        await tester.tap(ligne);
        await stabiliser(tester);
        expect(find.byType(DetailSeancePage), findsOneWidget);
        await _photo(tester, '3b_compte_rendu', largeur);
        final Finder classe = find.text(
          t.historique.compteRendu.voirProgression,
        );
        await tester.ensureVisible(classe);
        await stabiliser(tester);
        await tester.tap(classe);
        await stabiliser(tester);
        expect(find.byType(ProgressionClassePage), findsOneWidget);
        await _photo(tester, '3c_classe', largeur);
        await _retour(tester);
        expect(find.byType(DetailSeancePage), findsOneWidget);
        await _photo(tester, '3d_retour_compte_rendu', largeur);
        await _retour(tester);
        expect(find.byType(SuiviFoyerPage), findsOneWidget);
        expect(routeur.state.uri.path, Routes.tuteurSuivi);
        await _photo(tester, '3e_retour_historique', largeur);
      });

      testWidgets('$largeur : enseignant journee -> classe -> eleve -> '
          'retour', (WidgetTester tester) async {
        fixerVueCapture(tester, vue, 1);
        final GoRouter routeur = await _monter(
          tester,
          AppRole.teacher,
          Routes.enseignantJournee,
        );
        expect(find.byType(JourneePage), findsOneWidget);
        await _photo(tester, '4a_journee', largeur);
        unawaited(routeur.push(Routes.groupePour(_groupe)));
        await stabiliser(tester);
        expect(find.byType(FicheGroupePage), findsOneWidget);
        await _photo(tester, '4b_classe', largeur);
        final Finder eleve = find.text('Yusuf').first;
        await tester.ensureVisible(eleve);
        await stabiliser(tester);
        await tester.tap(eleve);
        await stabiliser(tester);
        expect(find.byType(FicheEleveEnseignant), findsWidgets);
        await _photo(tester, '4c_eleve', largeur);
        // Le retour ferme d'abord la fiche de l'eleve (feuille ou panneau).
        await tester.binding.handlePopRoute();
        await stabiliser(tester);
        expect(find.byType(FicheGroupePage), findsOneWidget);
        await _photo(tester, '4d_eleve_ferme', largeur);
        await tester.binding.handlePopRoute();
        await stabiliser(tester);
        expect(find.byType(JourneePage), findsOneWidget);
        await _photo(tester, '4e_retour_journee', largeur);
      });
    }
  });
}
