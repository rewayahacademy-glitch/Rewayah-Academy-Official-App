import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/communications/modeles_communication.dart';
import 'package:rewayah_academy/core/domain/enums.dart' show StatutSeance;
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/port_remplacements.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/stat_tile.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/com_annonces/annonces_de_classe.dart';
import 'package:rewayah_academy/features/com_messages/entree_messages_contexte.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/preparation_seance.dart';
import 'package:rewayah_academy/features/foyer/photo_eleve.dart';
import 'package:rewayah_academy/features/journee/carte_nouvelle_date.dart';
import 'package:rewayah_academy/features/revue_groupe/anomalies_revue.dart';
import 'package:rewayah_academy/features/salle/position_reprise.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/emplacements_groupe.dart';

import '../capture/outil_capture.dart';
import '../support/aucun_mot_coupe.dart';
import '../support/harnais.dart';
import '../support/hors_ligne_une_fois.dart';
import '../support/relecture_ratee.dart';
import '../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;

const String _groupeId = 'g1';

GroupeEnseignant _groupe({
  String id = _groupeId,
  String libelle = 'Perles du Coran',
  TypePublicGroupe type = TypePublicGroupe.enfant,
  int seuilMax = 5,
  int nbMembres = 3,
  int jour = 3,
  int heure = 17,
}) => GroupeEnseignant(
  id: id,
  libelle: libelle,
  type: type,
  seuilMax: seuilMax,
  creneau: Creneau(jour: jour, heure: heure, fuseau: 'Europe/Paris'),
  nbMembres: nbMembres,
  creeLe: DateTime.now(),
);

List<Override> _surcharges(FauxServiceEnseignant enseignant) => <Override>[
  serviceEnseignantProvider.overrideWithValue(enseignant),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  groupeProvider(_groupeId).overrideWith((Ref _) async => null),
  // Lot salle 3 : la carte lit l'horloge de la Classe ; aucune seance ni
  // occurrence ici, elle dit « Aucune seance prevue ».
  portHorlogeSeanceProvider.overrideWithValue(const PortHorlogeMuet()),
  // Une Classe absente de ses groupes est cherchee parmi ses remplacements ;
  // aucun ici, la fiche reste « introuvable ».
  offresCommunesProvider.overrideWith(
    (Ref _) => Stream<List<OffreCommune>>.value(const <OffreCommune>[]),
  ),
];

/// Un service qui rend un groupe et ses membres.
FauxServiceEnseignant _avec({
  List<GroupeEnseignant>? groupes,
  List<MembreSeance> membres = const <MembreSeance>[],
}) => FauxServiceEnseignant()
  ..groupesRendus = groupes ?? <GroupeEnseignant>[_groupe()]
  ..membresRendus = <String, List<MembreSeance>>{_groupeId: membres};

/// La fenetre du telephone ou l'enseignant travaille.
void _fenetreTelephone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Une fenetre haute, le temps d'un test.
///
/// `tester.tap` ne touche rien hors du viewport : sans cette fenetre, l'action
/// posee sous la liste des membres ne serait pas atteignable, et le test
/// mesurerait la hauteur de la fenetre au lieu du chemin de navigation.
void _fenetreHaute(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Le routeur minimal : la fiche, et les deux ecrans qu'elle peut atteindre.
List<RouteBase> _routes() => <RouteBase>[
  GoRoute(
    path: '/enseignant/groupe/:groupeId',
    builder: (BuildContext _, GoRouterState etat) =>
        FicheGroupePage(groupeId: etat.pathParameters['groupeId'] ?? ''),
  ),
  GoRoute(
    path: '/enseignant/groupe/:groupeId/revue',
    builder: (BuildContext _, GoRouterState etat) =>
        Text('revue:${etat.pathParameters['groupeId']}'),
  ),
  GoRoute(
    path: Routes.enseignantJournee,
    builder: (BuildContext _, GoRouterState _) => const Text('journee'),
  ),
  GoRoute(
    path: Routes.enseignantClasses,
    builder: (BuildContext _, GoRouterState _) => const Text('classes'),
  ),
];

/// La position de reprise lue au serveur, fixee.
class _PositionFixe extends PositionRepriseAbsente {
  const _PositionFixe(this.page);

  final int page;

  @override
  Future<int?> pageDeLaClasse(String groupeId) async => page;
}

/// « Lundi 21 septembre · À écrire » : le point qui manque, et son cours.
Finder _pointAttenduDu(DateTime jour) => find.text(
  LibellesGroupe.joindre(
    dateDeLAppareil(jour),
    t.enseignant.ficheGroupe.pointAttendu,
  ),
);

void main() {
  for (final StatutSeance statut in const <StatutSeance>[
    StatutSeance.eleveAbsent,
    StatutSeance.incidentTechnique,
  ]) {
    testWidgets('derniere seance ${statut.name} : la ligne mene a son point, '
        'comme sur l accueil', (WidgetTester tester) async {
      _fenetreHaute(tester);
      final FauxServiceEnseignant enseignant = _avec()
        ..seancesRendues = <SeanceEnseignant>[
          seanceDeTest(
            debut: DateTime.now().subtract(const Duration(days: 1)),
            statut: statut,
            groupeId: _groupeId,
          ),
        ];
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: <Override>[
            ..._surcharges(enseignant),
            // Le serveur ne rend jamais l'etat du point de cette seance.
            etatsPointsProvider.overrideWith(
              (Ref _) async => EtatsPoints(
                debut: DateTime.now().subtract(const Duration(days: 30)),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _pointAttenduDu(DateTime.now().subtract(const Duration(days: 1))),
        findsOneWidget,
      );
    });
  }

  testWidgets('un point manque a une seance d avant la derniere : c est lui '
      'que la page dit, comme la carte de « Classes »', (
    WidgetTester tester,
  ) async {
    _fenetreHaute(tester);
    final DateTime hier = DateTime.now().subtract(const Duration(days: 1));
    SeanceEnseignant tenue(String id, DateTime debut) => seanceDeTest(
      id: id,
      debut: debut,
      statut: StatutSeance.terminee,
      groupeId: _groupeId,
    );
    await tester.pumpWidget(
      hote(
        const FicheGroupePage(groupeId: _groupeId),
        surcharges: <Override>[
          ..._surcharges(
            _avec()
              ..seancesRendues = <SeanceEnseignant>[
                tenue('ecrite', hier),
                tenue('manque', hier.subtract(const Duration(days: 1))),
              ],
          ),
          etatsPointsProvider.overrideWith(
            (Ref _) async => EtatsPoints(
              debut: hier.subtract(const Duration(days: 30)),
              seances: const <String, EtatPoint>{
                'ecrite': EtatPoint.envoye,
                'manque': EtatPoint.aEcrire,
              },
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    // Et de quel cours : pas celui d'hier, dont le point est ecrit.
    expect(
      _pointAttenduDu(hier.subtract(const Duration(days: 1))),
      findsOneWidget,
    );
  });

  // Lot salle 3 : `mes_groupes_famille_v` ne rend rien a l'enseignant (le faux
  // du port rend `null`, comme la base) ; la carte lit l'horloge de la Classe
  // et propose « Rejoindre la salle » pendant une seance en cours.
  testWidgets('enseignant, seance en cours : « Rejoindre la salle », jamais '
      '« Aucune seance prevue »', (WidgetTester tester) async {
    _fenetreHaute(tester);
    final DateTime debut = DateTime.utc(2026, 10, 25, 18);
    final SessionClockVM enCours = SessionClockVM.depuisFenetre(
      fenetre: FenetreSeance(
        debutUtc: debut,
        finPrevueUtc: debut.add(const Duration(minutes: 90)),
        fenetreAcces: const Duration(minutes: 20),
        graceApresFin: const Duration(minutes: 15),
      ),
      maintenantServeurUtc: debut.add(const Duration(minutes: 35)),
      sessionId: 'seance-en-cours',
      horlogeUtilisateur: const HorlogeAffichee(
        fuseauIana: 'Europe/Paris',
        libelleVille: 'Paris',
        heureLocaleRendue: '19:00',
        dateLocaleRendue: 'Dimanche 25 octobre',
      ),
    );
    final List<String> entrees = <String>[];
    Object? erreur;
    await tester.pumpWidget(
      hote(
        FicheGroupePage(groupeId: _groupeId, onPreparer: entrees.add),
        surcharges: <Override>[
          ..._surcharges(_avec()),
          // Un report attend sa date : il ne passe pas devant la salle ouverte.
          mesSeancesReporteesProvider.overrideWith(
            (Ref _) async => <SeanceReportee>[
              SeanceReportee(
                id: 'r1',
                seanceId: 'reportee',
                groupeId: _groupeId,
                classe: 'Alif',
                debut: debut.subtract(const Duration(days: 7)),
                fin: debut.subtract(const Duration(days: 7, hours: -1)),
                fuseau: 'Europe/Paris',
                enseignant: '',
              ),
            ],
          ),
          horlogeClasseLueProvider(_groupeId)
              .overrideWith((Ref _) async => enCours),
          horlogeGroupeProvider(_groupeId).overrideWith(
            (Ref _) => switch (erreur) {
              null => Stream<SessionClockVM>.value(enCours),
              final Object e => Stream<SessionClockVM>.error(e),
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.classe.entree.aucune), findsNothing);
    expect(find.text(LibellesGroupe.aucuneSeance), findsNothing);
    final Finder bouton = find.widgetWithText(
      ActionPrincipale,
      t.enseignant.journee.rejoindreSalle,
    );
    expect(bouton, findsOneWidget);
    expect(
      tester.getTopLeft(bouton).dy,
      lessThan(tester.getTopLeft(find.byType(CarteNouvelleDate)).dy),
    );
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pumpAndSettle();
    expect(entrees, <String>['seance-en-cours']);
    // Relue : la lecture ponctuelle d'avant ne remplace pas un refus.
    final ProviderContainer c = ProviderScope.containerOf(
      tester.element(find.byType(FicheGroupePage)),
    );
    await horlogeRelue(
      tester,
      rejoindre: bouton,
      relire: (Object e) {
        erreur = e;
        c.invalidate(horlogeGroupeProvider(_groupeId));
      },
    );
  });

  testWidgets('enseignant, horloge vivante refusee des sa premiere lecture : '
      'pas de « Rejoindre », meme si l autre lecture a reussi', (
    WidgetTester tester,
  ) async {
    _fenetreHaute(tester);
    final DateTime debut = DateTime.utc(2026, 10, 25, 18);
    await tester.pumpWidget(
      hote(
        const FicheGroupePage(groupeId: _groupeId),
        surcharges: <Override>[
          ..._surcharges(_avec()),
          horlogeClasseLueProvider(_groupeId).overrideWith(
            (Ref _) async => SessionClockVM.depuisFenetre(
              fenetre: FenetreSeance(
                debutUtc: debut,
                finPrevueUtc: debut.add(const Duration(minutes: 90)),
                fenetreAcces: const Duration(minutes: 20),
                graceApresFin: const Duration(minutes: 15),
              ),
              maintenantServeurUtc: debut.add(const Duration(minutes: 35)),
              sessionId: 'seance-en-cours',
              horlogeUtilisateur: const HorlogeAffichee(
                fuseauIana: 'Europe/Paris',
                libelleVille: 'Paris',
                heureLocaleRendue: '19:00',
                dateLocaleRendue: 'Dimanche 25 octobre',
              ),
            ),
          ),
          horlogeGroupeProvider(
            _groupeId,
          ).overrideWith((Ref _) => Stream<SessionClockVM>.error(refusServeur)),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.enseignant.journee.rejoindreSalle), findsNothing);
    expect(find.text(t.classe.entree.indisponibleCourt), findsOneWidget);
  });

  testWidgets('enseignant, aucune seance ni occurrence : « Aucune seance '
      'prevue »', (WidgetTester tester) async {
    _fenetreHaute(tester);
    await tester.pumpWidget(
      hote(
        const FicheGroupePage(groupeId: _groupeId),
        surcharges: _surcharges(_avec()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(LibellesGroupe.aucuneSeance), findsOneWidget);
    expect(
      find.widgetWithText(
        ActionPrincipale,
        t.enseignant.journee.rejoindreSalle,
      ),
      findsNothing,
    );
  });

  group('ENS-07 : les etats de la fiche', () {
    testWidgets('loading : un squelette a la forme de la fiche', (
      WidgetTester tester,
    ) async {
      final FauxServiceEnseignant enseignant = _avec(
        membres: <MembreSeance>[membreDeTest()],
      )..delai = const Duration(milliseconds: 40);

      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(enseignant),
        ),
      );
      await tester.pump();

      expect(find.byType(Skeleton), findsWidgets);

      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
    });

    testWidgets('content : le groupe, son public, son creneau hebdomadaire', (
      WidgetTester tester,
    ) async {
      final FauxServiceEnseignant enseignant = _avec(
        membres: <MembreSeance>[
          membreDeTest(prenom: 'Khadija', niveau: 'Debutant'),
          membreDeTest(
            studentId: 'e2',
            identifiant: 'STUD-IB-000004',
            prenom: 'Ibrahim',
          ),
        ],
      );

      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(enseignant),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Perles du Coran'), findsOneWidget);
      expect(find.text('Fiche du groupe'), findsNothing);
      // Le type de groupe, information pedagogique : les libelles de public
      // existent deja sous `admin.groupes.*`, aucune cle jumelle n'a ete creee.
      expect(find.text(t.admin.groupes.typeEnfant), findsOneWidget);
      expect(find.text(t.admin.groupes.typeAdulte), findsNothing);
      // Le rendez-vous hebdomadaire, sur une ligne discrete.
      expect(
        find.text(
          t.enseignant.ficheGroupe.creneauHebdo(
            jour: t.disponibilites.joursLongs[2],
            // Sans lecture du fuseau de la classe, son heure est dite avec la
            // ville de son fuseau.
            heure: '17:00 (heure de Paris)',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Khadija'), findsOneWidget);
      expect(find.text('Ibrahim'), findsOneWidget);
    });

    testWidgets('CAHIER-C1 : la page presentee au serveur devient « On '
        'reprend page 14 » dans la preparation', (WidgetTester tester) async {
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: <Override>[
            ..._surcharges(_avec()),
            portPositionRepriseProvider.overrideWithValue(
              const _PositionFixe(14),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(t.enseignant.ficheGroupe.positionReprise),
        findsOneWidget,
      );
      expect(find.text(t.cahierC1.onReprendPage(page: 14)), findsOneWidget);
      expect(find.text(t.enseignant.ficheGroupe.preparationVide), findsNothing);
    });

    testWidgets('sans seance a venir ni rien a dire : pas de bloc « A '
        'preparer » ; revue vide : pas de lien', (WidgetTester tester) async {
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: <Override>[
            ..._surcharges(_avec(membres: <MembreSeance>[membreDeTest()])),
            groupeProvider.overrideWith((Ref _, String _) async => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(t.enseignant.ficheGroupe.preparationTitre),
        findsNothing,
      );
      expect(find.text(t.enseignant.ficheGroupe.revue), findsNothing);
    });

    testWidgets('empty : un groupe sans eleve le dit, sans bouton', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(
            _avec(groupes: <GroupeEnseignant>[_groupe(nbMembres: 0)]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.enseignant.ficheGroupe.aucunMembre), findsOneWidget);
      expect(
        find.text(t.enseignant.ficheGroupe.aucunMembreDetail),
        findsOneWidget,
      );
      // L'enseignant ne compose pas son groupe : aucune action ne lui est
      // proposee pour y remedier.
      expect(find.text(t.commun.reessayer), findsNothing);
    });

    testWidgets('une relecture en panne garde la fiche, un refus la '
        'remplace', (WidgetTester tester) async {
      final FauxServiceEnseignant enseignant = _avec();
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(enseignant),
          avis: true,
        ),
      );
      await tester.pumpAndSettle();
      await panneGardeRefusRemplace(
        tester,
        page: find.byType(FicheGroupePage),
        contenu: find.text('Perles du Coran'),
        erreur: find.text(t.enseignant.ficheGroupe.erreur),
        casser: (Object? e) => enseignant.erreurLecture = e,
        relire: (ProviderContainer c) => c
          ..invalidate(groupesEnseignantProvider)
          ..invalidate(membresGroupeEnseignantProvider(_groupeId)),
      );
    });

    testWidgets('error : une phrase, et une relecture qui relit vraiment', (
      WidgetTester tester,
    ) async {
      final FauxServiceEnseignant enseignant = _avec()
        ..erreurLecture = StateError('mes_groupes_v absente');

      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(enseignant),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.enseignant.ficheGroupe.erreur), findsOneWidget);

      enseignant.erreurLecture = null;
      await tester.tap(find.text(t.commun.reessayer));
      await tester.pumpAndSettle();

      expect(find.text('Perles du Coran'), findsOneWidget);
    });

    testWidgets('un groupe qui n est pas le sien ne devient pas une erreur', (
      WidgetTester tester,
    ) async {
      // `mes_groupes_v` ne rend que ses groupes actifs : une absence est un
      // groupe cloture ou celui d'un collegue, pas une panne de lecture.
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: 'autre'),
          surcharges: _surcharges(_avec()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.enseignant.ficheGroupe.introuvable), findsOneWidget);
      expect(find.text(t.enseignant.ficheGroupe.erreur), findsNothing);
    });
  });

  group('ENS-07 : ce que la fiche ne montre jamais', () {
    testWidgets('un membre porte prenom, identifiant immuable et niveau', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(
            _avec(
              membres: <MembreSeance>[
                membreDeTest(prenom: 'Khadija', niveau: 'Debutant'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Khadija'), findsOneWidget);
      // L'identifiant immuable est le seul moyen de nommer un eleve sans nom de
      // famille : il est rendu en entier.
      expect(find.text('RA-0001'), findsOneWidget);
      // CL-4.4b : le niveau tient la ligne secondaire, tel que saisi
      // (`student_profiles.level`, un texte libre), dans la ligne de l'eleve.
      expect(
        find.descendant(
          of: find.byType(GroupeReglages),
          matching: find.text('Debutant'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'sans niveau, la fiche se tait plutot que d afficher un tiret',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          hote(
            const FicheGroupePage(groupeId: _groupeId),
            surcharges: _surcharges(
              _avec(membres: <MembreSeance>[membreDeTest(prenom: 'Khadija')]),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Khadija'), findsOneWidget);
        // Aucune ligne « niveau : - » : une promesse non tenue a chaque eleve
        // coute plus cher que le silence.
        expect(find.textContaining('Niveau'), findsNothing);
      },
    );

    testWidgets('un prenom masque laisse l identifiant nommer l eleve', (
      WidgetTester tester,
    ) async {
      // Sous observation, la base masque le prenom : l'eleve doit rester
      // designable.
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(
            _avec(
              membres: <MembreSeance>[
                membreDeTest(prenom: null, identifiant: 'RA-0042'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // L'identifiant nomme la ligne ; il n'est pas repete en valeur.
      expect(
        find.descendant(
          of: find.byType(GroupeReglages),
          matching: find.text('RA-0042'),
        ),
        findsOneWidget,
      );
    });
  });

  group('ENS-07 : la capacite et le seuil (CL-4.4b)', () {
    testWidgets('la capacite se lit en pastille sur le seuil du groupe, '
        'sans tuile de places libres', (WidgetTester tester) async {
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(
            _avec(
              groupes: <GroupeEnseignant>[_groupe(seuilMax: 5, nbMembres: 3)],
              membres: <MembreSeance>[membreDeTest()],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder pastille = find.widgetWithText(
        StatusPill,
        t.tc.groupe.carte.capacitePhrase(membres: 3, seuil: 5),
      );
      expect(pastille, findsOneWidget);
      expect(tester.widget<StatusPill>(pastille).ton, TonEtat.neutre);
      expect(find.byType(StatTile), findsNothing);
      expect(find.text('places libres'), findsNothing);
      expect(find.text('place libre'), findsNothing);
    });

    testWidgets('un groupe complet le dit par le ton de sa pastille', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(
            _avec(
              groupes: <GroupeEnseignant>[_groupe(seuilMax: 5, nbMembres: 5)],
              membres: <MembreSeance>[
                membreDeTest(prenom: 'Un'),
                membreDeTest(
                  studentId: 'e2',
                  identifiant: 'RA-2',
                  prenom: 'Deux',
                ),
                membreDeTest(
                  studentId: 'e3',
                  identifiant: 'RA-3',
                  prenom: 'Trois',
                ),
                membreDeTest(
                  studentId: 'e4',
                  identifiant: 'RA-4',
                  prenom: 'Quatre',
                ),
                membreDeTest(
                  studentId: 'e5',
                  identifiant: 'RA-5',
                  prenom: 'Cinq',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder pastille = find.widgetWithText(
        StatusPill,
        t.tc.groupe.carte.capacitePhrase(membres: 5, seuil: 5),
      );
      expect(pastille, findsOneWidget);
      expect(tester.widget<StatusPill>(pastille).ton, TonEtat.avertissement);
      // Une ligne par eleve, dans un seul groupe, jamais une carte par eleve ;
      // L11 : le second groupe est la ligne « Reglages de la classe ».
      expect(find.byType(GroupeReglages), findsNWidgets(2));
      for (final String prenom in <String>[
        'Un',
        'Deux',
        'Trois',
        'Quatre',
        'Cinq',
      ]) {
        expect(
          find.descendant(
            of: find.byType(GroupeReglages),
            matching: find.text(prenom),
          ),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: find.byType(AppCard), matching: find.text('Un')),
        findsNothing,
      );
    });
  });

  group('ENS-07 : une pose, avec sa sortie', () {
    // H19-G (enseignant S2-9) : la fleche d'en-tete ; sans page d'avant
    // (rechargement, sortie de la salle), « Classes », a qui la fiche
    // appartient, et plus la Journee.
    testWidgets('la fleche sans page d avant ramene a Classes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.groupePour(_groupeId),
          routes: _routes(),
          surcharges: _surcharges(_avec()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DisqueRetour), findsOneWidget);
      await tester.tap(find.byType(DisqueRetour));
      await tester.pumpAndSettle();

      expect(find.text('classes'), findsOneWidget);
      expect(find.text('journee'), findsNothing);
    });

    // Ouvert par-dessus un ecran, le Retour y ramene (branche `pop`).
    testWidgets('ouverte par-dessus, le retour ramene a l ecran precedent', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hoteRoutant(
          depart: '/precedent',
          routes: <RouteBase>[
            GoRoute(
              path: '/precedent',
              builder: (BuildContext contexte, GoRouterState _) => TextButton(
                onPressed: () =>
                    GoRouter.of(contexte).push(Routes.groupePour(_groupeId)),
                child: const Text('precedent'),
              ),
            ),
            ..._routes(),
          ],
          surcharges: _surcharges(_avec()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('precedent'));
      await tester.pumpAndSettle();
      expect(find.byType(FicheGroupePage), findsOneWidget);

      await tester.tap(find.byType(DisqueRetour));
      await tester.pumpAndSettle();

      expect(find.text('precedent'), findsOneWidget);
      expect(find.byType(FicheGroupePage), findsNothing);
      expect(find.text('journee'), findsNothing);
    });

    testWidgets('la revue courte du groupe s ouvre depuis la fiche', (
      WidgetTester tester,
    ) async {
      // 1200 de large : la fiche passe a deux colonnes, et l'action de revue
      // reste atteignable.
      _fenetreHaute(tester);
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.groupePour(_groupeId),
          routes: _routes(),
          surcharges: <Override>[
            ..._surcharges(_avec(membres: <MembreSeance>[membreDeTest()])),
            anomaliesGroupeProvider.overrideWith(
              (Ref _, String _) async => const <AnomalieRevue>[
                AnomalieRevue(
                  type: TypeAnomalieRevue.gateAVenir,
                  studentId: 'e1',
                  eleve: 'Khadija',
                ),
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t.enseignant.ficheGroupe.revue));
      await tester.pumpAndSettle();

      expect(find.text('revue:g1'), findsOneWidget);
    });

    testWidgets('a 390 x 844, la fiche tient sans deborder', (
      WidgetTester tester,
    ) async {
      _fenetreTelephone(tester);
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(
            _avec(
              membres: <MembreSeance>[
                membreDeTest(prenom: 'Khadija', niveau: 'Debutant'),
                membreDeTest(
                  studentId: 'e2',
                  identifiant: 'STUD-IB-000004',
                  prenom: 'Ibrahim',
                  niveau: 'Intermediaire',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('a 200 % de taille de texte, rien n est rogne', (
      WidgetTester tester,
    ) async {
      _fenetreTelephone(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: _surcharges(
            _avec(
              membres: <MembreSeance>[
                membreDeTest(prenom: 'Khadija', niveau: 'Debutant'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('ENS-07 perfectionne (EN-3)', () {
    List<Override> avecProjections(
      FauxServiceEnseignant enseignant,
    ) => <Override>[
      ..._surcharges(enseignant),
      projectionElevesProvider(_groupeId).overrideWith(
        (Ref _) => const <String, ProjectionEleve>{
          'e1': ProjectionEleve(pageReprise: 'Page 6'),
          'e2': ProjectionEleve(pageReprise: 'Page 8'),
        },
      ),
      progressionGroupeProvider(_groupeId).overrideWith(
        (Ref _) =>
            const ProgressionCompacte(chapitre: 'Chapitre 2', fraction: 0.4),
      ),
    ];
    final List<MembreSeance> deux = <MembreSeance>[
      membreDeTest(),
      membreDeTest(studentId: 'e2', identifiant: 'RA-0002', prenom: 'Idris'),
    ];

    testWidgets('aucun indicateur par eleve (N2, EN-IND)', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: avecProjections(_avec(membres: deux)),
        ),
      );
      await tester.pumpAndSettle();

      for (final String mot in <String>[
        'Présence régulière',
        'À renforcer',
        'Absence récente',
      ]) {
        expect(find.text(mot), findsNothing);
      }
      // La progression de la classe tient une ligne, valeur ecrite.
      expect(
        find.text(t.enseignant.ficheGroupe.progressionTitre),
        findsOneWidget,
      );
      expect(
        find.text(
          t.classe.entree.progressionValeur(
            chapitre: 'Chapitre 2',
            pourcentage: 40,
          ),
        ),
        findsOneWidget,
      );
      // La photo de l'eleve, initiales en repli (E5, K-44).
      expect(find.byType(PhotoEleve), findsNWidgets(2));
    });

    testWidgets(
      'toute la ligne d un eleve passe par le point d entree unique',
      (WidgetTester tester) async {
        _fenetreHaute(tester);
        final List<String> ouverts = <String>[];
        await tester.pumpWidget(
          hote(
            FicheGroupePage(groupeId: _groupeId, onOuvrirEleve: ouverts.add),
            surcharges: avecProjections(_avec(membres: deux)),
          ),
        );
        await tester.pumpAndSettle();

        // Un appui sur l'identifiant, pas sur le prenom : c'est toute la
        // ligne.
        await tester.tap(find.text('RA-0002'));
        await tester.pumpAndSettle();
        expect(ouverts, <String>['e2']);
      },
    );

    // UX_REVIEW_04 n. 12 b : a 1200, le panneau ferme rend le focus a la
    // ligne de l'eleve.
    testWidgets('le panneau ferme, le focus revient a la ligne', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      await tester.pumpWidget(
        hote(
          FicheGroupePage(groupeId: _groupeId, onOuvrirEleve: (String _) {}),
          surcharges: avecProjections(_avec(membres: deux)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('RA-0002'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('panneau-e2')), findsOneWidget);

      await tester.tap(find.text(t.enseignant.eleve.retour));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('panneau-e2')), findsNothing);

      final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
      expect(focus, isNotNull);
      expect(
        find.descendant(
          of: find.byElementPredicate((Element e) => e == focus),
          matching: find.text('RA-0002'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('sans point d entree, la ligne ne promet rien', (
      WidgetTester tester,
    ) async {
      _fenetreHaute(tester);
      await tester.pumpWidget(
        hote(
          const FicheGroupePage(groupeId: _groupeId),
          surcharges: avecProjections(_avec(membres: deux)),
        ),
      );
      await tester.pumpAndSettle();

      // Aucune ligne d'eleve ne se presse tant qu'ENS-11 n'existe pas.
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Idris'),
            matching: find.byType(GroupeReglages),
          ),
          matching: find.byType(Pressable),
        ),
        findsNothing,
      );
    });
  });

  // Reprise de EA-HL-DOUBLE-1f (K-59, decide par delegation le 09/10,
  // DIR-REP-1) : la seance qui n'a pas pu etre lue ne dit plus
  // « L'information sur la seance est indisponible pour l'instant. »,
  // indisponibilite affirmee cote service. Elle dit ce qui n'a pas abouti et
  // la cause probable dans la formulation unique, sous le bandeau.
  group('EA-HL-DOUBLE-1f : seance illisible', () {
    List<Override> surchargesEchec({bool horsLigne = true}) => <Override>[
      serviceEnseignantProvider.overrideWithValue(_avec()),
      serviceReseauProvider.overrideWithValue(
        FauxServiceReseau(horsLigneRendu: horsLigne),
      ),
      // Lot salle 3 : la carte lit l'horloge de la Classe, plus
      // `groupeProvider` ; c'est sa lecture qui echoue ici.
      horlogeClasseLueProvider(_groupeId)
          .overrideWith((Ref _) async => throw StateError('lecture coupee')),
      horlogeGroupeProvider(_groupeId).overrideWith(
        (Ref _) => Stream<SessionClockVM>.error(StateError('lecture coupee')),
      ),
    ];

    Future<void> monter(
      WidgetTester tester, {
      bool horsLigne = true,
      ThemeMode themeMode = ThemeMode.light,
      TextDirection? direction,
      double echelle = 1,
    }) async {
      await tester.pumpWidget(
        hoteRoutant(
          depart: '/enseignant/groupe/$_groupeId',
          routes: _routes(),
          surcharges: surchargesEchec(horsLigne: horsLigne),
          themeMode: themeMode,
          direction: direction,
          echelle: echelle,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('hors ligne : aucune cause cote service affirmee, la cause '
        'probable une fois, et Reessayer', (WidgetTester tester) async {
      _fenetreHaute(tester);
      await monter(tester);

      expect(find.text(t.classe.entree.indisponibleCourt), findsOneWidget);
      expect(find.text(t.classe.entree.indisponibleInvitation), findsOneWidget);
      expect(causesAffirmees(), findsNothing);
      expect(find.textContaining(formulationCauseProbable), findsOneWidget);
      expectHorsLigneUneFois();
      expect(find.text(t.classe.entree.reessayer), findsOneWidget);
    });

    // La phrase entiere de cause probable posee dans le message en style titre
    // faisait 14 lignes en gras a 320 px texte x2. Le message, rendu, tient en
    // 4 lignes au plus ; la cause est dans l'invitation, en style courant.
    group('320 texte x2 : message court (polices du depot)', () {
      setUpAll(chargerPolicesDuDepot);
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('${sens.name} : le message en titre tient en 4 lignes', (
          WidgetTester tester,
        ) async {
          tester.view.physicalSize = const Size(320, 2400);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await monter(tester, direction: sens, echelle: 2);

          final Finder message = find.textContaining(
            RegExp("n'a pas pu être chargée"),
          );
          expect(message, findsOneWidget);
          final RenderParagraph rendu = tester.renderObject<RenderParagraph>(
            find.descendant(of: message, matching: find.byType(RichText)),
          );
          final TextPainter mesure = TextPainter(
            text: rendu.text,
            textDirection: rendu.textDirection,
            textScaler: rendu.textScaler,
          )..layout(maxWidth: rendu.size.width);
          final int lignes = mesure.computeLineMetrics().length;
          mesure.dispose();
          expect(
            lignes,
            lessThanOrEqualTo(4),
            reason: 'message en $lignes lignes',
          );
          // La cause probable n'est pas dans le message en titre.
          expect(find.textContaining(formulationCauseProbable), findsOneWidget);
          expect(
            formulationCauseProbable.hasMatch(rendu.text.toPlainText()),
            isFalse,
            reason: 'la cause probable est dans le message en titre',
          );
        });
      }
    });

    group('320 texte x2 (polices du depot)', () {
      setUpAll(chargerPolicesDuDepot);
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('320 texte x2, ${sens.name} : aucun mot coupe ni tronque', (
          WidgetTester tester,
        ) async {
          tester.view.physicalSize = const Size(320, 2400);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await monter(tester, direction: sens, echelle: 2);
          expect(find.text(t.classe.entree.indisponibleCourt), findsOneWidget);
          verifierAucunMotCoupe(tester, find.byType(MaterialApp));
        });
      }
    });

    group('Capture EA-HL-DOUBLE-1f', skip: sautSansCapture, () {
      setUpAll(chargerPolicesDuDepot);
      for (final (String, Size, ThemeMode, double, TextDirection, bool) cas
          in <(String, Size, ThemeMode, double, TextDirection, bool)>[
            (
              '390_clair',
              const Size(390, 844),
              ThemeMode.light,
              1,
              TextDirection.ltr,
              true,
            ),
            (
              '390_sombre',
              const Size(390, 844),
              ThemeMode.dark,
              1,
              TextDirection.ltr,
              true,
            ),
            (
              '320x2_clair',
              const Size(320, 1700),
              ThemeMode.light,
              2,
              TextDirection.ltr,
              true,
            ),
            (
              '320x2_rtl_clair',
              const Size(320, 1700),
              ThemeMode.light,
              2,
              TextDirection.rtl,
              true,
            ),
            (
              '320x2_rtl_sombre',
              const Size(320, 1700),
              ThemeMode.dark,
              2,
              TextDirection.rtl,
              true,
            ),
            (
              '1440_clair',
              const Size(1440, 900),
              ThemeMode.light,
              1,
              TextDirection.ltr,
              true,
            ),
            (
              '390_en_ligne_clair',
              const Size(390, 844),
              ThemeMode.light,
              1,
              TextDirection.ltr,
              false,
            ),
          ]) {
        testWidgets(cas.$1, (WidgetTester tester) async {
          fixerVueCapture(tester, cas.$2, 1);
          await monter(
            tester,
            horsLigne: cas.$6,
            themeMode: cas.$3,
            direction: cas.$5,
            echelle: cas.$4,
          );
          expect(tester.takeException(), isNull);
          expect(find.text(t.classe.entree.indisponibleCourt), findsOneWidget);
          expect(causesAffirmees(), findsNothing);
          if (cas.$6) {
            expectHorsLigneUneFois();
          }
          verifierAucunMotCoupe(tester, find.byType(MaterialApp));
          debugPrint(
            'PNG ${await capturerVue(tester, 'ea_hl_double1f_fiche_seance_echec_${cas.$1}')}',
          );
        });
      }
    });
  });

  testWidgets('COM-F : annonces et Messages de la Classe rendus en fin de '
      'section, sur le groupe affiche', (WidgetTester tester) async {
    await tester.pumpWidget(
      hote(
        const FicheGroupePage(groupeId: _groupeId),
        surcharges: _surcharges(_avec()),
      ),
    );
    await tester.pumpAndSettle();
    final AnnoncesDeClasse annonces = tester.widget<AnnoncesDeClasse>(
      find.byType(AnnoncesDeClasse),
    );
    expect(annonces.classeId, _groupeId);
    expect(annonces.ecartAvant, isNotNull);
    expect(annonces.ecartApres, isNull);
    final EntreeMessagesContexte messages = tester
        .widget<EntreeMessagesContexte>(find.byType(EntreeMessagesContexte));
    expect(messages.type, TypeObjetLie.classe);
    expect(messages.objetId, _groupeId);
    expect(messages.ecartAvant, isNotNull);
    expect(messages.ecartApres, isNull);
  });
}
