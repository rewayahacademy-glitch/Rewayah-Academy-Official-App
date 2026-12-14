import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/nos_enseignants/ligne_nos_enseignants.dart';
import 'package:rewayah_academy/features/parcours_offres/bloc_parcours.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_parcours.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../support/harnais.dart';
import 'faux_service_offres.dart';

final DateTime _fait = DateTime(2026, 9, 20, 10);

List<Override> _avec(FauxServiceOffres faux) => <Override>[
  serviceOffresProvider.overrideWithValue(faux),
];

/// Un apprenant dont les six questions sont repondues.
ParcoursApprenant _personnalise({
  EtatIntention? intention,
  StatutDiagnostic diagnostic = StatutDiagnostic.aPlanifier,
  bool offreIndisponible = false,
  bool fuseauChange = false,
}) => apprenantDeTest(
  cohorte: 'enfant_8_10',
  langue: 'francais',
  onboardingFaitLe: _fait,
  fuseauFoyer: 'Europe/Paris',
  intention: intention,
  diagnostic: diagnostic,
  offreIndisponible: offreIndisponible,
  fuseauChange: fuseauChange,
);

/// VT-STOCK-E : les trois jours un par un, l'heure (« 17 »), la recherche,
/// jusqu'aux places.
Future<void> _versCartes(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpAndSettle();
  for (final int j in <int>[2, 4, 6]) {
    final Finder jour = find.byKey(ValueKey<String>('vitrine-jour-$j'));
    await tester.ensureVisible(jour);
    await tester.pumpAndSettle();
    await tester.tap(jour);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(t.commun.continuer));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byKey(ChampHeure.champKey),
      matching: find.byType(TextField),
    ),
    '17',
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(t.vitrine.chercher));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.vitrine.chercher));
  // La recherche tourne en boucle tant que le serveur cherche : pas de
  // pumpAndSettle avant la fin.
  await tester.pump();
  await tester.pump(AppMouvement.vitrineRechercheMin);
  await tester.pump();
  await tester.pumpAndSettle();
}

/// Touche la premiere place, « Choisir ce creneau », puis « Envoyer la
/// demande ».
Future<void> _choisirEtEnvoyer(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey<String>('carte-demo-a')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('carte-demo-a')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(t.vitrine.choisir));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.vitrine.choisir));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(t.vitrine.envoyer));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.vitrine.envoyer));
  await tester.pumpAndSettle();
}

void main() {
  group('etapeParcours, les sept etats et l ordre qui les separe', () {
    test('un profil vide est a personnaliser', () {
      expect(etapeParcours(apprenantDeTest()), EtapeParcours.aPersonnaliser);
    });

    test('un profil rempli sans intention attend un horaire', () {
      expect(etapeParcours(_personnalise()), EtapeParcours.horaireAChoisir);
    });

    test('une intention retiree ramene au choix d horaire', () {
      expect(
        etapeParcours(_personnalise(intention: EtatIntention.retiree)),
        EtapeParcours.horaireAChoisir,
      );
    });

    test('une offre retiree passe DEVANT en formation : ne jamais annoncer un '
        'groupe sur une offre qui n existe plus', () {
      expect(
        etapeParcours(
          _personnalise(
            intention: EtatIntention.enFormation,
            offreIndisponible: true,
          ),
        ),
        EtapeParcours.offreIndisponible,
      );
    });

    test('une intention enregistree renvoie au diagnostic', () {
      expect(
        etapeParcours(_personnalise(intention: EtatIntention.enregistree)),
        EtapeParcours.diagnosticRequis,
      );
    });

    test('un diagnostic planifie se dit en attente', () {
      expect(
        etapeParcours(
          _personnalise(
            intention: EtatIntention.enregistree,
            diagnostic: StatutDiagnostic.planifie,
          ),
        ),
        EtapeParcours.diagnosticEnAttente,
      );
    });

    test('en formation, puis confirme', () {
      expect(
        etapeParcours(_personnalise(intention: EtatIntention.enFormation)),
        EtapeParcours.groupeEnFormation,
      );
      expect(
        etapeParcours(_personnalise(intention: EtatIntention.affectee)),
        EtapeParcours.groupeConfirme,
      );
    });

    test('un onboarding sans date n est pas rempli', () {
      // La date est la preuve que les six questions sont parties ensemble. Sans
      // elle, deux colonnes ecrites suffiraient a faire croire au parcours
      // qu'il est fini.
      expect(
        etapeParcours(
          apprenantDeTest(cohorte: 'enfant_8_10', langue: 'francais'),
        ),
        EtapeParcours.aPersonnaliser,
      );
    });
  });

  group('fuseauSuggere suggere, et ne decide pas', () {
    test('le fuseau deja connu du foyer gagne sur l horloge', () {
      expect(
        fuseauSuggere(
          fuseauConnu: 'Africa/Conakry',
          decalageAppareil: const Duration(hours: 2),
        )?.iana,
        'Africa/Conakry',
      );
    });

    test('sans fuseau connu, le plus proche de l horloge', () {
      expect(
        fuseauSuggere(decalageAppareil: const Duration(hours: 1))?.iana,
        'Europe/Paris',
      );
      expect(
        fuseauSuggere(decalageAppareil: const Duration(hours: -5))?.iana,
        'America/Toronto',
      );
    });

    test('au-dela de deux heures d ecart, aucune suggestion', () {
      // Mieux vaut aucune case cochee qu'une case fausse validee sans etre lue.
      expect(fuseauSuggere(decalageAppareil: const Duration(hours: 9)), isNull);
    });

    test('un fuseau connu hors de la liste retombe sur l horloge', () {
      expect(
        fuseauSuggere(
          fuseauConnu: 'Asia/Tokyo',
          decalageAppareil: const Duration(hours: 1),
        )?.iana,
        'Europe/Paris',
      );
    });
  });

  group('les libelles d une offre', () {
    test('les jours se lisent en toutes lettres', () {
      expect(
        libelleJours(const <CreneauVu>[
          CreneauVu(jourIso: 1, heure: 18),
          CreneauVu(jourIso: 6, heure: 18),
        ]),
        'lundi, samedi',
      );
    });

    test('une heure unique quand les creneaux coincident', () {
      expect(
        libelleHeures(const <CreneauVu>[
          CreneauVu(jourIso: 1, heure: 18),
          CreneauVu(jourIso: 3, heure: 18),
        ]),
        '18:00',
      );
    });

    test(
      'deux heures quand un changement d heure decale un jour et pas l autre',
      () {
        expect(
          libelleHeures(const <CreneauVu>[
            CreneauVu(jourIso: 1, heure: 19),
            CreneauVu(jourIso: 3, heure: 20),
          ]),
          '19:00 / 20:00',
        );
      },
    );

    test('une offre sans creneau ne leve pas', () {
      expect(libelleJours(const <CreneauVu>[]), '');
      expect(libelleHeures(const <CreneauVu>[]), '');
    });
  });

  group('la carte vitrine ne promet rien', () {
    // LIEU PRE-SELECTIONNE (directeur, 07/11/2026) : le fuseau connu du
    // foyer est choisi d'avance, meme hors de la liste, et reste modifiable.
    testWidgets('le lieu reprend le fuseau du foyer, et se change', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[
          apprenantDeTest(cohorte: 'enfant_8_10', fuseauFoyer: 'Africa/Dakar'),
        ],
      );
      final Map<String, BrouillonParcours> brouillons =
          <String, BrouillonParcours>{'e1': BrouillonParcours()..page = 1};
      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1'),
          surcharges: <Override>[
            ..._avec(faux),
            brouillonsParcoursProvider.overrideWithValue(brouillons),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.parcours.lieuQuestion), findsOneWidget);
      // Choisi d'avance sous le nom de sa ville ; rien n'est « devine ».
      expect(find.text('Dakar'), findsOneWidget);
      expect(find.text(t.parcours.lieuSuggere), findsNothing);
      // SANS-BARRE-FIXE : « Continuer » suit le contenu, dans le fil de la
      // page (PLAN-TROIS-SALLES §2.2) ; on le fait venir dans la vue.
      await tester.ensureVisible(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      expect(brouillons['e1']!.fuseau, 'Africa/Dakar');

      // Modifiable : retour au lieu, un autre choix.
      brouillons['e1']!.page = 1;
      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1'),
          surcharges: <Override>[
            ..._avec(faux),
            brouillonsParcoursProvider.overrideWithValue(brouillons),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.lieuQuestion), findsOneWidget);
      await tester.ensureVisible(find.text('Maroc'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maroc'));
      await tester.pumpAndSettle();
      // SANS-BARRE-FIXE : « Continuer » suit le contenu, dans le fil de la
      // page (PLAN-TROIS-SALLES §2.2) ; on le fait venir dans la vue.
      await tester.ensureVisible(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      expect(brouillons['e1']!.fuseau, 'Africa/Casablanca');
    });

    // Robot de la pile (07/11/2026) : en revenant du niveau, le lieu du
    // foyer etait affiche sans etre coche (etat du groupe voisin repris).
    testWidgets('au retour du niveau, le lieu du foyer reste coche', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[
          apprenantDeTest(cohorte: 'enfant_8_10', fuseauFoyer: 'Africa/Dakar'),
        ],
      );
      final Map<String, BrouillonParcours> brouillons =
          <String, BrouillonParcours>{'e1': BrouillonParcours()..page = 1};
      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1'),
          surcharges: <Override>[
            ..._avec(faux),
            brouillonsParcoursProvider.overrideWithValue(brouillons),
          ],
        ),
      );
      await tester.pumpAndSettle();
      // SANS-BARRE-FIXE : « Continuer » suit le contenu, dans le fil de la
      // page (PLAN-TROIS-SALLES §2.2) ; on le fait venir dans la vue.
      await tester.ensureVisible(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.lieuQuestion), findsNothing);
      // Comme le robot : le niveau a deja une reponse.
      await tester.ensureVisible(
        find.text(libelleNiveau(NiveauDeclare.debutLettres)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(libelleNiveau(NiveauDeclare.debutLettres)));
      await tester.pumpAndSettle();
      // La tete (et son disque retour) defile avec le contenu : on la fait
      // revenir dans la vue.
      await tester.ensureVisible(find.byType(DisqueRetour));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DisqueRetour));
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.lieuQuestion), findsOneWidget);
      final SemanticsHandle semantique = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Dakar')),
        isSemantics(isChecked: true),
      );
      semantique.dispose();
    });

    // FOYER-PARCOURS (07/11/2026), repris par VT-F : la demande envoyee efface
    // le brouillon ; garde, il faisait reprendre le questionnaire a sa derniere
    // page et redemander l'age.
    testWidgets('la demande envoyee efface le brouillon du profil', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[_personnalise()],
      );
      final VitrineDemo vitrine = VitrineDemo();
      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1'),
          surcharges: <Override>[
            ..._avec(faux),
            portVitrineProvider.overrideWithValue(vitrine),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final ProviderContainer conteneur = ProviderScope.containerOf(
        tester.element(find.byType(ParcoursOffresPage)),
      );
      // Un brouillon en cours (age repondu, page avancee), comme en
      // production.
      conteneur.read(brouillonsParcoursProvider)['e1']!
        ..cohorte = 'adulte_18_plus'
        ..page = 5;

      await _versCartes(tester);
      await _choisirEtEnvoyer(tester);

      expect(vitrine.choix, <String>['demo-a']);
      // La page relit un brouillon NEUF : ni page retenue, ni age repondu.
      final BrouillonParcours? apres = conteneur.read(
        brouillonsParcoursProvider,
      )['e1'];
      expect(apres?.page, isNull);
      expect(apres?.cohorte, isNull);
      // La confirmation reste lisible pendant cette visite.
      expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
    });

    testWidgets('aucune place : une phrase vraie, jamais un formulaire de '
        'creneau', (WidgetTester tester) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[_personnalise()],
      );

      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1'),
          surcharges: <Override>[
            ..._avec(faux),
            portVitrineProvider.overrideWithValue(VitrineDemo(sansCarte: true)),
          ],
        ),
      );
      await _versCartes(tester);

      expect(find.text(t.vitrine.videTitre), findsOneWidget);
      expect(find.text(t.vitrine.choisir), findsNothing);
    });

    testWidgets('choisir un creneau envoie une DEMANDE, jamais une place', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[_personnalise()],
      );
      final VitrineDemo vitrine = VitrineDemo();

      await tester.pumpWidget(
        hoteRoutant(
          depart: '/p',
          surcharges: <Override>[
            ..._avec(faux),
            portVitrineProvider.overrideWithValue(vitrine),
          ],
          routes: <RouteBase>[
            GoRoute(
              path: '/p',
              builder: (BuildContext _, GoRouterState _) =>
                  const ParcoursOffresPage(eleveId: 'e1'),
            ),
            GoRoute(
              path: '/tuteur',
              builder: (BuildContext _, GoRouterState _) =>
                  const Scaffold(body: Text('accueil')),
            ),
          ],
        ),
      );
      await _versCartes(tester);
      await _choisirEtEnvoyer(tester);

      expect(vitrine.choix.length, 1);
      // « Demande envoyee » : les etapes sont dites, jamais une place
      // reservee.
      expect(find.text(t.vitrine.envoyeeTitre), findsOneWidget);
      expect(find.textContaining('place est réservée'), findsNothing);
    });

    testWidgets('un profil rempli avec une demande ouvre le recapitulatif, et '
        '« Changer d horaire » mene a « Choisir la classe »', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[
          apprenantDeTest(
            cohorte: 'enfant_8_10',
            langue: 'francais',
            onboardingFaitLe: _fait,
            fuseauFoyer: 'Europe/Paris',
            intention: EtatIntention.enregistree,
            offreId: 'ancienne',
          ),
        ],
      );

      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1'),
          surcharges: <Override>[
            ..._avec(faux),
            portVitrineProvider.overrideWithValue(VitrineDemo()),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(ParcoursOffresPage.recapitulatifKey), findsOneWidget);
      await tester.tap(find.text(t.parcours.changerHoraire));
      await tester.pumpAndSettle();

      expect(find.text(t.vitrine.jours1), findsOneWidget);
    });

    testWidgets('NOS-ENSEIGNANTS-VISIBLE : le recapitulatif de la demande '
        'montre le lien « Nos enseignants » a la famille', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[
          apprenantDeTest(
            cohorte: 'enfant_8_10',
            langue: 'francais',
            onboardingFaitLe: _fait,
            fuseauFoyer: 'Europe/Paris',
            intention: EtatIntention.enregistree,
            offreId: 'ancienne',
          ),
        ],
      );

      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1'),
          surcharges: <Override>[
            ..._avec(faux),
            portVitrineProvider.overrideWithValue(VitrineDemo()),
            sourceSessionProvider.overrideWithValue(
              FausseSourceSession(
                const SessionState(
                  resolue: true,
                  role: AppRole.guardian,
                  profileId: 'moi',
                  accountStatus: AccountStatus.active,
                  lectureProfil: LectureProfil.presente,
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(ParcoursOffresPage.recapitulatifKey), findsOneWidget);
      expect(find.byKey(cleLienNosEnseignants), findsOneWidget);
      expect(find.text(t.nosEnseignants.ligne), findsOneWidget);
    });

    testWidgets('backend du parcours absent : indisponible honnete', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres()
        ..erreurParcours = const PostgrestException(
          message: 'relation absente',
          code: 'PGRST205',
        );

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.parcours.indisponibleTitre), findsOneWidget);
      expect(find.text(t.parcours.erreur), findsNothing);
    });
  });

  group('le bloc de l accueil dit la verite, ou se tait', () {
    Future<void> monter(
      WidgetTester tester,
      List<ParcoursApprenant> foyer,
    ) async {
      await tester.pumpWidget(
        hote(
          const Scaffold(body: SingleChildScrollView(child: BlocParcours())),
          surcharges: _avec(FauxServiceOffres(parcoursRendu: foyer)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sans 0043 il dit que le questionnaire n est pas ouvert (K5)', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres()
        ..erreurParcours = const PostgrestException(
          message: 'relation does not exist',
          code: '42P01',
        );
      await tester.pumpWidget(
        hote(
          const Scaffold(body: SingleChildScrollView(child: BlocParcours())),
          surcharges: _avec(faux),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('bloc-parcours-indisponible')),
        findsOneWidget,
      );
      expect(find.text(t.parcours.indisponibleTitre), findsOneWidget);
      expect(find.text(t.parcours.indisponibleDetail), findsOneWidget);
    });

    testWidgets('une autre erreur reste silencieuse', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres()
        ..erreurParcours = const PostgrestException(message: 'x', code: '500');
      await tester.pumpWidget(
        hote(
          const Scaffold(body: SingleChildScrollView(child: BlocParcours())),
          surcharges: _avec(faux),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bloc-parcours-indisponible')), findsNothing);
      expect(find.text(t.parcours.indisponibleTitre), findsNothing);
    });

    testWidgets('il se tait quand tout le foyer a son groupe', (
      WidgetTester tester,
    ) async {
      await monter(tester, <ParcoursApprenant>[
        _personnalise(intention: EtatIntention.affectee),
      ]);
      expect(find.text(t.parcours.etatClasseConfirmee), findsNothing);
      expect(find.byType(SizedBox), findsWidgets);
    });

    testWidgets('en formation annonce le minimum, jamais une place reservee', (
      WidgetTester tester,
    ) async {
      await monter(tester, <ParcoursApprenant>[
        _personnalise(intention: EtatIntention.enFormation),
      ]);

      expect(find.text(t.parcours.etatClasseEnFormation), findsOneWidget);
      // Le minimum vient des regles serveur, pas d'une constante d'ecran.
      expect(
        find.text(t.parcours.etatClasseEnFormationDetail(minimum: 3)),
        findsOneWidget,
      );
      expect(find.textContaining('réserv'), findsNothing);
      // Aucune action : cet etat depend de l'academie, pas de la famille.
      expect(find.text(t.parcours.voirHoraires), findsNothing);
    });

    testWidgets('un fuseau change est dit, jamais taise', (
      WidgetTester tester,
    ) async {
      await monter(tester, <ParcoursApprenant>[
        _personnalise(intention: EtatIntention.enFormation, fuseauChange: true),
      ]);
      expect(find.text(t.parcours.fuseauChangeDetail), findsOneWidget);
    });

    testWidgets('une offre retiree propose de changer d horaire', (
      WidgetTester tester,
    ) async {
      await monter(tester, <ParcoursApprenant>[
        _personnalise(
          intention: EtatIntention.enFormation,
          offreIndisponible: true,
        ),
      ]);
      expect(find.text(t.parcours.etatOffreIndisponible), findsOneWidget);
      expect(find.text(t.parcours.changerHoraire), findsOneWidget);
    });

    testWidgets('une lecture en echec ne dit rien plutot que de mentir', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres()
        ..erreurParcours = Exception('reseau');
      await tester.pumpWidget(
        hote(const Scaffold(body: BlocParcours()), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();
      // Surtout pas « parcours a personnaliser » : une famille deja inscrite
      // croirait qu'il lui manque quelque chose.
      expect(find.text(t.parcours.etatAPersonnaliser), findsNothing);
    });
  });

  // R-04 (reste) : un adulte qui s'inscrit pour lui-meme est parle a la
  // deuxieme personne, jamais par son prenom a la troisieme.
  group('un adulte qui s inscrit pour lui-meme est vouvoye', () {
    testWidgets('l age et le niveau se demandent sans prenom', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
      );
      await tester.pumpWidget(
        hote(
          const ParcoursOffresPage(eleveId: 'e1', soi: true),
          surcharges: _avec(faux),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.ageQuestionSoi), findsOneWidget);
      expect(find.textContaining('Amina'), findsNothing);
      expect(find.text(t.parcours.ageQuestion(prenom: 'Amina')), findsNothing);
    });

    test('chaque etat dit « vous » et ne contient pas le prenom', () {
      for (final EtapeParcours e in EtapeParcours.values) {
        final String tiers = detailEtape(
          e,
          prenom: 'Amina',
          minimumLancement: 4,
        );
        final String soi = detailEtape(
          e,
          prenom: 'Amina',
          minimumLancement: 4,
          soi: true,
        );
        expect(soi, isNot(contains('Amina')), reason: '$e');
        if (tiers.contains('Amina')) {
          expect(soi, isNot(equals(tiers)), reason: '$e : a reecrire');
        }
      }
    });
  });

  group('le parcours ne demande jamais d horaire sur mesure', () {
    testWidgets('aucun champ de saisie, aucune carte Autre', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
      );

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(t.parcours.ageQuestion(prenom: 'Amina')),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text(t.choix.autre), findsNothing);
    });

    testWidgets('les cinq reponses partent ENSEMBLE, jamais a moitie', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
      );

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();

      // SANS-BARRE-FIXE : « Continuer » suit le contenu, dans le fil de la
      // page (PLAN-TROIS-SALLES §2.2) ; chaque cible vient d'abord dans la vue.
      Future<void> toucher(Finder cible) async {
        await tester.ensureVisible(cible);
        await tester.pumpAndSettle();
        await tester.tap(cible);
        await tester.pumpAndSettle();
      }

      Future<void> repondre(String libelle) async {
        await toucher(find.text(libelle));
        await toucher(find.text(t.commun.continuer));
      }

      // La fiche n'a pas encore de tranche : l'age revient, en annees, et la
      // tranche envoyee en decoule.
      await toucher(find.byKey(ParcoursOffresPage.ageChoixKey(9)));
      await toucher(find.text(t.commun.continuer));
      expect(faux.profilsEnregistres, isEmpty);
      await repondre('Français');
      await repondre('France, Belgique, Espagne');
      await repondre(libelleNiveau(NiveauDeclare.debutLettres));
      // Aucune branche cote client : l'objectif est demande aussi au
      // debutant (REVUE LA-F, branches serveur seulement).
      expect(find.text(t.parcours.objectifQuestion), findsOneWidget);
      // Rien n'est parti avant la derniere question.
      expect(faux.profilsEnregistres, isEmpty);
      // VT-STOCK-E : la question des moments a disparu ; l'objectif est la
      // derniere question, son « Continuer » enregistre le profil.
      await repondre(libelleObjectif(ObjectifApprentissage.apprendreALire));

      expect(faux.profilsEnregistres.length, 1);
      expect(faux.profilsEnregistres.single.cohorteCode, 'enfant_8_10');
      expect(faux.profilsEnregistres.single.langueCode, 'francais');
      expect(faux.profilsEnregistres.single.fuseau, 'Europe/Paris');
      expect(faux.profilsEnregistres.single.niveau, NiveauDeclare.debutLettres);
      expect(
        faux.profilsEnregistres.single.objectif,
        ObjectifApprentissage.apprendreALire,
      );
    });

    testWidgets('la langue du cours n est pas celle de l interface', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
      );

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ParcoursOffresPage.ageChoixKey(9)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();

      // Le poular est une langue d'ENSEIGNEMENT (ADR-029), meme si ADR-015 l'a
      // retire des locales de l'application. Son nom vient du serveur et n'est
      // jamais traduit.
      expect(find.text('Pulaar'), findsOneWidget);
      expect(find.textContaining(t.parcours.langueRaison), findsOneWidget);
      // Le prenom de l'eleve reste en contexte.
      expect(
        find.textContaining(t.parcours.pourPrenom(prenom: 'Amina')),
        findsOneWidget,
      );
    });

    testWidgets(
      'un foyer deja personnalise ne repond pas deux fois aux six questions',
      (WidgetTester tester) async {
        final FauxServiceOffres faux = FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[_personnalise()],
        );

        await tester.pumpWidget(
          hote(
            const ParcoursOffresPage(eleveId: 'e1'),
            surcharges: <Override>[
              ..._avec(faux),
              portVitrineProvider.overrideWithValue(VitrineDemo()),
            ],
          ),
        );
        await tester.pumpAndSettle();

        // On ouvre directement sur le parcours de la vitrine : ne jamais
        // redemander ce que l'on sait deja.
        expect(find.text(t.vitrine.jours1), findsOneWidget);
        expect(
          find.text(t.parcours.ageQuestion(prenom: 'Amina')),
          findsNothing,
        );
      },
    );
  });

  group(
    'le parcours s atteint par un geste depuis l accueil, pas par go()',
    () {
      testWidgets(
        'taper l action du bloc de l accueil ouvre le parcours de cet eleve',
        (WidgetTester tester) async {
          final FauxServiceOffres faux = FauxServiceOffres(
            parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
          );

          await tester.pumpWidget(
            hoteRoutant(
              depart: Routes.tuteurAccueil,
              surcharges: <Override>[
                ..._avec(faux),
                portVitrineProvider.overrideWithValue(VitrineDemo()),
              ],
              routes: <RouteBase>[
                GoRoute(
                  path: Routes.tuteurAccueil,
                  builder: (BuildContext _, GoRouterState _) => const Scaffold(
                    body: SingleChildScrollView(child: BlocParcours()),
                  ),
                ),
                GoRoute(
                  path: '${Routes.tuteurParcours}/:eleveId',
                  builder: (BuildContext _, GoRouterState etat) =>
                      ParcoursOffresPage(
                        eleveId: etat.pathParameters['eleveId'] ?? '',
                      ),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();

          // Le geste part du bloc de l'accueil, pas d'un `routeur.go()` ecrit
          // par le test : c'est le bouton que la famille voit et touche.
          expect(find.text(t.parcours.commencer), findsOneWidget);
          await tester.ensureVisible(find.text(t.parcours.commencer));
          await tester.tap(find.text(t.parcours.commencer));
          await tester.pumpAndSettle();

          expect(
            find.text(t.parcours.ageQuestion(prenom: 'Amina')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'un foyer avec horaire a choisir ouvre directement les horaires',
        (WidgetTester tester) async {
          final FauxServiceOffres faux = FauxServiceOffres(
            parcoursRendu: <ParcoursApprenant>[_personnalise()],
          );

          await tester.pumpWidget(
            hoteRoutant(
              depart: Routes.tuteurAccueil,
              surcharges: <Override>[
                ..._avec(faux),
                portVitrineProvider.overrideWithValue(VitrineDemo()),
              ],
              routes: <RouteBase>[
                GoRoute(
                  path: Routes.tuteurAccueil,
                  builder: (BuildContext _, GoRouterState _) => const Scaffold(
                    body: SingleChildScrollView(child: BlocParcours()),
                  ),
                ),
                GoRoute(
                  path: '${Routes.tuteurParcours}/:eleveId',
                  builder: (BuildContext _, GoRouterState etat) =>
                      ParcoursOffresPage(
                        eleveId: etat.pathParameters['eleveId'] ?? '',
                      ),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.text(t.parcours.voirHoraires));
          await tester.tap(find.text(t.parcours.voirHoraires));
          await tester.pumpAndSettle();

          expect(find.text(t.vitrine.jours1), findsOneWidget);
        },
      );
    },
  );

  group('les etats de lecture du parcours', () {
    testWidgets(
      'pendant le chargement, un squelette, jamais une question a moitie',
      (WidgetTester tester) async {
        final FauxServiceOffres faux = FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
        )..attenteParcours = Completer<void>();

        await tester.pumpWidget(
          hote(
            const ParcoursOffresPage(eleveId: 'e1'),
            surcharges: _avec(faux),
          ),
        );
        // Un seul pump : la lecture n'a pas encore abouti.
        await tester.pump();

        expect(find.byType(Skeleton), findsWidgets);
        expect(
          find.text(t.parcours.ageQuestion(prenom: 'Amina')),
          findsNothing,
        );

        faux.attenteParcours!.complete();
        await tester.pumpAndSettle();

        expect(
          find.text(t.parcours.ageQuestion(prenom: 'Amina')),
          findsOneWidget,
        );
      },
    );

    testWidgets('hors ligne : etat hors ligne honnete, avec Reessayer', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres()
        ..erreurParcours = Exception(
          'SocketException: Failed host lookup: supabase.co',
        );

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.parcours.horsLigneTitre), findsOneWidget);
      expect(find.text(t.parcours.reessayer), findsOneWidget);
      // Ce n'est PAS l'etat "backend absent" : ce sont deux pannes distinctes.
      expect(find.text(t.parcours.indisponibleTitre), findsNothing);

      faux.erreurParcours = null;
      await tester.tap(find.text(t.parcours.reessayer));
      await tester.pumpAndSettle();

      expect(find.text(t.parcours.introuvableTitre), findsOneWidget);
    });

    testWidgets('une erreur ordinaire propose aussi de reessayer', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres()
        ..erreurParcours = Exception('boom');

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();

      expect(find.text(t.parcours.erreurChargement), findsOneWidget);
      expect(find.text(t.parcours.reessayer), findsOneWidget);
    });
  });

  group('les regles dures du parcours', () {
    testWidgets('aucun age n est preselectionne au depart', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
      );

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();

      // Sans choix, Continuer n'avance pas : la question reste affichee.
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      expect(
        find.text(t.parcours.ageQuestion(prenom: 'Amina')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(ParcoursOffresPage.ageChoixKey(9)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();

      // Un choix fait, Continuer avance bien : la question n'etait donc
      // desactivee que par l'absence de reponse.
      expect(find.text(t.parcours.langueQuestion), findsOneWidget);
    });

    testWidgets(
      'choisir un creneau deux fois de suite n envoie qu UNE demande',
      (WidgetTester tester) async {
        final FauxServiceOffres faux = FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[_personnalise()],
        );
        final Completer<void> attente = Completer<void>();
        final VitrineDemo vitrine = _VitrineLente(attente);

        await tester.pumpWidget(
          hote(
            const ParcoursOffresPage(eleveId: 'e1'),
            surcharges: <Override>[
              ..._avec(faux),
              portVitrineProvider.overrideWithValue(vitrine),
            ],
          ),
        );
        await tester.pumpAndSettle();

        // Le premier geste part, mais son envoi reste en attente : un second
        // toucher pendant cette fenetre n'a aucune prise.
        await _versCartes(tester);
        await tester.tap(find.byKey(const ValueKey<String>('carte-demo-a')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(t.vitrine.choisir));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.vitrine.choisir));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(t.vitrine.envoyer));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.vitrine.envoyer));
        await tester.pump();
        await tester.tap(find.text(t.vitrine.envoyer), warnIfMissed: false);
        await tester.pump();

        attente.complete();
        await tester.pumpAndSettle();

        expect(vitrine.choix.length, 1);
      },
    );
  });

  group('l age n est demande qu une fois, en annees', () {
    test('la tranche se deduit de l age, jamais par devinette', () {
      const List<CohorteAge> tranches = <CohorteAge>[
        CohorteAge(
          code: 'enfant_6_9',
          nom: '6 à 9 ans',
          typePublic: PublicOffre.enfants,
        ),
        CohorteAge(
          code: 'enfant_10_13',
          nom: '10 à 13 ans',
          typePublic: PublicOffre.enfants,
        ),
        CohorteAge(
          code: 'adulte_18_plus',
          nom: '18 ans et plus',
          typePublic: PublicOffre.adultes,
        ),
        CohorteAge(
          code: 'speciale',
          nom: 'Classe spéciale',
          typePublic: PublicOffre.enfants,
        ),
      ];
      expect(cohortePourAge(6, tranches), 'enfant_6_9');
      expect(cohortePourAge(9, tranches), 'enfant_6_9');
      expect(cohortePourAge(10, tranches), 'enfant_10_13');
      expect(cohortePourAge(18, tranches), 'adulte_18_plus');
      expect(cohortePourAge(40, tranches), 'adulte_18_plus');
      // 14 a 17 ans : aucune tranche rendue ne les couvre.
      expect(cohortePourAge(15, tranches), isNull);
    });

    testWidgets(
      'tranche connue du serveur : le parcours commence a la langue',
      (WidgetTester tester) async {
        final FauxServiceOffres faux = FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[
            apprenantDeTest(cohorte: 'enfant_8_10'),
          ],
        );

        await tester.pumpWidget(
          hote(
            const ParcoursOffresPage(eleveId: 'e1'),
            surcharges: _avec(faux),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(t.parcours.langueQuestion), findsOneWidget);
        expect(
          find.text(t.parcours.ageQuestion(prenom: 'Amina')),
          findsNothing,
        );
        expect(find.byKey(ParcoursOffresPage.ageKey), findsNothing);
      },
    );

    testWidgets('au repli, l age se choisit en annees, comme au profil', (
      WidgetTester tester,
    ) async {
      final FauxServiceOffres faux = FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
      );

      await tester.pumpWidget(
        hote(const ParcoursOffresPage(eleveId: 'e1'), surcharges: _avec(faux)),
      );
      await tester.pumpAndSettle();

      // Meme titre qu'a l'ajout du profil, aucune tranche proposee.
      expect(find.text(t.foyer.ajout.identite.age), findsOneWidget);
      expect(find.text('8 à 10 ans'), findsNothing);
      expect(find.byKey(ParcoursOffresPage.ageChoixKey(6)), findsOneWidget);
      // MINEUR-FANTOME (directeur, 07/11/2026) : de 6 a 17 ans ; a partir de
      // 18 ans, l'eleve cree son propre compte adulte, et la phrase le dit.
      expect(find.byKey(ParcoursOffresPage.ageChoixKey(17)), findsOneWidget);
      expect(find.byKey(ParcoursOffresPage.ageChoixKey(18)), findsNothing);
      expect(find.text(t.foyer.ajout.identite.ageAdulte), findsOneWidget);

      // 6 ans : aucune tranche rendue ne le couvre. Le parcours le dit et
      // n'avance pas.
      await tester.tap(find.byKey(ParcoursOffresPage.ageChoixKey(6)));
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.ageSansTranche), findsOneWidget);
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.langueQuestion), findsNothing);

      // 8 ans : la tranche « 8 a 10 ans » rendue le couvre.
      await tester.tap(find.byKey(ParcoursOffresPage.ageChoixKey(8)));
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.ageSansTranche), findsNothing);
      await tester.tap(find.text(t.commun.continuer));
      await tester.pumpAndSettle();
      expect(find.text(t.parcours.langueQuestion), findsOneWidget);
    });
  });
}

/// Une vitrine dont l'envoi n'aboutit qu'a la completion de [_attente].
class _VitrineLente extends VitrineDemo {
  _VitrineLente(this._attente);

  final Completer<void> _attente;

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
  }) async {
    await _attente.future;
    return super.choisir(
      eleveId: eleveId,
      carte: carte,
      fuseau: fuseau,
      cle: cle,
    );
  }
}
