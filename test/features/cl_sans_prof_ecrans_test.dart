// CL-SANS-PROF (directeur, 01/12/2026 : « je ne vais pas avoir un prof pour
// l'instant ») : les ecrans de la direction et de la famille.
//
// Ce que le test tient, sur les VRAIES pages (seuls les ports sont des
// doubles) :
// - la fiche d'une classe qui attend son enseignant dit « En attente
//   d'enseignant » et propose « Affecter un enseignant » ; le geste part avec
//   la classe, l'enseignant, le motif et une cle d'envoi ; un refus du serveur
//   se dit en une phrase et le renvoi part avec une cle neuve ; apres
//   l'affectation, retour a la liste ;
// - le menu de la ligne propose le meme geste, seulement avec `classes.gerer` ;
// - « Reglages des classes » : rendu seulement avec `reglages.mixite_enfants`,
//   deux bascules qui disent leur effet, un motif, une cle ; chargement,
//   erreur et « Reessayer », hors ligne sans redire le bandeau ;
// - la ligne d'une classe sans enseignant dit « Sans enseignant » une
//   fois, sans deborder, et les autres lignes gardent leur hauteur ;
// - le bloc de l'accueil de la famille : la carte « Classe confirmee,
//   enseignant a venir », l'echec avec « Reessayer », le hors ligne, le
//   chargement.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/port_classes_admin.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/port_creation_classe.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/formulaires/motifs_proposes.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/classes_attente_foyer.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart'
    show portPlacementProvider;
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Creneau;
import 'package:rewayah_academy/core/reseau/etat_sans_donnees.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/avatar_nom.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_attente.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/admin_classes/reglages_classes.dart';
import 'package:rewayah_academy/features/admin_classes/vues_classes.dart'
    show PastillePhase;
import 'package:rewayah_academy/features/admin_groupes/affecter_enseignant_classe.dart';
import 'package:rewayah_academy/features/admin_groupes/groupes_page.dart'
    show FicheClasseAdminPage;

import '../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../support/garde_interface.dart';
import '../support/gestion_eleves/faux_capacites.dart';
import '../support/gestion_eleves/faux_placement.dart';
import '../support/harnais.dart';
import 'support_form_l2.dart';

const String _paris = 'Europe/Paris';

/// Une classe de filles qui attend son enseignante.
const GroupeAdmin _attente = GroupeAdmin(
  id: 'g-attente',
  libelle: 'Al-Huda',
  type: TypePublicGroupe.enfant,
  seuilMax: 5,
  teacherId: '',
  teacherIdentifiant: '',
  teacherPrenom: null,
  teacherNom: null,
  creneau: Creneau(jour: 3, heure: 18, fuseau: _paris),
  nombreMembres: 2,
  actif: true,
);

/// Deux personnes : une enseignante et un enseignant (non choisissable pour
/// une classe de filles).
final List<EnseignantPropose> _enseignants = <EnseignantPropose>[
  const EnseignantPropose(
    id: 'f1',
    libelle: 'Enseignante Exemple',
    identifiant: 'ENS-EE-201',
    genre: GenreEnseignant.femme,
    classesActives: 1,
    fuseauIana: _paris,
  ),
  const EnseignantPropose(
    id: 'h1',
    libelle: 'Enseignant Fictif',
    identifiant: 'ENS-EF-202',
    genre: GenreEnseignant.homme,
    classesActives: 0,
    fuseauIana: _paris,
  ),
];

/// Le service des classes de la direction, avec la classe qui attend.
class _GroupesAvecAttente extends FauxGroupesFormL2 {
  @override
  Future<List<GroupeAdmin>> groupes() async => <GroupeAdmin>[
    groupeFormL2(),
    _attente,
  ];
}

List<Override> _surcharges({
  required FauxPlacement placement,
  Iterable<CapaciteDirection>? capacites,
  bool horsLigne = false,
}) => <Override>[
  ...surchargesFormL2(
    comptes: FauxComptesFormL2(comptesFormL2),
    groupes: _GroupesAvecAttente(),
  ),
  portEnseignantsClasseProvider.overrideWithValue(
    FauxEnseignantsClasse(_enseignants),
  ),
  portPlacementProvider.overrideWithValue(placement),
  portCreationClasseProvider.overrideWithValue(FauxCreationClasse()),
  capacitesDirectionProvider.overrideWith(
    (Ref _) =>
        (capacites == null
                ? FauxCapacites.toutes()
                : FauxCapacites.liste(capacites))
            .lire(),
  ),
  serviceReseauProvider.overrideWithValue(
    FauxServiceReseau(horsLigneRendu: horsLigne),
  ),
];

Future<void> _taille(WidgetTester tester, Size taille) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _presser(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

/// La fiche de [classe], empilee au-dessus de la liste (le retour y mene).
Future<void> _monterFiche(
  WidgetTester tester,
  ClasseListee classe, {
  required FauxPlacement placement,
  Size taille = const Size(1440, 900),
}) async {
  await _taille(tester, taille);
  await tester.pumpWidget(
    hoteRoutant(
      depart: '${Routes.adminOperationsGroupes}/${classe.id}',
      routes: <RouteBase>[
        GoRoute(
          path: Routes.adminOperationsGroupes,
          builder: (BuildContext _, GoRouterState _) => const ClassesPage(),
          routes: <RouteBase>[
            GoRoute(
              path: ':groupeId',
              builder: (BuildContext _, GoRouterState etat) =>
                  FicheClasseAdminPage(
                    groupeId: etat.pathParameters['groupeId']!,
                    classe: classe,
                  ),
            ),
          ],
        ),
      ],
      surcharges: _surcharges(placement: placement),
    ),
  );
  await tester.pumpAndSettle();
}

/// La direction change l'enseignant d'une classe pendant un cours ; le serveur
/// repond [cas].
Future<void> _changer(
  WidgetTester tester,
  String cas, {
  Size taille = const Size(1440, 900),
}) async {
  await _taille(tester, taille);
  await tester.pumpWidget(
    hoteRoutant(
      depart: '/',
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) =>
                Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () =>
                          ouvrirAffecterEnseignant(context, ref, _ficheTenue),
                      child: const Text('ouvrir'),
                    ),
                  ),
                ),
          ),
        ),
      ],
      surcharges: _surcharges(
        placement: FauxPlacement()
          ..seanceEnCours = cas
          ..peutEntrerJusqua = cas == 'maintenant'
              ? DateTime(2027, 1, 8, 18, 30)
              : null,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _presser(tester, find.text('ouvrir'));
  await _presser(tester, find.byKey(const ValueKey<String>('personne-f1')));
  await _presser(
    tester,
    find.text(MotifsProposes.affectationEnseignant().first),
  );
  await _presser(
    tester,
    find.widgetWithText(
      ActionPrincipale,
      t.admin.groupes.dossier.changer.envoyer,
    ),
  );
}

/// La liste des classes de la direction.
Future<void> _monterListe(
  WidgetTester tester, {
  required FauxPlacement placement,
  Iterable<CapaciteDirection>? capacites,
  Size taille = const Size(1440, 900),
  bool horsLigne = false,
}) async {
  await _taille(tester, taille);
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.adminOperationsGroupes,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.adminOperationsGroupes,
          builder: (BuildContext _, GoRouterState _) => const ClassesPage(),
        ),
      ],
      surcharges: _surcharges(
        placement: placement,
        capacites: capacites,
        horsLigne: horsLigne,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const ClasseListee _ficheAttente = ClasseListee(
  groupe: _attente,
  genre: GenreClasse.femmes,
  sansEnseignant: true,
  peutAffecterEnseignant: true,
);

/// Une classe qui a son enseignante : la direction en change.
const ClasseListee _ficheTenue = ClasseListee(
  groupe: GroupeAdmin(
    id: 'g-tenue',
    libelle: 'Al-Huda',
    type: TypePublicGroupe.enfant,
    seuilMax: 5,
    teacherId: 'f0',
    teacherIdentifiant: 'ENS-AN-200',
    teacherPrenom: 'Ancienne',
    teacherNom: 'Exemple',
    creneau: Creneau(jour: 3, heure: 18, fuseau: _paris),
    nombreMembres: 2,
    actif: true,
  ),
  genre: GenreClasse.femmes,
  peutAffecterEnseignant: true,
);

/// [cible] dans la feuille des reglages (la page derriere garde son bouton).
Finder _dansReglages(Finder cible) =>
    find.descendant(of: find.byType(FeuilleReglagesClasses), matching: cible);

Finder _envoyerAffecter() =>
    find.widgetWithText(ActionPrincipale, t.admin.groupes.affecter.envoyer);

void main() {
  group('fiche d\'une classe qui attend son enseignant', () {
    for (final Size taille in const <Size>[
      Size(1440, 900),
      Size(1280, 800),
      Size(390, 844),
    ]) {
      testWidgets('${taille.width.toInt()} px : « En attente d\'enseignant », '
          '« Affecter un enseignant », le geste, puis retour a la liste', (
        WidgetTester tester,
      ) async {
        final FauxPlacement placement = FauxPlacement();
        await _monterFiche(
          tester,
          _ficheAttente,
          placement: placement,
          taille: taille,
        );
        final Finder fiche = find.byKey(FicheClasseAdminPage.cleFiche);
        expect(fiche, findsOneWidget);
        expect(
          find.descendant(
            of: fiche,
            matching: find.text(t.admin.groupes.liste.etatAttente),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: fiche,
            matching: find.text(t.admin.groupes.liste.sansEnseignant),
          ),
          findsOneWidget,
        );
        final Finder affecter = find.byKey(FicheClasseAdminPage.cleAffecter);
        expect(affecter, findsOneWidget);
        // Une action secondaire : jamais un second bouton plein.
        expect(
          tester.widget<ActionPrincipale>(affecter).niveau,
          NiveauAction.secondaire,
        );
        verifierUnSeulBoutonPlein(tester);

        await _presser(tester, affecter);
        expect(find.text(t.admin.groupes.affecter.titre), findsWidgets);
        expect(
          find.text(t.admin.groupes.affecter.intro(nom: _attente.libelle)),
          findsOneWidget,
        );
        // L'enseignant d'une classe de filles est visible, non choisissable.
        expect(
          find.byKey(const ValueKey<String>('personne-h1')),
          findsOneWidget,
        );
        await _presser(
          tester,
          find.byKey(const ValueKey<String>('personne-f1')),
        );
        await _presser(
          tester,
          find.text(MotifsProposes.affectationEnseignant().first),
        );
        await _presser(tester, _envoyerAffecter());

        final ({String geste, Map<String, Object?> params}) g =
            placement.gestes.single;
        expect(g.geste, 'changerEnseignant');
        expect(g.params['classe'], 'g-attente');
        expect(g.params['enseignant'], 'f1');
        expect(g.params['motif'], MotifsProposes.affectationEnseignant().first);
        expect(g.params['cle'], isA<String>());
        expect((g.params['cle']! as String).isNotEmpty, isTrue);
        // La classe a change de ligne : retour a la liste, relue.
        expect(find.byKey(FicheClasseAdminPage.cleFiche), findsNothing);
        expect(find.byType(ClassesPage), findsOneWidget);
      });
    }

    testWidgets('RESTES-CL R-07d : un enseignant sans disponibilite declaree '
        'est affecte, la feuille le dit et se ferme avec « Fermer »', (
      WidgetTester tester,
    ) async {
      final FauxPlacement placement = FauxPlacement()..sansDisponibilite = true;
      await _monterFiche(tester, _ficheAttente, placement: placement);
      await _presser(tester, find.byKey(FicheClasseAdminPage.cleAffecter));
      await _presser(tester, find.byKey(const ValueKey<String>('personne-f1')));
      await _presser(
        tester,
        find.text(MotifsProposes.affectationEnseignant().first),
      );
      await _presser(tester, _envoyerAffecter());
      expect(placement.gestes, hasLength(1));
      // La feuille reste, avec l'avertissement ; la fiche n'a pas bouge.
      expect(
        find.text(t.admin.groupes.affecter.sansDisponibilite),
        findsOneWidget,
      );
      expect(find.byKey(FicheClasseAdminPage.cleFiche), findsOneWidget);
      expect(_envoyerAffecter(), findsNothing);
      await _presser(
        tester,
        find.widgetWithText(ActionPrincipale, t.commun.fermer),
      );
      // Fermee : la suite du geste (retour a la liste) a lieu, image apres image.
      for (int i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.pumpAndSettle();
      expect(
        find.text(t.admin.groupes.affecter.sansDisponibilite),
        findsNothing,
      );
      expect(find.byKey(FicheClasseAdminPage.cleFiche), findsNothing);
    });

    for (final (String cas, String Function() phrase)
        in <(String, String Function())>[
          (
            'maintenant',
            () => t.admin.groupes.affecter.enCoursMaintenantLimite(
              heure: heureChezMoi(DateTime(2027, 1, 8, 18, 30)),
            ),
          ),
          ('trop_tard', () => t.admin.groupes.affecter.enCoursTropTard),
          ('tenue', () => t.admin.groupes.affecter.enCoursTenue),
          ('occupe', () => t.admin.groupes.affecter.enCoursOccupe),
        ]) {
      testWidgets('un cours est en cours ($cas) : la direction lit ce qu il '
          'devient', (WidgetTester tester) async {
        await _changer(tester, cas);
        expect(find.text(phrase()), findsOneWidget);
      });
    }

    testWidgets('sans enseignant choisi : rien ne part, la phrase le dit', (
      WidgetTester tester,
    ) async {
      final FauxPlacement placement = FauxPlacement();
      await _monterFiche(tester, _ficheAttente, placement: placement);
      await _presser(tester, find.byKey(FicheClasseAdminPage.cleAffecter));
      await _presser(
        tester,
        find.text(MotifsProposes.affectationEnseignant().first),
      );
      await _presser(tester, _envoyerAffecter());
      expect(placement.gestes, isEmpty);
      expect(find.text(t.admin.groupes.manqueEnseignant), findsOneWidget);
    });

    testWidgets('refus du serveur : une phrase par code, la feuille reste ; '
        'le renvoi part avec une cle neuve', (WidgetTester tester) async {
      final FauxPlacement placement = FauxPlacement()
        ..erreurGeste = const GesteRefuse('enseignant_indisponible');
      await _monterFiche(tester, _ficheAttente, placement: placement);
      await _presser(tester, find.byKey(FicheClasseAdminPage.cleAffecter));
      await _presser(tester, find.byKey(const ValueKey<String>('personne-f1')));
      await _presser(
        tester,
        find.text(MotifsProposes.affectationEnseignant().first),
      );
      await _presser(tester, _envoyerAffecter());
      expect(
        find.text(
          phraseDuCode(t, 'enseignant_indisponible', const <String, Object?>{}),
        ),
        findsOneWidget,
      );
      expect(find.byKey(FicheClasseAdminPage.cleFiche), findsOneWidget);
      expect(_envoyerAffecter(), findsOneWidget);

      placement.erreurGeste = null;
      await _presser(tester, _envoyerAffecter());
      expect(placement.gestes, hasLength(2));
      expect(
        placement.gestes.last.params['cle'],
        isNot(placement.gestes.first.params['cle']),
      );
      expect(find.byKey(FicheClasseAdminPage.cleFiche), findsNothing);
    });

    testWidgets('reponse perdue : « non confirme », et le renvoi garde la '
        'meme cle (rien n\'est fait deux fois)', (WidgetTester tester) async {
      final FauxPlacement placement = FauxPlacement()
        ..erreurGeste = Exception('reseau');
      await _monterFiche(tester, _ficheAttente, placement: placement);
      await _presser(tester, find.byKey(FicheClasseAdminPage.cleAffecter));
      await _presser(tester, find.byKey(const ValueKey<String>('personne-f1')));
      await _presser(
        tester,
        find.text(MotifsProposes.affectationEnseignant().first),
      );
      await _presser(tester, _envoyerAffecter());
      expect(find.text(t.admin.groupes.affecter.nonConfirme), findsOneWidget);
      placement.erreurGeste = null;
      await _presser(tester, _envoyerAffecter());
      expect(placement.gestes, hasLength(2));
      expect(
        placement.gestes.last.params['cle'],
        placement.gestes.first.params['cle'],
      );
    });

    testWidgets('une classe qui a son enseignant : « Changer d\'enseignant » '
        '(CL-E3), jamais « Affecter »', (WidgetTester tester) async {
      await _monterFiche(
        tester,
        ClasseListee(groupe: groupeFormL2()),
        placement: FauxPlacement(),
      );
      expect(find.byKey(FicheClasseAdminPage.cleFiche), findsOneWidget);
      final Finder bouton = find.byKey(FicheClasseAdminPage.cleAffecter);
      expect(bouton, findsOneWidget);
      expect(
        find.descendant(
          of: bouton,
          matching: find.text(t.admin.groupes.dossier.changer.action),
        ),
        findsOneWidget,
      );
      expect(find.text(t.admin.groupes.affecter.action), findsNothing);
    });
  });

  group('ligne d\'une classe en attente, au bureau', () {
    for (final double largeur in const <double>[1280, 1366, 1440]) {
      testWidgets('${largeur.toInt()} px : « Sans enseignant » dit une fois, '
          'par la colonne Enseignant, sans debordement', (
        WidgetTester tester,
      ) async {
        await _monterListe(
          tester,
          placement: FauxPlacement(),
          capacites: const <CapaciteDirection>[],
          taille: Size(largeur, 800),
        );
        final Finder ligne = find.byKey(ClassesPage.cleLigne('g-attente'));
        final Finder nom = find.descendant(
          of: ligne,
          matching: find.text(_attente.libelle),
        );
        expect(nom, findsOneWidget);
        // La phase n'est pas redite a cote du nom : la colonne Enseignant
        // le dit, une seule fois dans la ligne.
        expect(
          find.descendant(of: ligne, matching: find.byType(PastillePhase)),
          findsNothing,
        );
        expect(
          find.descendant(
            of: ligne,
            matching: find.text(t.ge.classes.sansEnseignant),
          ),
          findsOneWidget,
        );
        // Une classe qui a son enseignant garde sa phase a cote du nom, sur
        // la meme ligne (la hauteur des lignes ne change pas : LISTES-1).
        final Finder phaseAutre = find.byType(PastillePhase);
        expect(phaseAutre, findsWidgets);
        final Rect pastille = tester.getRect(phaseAutre.first);
        final Rect ligneAutre = tester.getRect(
          find
              .ancestor(of: phaseAutre.first, matching: find.byType(AvatarNom))
              .first,
        );
        expect(pastille.top, lessThan(ligneAutre.center.dy));
        expect(pastille.bottom, greaterThan(ligneAutre.center.dy));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('menu de la ligne', () {
    Future<void> ouvrirMenuAttente(WidgetTester tester) async {
      final Finder ligne = find.byKey(ClassesPage.cleLigne('g-attente'));
      expect(ligne, findsOneWidget);
      await _presser(
        tester,
        find.descendant(of: ligne, matching: find.byType(MenuActions)),
      );
    }

    testWidgets('avec « classes.gerer » : « Affecter un enseignant » ouvre la '
        'meme feuille', (WidgetTester tester) async {
      final FauxPlacement placement = FauxPlacement();
      await _monterListe(
        tester,
        placement: placement,
        capacites: <CapaciteDirection>[CapaciteDirection.classesGerer],
      );
      await ouvrirMenuAttente(tester);
      await _presser(tester, find.text(t.admin.groupes.affecter.action).last);
      expect(
        find.text(t.admin.groupes.affecter.intro(nom: _attente.libelle)),
        findsOneWidget,
      );
    });

    testWidgets('sans « classes.gerer » : le geste n\'est pas propose', (
      WidgetTester tester,
    ) async {
      await _monterListe(
        tester,
        placement: FauxPlacement(),
        capacites: const <CapaciteDirection>[],
      );
      await ouvrirMenuAttente(tester);
      expect(find.text(t.admin.groupes.affecter.action), findsNothing);
    });
  });

  group('Reglages des classes', () {
    final k = t.ge.classes.reglages;

    testWidgets('sans « reglages.mixite_enfants » : aucune entree', (
      WidgetTester tester,
    ) async {
      await _monterListe(
        tester,
        placement: FauxPlacement(),
        capacites: <CapaciteDirection>[CapaciteDirection.classesGerer],
      );
      expect(find.byKey(ClassesPage.cleReglages), findsNothing);
    });

    for (final Size taille in const <Size>[
      Size(1440, 900),
      Size(1280, 800),
      Size(390, 844),
    ]) {
      testWidgets('${taille.width.toInt()} px : l\'entree, les deux bascules '
          'qui disent leur effet, puis « Photo » eteinte avec un motif', (
        WidgetTester tester,
      ) async {
        final FauxPlacement placement = FauxPlacement();
        await _monterListe(
          tester,
          placement: placement,
          capacites: <CapaciteDirection>[
            CapaciteDirection.reglagesMixiteEnfants,
          ],
          taille: taille,
        );
        final Finder entree = find.byKey(ClassesPage.cleReglages);
        expect(entree, findsOneWidget);
        // Au bureau, une icone sur la ligne du titre ; au telephone, un lien.
        expect(
          tester.widget(entree),
          taille.width < 600 ? isA<LienFleche>() : isA<BoutonIcone>(),
        );
        await _presser(tester, entree);
        expect(find.text(k.contexte), findsOneWidget);
        expect(find.text(k.mixiteTitre), findsOneWidget);
        expect(find.text(k.photoTitre), findsOneWidget);
        // L'effet de la valeur du serveur, sous chaque titre.
        expect(find.text(k.mixiteEteinte), findsOneWidget);
        expect(find.text(k.photoActive), findsOneWidget);
        // Rien a envoyer tant que rien ne change.
        expect(_dansReglages(find.byType(ActionPrincipale)), findsNothing);

        await _presser(
          tester,
          find.byKey(
            FeuilleReglagesClasses.cleBascule(ReglageClasses.photoEnfant),
          ),
        );
        expect(find.text(k.eteindreTitre), findsOneWidget);
        expect(find.text(k.photoEteinte), findsOneWidget);
        // Un seul bouton plein dans la feuille ; au bureau, la feuille est
        // posee sur sa page, qui garde « Nouvelle classe ».
        expect(
          _dansReglages(
            find.byWidgetPredicate(
              (Widget w) =>
                  w is ActionPrincipale && w.niveau == NiveauAction.principale,
            ),
          ),
          findsOneWidget,
        );
        verifierUnSeulBoutonPlein(tester, maximum: 2);
        await _presser(
          tester,
          find.text(MotifsProposes.reglagesClasses().first),
        );
        await _presser(
          tester,
          find.widgetWithText(ActionPrincipale, k.envoyerEteindre),
        );
        final ({String geste, Map<String, Object?> params}) g =
            placement.gestes.single;
        expect(g.geste, 'reglerPhoto');
        expect(g.params['valeur'], isFalse);
        expect(g.params['motif'], MotifsProposes.reglagesClasses().first);
        expect((g.params['cle']! as String).isNotEmpty, isTrue);
        // La feuille se ferme.
        expect(find.text(k.contexte), findsNothing);
      });
    }

    testWidgets('mixite allumee : le geste de la mixite ; revenir a la valeur '
        'du serveur annule le changement', (WidgetTester tester) async {
      final FauxPlacement placement = FauxPlacement();
      await _monterListe(tester, placement: placement);
      await _presser(tester, find.byKey(ClassesPage.cleReglages));
      final Finder mixite = find.byKey(
        FeuilleReglagesClasses.cleBascule(ReglageClasses.mixiteEnfants),
      );
      await _presser(tester, mixite);
      expect(find.text(k.activerTitre), findsOneWidget);
      await _presser(tester, mixite);
      expect(find.text(k.activerTitre), findsNothing);
      expect(_dansReglages(find.byType(ActionPrincipale)), findsNothing);
      await _presser(tester, mixite);
      await _presser(tester, find.text(MotifsProposes.reglagesClasses()[1]));
      await _presser(
        tester,
        find.widgetWithText(ActionPrincipale, k.envoyerActiver),
      );
      expect(placement.gestes.single.geste, 'reglerMixite');
      expect(placement.gestes.single.params['active'], isTrue);
    });

    testWidgets('sans motif : rien ne part', (WidgetTester tester) async {
      final FauxPlacement placement = FauxPlacement();
      await _monterListe(tester, placement: placement);
      await _presser(tester, find.byKey(ClassesPage.cleReglages));
      await _presser(
        tester,
        find.byKey(
          FeuilleReglagesClasses.cleBascule(ReglageClasses.photoEnfant),
        ),
      );
      await _presser(
        tester,
        find.widgetWithText(ActionPrincipale, k.envoyerEteindre),
      );
      expect(placement.gestes, isEmpty);
      expect(find.text(t.formulaire.motif.manque), findsOneWidget);
    });

    testWidgets('refus du serveur : la phrase du code, une cle neuve au '
        'renvoi', (WidgetTester tester) async {
      final FauxPlacement placement = FauxPlacement()
        ..erreurGeste = const CapaciteManquante();
      await _monterListe(tester, placement: placement);
      await _presser(tester, find.byKey(ClassesPage.cleReglages));
      await _presser(
        tester,
        find.byKey(
          FeuilleReglagesClasses.cleBascule(ReglageClasses.photoEnfant),
        ),
      );
      await _presser(tester, find.text(MotifsProposes.reglagesClasses().first));
      final Finder envoyer = find.widgetWithText(
        ActionPrincipale,
        k.envoyerEteindre,
      );
      await _presser(tester, envoyer);
      expect(
        find.text(
          phraseDuCode(t, 'capacite_manquante', const <String, Object?>{}),
        ),
        findsOneWidget,
      );
      placement.erreurGeste = const GesteRefuse('motif_requis');
      await _presser(tester, envoyer);
      placement.erreurGeste = null;
      await _presser(tester, envoyer);
      expect(placement.gestes, hasLength(3));
      // Apres un refus definitif (GesteRefuse), la cle change.
      expect(
        placement.gestes[2].params['cle'],
        isNot(placement.gestes[1].params['cle']),
      );
    });

    testWidgets('lecture en echec : la phrase et « Reessayer », qui relit', (
      WidgetTester tester,
    ) async {
      final FauxPlacement placement = FauxPlacement()
        ..erreurLecture = Exception('lecture');
      await _monterListe(tester, placement: placement);
      await _presser(tester, find.byKey(ClassesPage.cleReglages));
      expect(find.text(k.erreur), findsOneWidget);
      expect(find.byType(EtatSysteme), findsOneWidget);
      placement.erreurLecture = null;
      await _presser(tester, find.text(t.commun.reessayer));
      expect(find.text(k.mixiteTitre), findsOneWidget);
    });

    testWidgets('hors ligne : ce qui manque, sans redire le bandeau, et '
        'relire', (WidgetTester tester) async {
      final FauxPlacement placement = FauxPlacement()
        ..erreurLecture = Exception('lecture');
      await _monterListe(tester, placement: placement, horsLigne: true);
      await _presser(tester, find.byKey(ClassesPage.cleReglages));
      expect(_dansReglages(find.byType(EtatSansDonnees)), findsOneWidget);
      expect(find.text(k.sansDonnees), findsOneWidget);
      expect(find.text(k.erreur), findsNothing);
      placement.erreurLecture = null;
      await _presser(
        tester,
        _dansReglages(find.text(t.commun.etats.actions.reessayer)),
      );
      expect(find.text(k.mixiteTitre), findsOneWidget);
    });
  });

  group('accueil de la famille : le bloc de la classe en attente', () {
    const ClasseAttenteFoyer classe = ClasseAttenteFoyer(
      eleveId: 'e1',
      groupeId: 'g-attente',
      libelle: 'Al-Huda',
      fuseau: _paris,
      creneaux: <({int jour, int heure, int minute})>[
        (jour: 3, heure: 18, minute: 0),
      ],
    );

    Future<void> monterBloc(
      WidgetTester tester,
      AsyncValue<List<ClasseAttenteFoyer>> attente, {
      bool horsLigne = false,
    }) async {
      await _taille(tester, const Size(390, 844));
      await tester.pumpWidget(
        hote(
          Scaffold(
            body: SingleChildScrollView(
              child: BlocClasseAttente(
                attente: attente,
                eleveId: 'e1',
                prenom: 'Mariam',
              ),
            ),
          ),
          surcharges: <Override>[
            serviceReseauProvider.overrideWithValue(
              FauxServiceReseau(horsLigneRendu: horsLigne),
            ),
          ],
        ),
      );
      await tester.pump();
    }

    test('une ligne du serveur : les creneaux valides seulement', () {
      final ClasseAttenteFoyer c = ClasseAttenteFoyer.depuisLigne(
        const <String, dynamic>{
          'eleve_id': 'e1',
          'groupe_id': 'g1',
          'libelle': ' Al-Huda ',
          'type_public': 'enfant',
          'timezone_iana': _paris,
          'creneaux': <Object?>[
            <String, Object?>{
              'jour': 3,
              'heure': 18,
              'duree': 45,
              'prochaine': null,
            },
            <String, Object?>{'jour': 0, 'heure': 18},
            <String, Object?>{'jour': 'lundi', 'heure': 18},
            null,
          ],
        },
      );
      expect(c.libelle, 'Al-Huda');
      expect(c.fuseau, _paris);
      expect(c.creneaux, <({int jour, int heure, int minute})>[
        (jour: 3, heure: 18, minute: 0),
      ]);
    });

    test('le bloc ne prend la place des blocs « sans classe » que s\'il a '
        'quelque chose a dire', () {
      const AsyncValue<List<ClasseAttenteFoyer>> avec =
          AsyncData<List<ClasseAttenteFoyer>>(<ClasseAttenteFoyer>[classe]);
      expect(blocAttenteARendre(avec, 'e1'), isTrue);
      expect(blocAttenteARendre(avec, 'e2'), isFalse);
      expect(blocAttenteARendre(null, 'e1'), isFalse);
      expect(
        blocAttenteARendre(
          const AsyncLoading<List<ClasseAttenteFoyer>>(),
          'e1',
        ),
        isTrue,
      );
      expect(
        blocAttenteARendre(
          AsyncError<List<ClasseAttenteFoyer>>(
            Exception('x'),
            StackTrace.empty,
          ),
          'e1',
        ),
        isTrue,
      );
    });

    testWidgets('contenu : « Classe confirmee, enseignant a venir », la '
        'classe et son horaire', (WidgetTester tester) async {
      await monterBloc(
        tester,
        const AsyncData<List<ClasseAttenteFoyer>>(<ClasseAttenteFoyer>[classe]),
      );
      await tester.pumpAndSettle();
      final k = t.tuteur.accueil.classeAttente;
      expect(find.byKey(BlocClasseAttente.cleCarte), findsOneWidget);
      expect(find.text(k.titre), findsOneWidget);
      expect(
        find.text(k.phrase(prenom: 'Mariam', classe: 'Al-Huda')),
        findsOneWidget,
      );
      expect(find.text(k.horaire), findsOneWidget);
    });

    testWidgets('chargement : un squelette', (WidgetTester tester) async {
      await monterBloc(tester, const AsyncLoading<List<ClasseAttenteFoyer>>());
      expect(find.byType(Skeleton), findsOneWidget);
      expect(find.byKey(BlocClasseAttente.cleCarte), findsNothing);
    });

    testWidgets('erreur : la phrase et « Reessayer »', (
      WidgetTester tester,
    ) async {
      await monterBloc(
        tester,
        AsyncError<List<ClasseAttenteFoyer>>(Exception('x'), StackTrace.empty),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.tuteur.accueil.classeAttente.erreur), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsOneWidget);
    });

    testWidgets('hors ligne : ce qui manque, sans redire le bandeau', (
      WidgetTester tester,
    ) async {
      await monterBloc(
        tester,
        AsyncError<List<ClasseAttenteFoyer>>(Exception('x'), StackTrace.empty),
        horsLigne: true,
      );
      await tester.pumpAndSettle();
      expect(find.byType(EtatSansDonnees), findsOneWidget);
      expect(
        find.text(t.tuteur.accueil.classeAttente.sansDonnees),
        findsOneWidget,
      );
      expect(find.text(t.tuteur.accueil.classeAttente.erreur), findsNothing);
    });
  });

  // Captures R3 : les VRAIES pages, polices du depot, densite 1. Sautees sans
  // CAPTURE_DIR.
  group('captures R3', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    const List<(String, Size)> tailles = <(String, Size)>[
      ('1440', Size(1440, 900)),
      ('1280', Size(1280, 800)),
      ('390', Size(390, 844)),
    ];

    for (final (String nom, Size taille) in tailles) {
      testWidgets('creation sans enseignant $nom', (WidgetTester tester) async {
        await _monterListe(
          tester,
          placement: FauxPlacement(),
          taille: taille.width < 600 ? const Size(390, 2000) : taille,
        );
        await _presser(tester, find.byKey(ClassesPage.cleCreer));
        await _presser(
          tester,
          find.byKey(const ValueKey<String>('classe-genre-femmes')),
        );
        await _presser(
          tester,
          find.byKey(const ValueKey<String>('classe-enseignant-sans')),
        );
        await capturerVue(tester, 'creation_sans_enseignant_fr_$nom');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('liste et fiche $nom', (WidgetTester tester) async {
        await _monterListe(
          tester,
          placement: FauxPlacement(),
          capacites: <CapaciteDirection>[
            CapaciteDirection.classesGerer,
            CapaciteDirection.reglagesMixiteEnfants,
          ],
          taille: taille,
        );
        await capturerVue(tester, 'classes_liste_attente_fr_$nom');
        await tester.pumpWidget(const SizedBox());
        await _monterFiche(
          tester,
          _ficheAttente,
          placement: FauxPlacement(),
          taille: taille,
        );
        await capturerVue(tester, 'fiche_attente_enseignant_fr_$nom');
        await _presser(tester, find.byKey(FicheClasseAdminPage.cleAffecter));
        await _presser(
          tester,
          find.byKey(const ValueKey<String>('personne-f1')),
        );
        await _presser(
          tester,
          find.text(MotifsProposes.affectationEnseignant().first),
        );
        await capturerVue(tester, 'affecter_enseignant_fr_$nom');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('reglages $nom', (WidgetTester tester) async {
        await _monterListe(
          tester,
          // En production, la mixite des enfants est allumee (207400).
          placement: FauxPlacement()..mixite = true,
          capacites: <CapaciteDirection>[
            CapaciteDirection.reglagesMixiteEnfants,
          ],
          taille: taille,
        );
        await _presser(tester, find.byKey(ClassesPage.cleReglages));
        await capturerVue(tester, 'reglages_classes_fr_$nom');
        await _presser(
          tester,
          find.byKey(
            FeuilleReglagesClasses.cleBascule(ReglageClasses.photoEnfant),
          ),
        );
        await capturerVue(tester, 'reglages_classes_photo_eteinte_fr_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  // Captures R3 : R-07d, l'avertissement quand l'enseignant n'a pas declare
  // l'heure.
  group('captures R3 RESTES-CL', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (String nom, Size taille) in const <(String, Size)>[
      ('390', Size(390, 844)),
      ('1440', Size(1440, 900)),
    ]) {
      testWidgets('avertissement sans disponibilite $nom', (
        WidgetTester tester,
      ) async {
        final FauxPlacement placement = FauxPlacement()
          ..sansDisponibilite = true;
        await _monterFiche(
          tester,
          _ficheAttente,
          placement: placement,
          taille: taille,
        );
        await _presser(tester, find.byKey(FicheClasseAdminPage.cleAffecter));
        await _presser(
          tester,
          find.byKey(const ValueKey<String>('personne-f1')),
        );
        await _presser(
          tester,
          find.text(MotifsProposes.affectationEnseignant().first),
        );
        await capturerVue(tester, 'r07d_1_avant_affecter_fr_$nom');
        await _presser(tester, _envoyerAffecter());
        await capturerVue(tester, 'r07d_2_avertissement_fr_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  // Captures R3 : changer l'enseignant pendant un cours (01/01/2027).
  group('captures R3 NOMME', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final String cas in <String>['maintenant', 'tenue', 'trop_tard']) {
      testWidgets('changer pendant un cours $cas', (WidgetTester tester) async {
        await _changer(tester, cas, taille: const Size(390, 844));
        await capturerVue(tester, 'changer-pendant-un-cours-$cas-390-fr');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });
}
