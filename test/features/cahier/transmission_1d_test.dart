// SALLE-1D (reprise du 10/12/2026, `fonctions.json` F04) : l'enseignant remplit
// et envoie le cahier ; la page de la classe montre la transmission et la page
// de reprise juste.
//
// Le parcours est joue de bout en bout dans UN routeur : la page de la classe
// (avant), le cahier (rempli, envoye d'un toucher), la page de la classe
// (apres). Aucune lecture n'est forcee a la main entre les deux.
//
// Les tests ECHOUENT sur l'ancien code : la page de la classe ne disait rien du
// cahier, et la page de reprise restait celle que le serveur avait avant
// l'envoi.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/salle/position_reprise.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;

const Size t390 = Size(390, 844);
const Size t844 = Size(844, 390);
const Size t768 = Size(768, 1024);
const Size t1024 = Size(1024, 768);
const Size t1280 = Size(1280, 800);
const Size t1440 = Size(1440, 900);
const List<Size> toutes = <Size>[t390, t844, t768, t1024, t1280, t1440];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

const String _groupe = 'g1';
const String _seance = 's1';
final DateTime _debut = DateTime(2026, 12, 9, 17);

/// Le service : la seance est terminee, son cahier devient « depose » des
/// que l'enseignant l'envoie, comme chez le serveur.
class ServiceTransmission extends FauxServiceEnseignant {
  @override
  Future<List<SeanceEnseignant>> seances() async {
    lecturesSeances++;
    return <SeanceEnseignant>[
      SeanceEnseignant(
        id: _seance,
        debut: _debut,
        fin: _debut.add(const Duration(minutes: 45)),
        statut: StatutSeance.terminee,
        nbParticipants: 1,
        cahierDepose: cahiersDeposes.isNotEmpty,
        groupeId: _groupe,
        groupeLibelle: 'Perles du Coran',
      ),
    ];
  }
}

/// Le serveur des positions de reprise : la Classe dit 40 (lecture
/// retardee), la seance dit 42 (la page presentee). Ecrire une page la pose
/// pour les deux, comme `enregistrer_page_presentee`.
class PositionsServeur extends PositionRepriseAbsente {
  int classe = 40;
  int seance = 42;
  final List<int> ecrites = <int>[];

  @override
  Future<int?> pageDeLaClasse(String groupeId) async => classe;

  @override
  Future<int?> pageDeLaSeance(String sessionId) async => seance;

  @override
  Future<void> enregistrer({
    required String sessionId,
    required int page,
  }) async {
    ecrites.add(page);
    classe = page;
    seance = page;
  }
}

Future<GoRouter> monterTransmission(
  WidgetTester tester, {
  required ServiceTransmission service,
  required PositionsServeur positions,
  required Size taille,
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  service
    ..groupesRendus = <GroupeEnseignant>[
      GroupeEnseignant(
        id: _groupe,
        libelle: 'Perles du Coran',
        type: TypePublicGroupe.enfant,
        seuilMax: 5,
        creneau: const Creneau(jour: 3, heure: 17, fuseau: 'Europe/Paris'),
        nbMembres: 1,
        creeLe: DateTime(2026, 9, 1),
      ),
    ]
    ..membresRendus = <String, List<MembreSeance>>{
      _groupe: <MembreSeance>[
        membreDeTest(studentId: 'e1', identifiant: 'RA-e1', prenom: 'Khadija'),
      ],
    }
    ..brouillonRendu = BrouillonCahier(
      seanceId: _seance,
      groupeId: _groupe,
      debut: _debut,
      fin: _debut.add(const Duration(minutes: 45)),
      statut: StatutSeance.terminee,
      dureeMinutes: 45,
      minutesInterruption: 0,
      dejaDepose: false,
      participants: <ParticipantBrouillon>[
        ParticipantBrouillon(
          membre: membreDeTest(
            studentId: 'e1',
            identifiant: 'RA-e1',
            prenom: 'Khadija',
          ),
          presence: EtatPresence.presente,
          suspensionPermise: true,
          entreLe: _debut,
        ),
      ],
      evenements: const <EvenementSeance>[],
    );
  final GoRouter routeur = GoRouter(
    initialLocation: Routes.groupePour(_groupe),
    routes: <RouteBase>[
      GoRoute(
        path: '/enseignant/groupe/:groupeId',
        builder: (BuildContext _, GoRouterState etat) =>
            FicheGroupePage(groupeId: etat.pathParameters['groupeId'] ?? ''),
      ),
      GoRoute(
        path: Routes.cahierPour(':seanceId'),
        builder: (BuildContext _, GoRouterState etat) =>
            CahierPage(seanceId: etat.pathParameters['seanceId'] ?? ''),
      ),
      GoRoute(
        path: Routes.enseignantJournee,
        builder: (BuildContext _, GoRouterState _) => const Text('journee'),
      ),
    ],
  );
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        serviceEnseignantProvider.overrideWithValue(service),
        depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
        serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        portPositionRepriseProvider.overrideWithValue(positions),
        groupeProvider(_groupe).overrideWith((Ref _) async => null),
        portHorlogeSeanceProvider.overrideWithValue(const PortHorlogeMuet()),
      ],
      child: TranslationProvider(
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
          themeMode: theme,
          routerConfig: routeur,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('F04 : remplir, envoyer, retrouver la transmission sur la classe', () {
    for (final Size taille in toutes) {
      testWidgets(
        '${_n(taille)} : avant l envoi, la classe dit « A completer » '
        'et la page du serveur ; apres l envoi d un toucher, « Envoye » et '
        'la page confirmee',
        (WidgetTester tester) async {
          final ServiceTransmission service = ServiceTransmission();
          final PositionsServeur positions = PositionsServeur();
          final GoRouter routeur = await monterTransmission(
            tester,
            service: service,
            positions: positions,
            taille: taille,
          );

          // Avant : la transmission est attendue, la page est celle du
          // serveur (en retard : 40).
          expect(
            find.text(t.enseignant.ficheGroupe.cahierTitre),
            findsOneWidget,
          );
          expect(
            find.text(t.enseignant.ficheGroupe.cahierAttendu),
            findsOneWidget,
          );
          expect(
            find.text(t.enseignant.ficheGroupe.cahierEnvoye),
            findsNothing,
          );
          expect(find.text(t.cahierC1.onReprendPage(page: 40)), findsOneWidget);

          // L'enseignant ouvre le cahier, le remplit (tout est nominal : la
          // page proposee est la page presentee, 42) et l'envoie, d'un toucher.
          routeur.go(Routes.cahierPour(_seance));
          await tester.pumpAndSettle();
          final Finder valider = find.byKey(
            const ValueKey<String>('cahier-valider'),
          );
          await tester.ensureVisible(valider);
          await tester.pumpAndSettle();
          await tester.tap(valider);
          await tester.pumpAndSettle();
          expect(service.cahiersDeposes, hasLength(1));
          expect(service.cahiersDeposes.single.contenu['page_reprise'], 42);
          expect(positions.ecrites, <int>[42]);

          // Apres : la classe montre la transmission et la page confirmee.
          routeur.go(Routes.groupePour(_groupe));
          await tester.pumpAndSettle();
          expect(
            find.text(t.enseignant.ficheGroupe.cahierEnvoye),
            findsOneWidget,
          );
          expect(
            find.text(t.enseignant.ficheGroupe.cahierAttendu),
            findsNothing,
          );
          expect(find.text(t.cahierC1.onReprendPage(page: 42)), findsOneWidget);
          expect(find.text(t.cahierC1.onReprendPage(page: 40)), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
