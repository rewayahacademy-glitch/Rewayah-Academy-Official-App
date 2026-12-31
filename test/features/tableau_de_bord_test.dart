import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_admin.dart';
import 'package:rewayah_academy/core/alertes/alerte.dart';
import 'package:rewayah_academy/core/alertes/port_alertes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/service_validation.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart'
    show nombreDemandesCreneauxATraiterProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/journal/service_journal.dart';
import 'package:rewayah_academy/core/matching/service_matching.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/halo_lumiere.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_tableau/activite_recente.dart';
import 'package:rewayah_academy/features/admin_tableau/bento_vivant.dart';
import 'package:rewayah_academy/features/admin_tableau/tableau_de_bord_page.dart';

import '../capture/outil_capture.dart'
    show
        capturer,
        chargerPolicesDuDepot,
        fixerVueCapture,
        hoteCapture,
        sautSansCapture;
import '../support/aucun_mot_coupe.dart';
import '../support/garde_lumiere.dart';
import '../support/harnais.dart';

/// Un mardi de septembre, a dix-sept heures.
final DateTime _maintenant = DateTime(2026, 9, 8, 17);

IndicateursAdmin _indicateurs({
  int dossiers = 0,
  int rapports = 0,
  int incidents = 0,
  int comptes = 0,
}) => IndicateursAdmin(
  dossiersAValider: dossiers,
  rapportsManquants: rapports,
  incidents24h: incidents,
  comptesEchus: comptes,
);

DossierAValider _dossier({
  String id = 'doc1',
  String prenom = 'Moussa',
  DateTime? depose,
  AppRole role = AppRole.teacher,
}) => DossierAValider(
  documentId: id,
  profilId: 'p-$id',
  type: TypePiece.carteIdentite,
  cleObjet: 'p1/piece.webp',
  deposeLe: depose ?? DateTime(2026, 9, 5, 9),
  prenom: prenom,
  nom: 'Barry',
  identifiantImmuable: 'TEACHER-MB-000001',
  role: role,
);

Demande _demande({
  String id = 'req1',
  String prenom = 'Aissatou',
  SorteDemande sorte = SorteDemande.reaffectation,
  DateTime? creee,
}) => Demande(
  id: id,
  sorte: sorte,
  sujetId: 'e1',
  sujetPrenom: prenom,
  sujetIdentifiant: 'STUDENT-AD-000001',
  motif: 'Les horaires ne conviennent plus.',
  roleDemandeur: AppRole.guardian,
  creeeLe: creee ?? DateTime(2026, 9, 7, 9),
);

/// Les situations des eleves de la page Eleves (H10 : la case « Élèves à
/// placer » en porte le nombre).
SituationsEleves _situations({int aPlacer = 0}) => SituationsEleves(
  aPlacer: aPlacer,
  demandes: 0,
  bloques: 0,
  enClasse: 5,
  enPause: 0,
  partis: 0,
  tous: 5 + aPlacer,
);

/// La lecture des compteurs de la page Eleves, servie.
Override _compteurs({int aPlacer = 0}) => compteursGestionProvider.overrideWith(
  (Ref _) async => CompteursGestion(situations: _situations(aPlacer: aPlacer)),
);

/// H10 et H10-BIS : « Demandes à trancher » porte le nombre « a traiter » de
/// la page Demandes de creneaux, pour qui voit les classes ; sans cette
/// capacite, la case ne s'affiche pas.
List<Override> _demandes(int aTraiter) => <Override>[
  capacitesDirectionProvider.overrideWith(
    (_) async => const CapacitesDirection(codes: <String>{'classes.voir'}),
  ),
  nombreDemandesCreneauxATraiterProvider.overrideWith((_) async => aTraiter),
];

Future<void> _monter(
  WidgetTester tester, {
  required FauxServiceAdmin admin,
  FauxServiceValidation? validation,
  int aPlacer = 0,
  int? demandes,
}) async {
  await tester.pumpWidget(
    hote(
      TableauDeBordPage(horloge: () => _maintenant),
      surcharges: <Override>[
        serviceAdminProvider.overrideWithValue(admin),
        serviceValidationProvider.overrideWithValue(
          validation ?? FauxServiceValidation(),
        ),
        _compteurs(aPlacer: aPlacer),
        if (demandes != null) ..._demandes(demandes),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

/// Les formes de cases du squelette de la grille (hors squelettes de lignes).
int _formesDeCases(WidgetTester tester) => tester
    .widgetList<Skeleton>(find.byType(Skeleton))
    .where((Skeleton s) => s.lignes == 1)
    .length;

/// Fait defiler jusqu'a un libelle, comme l'administrateur le ferait.
Future<void> _allerA(WidgetTester tester, Finder cible) async {
  await tester.scrollUntilVisible(
    cible,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  // Le tableau de bord parle des eleves.
  testWidgets('Eleves : a faire aujourd hui, avec les nombres de la page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hote(
        TableauDeBordPage(horloge: () => _maintenant),
        surcharges: <Override>[
          serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
          serviceValidationProvider.overrideWithValue(FauxServiceValidation()),
          compteursGestionProvider.overrideWith(
            (Ref _) async => const CompteursGestion(
              situations: SituationsEleves(
                aPlacer: 4,
                demandes: 0,
                bloques: 2,
                enClasse: 30,
                enPause: 1,
                partis: 3,
                tous: 37,
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final k = t.admin.tableau.eleves;
    expect(find.byKey(TableauDeBordPage.cleEleves), findsOneWidget);
    expect(find.text(k.bloques(n: '2')), findsOneWidget);
    expect(
      find.text(k.effectif(tous: '37', enClasse: '30', enPause: '1')),
      findsOneWidget,
    );
    // Les eleves a placer sont la case « Élèves à placer » de la grille, avec
    // le meme nombre ; la section ne le repete pas, ni les demandes d'horaire.
    expect(
      find.descendant(
        of: find.byKey(BentoVivant.cleEleves),
        matching: find.text('4'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(TableauDeBordPage.cleEleves),
        matching: find.textContaining('4'),
      ),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('tableau-eleves-a_placer')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('tableau-eleves-demandes')),
      findsNothing,
    );
  });

  testWidgets('Eleves : rien quand les compteurs ne sont pas servis', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hote(
        TableauDeBordPage(horloge: () => _maintenant),
        surcharges: <Override>[
          serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
          serviceValidationProvider.overrideWithValue(FauxServiceValidation()),
          compteursGestionProvider.overrideWith(
            (Ref _) async => const CompteursGestion(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(TableauDeBordPage.cleEleves), findsNothing);
    // Sans situations servies, pas de case « Élèves à placer ».
    expect(find.byKey(BentoVivant.cleEleves), findsNothing);
  });

  testWidgets('Eleves : une forme en chargement, puis une phrase et '
      '« Réessayer » en echec', (WidgetTester tester) async {
    final Completer<CompteursGestion> reponse = Completer<CompteursGestion>();
    int lectures = 0;
    await tester.pumpWidget(
      hote(
        TableauDeBordPage(horloge: () => _maintenant),
        surcharges: <Override>[
          serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
          serviceValidationProvider.overrideWithValue(FauxServiceValidation()),
          compteursGestionProvider.overrideWith((Ref _) {
            lectures++;
            return reponse.future;
          }),
        ],
      ),
    );
    await tester.pump();
    expect(find.byKey(TableauDeBordPage.cleEleves), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(TableauDeBordPage.cleEleves),
        matching: find.byType(Skeleton),
      ),
      findsOneWidget,
    );
    reponse.completeError(StateError('panne'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('tableau-eleves-echec')),
      findsOneWidget,
    );
    expect(find.text(t.admin.tableau.eleves.echec), findsOneWidget);
    final int avant = lectures;
    final Finder reessayer = find.descendant(
      of: find.byKey(TableauDeBordPage.cleEleves),
      matching: find.text(t.commun.reessayer),
    );
    await tester.ensureVisible(reessayer);
    await tester.pumpAndSettle();
    await tester.tap(reessayer);
    await tester.pump();
    expect(lectures, avant + 1);
  });

  testWidgets('la premiere lecture des compteurs montre un squelette', (
    WidgetTester tester,
  ) async {
    final Completer<IndicateursAdmin> reponse = Completer<IndicateursAdmin>();

    await tester.pumpWidget(
      hote(
        TableauDeBordPage(horloge: () => _maintenant),
        surcharges: <Override>[
          serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
          indicateursProvider.overrideWith((_) => reponse.future),
        ],
      ),
    );
    await tester.pump();

    // VIVANT : la forme de la grille (la grande case, puis quatre cases). La
    // section Alertes a son propre squelette de lignes.
    expect(_formesDeCases(tester), 5);
    expect(find.text(t.commun.chargement), findsNothing);

    reponse.complete(_indicateurs());
    await tester.pumpAndSettle();
  });

  group('Scenario 11 : les compteurs affichent zero sans disparaitre', () {
    testWidgets('les compteurs sont rendus, tous a zero', (
      WidgetTester tester,
    ) async {
      await _monter(tester, admin: FauxServiceAdmin(), demandes: 0);

      // Invariant I9. Un compteur qui disparait a zero laisse douter s'il a ete
      // charge ou s'il est reellement nul.
      for (final String libelle in <String>[
        t.admin.tableau.demandes,
        t.admin.tableau.foyers,
        t.admin.tableau.rapports,
        t.admin.tableau.incidents,
        t.admin.tableau.comptes,
      ]) {
        expect(find.text(libelle), findsOneWidget);
      }
      expect(find.text('0'), findsNWidgets(5));
      // Une exception, « Dossiers à valider » (les dossiers que le parcours des
      // candidats ne compte pas deja) n'existe pas a zero.
      expect(find.text(t.admin.tableau.dossiers), findsNothing);
    });

    testWidgets('la mesure inverse : des valeurs non nulles s affichent', (
      WidgetTester tester,
    ) async {
      // Le meme ecran, la meme lecture, avec quatre compteurs remplis : les
      // deux zeros restants sont toujours la, a cote des chiffres.
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(
            dossiers: 3,
            rapports: 1,
            incidents: 2,
          ),
        demandes: 4,
        validation: FauxServiceValidation()
          ..file = <DossierAValider>[
            _dossier(id: 'd1'),
            _dossier(id: 'd2'),
            _dossier(id: 'd3'),
          ],
      );

      expect(find.text('3'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('0'), findsNWidgets(2));
    });

    // AD-NETTOYAGE (m1) : le compteur serveur compte encore les tuteurs
    // `pending_kyc` ; la tuile compte comme la liste « A traiter ».
    testWidgets('la tuile Dossiers ne compte pas les tuteurs', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(dossiers: 3),
        validation: FauxServiceValidation()
          ..file = <DossierAValider>[
            _dossier(),
            _dossier(id: 'd2', role: AppRole.guardian),
            _dossier(id: 'd3', role: AppRole.guardian),
          ],
      );

      expect(find.text('1'), findsOneWidget);
      expect(find.text('3'), findsNothing);
    });

    testWidgets('une lecture en echec le dit, et ne rend pas six zeros', (
      WidgetTester tester,
    ) async {
      // Six zeros sur une lecture ratee seraient un mensonge tranquille :
      // l'ecran annoncerait « rien a faire » alors qu'il n'a rien lu.
      await _monter(
        tester,
        admin: FauxServiceAdmin()..erreurIndicateurs = StateError('reseau'),
      );

      expect(find.text(t.admin.tableau.compteursErreur), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });
  });

  group('DASH-ADM-1 : resume et liens (DASH_STRATEGIE 3.1)', () {
    testWidgets('la liste A traiter en premier a quitte le tableau de bord', (
      WidgetTester tester,
    ) async {
      // Chaque file a sa page, la tuile y mene. Une demande ne se voit plus que
      // par son chiffre.
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..file = <Demande>[_demande()]
          ..indicateursRendus = _indicateurs(),
        demandes: 1,
      );

      expect(find.textContaining('Aissatou'), findsNothing);
      expect(find.text('À traiter en premier'), findsNothing);
      expect(find.text(t.admin.tableau.demandes), findsOneWidget);
    });

    testWidgets('les trois plus anciens dossiers, chacun avec son anciennete', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(dossiers: 4),
        validation: FauxServiceValidation()
          ..file = <DossierAValider>[
            _dossier(prenom: 'Recent', depose: DateTime(2026, 9, 8, 9)),
            _dossier(id: 'd2', prenom: 'Ancien', depose: DateTime(2026, 9, 1)),
            _dossier(id: 'd3', prenom: 'Hier', depose: DateTime(2026, 9, 7, 9)),
            _dossier(id: 'd4', prenom: 'Milieu', depose: DateTime(2026, 9, 5)),
          ],
      );

      final List<String> lus = <String>[
        for (final Text texte in tester.widgetList<Text>(
          find.descendant(
            of: find.byKey(BentoVivant.cleDossiers),
            matching: find.textContaining(' · '),
          ),
        ))
          texte.data ?? '',
      ];
      // Du plus ancien au plus recent ; le quatrieme reste dans la file.
      expect(lus, <String>[
        'Ancien · ${LibellesGroupe.insecable(t.admin.tableau.attenteJours(jours: 7))}',
        'Milieu · ${LibellesGroupe.insecable(t.admin.tableau.attenteJours(jours: 3))}',
        'Hier · ${t.admin.tableau.attenteUnJour}',
      ]);
      expect(find.textContaining('Recent'), findsNothing);
    });

    // K-47 (HL-A-6) : un tuteur pending_kyc n'est pas un dossier d'identite ;
    // son nom ouvrirait une fiche que la file ADM-02 ecarte (lien mort).
    testWidgets('l apercu ne porte que des enseignants', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(dossiers: 2),
        validation: FauxServiceValidation()
          ..file = <DossierAValider>[
            _dossier(prenom: 'Enseignante'),
            _dossier(id: 'doc2', prenom: 'Tutrice', role: AppRole.guardian),
          ],
      );

      expect(find.textContaining('Enseignante'), findsOneWidget);
      expect(find.textContaining('Tutrice'), findsNothing);
    });

    /// Monte le centre de commande dans un routeur ou la file des dossiers
    /// affiche ce qu'elle a recu par `extra`.
    Future<void> monterRoutant(
      WidgetTester tester, {
      required FauxServiceAdmin admin,
      FauxServiceValidation? validation,
    }) async {
      await tester.pumpWidget(
        hoteRoutant(
          depart: Routes.admin,
          routes: <RouteBase>[
            GoRoute(
              path: Routes.admin,
              builder: (BuildContext _, GoRouterState _) =>
                  TableauDeBordPage(horloge: () => _maintenant),
            ),
            GoRoute(
              path: Routes.adminPersonnesDossiers,
              builder: (BuildContext _, GoRouterState etat) =>
                  Scaffold(body: Text('ADM-02 ${etat.extra}')),
            ),
            for (final (String route, String code) in <(String, String)>[
              (Routes.adminOperationsDemandesCreneaux, 'CY-E1'),
              (Routes.adminPedagogieQualite, 'ADM-14'),
              (Routes.adminOperationsGroupes, 'GROUPES'),
              (Routes.adminSecuriteAuditAccesAgents, 'ADM-07'),
            ])
              GoRoute(
                path: route,
                builder: (BuildContext _, GoRouterState _) =>
                    Scaffold(body: Text(code)),
              ),
            GoRoute(
              path: Routes.adminPersonnesComptes,
              builder: (BuildContext _, GoRouterState _) =>
                  const Scaffold(body: Text('ADM-08')),
            ),
            // « Élèves à placer » ouvre la page Eleves sur sa vue.
            GoRoute(
              path: RoutesGestionEleves.eleves,
              builder: (BuildContext _, GoRouterState etat) => Scaffold(
                body: Text('ELEVES ${etat.uri.queryParameters['vue']}'),
              ),
            ),
            // G3 bis : la tuile « Acces echus » ouvre la liste des familles
            // filtree sur le signal (la meme adresse que le serveur compte).
            GoRoute(
              path: RoutesGestionEleves.familles,
              builder: (BuildContext _, GoRouterState etat) => Scaffold(
                body: Text(
                  etat.uri.queryParameters['signal'] == 'acces_echu'
                      ? 'ADM-08 echus'
                      : 'FAMILLES',
                ),
              ),
            ),
          ],
          surcharges: <Override>[
            serviceAdminProvider.overrideWithValue(admin),
            serviceValidationProvider.overrideWithValue(
              validation ?? FauxServiceValidation(),
            ),
            _compteurs(aPlacer: 3),
            ..._demandes(2),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('un nom de l apercu ouvre SON dossier, pas la file', (
      WidgetTester tester,
    ) async {
      await monterRoutant(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(dossiers: 2),
        validation: FauxServiceValidation()
          ..file = <DossierAValider>[
            _dossier(prenom: 'Premier', depose: DateTime(2026, 9, 1)),
            _dossier(id: 'doc2', prenom: 'Second'),
          ],
      );

      await tester.tap(find.textContaining('Second'));
      await tester.pumpAndSettle();

      expect(find.text('ADM-02 p-doc2'), findsOneWidget);
    });

    testWidgets('le chiffre des dossiers ouvre la file entiere', (
      WidgetTester tester,
    ) async {
      await monterRoutant(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(dossiers: 1),
        validation: FauxServiceValidation()
          ..file = <DossierAValider>[_dossier()],
      );

      await tester.tap(find.text(t.admin.tableau.dossiers));
      await tester.pumpAndSettle();

      expect(find.text('ADM-02 null'), findsOneWidget);
    });

    for (final (String Function() libelle, String code) cas
        in <(String Function(), String)>[
          (() => t.admin.tableau.demandes, 'CY-E1'),
          // La vue « À placer » de la page Eleves, dont la case porte le nombre
          // (avant : la page des demandes, comme la case voisine).
          (() => t.admin.tableau.foyers, 'ELEVES a_placer'),
          (() => t.admin.tableau.rapports, 'ADM-14'),
          // La page Classes a une seule entree ; sa vue « Par horaire » s'y
          // choisit (l'outil « Pilotage des horaires » ouvrait la meme page),
          // et « Classes à ouvrir » ouvrait la page de la case « Demandes à
          // trancher ».
          (() => t.admin.groupes.titre, 'GROUPES'),
          (() => t.admin.tableau.outilsComptes, 'ADM-08'),
          (() => t.admin.tableau.outilsAccesAgents, 'ADM-07'),
          // La moitie « Acces echus » de la tuile double.
          (() => t.admin.tableau.comptes, 'ADM-08 echus'),
        ]) {
      testWidgets('un tap ouvre ${cas.$2}', (WidgetTester tester) async {
        // VIVANT : la liste de raccourcis ne reste qu'au telephone.
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await monterRoutant(
          tester,
          admin: FauxServiceAdmin()..indicateursRendus = _indicateurs(),
        );

        await _allerA(tester, find.text(cas.$1()));
        await tester.tap(find.text(cas.$1()));
        await tester.pumpAndSettle();

        expect(find.text(cas.$2), findsOneWidget);
      });
    }

    for (final IndicateursAdmin valeurs in <IndicateursAdmin>[
      _indicateurs(),
      _indicateurs(incidents: 3, comptes: 2),
      _indicateurs(incidents: 3),
    ]) {
      testWidgets('Incidents et acces : deux cases, chacune son chiffre '
          '(${valeurs.incidents24h} / ${valeurs.comptesEchus})', (
        WidgetTester tester,
      ) async {
        // VIVANT : la tuile double devient deux cases-chiffres, toujours
        // presentes quelles que soient leurs valeurs (D3, I9).
        await _monter(
          tester,
          admin: FauxServiceAdmin()..indicateursRendus = valeurs,
        );

        for (final (Key, String, int) c in <(Key, String, int)>[
          (
            BentoVivant.cleIncidents,
            t.admin.tableau.incidents,
            valeurs.incidents24h,
          ),
          (BentoVivant.cleEchus, t.admin.tableau.comptes, valeurs.comptesEchus),
        ]) {
          final Finder laCase = find.byKey(c.$1);
          expect(laCase, findsOneWidget);
          expect(
            find.descendant(of: laCase, matching: find.text(c.$2)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: laCase, matching: find.text('${c.$3}')),
            findsOneWidget,
          );
          // DASH-ADM-ECHUS et DASH-ADM-INC : chaque case mene a la page qui
          // liste ce qu'elle compte (D9) : un seul appui par case.
          expect(
            find.descendant(of: laCase, matching: find.byType(Pressable)),
            findsOneWidget,
          );
        }
      });
    }

    for (final (IndicateursAdmin, int, int?, bool) cas
        in <(IndicateursAdmin, int, int?, bool)>[
          (_indicateurs(), 0, 0, true),
          // Sans la capacite des classes, les demandes ne sont pas les
          // siennes : elles ne retiennent pas la phrase.
          (_indicateurs(), 0, null, true),
          // Incidents et acces echus sont des rapports, pas des files
          // d'action.
          (_indicateurs(incidents: 4, comptes: 1), 0, 0, true),
          (_indicateurs(dossiers: 1), 0, 0, false),
          // Le nombre de la page des demandes de creneaux.
          (_indicateurs(), 0, 1, false),
          // Les eleves a placer de la page Eleves comptent.
          (_indicateurs(), 1, 0, false),
          (_indicateurs(rapports: 1), 0, 0, false),
        ]) {
      testWidgets('phrase calme : ${cas.$4 ? 'dite' : 'tue'} '
          '(${cas.$1.dossiersAValider}, demandes ${cas.$3}, '
          'a placer ${cas.$2}, '
          '${cas.$1.rapportsManquants}, '
          '${cas.$1.incidents24h}, ${cas.$1.comptesEchus})', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          admin: FauxServiceAdmin()..indicateursRendus = cas.$1,
          aPlacer: cas.$2,
          demandes: cas.$3,
          // La file n'est lue que si le compteur dit qu'un dossier attend.
          validation: FauxServiceValidation()
            ..file = <DossierAValider>[_dossier()],
        );

        expect(
          find.text(t.admin.tableau.calme),
          cas.$4 ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('pas de phrase calme sur une lecture en echec', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        admin: FauxServiceAdmin()..erreurIndicateurs = StateError('reseau'),
      );

      expect(find.text(t.admin.tableau.calme), findsNothing);
    });

    testWidgets('le squelette a la forme de la grille', (
      WidgetTester tester,
    ) async {
      final Completer<IndicateursAdmin> reponse = Completer<IndicateursAdmin>();
      await tester.pumpWidget(
        hote(
          TableauDeBordPage(horloge: () => _maintenant),
          surcharges: <Override>[
            serviceAdminProvider.overrideWithValue(FauxServiceAdmin()),
            indicateursProvider.overrideWith((_) => reponse.future),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // VIVANT : cinq formes de cases (la grande, puis quatre) : la page ne
      // saute pas quand les chiffres arrivent (D11).
      expect(_formesDeCases(tester), 5);

      reponse.complete(_indicateurs());
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
    });

    testWidgets('une file de dossiers illisible n emporte que les noms', (
      WidgetTester tester,
    ) async {
      // `read_kyc_documents()` refuse la lecture quand le genre du lecteur est
      // inconnu. Les compteurs, eux, viennent d'une autre fonction : la tuile
      // garde son chiffre et dit que la liste manque, jamais un apercu vide
      // en silence.
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(dossiers: 2),
        validation: FauxServiceValidation()
          ..erreurFile = const GenreLecteurInconnu(),
      );

      expect(find.text('2'), findsOneWidget);
      expect(find.text(t.admin.tableau.apercuErreur), findsOneWidget);
    });

    testWidgets(
      'la file refusee apres une premiere lecture : les noms partent, '
      'le nombre reste celui du compteur',
      (WidgetTester tester) async {
        final FauxServiceValidation validation = FauxServiceValidation()
          ..file = <DossierAValider>[_dossier(prenom: 'Exemple')];
        await _monter(
          tester,
          admin: FauxServiceAdmin()
            ..indicateursRendus = _indicateurs(dossiers: 2),
          validation: validation,
        );
        final Finder nom = find.textContaining('Exemple');
        expect(nom, findsOneWidget);

        validation.erreurFile = const GenreLecteurInconnu();
        ProviderScope.containerOf(tester.element(find.byType(BentoVivant)))
            .invalidate(dossiersAValiderProvider);
        await tester.pumpAndSettle();
        expect(nom, findsNothing);
        expect(find.text('2'), findsOneWidget);
        expect(find.text(t.admin.tableau.apercuErreur), findsOneWidget);
      },
    );
  });

  group('DASH-ADM-1 : aucun mot coupe dans la grille', () {
    setUpAll(chargerPolicesDuDepot);

    for (final (double, double) cas in const <(double, double)>[
      (320, 1),
      (320, 2),
      (390, 1),
      (390, 2),
      (600, 2),
      (768, 1),
      (768, 2),
      (1024, 1),
      (1440, 1),
      (1440, 2),
    ]) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('${cas.$1.toInt()} px, texte x${cas.$2.toInt()}, '
            '${sens.name}', (WidgetTester tester) async {
          tester.view.physicalSize = Size(cas.$1, 3000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                serviceAdminProvider.overrideWithValue(
                  FauxServiceAdmin()
                    ..indicateursRendus = _indicateurs(
                      dossiers: 12,
                      rapports: 2,
                      incidents: 1,
                      comptes: 5,
                    ),
                ),
                ..._demandes(4),
                serviceValidationProvider.overrideWithValue(
                  FauxServiceValidation()
                    ..file = <DossierAValider>[
                      _dossier(
                        prenom: 'Abdourahmane',
                        depose: DateTime(2026, 9, 1),
                      ),
                      _dossier(
                        id: 'd2',
                        prenom: 'Mariama',
                        depose: DateTime(2026, 9, 7, 9),
                      ),
                      _dossier(id: 'd3', prenom: 'Ibrahima'),
                    ],
                ),
                _compteurs(aPlacer: 3),
              ],
              child: TranslationProvider(
                child: MaterialApp(
                  theme: AppTheme.pour(
                    InterfaceMode.standard,
                    Brightness.light,
                  ),
                  builder: (BuildContext c, Widget? app) => MediaQuery(
                    data: MediaQuery.of(c)
                        .copyWith(textScaler: TextScaler.linear(cas.$2)),
                    child: Directionality(textDirection: sens, child: app!),
                  ),
                  home: TableauDeBordPage(horloge: () => _maintenant),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final Finder grille = find.byType(BentoVivant);
          expect(grille, findsOneWidget);
          // La mesure porte sur quelque chose : un nom et la case des
          // incidents.
          expect(
            find.descendant(
              of: grille,
              matching: find.textContaining('Abdourahmane'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: grille,
              matching: find.text(t.admin.tableau.incidents),
            ),
            findsOneWidget,
          );
          verifierAucunMotCoupe(tester, grille);
        });
      }
    }
  });

  group('LUMIERE-ACCUEILS 4 : les lumieres des tuiles, depuis le serveur', () {
    testWidgets('tout a zero : aucune lumiere', (WidgetTester tester) async {
      await _monter(tester, admin: FauxServiceAdmin());
      expect(find.byType(HaloLumiere), findsNothing);
    });

    testWidgets('dossiers, demandes et incidents : orange sur leurs tuiles', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(
            dossiers: 2,
            incidents: 3,
            rapports: 4,
          ),
        demandes: 1,
        // La tuile compte les dossiers d'enseignants de la file : deux ici.
        validation: FauxServiceValidation()
          ..file = <DossierAValider>[_dossier(id: 'd1'), _dossier(id: 'd2')],
      );
      final Iterable<HaloLumiere> halos = tester.widgetList<HaloLumiere>(
        find.byType(HaloLumiere),
      );
      expect(halos, hasLength(3));
      expect(
        halos.every((HaloLumiere h) => h.nature == NatureHalo.aPreparer),
        isTrue,
      );
    });
  });

  // Les tuiles allumees de l'accueil de la direction ne sont coupees ni par les
  // bords ni par un parent.
  testWidgets(
    'LUMIERE-DOUCE : lumieres des tuiles jamais coupees, 320 et 390',
    (WidgetTester tester) async {
      for (final double largeur in <double>[320, 390]) {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = Size(largeur, 1600);
        addTearDown(tester.view.reset);
        await _monter(
          tester,
          admin: FauxServiceAdmin()
            ..indicateursRendus = _indicateurs(dossiers: 2, incidents: 3),
          demandes: 1,
          validation: FauxServiceValidation()
            ..file = <DossierAValider>[_dossier(id: 'd1'), _dossier(id: 'd2')],
        );
        await tester.pump(const Duration(milliseconds: 600));
        verifierLumieresEntieres(tester, auMoins: 3);
        await tester.pumpAndSettle();
        verifierLumieresEntieres(tester, auMoins: 3);
      }
    },
  );

  // Un signalement urgent (rouge, la seule qui tourne sous l'arbitre de la
  // coque) et des dossiers, demandes et incidents en attente (orange).
  testWidgets(
    'LUMIERE-ACCUEILS 4 : compteur serveur a 2, aucun dossier d enseignant '
    'dans la file : la case n existe pas, aucune lumiere',
    (WidgetTester tester) async {
      await _monter(
        tester,
        admin: FauxServiceAdmin()
          ..indicateursRendus = _indicateurs(dossiers: 2),
      );
      expect(find.byType(HaloLumiere), findsNothing);
      // La file lue ne porte personne, la case suit la file.
      expect(find.byKey(BentoVivant.cleDossiers), findsNothing);
    },
  );

  group('LUMIERE-ACCUEILS 4 : captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille, double densite)
        in <(String, Size, double)>[
          ('390', const Size(390, 1600), 3),
          ('1440', const Size(1440, 1100), 1),
        ]) {
      for (final (String m, ThemeMode mode) in <(String, ThemeMode)>[
        ('clair', ThemeMode.light),
        ('sombre', ThemeMode.dark),
      ]) {
        testWidgets('lumiere_direction_${l}_$m', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, densite);
          await tester.pumpWidget(
            hoteCapture(
              TableauDeBordPage(horloge: () => _maintenant),
              surcharges: <Override>[
                serviceAdminProvider.overrideWithValue(
                  FauxServiceAdmin()
                    ..indicateursRendus = _indicateurs(
                      dossiers: 2,
                      incidents: 3,
                      rapports: 4,
                    ),
                ),
                ..._demandes(1),
                serviceValidationProvider.overrideWithValue(
                  FauxServiceValidation()
                    ..file = <DossierAValider>[
                      _dossier(id: 'd1'),
                      _dossier(id: 'd2', prenom: 'Ibrahima'),
                    ],
                ),
                activiteRecenteProvider.overrideWith(
                  (Ref _) async => const <EntreeJournal>[],
                ),
                alertesProvider.overrideWith(
                  (Ref _) => Stream<List<Alerte>>.value(<Alerte>[
                    Alerte(
                      id: 'a1',
                      gravite: GraviteAlerte.urgent,
                      titre: 'Signalement : securite d un enfant (test)',
                      creeeLe: DateTime(2026, 9, 8, 16),
                    ),
                  ]),
                ),
              ],
              themeMode: mode,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, 'lumiere_direction_${l}_$m')}',
          );
        });
      }
    }
  });
}
