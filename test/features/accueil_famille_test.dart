// Accueil du tuteur : parcours touches depuis la barre de navigation, sur le
// VRAI routeur, et etats de l'ecran.
//
// Donnees : fixtures isolees de `test/fixtures/tuteur/` (deux foyers fictifs,
// seances et classes fictives, horloge serveur figee). Aucun service reel.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/capacites/classes_foyer_supabase.dart';
import 'package:rewayah_academy/core/capacites/consentements_supabase.dart';
import 'package:rewayah_academy/core/capacites/paiements_attendus.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart'
    show CompteRenduFamille, EtatCompteRendu;
import 'package:rewayah_academy/core/coran/noms_sourates.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/gestion_eleves/classes_attente_foyer.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart' show isolerSens;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/profil/service_acceptations.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/capacite_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_groupe/group_home_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/horloge_vivante.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/tc_outils/intention_pedagogique.dart';
import 'package:rewayah_academy/core/tc_parcours/port_travail_a_venir.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/halo_lumiere.dart';
import 'package:rewayah_academy/core/widgets/ligne_presence.dart';
import 'package:rewayah_academy/core/widgets/lumiere_autour.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/acces_finance/bandeau_paiement_attendu.dart';
import 'package:rewayah_academy/features/accueil_famille/accueil_famille_page.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart'
    show AncreServeur, ancreServeurMesureeProvider, horlogeAppareilProvider;
import 'package:rewayah_academy/features/accueil_famille/bandeau_blocage.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_choisir_classe.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_attente.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/ligne_bibliotheque_classe.dart';
import 'package:rewayah_academy/features/accueil_famille/ligne_derniere_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/liste_preparation.dart';
import 'package:rewayah_academy/features/cartes_eleve/carte_chemin.dart';
import 'package:rewayah_academy/features/cartes_eleve/carte_rendez_vous.dart';
import 'package:rewayah_academy/features/classe_tuteur/classe_tuteur_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/bloc_compte_rendu.dart'
    show CleCompteRendu, compteRenduFamilleProvider;

import '../capture/outil_capture.dart'
    show
        capturerVue,
        chargerPolicesDuDepot,
        dossierCapture,
        masquerRubanDebug,
        sautSansCapture;
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../fixtures/tuteur/faux_seances_famille.dart';
import '../fixtures/tuteur/foyers.dart';
import '../parcours/faux_service_offres.dart';
import '../router/support_routeur.dart';
import '../support/attente_donnees.dart';
import '../support/aucun_mot_coupe.dart';
import '../support/fausse_presence_enseignant.dart';
import '../support/garde_interface.dart';
import '../support/garde_lumiere.dart';
import '../support/harnais.dart';
import '../support/port_horloge_simule.dart';
import '../support/progression_factice.dart';
import '../support/relecture_ratee.dart';
import '../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;

/// Le premier profil retenu : « Élève A1 » (tri par prenom, contrat K1).
const String _a1 = 'foyer-a-eleve-1';
const String _a2 = 'foyer-a-eleve-2';

/// Une seance a venir : salle ouverte (fenetre fictive de 20 min), dans
/// 10 min (le compte a rebours arrondit au superieur : les millisecondes du
/// test ne le font pas changer).
SeanceFamille _prochaine({
  StatutSeance? statut = StatutSeance.planifiee,
  Duration avant = const Duration(minutes: 10),
  bool avecHorloge = true,
}) => seanceFictive(
  seanceId: 's1',
  eleveId: _a1,
  debutUtc: instantServeurFige.add(avant),
  statut: statut,
  avecHorloge: avecHorloge,
  heureFoyer: heureRendue('Europe/Paris', 'Paris', '18:10'),
);

/// Une prochaine seance dans trois heures, salle encore fermee : les tests du
/// blocage ne doivent pas voir « Rejoindre la salle avec » (D6, R8).
final List<SeanceFamille> _salleFermee = <SeanceFamille>[
  _prochaine(avant: const Duration(hours: 3)),
  _passee(),
];

/// Un cours commence il y a dix minutes, tel que le planning le lit.
final Seance _enCours = Seance(
  id: 's1',
  debut: instantServeurFige.subtract(const Duration(minutes: 10)),
  fin: instantServeurFige.add(const Duration(minutes: 35)),
  statut: StatutSeance.enCours,
  eleveId: _a1,
  elevePrenom: '',
  eleveIdentifiant: '',
  enseignantId: 'enseignant-x',
  enseignantPrenom: 'Enseignant X',
  enseignantIdentifiant: '',
);

/// Le serveur donne l'heure et la fenetre du cours [_enCours].
class _HorlogeDuCours implements PortHorlogeSeance {
  const _HorlogeDuCours();

  @override
  Future<SessionClockVM?> horlogeDe({
    required String groupeId,
    String? sessionId,
  }) async => SessionClockVM.depuisFenetre(
    fenetre: FenetreSeance(
      debutUtc: _enCours.debut,
      finPrevueUtc: _enCours.fin,
      fenetreAcces: const Duration(minutes: 20),
      graceApresFin: const Duration(minutes: 15),
    ),
    maintenantServeurUtc: instantServeurFige,
    sessionId: 's1',
    horlogeUtilisateur: heureRendue('Europe/Paris', 'Paris', '17:50'),
  );

  @override
  Stream<SessionClockVM> suivre({
    required String groupeId,
    String? sessionId,
  }) => Stream<SessionClockVM>.fromFuture(
    horlogeDe(groupeId: groupeId).then((SessionClockVM? h) => h!),
  );

  @override
  Future<DateTime> maintenantServeurUtc() async => instantServeurFige;
}

/// La derniere seance, tenue il y a deux jours.
SeanceFamille _passee() => seanceFictive(
  seanceId: 's0',
  eleveId: _a1,
  debutUtc: instantServeurFige.subtract(const Duration(days: 2)),
  statut: StatutSeance.terminee,
  heureFoyer: heureRendue(
    'Europe/Paris',
    'Paris',
    '18:00',
    date: 'Samedi 19 septembre',
  ),
);

/// La classe fictive A avec son parcours lisible (ligne « cours · niveau »
/// des maquettes V1 et V2), en donnees fictives.
const ClasseFoyer _classeAvecParcours = ClasseFoyer(
  eleveId: _a1,
  classe: GroupSummaryVM(
    groupeId: 'classe-a',
    libelle: 'Classe fictive A',
    couleurJeton: JetonCouleurGroupe(index: 0, codeStable: 'g0'),
    enseignant: EnseignantVM(
      enseignantId: 'enseignant-x',
      titre: TitreEnseignant.sayyid,
      nomAffichage: 'Enseignant X',
    ),
    nombreMembres: 3,
    seuilMax: 6,
    typePublic: TypePublicGroupeVM.enfant,
    actif: true,
    nomCours: 'Cours fictif',
    niveauHumain: 'Niveau fictif',
  ),
);

/// Un appareil actif de l'eleve A1.
AppareilAppaire _appareilA1() => AppareilAppaire(
  id: 'app-1',
  profilId: _a1,
  prenom: 'Élève A1',
  plateforme: 'Android',
  appaireA: DateTime.utc(2026, 9, 1),
);

/// Des classes illisibles (echec reseau) : la carte propose « Reessayer ».
class _ClassesEnEchec implements PortClassesFoyer {
  const _ClassesEnEchec();

  @override
  Future<List<ClasseFoyer>> classesDe(String eleveId) =>
      Future<List<ClasseFoyer>>.error(StateError('reseau fictif'));

  @override
  Future<ClasseFoyer?> classe({
    required String groupeId,
    required String eleveId,
  }) => Future<ClasseFoyer?>.error(StateError('reseau fictif'));
}

/// Le travail a venir, en memoire.
class _FauxTravail implements PortTravailAVenir {
  const _FauxTravail(this.actions);

  final List<SlotAction> actions;

  @override
  Future<List<SlotAction>> avantProchainCours({
    required String groupeId,
    String? studentId,
  }) async => actions;
}

/// Des classes dont la lecture se retient : une fois pour un eleve, ou pour la
/// prochaine lecture seulement. Le reste vient tout de suite.
class _ClassesRetenues implements PortClassesFoyer {
  _ClassesRetenues(this.classes);

  final List<ClasseFoyer> classes;

  /// Les lectures retenues par eleve : la lecture attend le completeur.
  final Map<String, Completer<void>> retenues = <String, Completer<void>>{};

  @override
  Future<List<ClasseFoyer>> classesDe(String eleveId) async {
    await retenues[eleveId]?.future;
    return classes.where((ClasseFoyer c) => c.eleveId == eleveId).toList();
  }

  @override
  Future<ClasseFoyer?> classe({
    required String groupeId,
    required String eleveId,
  }) async => null;
}

/// Monte l'application sur son vrai routeur, avec un tuteur actif et le
/// foyer fictif A, puis va a [depart].
Future<GoRouter> _monter(
  WidgetTester tester, {
  String depart = Routes.tuteurFoyer,
  List<EleveDuFoyer> foyer = FoyersFictifs.foyerA,
  List<SeanceFamille>? seances,
  List<ClasseFoyer>? classes,
  PortClassesFoyer? portClasses,
  List<AppareilAppaire>? appareils,
  PortTravailAVenir? travail,
  DateTime? maintenant,
  bool horlogeAbsente = false,
  Object? erreurSeances,
  Size taille = const Size(390, 844),
  List<Override> autres = const <Override>[],
  PortHorlogeSeance? horloges,
  // Le port des seances de l'application, lu sur ce planning, au lieu du faux.
  ServicePlanning? planning,
  double echelle = 1,
  bool avis = false,
  TextDirection? direction,
  ThemeMode theme = ThemeMode.light,
  // Un faux des offres et du parcours fourni par le test.
  ServiceOffres? offres,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final FauxServiceAppairage appairage = FauxServiceAppairage()
    ..elevesRendus = foyer
    ..appareilsRendus = appareils ?? <AppareilAppaire>[_appareilA1()];
  final FauxSeancesFamille faux = FauxSeancesFamille(
    seances: seances ?? <SeanceFamille>[_prochaine(), _passee()],
    maintenant: maintenant,
  );
  if (horlogeAbsente) {
    faux.maintenant = null;
  }
  faux.erreurAJeter = erreurSeances;
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: appairage,
          horloges: horloges ?? const PortHorlogeMuet(),
          offres: offres,
          planning: planning,
        ),
        if (planning == null)
          portSeancesFamilleProvider.overrideWithValue(faux),
        portClassesFoyerProvider.overrideWithValue(
          portClasses ??
              FauxClassesFoyer(
                classes:
                    classes ??
                    <ClasseFoyer>[
                      ClasseFoyer(eleveId: _a1, classe: classeFictive()),
                    ],
              ),
        ),
        portTravailAVenirProvider.overrideWithValue(travail),
        ...autres,
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
              themeMode: theme,
              // Sans echelle ni sens demandes, l'application reste telle quelle.
              builder: echelle == 1 && direction == null
                  ? (avis ? coucheAvisDeTest : null)
                  : (BuildContext c, Widget? app) => MediaQuery(
                      data: MediaQuery.of(c)
                          .copyWith(textScaler: TextScaler.linear(echelle)),
                      child: Directionality(
                        textDirection: direction ?? TextDirection.ltr,
                        child: app!,
                      ),
                    ),
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(depart);
  await stabiliser(tester);
  return routeur;
}

/// Touche l'onglet Accueil de la barre basse.
Future<void> _ouvrirAccueilParLaBarre(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(NavShell.barreBasseKey),
      matching: find.bySemanticsLabel(t.nav.tuteur.accueil),
    ),
  );
  await stabiliser(tester);
  expect(find.byType(AccueilFamillePage), findsOneWidget);
}

/// Touche un texte apres l'avoir amene a l'ecran.
Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await stabiliser(tester);
  await tester.tap(cible);
  await stabiliser(tester);
  // GOUTTE D'HUILE : un changement de profil acheve son cou, puis le nouveau
  // contenu tombe : on attend la fin avant de regarder.
  await stabiliser(tester);
}

/// Les classes sans enseignant du foyer, en memoire.
class _FauxAttente implements PortClassesAttenteFoyer {
  _FauxAttente(this.lignes, {this.erreur = false});

  final List<ClasseAttenteFoyer> lignes;
  final bool erreur;

  @override
  Future<List<ClasseAttenteFoyer>> lire() async {
    if (erreur) throw Exception('lecture');
    return lignes;
  }
}

String _lieu(GoRouter routeur) => routeur.state.uri.toString();

void main() {
  group('Accueil : parcours touches depuis la barre de navigation', () {
    testWidgets('la carte classe dit la classe, l enseignant, la seance, '
        'et « Voir la classe » ouvre la classe de CET eleve', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        classes: const <ClasseFoyer>[_classeAvecParcours],
      );
      await _ouvrirAccueilParLaBarre(tester);

      expect(find.text(t.tuteur.accueil.titre), findsWidgets);
      // L'enfant, sa classe et son enseignant, en une ligne.
      expect(
        find.text(
          LibellesGroupe.joindre(
            'Élève A1',
            LibellesGroupe.joindre(
              'Classe fictive A',
              '${t.tc.groupe.enseignant.sayyid} Enseignant X',
            ),
          ),
        ),
        findsOneWidget,
      );
      // A T-10, seul l'essai de la camera et du micro est ouvert : le selecteur
      // le dit, la carte dit l'heure en grand et dans combien de temps.
      expect(find.text(t.avantSalle.phaseCourt), findsOneWidget);
      expect(find.text(LibellesGroupe.salleOuverteCourt), findsNothing);
      expect(find.text(t.cartesEleve.dansMinutes(n: 10)), findsOneWidget);
      expect(find.text('18:10'), findsOneWidget);
      // La ville de cette heure, comme avant la carte.
      expect(
        find.textContaining(
          t.tuteur.accueil.heureDe(deVille: deDevant('Paris')),
        ),
        findsOneWidget,
      );

      await _toucher(tester, find.text(t.tuteur.accueil.voirLaClasse));
      expect(_lieu(routeur), Routes.classePour('classe-a', eleveId: _a1));
      expect(find.byType(ClasseTuteurPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PROFILS P2 : la Bibliotheque est sous la classe du profil '
        'choisi, a un toucher de l Accueil, et absente sans classe', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester);
      await _ouvrirAccueilParLaBarre(tester);
      final Finder ligne = find.byKey(LigneBibliothequeClasse.ligneKey);
      expect(ligne, findsOneWidget);
      expect(
        tester.getTopLeft(ligne).dy,
        greaterThan(tester.getTopLeft(find.byType(CarteClasseSeance)).dy),
      );

      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      expect(ligne, findsNothing);

      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A1'),
        ),
      );
      await _toucher(tester, find.byKey(LigneBibliothequeClasse.ligneKey));
      expect(
        routeur
            .routerDelegate
            .currentConfiguration
            .matches
            .last
            .matchedLocation,
        Routes.tcBibliotheque,
      );
    });

    testWidgets('deux enfants doivent : l accueil dit la dette de chacun, '
        'celle de l enfant choisi d abord', (WidgetTester tester) async {
      PaiementAttendu doit(String id, int mineur) => PaiementAttendu(
        eleveId: id,
        montant: Montant(mineur, 'USD'),
        mois: <DateTime>[DateTime(2026, 9)],
        ferme: false,
      );
      await _monter(
        tester,
        taille: const Size(390, 2400),
        autres: <Override>[
          paiementsAttendusProvider.overrideWith(
            (Ref _) async => <String, PaiementAttendu>{
              _a2: doit(_a2, 3300),
              _a1: doit(_a1, 5500),
            },
          ),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(
        tester
            .widgetList<BandeauPaiementAttendu>(
              find.byType(BandeauPaiementAttendu),
            )
            .map((BandeauPaiementAttendu b) => b.eleveId)
            .take(2),
        <String>[_a1, _a2],
      );
      expect(find.byKey(BandeauPaiementAttendu.cle), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('changer de profil met a jour la carte ; sans classe, '
        '« Voir les horaires » ouvre le parcours de cet eleve (catalogue '
        'ferme en production, tri du 31/10/2026)', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(tester);
      await _ouvrirAccueilParLaBarre(tester);

      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      expect(
        find.text(t.tuteur.accueil.sansClasseTitre(prenom: 'Élève A2')),
        findsOneWidget,
      );
      // Aucune valeur de l'eleve precedent ne subsiste.
      expect(find.text('Classe fictive A'), findsNothing);

      // Le parcours a son propre bouton dans `BlocParcours` : celui de
      // l'etat sans classe est le dernier.
      await _toucher(tester, find.text(t.parcours.voirHoraires).last);
      expect(_lieu(routeur), Routes.parcoursPour(_a2));
    });

    testWidgets('CL-SANS-PROF : place dans une classe qui attend son '
        'enseignant, l\'eleve voit « Classe confirmee, enseignant a venir », '
        'jamais « Aucune classe »', (WidgetTester tester) async {
      await _monter(
        tester,
        autres: <Override>[
          portClassesAttenteFoyerProvider.overrideWithValue(
            _FauxAttente(<ClasseAttenteFoyer>[
              const ClasseAttenteFoyer(
                eleveId: _a2,
                groupeId: 'g-attente',
                libelle: 'Classe fictive en attente',
                fuseau: 'Europe/Paris',
                creneaux: <({int jour, int heure, int minute})>[
                  (jour: 3, heure: 18, minute: 0),
                ],
              ),
            ]),
          ),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      final k = t.tuteur.accueil.classeAttente;
      expect(find.byKey(BlocClasseAttente.cleCarte), findsOneWidget);
      expect(find.text(k.titre), findsOneWidget);
      expect(
        find.text(
          k.phrase(prenom: 'Élève A2', classe: 'Classe fictive en attente'),
        ),
        findsOneWidget,
      );
      expect(
        find.text(t.tuteur.accueil.sansClasseTitre(prenom: 'Élève A2')),
        findsNothing,
      );
    });

    testWidgets('CL-SANS-PROF : lecture des classes en attente en echec : '
        '« Reessayer », jamais « Aucune classe »', (WidgetTester tester) async {
      await _monter(
        tester,
        autres: <Override>[
          portClassesAttenteFoyerProvider.overrideWithValue(
            _FauxAttente(const <ClasseAttenteFoyer>[], erreur: true),
          ),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      expect(find.text(t.tuteur.accueil.classeAttente.erreur), findsOneWidget);
      expect(
        find.text(t.tuteur.accueil.sansClasseTitre(prenom: 'Élève A2')),
        findsNothing,
      );
    });

    testWidgets('« Ajouter » du selecteur ouvre le meme flux que le Foyer', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester);
      await _ouvrirAccueilParLaBarre(tester);

      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text(t.commun.selecteurProfils.ajouter),
        ),
      );
      expect(_lieu(routeur), Routes.tuteurAjouterEnfant);
    });

    testWidgets('un seul blocage, confirme par les donnees : aucun appareil ; '
        '« Connecter un appareil » ouvre l emetteur de CET eleve', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        appareils: <AppareilAppaire>[],
        seances: _salleFermee,
      );
      await _ouvrirAccueilParLaBarre(tester);

      expect(find.byType(BandeauBlocage), findsOneWidget);
      expect(
        find.text(t.tuteur.accueil.blocageAppareilTitre(prenom: 'Élève A1')),
        findsOneWidget,
      );
      await _toucher(tester, find.text(t.tuteur.accueil.connecterAppareil));
      expect(_lieu(routeur), Routes.appairerPour(_a1));
    });

    testWidgets('L4-05 : une seule alerte d appareil, le meme composant a 390 '
        'et a 1440, son bouton est le seul bouton plein', (
      WidgetTester tester,
    ) async {
      for (final Size taille in <Size>[
        const Size(390, 844),
        const Size(1440, 900),
      ]) {
        await _monter(
          tester,
          appareils: <AppareilAppaire>[],
          seances: _salleFermee,
          taille: taille,
          depart: Routes.tuteurAccueil,
        );
        final Finder alerte = find.byKey(BandeauBlocage.cleAlerte);
        expect(alerte, findsOneWidget, reason: '${taille.width}');
        expect(
          tester.widget(alerte).runtimeType.toString(),
          'BandeauAttention',
        );
        final Finder action = find.descendant(
          of: alerte,
          matching: find.byType(ActionPrincipale),
        );
        expect(action, findsOneWidget);
        expect(
          tester.widget<ActionPrincipale>(action).niveau,
          NiveauAction.principale,
        );
        // Un seul bouton plein sur l'accueil : celui de l'alerte.
        final int pleins = tester
            .widgetList<ActionPrincipale>(find.byType(ActionPrincipale))
            .where((ActionPrincipale a) => a.niveau == NiveauAction.principale)
            .length;
        expect(pleins, 1, reason: '${taille.width}');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('L4-05-reprise : « Connecter un appareil » est un noeud '
        'a part, bouton, distinct du titre de l alerte ; le titre reste un '
        'titre', (WidgetTester tester) async {
      final SemanticsHandle semantique = tester.ensureSemantics();
      await _monter(
        tester,
        appareils: <AppareilAppaire>[],
        seances: _salleFermee,
        depart: Routes.tuteurAccueil,
      );
      final Finder alerte = find.byKey(BandeauBlocage.cleAlerte);
      final Finder bouton = find.descendant(
        of: alerte,
        matching: find.byType(ActionPrincipale),
      );
      expect(bouton, findsOneWidget);

      final SemanticsNode noeudAlerte = tester.getSemantics(alerte);
      final SemanticsNode noeudBouton = tester.getSemantics(bouton);
      expect(identical(noeudBouton, noeudAlerte), isFalse);
      expect(
        noeudBouton,
        isSemantics(
          label: t.tuteur.accueil.connecterAppareil,
          isButton: true,
          isHeader: false,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(
          find.text(t.tuteur.accueil.blocageAppareilTitre(prenom: 'Élève A1')),
        ),
        isSemantics(isHeader: true, isButton: false),
      );
      semantique.dispose();
    });

    testWidgets('un appareil actif : aucun blocage', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.byType(BandeauBlocage), findsNothing);
    });

    testWidgets('« Voir l historique » et « Details de la seance » menent a '
        'l Historique de cet eleve et au detail de la derniere seance', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester);
      await _ouvrirAccueilParLaBarre(tester);

      expect(find.text(t.tuteur.accueil.derniereSeance), findsOneWidget);
      await _toucher(tester, find.text(t.tuteur.accueil.voirHistorique));
      expect(_lieu(routeur), '${Routes.tuteurSuivi}?eleve=$_a1');

      await _ouvrirAccueilParLaBarre(tester);
      await _toucher(tester, find.text(t.tuteur.accueil.detailsSeance));
      // Empile, l'eleve dans l'adresse.
      expect(_lieu(routeur), '${Routes.seancePour('s0')}?eleve=$_a1');
    });

    testWidgets('lot F1 : la carte des finances mene en un geste aux '
        'finances du profil choisi, qui disent « pas encore publie »', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester);
      await _ouvrirAccueilParLaBarre(tester);
      final Finder carte = find.byKey(AccueilFamillePage.financesKey);
      expect(carte, findsOneWidget);
      expect(
        find.text(
          t.tuteur.accueil.financesTitre(dePrenom: deDevant('Élève A1')),
        ),
        findsOneWidget,
      );
      await _toucher(tester, carte);
      expect(_lieu(routeur), Routes.ficheEleveSousPage(_a1, 'finances'));
      expect(
        find.text(t.ficheEleve.finances.indisponibleTitre),
        findsOneWidget,
      );
    });

    testWidgets('L9 : un compte sans l accord des visites y est conduit '
        'depuis l accueil, toute la carte menant a l accord', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        autres: <Override>[
          consentementsLotAProvider.overrideWithValue(
            FauxPortConsentements()..signeesRendues = <Acceptation>[],
          ),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.text(t.consentement.compte.invite), findsOneWidget);
      await _toucher(tester, find.text(t.consentement.compte.invite));
      expect(_lieu(routeur), Routes.tuteurCompteConsentements);
    });

    testWidgets('L9 : lecture des accords absente, aucune invite', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.text(t.consentement.compte.invite), findsNothing);
    });

    testWidgets('travail branche : trois actions au plus, « Voir tout » ouvre '
        'le travail de la classe', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(
        tester,
        travail: const _FauxTravail(<SlotAction>[
          SlotAction(id: 'a', libelle: 'Action fictive 1'),
          SlotAction(id: 'b', libelle: 'Action fictive 2'),
          SlotAction(id: 'c', libelle: 'Action fictive 3'),
          SlotAction(id: 'd', libelle: 'Action fictive 4'),
        ]),
      );
      await _ouvrirAccueilParLaBarre(tester);

      expect(find.text('Action fictive 3'), findsOneWidget);
      expect(find.text('Action fictive 4'), findsNothing);
      await _toucher(tester, find.text(t.tuteur.accueil.voirTout));
      expect(
        _lieu(routeur),
        '${Routes.classeSousPage('classe-a', 'travail')}?eleve=$_a1',
      );
    });
  });

  // Un seul bouton primaire au plus ; avec blocage, c'est « Connecter un
  // appareil » ; sans blocage, aucun, et la carte classe est le lien.
  group('DASH-TUT-CTA : un seul bouton dominant', () {
    Iterable<ActionPrincipale> principales(WidgetTester tester) => tester
        .widgetList<ActionPrincipale>(find.byType(ActionPrincipale))
        .where((ActionPrincipale a) => a.niveau == NiveauAction.principale);

    AppCard carte(WidgetTester tester) => tester.widget<AppCard>(
      find
          .descendant(
            of: find.byType(CarteClasseSeance),
            matching: find.byType(AppCard),
          )
          .first,
    );

    testWidgets('sans blocage : aucun bouton plein, un lien ouvre la classe', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(tester, seances: _salleFermee);
      await _ouvrirAccueilParLaBarre(tester);

      expect(find.byType(BandeauBlocage), findsNothing);
      expect(principales(tester), isEmpty);
      // La carte porte plusieurs liens : elle n'en est pas un elle-meme.
      expect(carte(tester).onPress, isNull);
      await _toucher(tester, find.byKey(CarteClasseSeance.voirClasseKey));
      expect(_lieu(routeur), Routes.classePour('classe-a', eleveId: _a1));
    });

    testWidgets('avec blocage : « Connecter un appareil » est le seul '
        'bouton primaire', (WidgetTester tester) async {
      await _monter(
        tester,
        appareils: <AppareilAppaire>[],
        seances: _salleFermee,
      );
      await _ouvrirAccueilParLaBarre(tester);

      final List<ActionPrincipale> seules = principales(tester).toList();
      expect(seules, hasLength(1));
      expect(seules.single.libelle, t.tuteur.accueil.connecterAppareil);
    });

    // DASH-TUT-CTA-b (defaut 1 de DASH-TUT-CTA-R) : D5 ne prevoit aucune
    // exception pour la tablette ni le bureau.
    for (final Size taille in const <Size>[Size(1440, 900), Size(900, 1000)]) {
      testWidgets('avec blocage, gabarit ${taille.width.toInt()} : « Connecter '
          'un appareil » est le seul bouton primaire', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          taille: taille,
          appareils: <AppareilAppaire>[],
          seances: _salleFermee,
        );
        expect(find.byType(BandeauBlocage), findsOneWidget);
        expect(find.byKey(BandeauBlocage.cleAlerte), findsOneWidget);
        final List<ActionPrincipale> seules = principales(tester).toList();
        expect(seules, hasLength(1));
        expect(seules.single.libelle, t.tuteur.accueil.connecterAppareil);
      });
    }

    testWidgets('bureau sans blocage : aucun bouton plein', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        taille: const Size(1440, 900),
        seances: _salleFermee,
      );
      expect(find.byType(BandeauBlocage), findsNothing);
      expect(principales(tester), isEmpty);
    });

    // D6 et R8 : salle ouverte, entrer est la tache immediate ; le bouton prend
    // la place du blocage, seul bouton plein, hors de la carte-lien, et mene a
    // la salle avec le billet de l'eleve.
    testWidgets('salle ouverte, sans appareil : « Rejoindre la salle avec » '
        'remplace le blocage et reste le seul bouton plein', (
      WidgetTester tester,
    ) async {
      await _monter(tester, appareils: <AppareilAppaire>[]);
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.byKey(AccueilFamillePage.rejoindreKey), findsOneWidget);
      expect(find.byType(BandeauBlocage), findsNothing);
      final List<ActionPrincipale> seules = principales(tester).toList();
      expect(seules, hasLength(1));
      // La seance des fixtures est dans l'avant-salle ; le bouton dit ce qu'il
      // fait.
      expect(
        seules.single.libelle,
        t.avantSalle.essayerAvec(prenom: 'Élève A1'),
      );
      expect(
        find.descendant(
          of: find.byType(CarteClasseSeance),
          matching: find.byType(ActionPrincipale),
        ),
        findsNothing,
      );
    });

    // Le parent presse entre en UN toucher, d'une main : l'heure locale se lit
    // une fois dans le bloc de la seance, puis le seul bouton plein, large au
    // telephone. Au telephone, ce bouton est epingle dans la moitie basse (sous
    // le pouce).
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(844, 390),
      Size(768, 1024),
      Size(1024, 768),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      testWidgets('SALLE-1C ${taille.width.toInt()}x${taille.height.toInt()} : '
          'l heure locale une fois, un seul bouton plein, une grande cible', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          appareils: <AppareilAppaire>[],
          taille: taille,
          depart: Routes.tuteurAccueil,
        );
        final Finder bouton = find.descendant(
          of: find.byKey(AccueilFamillePage.rejoindreKey),
          matching: find.byType(ActionPrincipale),
        );
        expect(bouton, findsOneWidget);
        // L'heure locale (18:10, Paris) se lit UNE fois dans le bloc seance.
        expect(
          find.descendant(
            of: find.byType(RendezVousFamille),
            matching: find.textContaining('18:10'),
          ),
          findsOneWidget,
        );
        // Un seul bouton plein a l'ecran.
        expect(
          tester
              .widgetList<ActionPrincipale>(find.byType(ActionPrincipale))
              .where(
                (ActionPrincipale a) => a.niveau == NiveauAction.principale,
              ),
          hasLength(1),
        );
        // Le bouton est a l'ecran tel quel, sans defiler, et se touche d'un
        // pouce : au moins 48 de haut, et la largeur de la carte au telephone.
        final Rect zone = tester.getRect(bouton);
        final Size ecran = tester.view.physicalSize;
        expect(zone.height, greaterThanOrEqualTo(48));
        expect(zone.top, greaterThanOrEqualTo(0));
        expect(
          zone.bottom,
          lessThanOrEqualTo(ecran.height),
          reason: 'le bouton est visible sans defiler',
        );
        if (taille.width < 600) {
          // Une grande cible, sur presque toute la largeur.
          expect(zone.width, greaterThan(taille.width * 0.6));
          // Le bouton est epingle dans la MOITIE BASSE de l'ecran, sous le
          // pouce, au-dessus de la barre basse (jamais dessous), et rien
          // d'autre ne change d'ordre.
          expect(
            zone.center.dy,
            greaterThan(ecran.height / 2),
            reason: 'le bouton est sous le pouce, dans la moitie basse',
          );
          final Rect barre = tester.getRect(find.byKey(NavShell.barreBasseKey));
          expect(
            zone.bottom,
            lessThanOrEqualTo(barre.top),
            reason: 'le bouton ne passe pas sous la barre basse',
          );
          // Le reste de l'Accueil garde son ordre : la carte de la classe,
          // « A preparer », puis la derniere seance.
          final double carte = tester
              .getTopLeft(find.byType(CarteClasseSeance))
              .dy;
          final double preparation = tester
              .getTopLeft(find.byType(ListePreparation))
              .dy;
          expect(carte, lessThan(preparation));
        }
      });
    }

    // Les captures du parent presse (donnees de demonstration des fixtures), en
    // clair et en sombre, a 390 et a 1280.
    group(
      'SALLE-1C : captures de l accueil du parent',
      skip: sautSansCapture,
      () {
        setUpAll(chargerPolicesDuDepot);
        setUp(masquerRubanDebug);
        for (final ThemeMode theme in <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          for (final Size taille in const <Size>[
            Size(390, 844),
            Size(1280, 800),
          ]) {
            final String nom =
                '${taille.width.toInt()}x${taille.height.toInt()}-parent-'
                '${theme == ThemeMode.light ? 'clair' : 'sombre'}-e06-accueil';
            testWidgets(nom, (WidgetTester tester) async {
              await _monter(
                tester,
                appareils: <AppareilAppaire>[],
                taille: taille,
                theme: theme,
                depart: Routes.tuteurAccueil,
              );
              await capturerVue(tester, nom);
            });
          }
        }
      },
    );

    testWidgets('avant la porte : « La salle ouvre a » dans la carte, aucun '
        'bouton pour entrer', (WidgetTester tester) async {
      await _monter(tester, seances: _salleFermee);
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.byKey(CarteClasseSeance.salleOuvreKey), findsOneWidget);
      expect(find.byKey(AccueilFamillePage.rejoindreKey), findsNothing);
    });

    // Pilote, 24/12/2026 : « on ne retire pas une habitude sans ordre ».
    testWidgets('un appui sur la carte, hors de ses boutons, ouvre la classe', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        depart: Routes.tuteurAccueil,
      );
      final Finder carte = find.byKey(CarteClasseSeance.appuiCarteKey);
      await tester.ensureVisible(carte);
      await tester.pumpAndSettle();
      // La marge de la carte : aucun bouton, aucun texte.
      await tester.tapAt(tester.getTopLeft(carte) + const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(_lieu(routeur), Routes.classePour('classe-a', eleveId: _a1));
    });

    // Defaut 2 : la carte mene a un endroit, elle s'annonce comme lien.
    testWidgets('la carte classe est annoncee comme lien, pas comme bouton', (
      WidgetTester tester,
    ) async {
      await _monter(tester, depart: Routes.tuteurAccueil);
      expect(
        tester.getSemantics(
          find.bySemanticsLabel(RegExp(t.tuteur.accueil.voirLaClasse)),
        ),
        isSemantics(isLink: true, isButton: false),
      );
    });

    // Defaut 3 : jamais un bouton dans un bouton, jamais un lien vers rien.
    testWidgets('classe illisible : « Reessayer » dans la carte, la carte '
        'n est pas un lien', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        portClasses: const _ClassesEnEchec(),
      );
      expect(find.text(t.tuteur.accueil.classeIllisible), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CarteClasseSeance),
          matching: find.text(t.commun.reessayer),
        ),
        findsOneWidget,
      );
      expect(carte(tester).onPress, isNull);
      expect(
        find.byKey(const ValueKey<String>('carte-classe-indice-lien')),
        findsNothing,
      );
    });

    testWidgets('seance illisible, classe connue : « Reessayer » dans la '
        'carte, la carte n est pas un lien', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        erreurSeances: StateError('reseau fictif'),
      );
      expect(find.textContaining('Classe fictive A'), findsOneWidget);
      expect(find.text(t.tuteur.accueil.seanceIllisible), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CarteClasseSeance),
          matching: find.text(t.commun.reessayer),
        ),
        findsOneWidget,
      );
      expect(carte(tester).onPress, isNull);
      expect(find.byKey(CarteClasseSeance.voirClasseKey), findsOneWidget);
      // « Reessayer » est dans la carte : elle ne s'ouvre pas d'un appui.
      expect(find.byKey(CarteClasseSeance.appuiCarteKey), findsNothing);
    });

    testWidgets('une relecture en panne garde la seance, un refus la '
        'remplace', (WidgetTester tester) async {
      await _monter(tester, depart: Routes.tuteurAccueil, avis: true);
      final FauxSeancesFamille faux = ProviderScope.containerOf(
        tester.element(find.byType(AccueilFamillePage)),
      ).read(portSeancesFamilleProvider) as FauxSeancesFamille;
      await panneGardeRefusRemplace(
        tester,
        page: find.byType(AccueilFamillePage),
        contenu: find.text(t.avantSalle.phaseCourt),
        erreur: find.text(t.tuteur.accueil.seanceIllisible),
        casser: (Object? e) => faux.erreurAJeter = e,
        relire: (ProviderContainer c) => c.invalidate(prochaineSeanceProvider),
      );
    });

    testWidgets('sous chaque prenom : une panne garde l etat et « Rejoindre », '
        'un refus le dit', (WidgetTester tester) async {
      await _monter(tester, depart: Routes.tuteurAccueil);
      final ProviderContainer c = ProviderScope.containerOf(
        tester.element(find.byType(AccueilFamillePage)),
      );
      final FauxSeancesFamille faux =
          c.read(portSeancesFamilleProvider) as FauxSeancesFamille;
      final Finder illisible = find.text(t.tuteur.accueil.etatCourt.illisible);
      faux.erreurAJeter = TimeoutException('reseau');
      c.invalidate(prochaineSeanceProvider);
      await stabiliser(tester);
      expect(illisible, findsNothing);
      final Finder rejoindre = find.byKey(AccueilFamillePage.rejoindreKey);
      expect(rejoindre, findsOneWidget);
      faux.erreurAJeter = refusServeur;
      c.invalidate(prochaineSeanceProvider);
      await stabiliser(tester);
      expect(illisible, findsWidgets);
      expect(rejoindre, findsNothing);
    });

    testWidgets('classe inconnue : la carte n est pas un lien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        classes: const <ClasseFoyer>[],
      );
      expect(find.byType(CarteClasseSeance), findsOneWidget);
      expect(carte(tester).onPress, isNull);
      expect(
        find.byKey(const ValueKey<String>('carte-classe-indice-lien')),
        findsNothing,
      );
    });

    // Defaut 4 : sur bureau, l'indice « Voir la classe » ferme la carte.
    testWidgets('bureau : « Voir la classe » ferme la carte ; le conseil '
        'd appareil ne se dit que la veille ou avant', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        taille: const Size(1440, 900),
      );
      expect(find.byType(ConseilAppareil), findsNothing);
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        taille: const Size(1440, 900),
        seances: <SeanceFamille>[_prochaine(avant: const Duration(days: 3))],
      );
      final Rect lien = tester.getRect(
        find.byKey(CarteClasseSeance.voirClasseKey),
      );
      final Rect conseil = tester.getRect(find.byType(ConseilAppareil));
      expect(lien.top, greaterThanOrEqualTo(conseil.bottom));
    });
  });

  group('Accueil : etats', () {
    testWidgets('travail non branche : une phrase honnete, jamais « Rien a '
        'preparer »', (WidgetTester tester) async {
      await _monter(tester, depart: Routes.tuteurAccueil);
      expect(find.text(t.tuteur.accueil.travailIndisponible), findsOneWidget);
      expect(find.text(t.tuteur.accueil.rienAPreparer), findsNothing);
    });

    for (final bool present in <bool>[true, false]) {
      testWidgets('l enseignant en classe : $present ; la carte et le '
          'selecteur disent la meme chose', (WidgetTester tester) async {
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          seances: <SeanceFamille>[
            _prochaine(avant: const Duration(minutes: -10)),
          ],
          autres: <Override>[
            portSalleAttenteProvider.overrideWithValue(
              FaussePresenceEnseignant(present: present),
            ),
          ],
        );
        final p = t.classe.enseignantEnClasse;
        expect(find.text(present ? p.present : p.pasEncore), findsOneWidget);
        expect(
          find.text(present ? t.tc.groupe.temps.enDirect : t.etat.cestLHeure),
          findsOneWidget,
        );
        // La carte : « Séance en direct » seulement s'il est la, sinon « C'est
        // l'heure du cours ».
        final e = t.classe.entree;
        expect(
          find.text(present ? e.enDirect : e.heureDuCours),
          findsOneWidget,
        );
        expect(find.text(present ? e.heureDuCours : e.enDirect), findsNothing);
      });
    }

    // Le port des seances de l'application, sans double : l'heure du serveur
    // arrive jusqu'a la carte.
    for (final bool present in <bool>[true, false]) {
      testWidgets('pendant le cours, port de l application, enseignant en '
          'classe : $present ; l heure seule en grand et ce qui se passe', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          planning: FauxServicePlanning()..seancesRendues = <Seance>[_enCours],
          horloges: const _HorlogeDuCours(),
          autres: <Override>[
            portSalleAttenteProvider.overrideWithValue(
              FaussePresenceEnseignant(present: present),
            ),
          ],
        );
        if (dossierCapture != null) {
          // Les vraies polices, chargees pour la seule image.
          masquerRubanDebug();
          await tester.runAsync(chargerPolicesDuDepot);
          await tester.pumpAndSettle();
          await capturerVue(
            tester,
            '390-pendant-le-cours-${present ? 'enseignant-la' : 'sans'}',
          );
        }
        expect(
          tester.widget<Text>(find.byKey(EnTeteRendezVous.heureKey)).data,
          contains('17:50'),
        );
        expect(
          tester.widget<Text>(find.byKey(EnTeteRendezVous.heureKey)).data,
          isNot(contains('21')),
        );
        final e = t.classe.entree;
        expect(
          find.text(present ? e.enDirect : e.heureDuCours),
          findsOneWidget,
        );
      });
    }

    testWidgets('sans horloge serveur : aucune salle ouverte ni compte a '
        'rebours, l heure est dite « de cet appareil »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        horlogeAbsente: true,
        seances: <SeanceFamille>[_prochaine(avecHorloge: false)],
      );
      expect(find.text(LibellesGroupe.salleOuverteCourt), findsNothing);
      // Ouverture non verifiee : avant l'heure, quand le bouton parait ; a
      // l'heure, quoi faire ; apres la fin, que l'heure est passee. L'horloge de
      // l'appareil choisit.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Text &&
              (w.data == t.tuteur.accueil.horaireIncertainAvant(n: 20) ||
                  w.data == t.tuteur.accueil.horaireIncertainPendant ||
                  w.data == t.tuteur.accueil.horaireIncertainApres),
        ),
        findsOneWidget,
      );
      expect(find.text(t.tuteur.accueil.horaireIncertain), findsNothing);
      expect(find.text(t.tuteur.accueil.heureAppareil), findsOneWidget);
      expect(find.text(t.tuteur.accueil.etatCourt.prevue), findsOneWidget);
    });

    testWidgets(
      'seance prolongee sans l enseignant : « Temps prévu écoulé », sans nombre',
      (WidgetTester tester) async {
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          seances: <SeanceFamille>[
            _prochaine(
              statut: StatutSeance.enCours,
              avant: const Duration(minutes: -50),
            ),
          ],
        );
        // Sans l'enseignant, rien ne dit « en direct » apres l'heure de fin :
        // le selecteur, la pastille et la ligne de la carte le disent pareil.
        expect(find.text(LibellesGroupe.prolongee), findsNothing);
        expect(find.text(t.tc.groupe.temps.enDirect), findsNothing);
        expect(find.text(t.classe.entree.tempsEcoule), findsNWidgets(3));
        // Le point du selecteur aussi : plus de vert.
        expect(
          tester
              .widget<SelecteurProfils>(find.byType(SelecteurProfils))
              .profils
              .first
              .point,
          PointStatut.neutre,
        );
        expect(find.textContaining('-'), findsNothing);
      },
    );

    testWidgets('seance annulee : pastille « Annulee », jamais de compte a '
        'rebours', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        seances: <SeanceFamille>[_prochaine(statut: StatutSeance.annulee)],
      );
      final StatusPill pastille = tester.widget<StatusPill>(
        find.widgetWithText(StatusPill, t.tuteur.accueil.pastilleAnnulee),
      );
      expect(pastille.ton, TonEtat.alerte);
      expect(find.text(LibellesGroupe.dansMinutes(10)), findsNothing);
    });

    testWidgets('classes indisponibles (production) : la seance reste, sans '
        'CTA qui ne pourrait mener nulle part', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        portClasses: const ClassesFoyerIndisponible(),
      );
      expect(find.text(t.tuteur.accueil.classeIndisponible), findsOneWidget);
      expect(find.text(t.tuteur.accueil.voirLaClasse), findsNothing);
      expect(find.text(t.cartesEleve.dansMinutes(n: 10)), findsOneWidget);
    });

    testWidgets('foyer vide : invitation a ajouter un profil eleve', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        foyer: FoyersFictifs.foyerVide,
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.text(t.tuteur.accueil.foyerVideTitre), findsOneWidget);
      await _toucher(tester, find.text(t.tuteur.accueil.ajouterProfil));
      expect(_lieu(routeur), Routes.tuteurAjouterEnfant);
    });

    testWidgets('bureau 1440 : deux colonnes, carte classe a gauche et carte '
        'groupee a droite', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        taille: const Size(1440, 900),
      );
      final Offset classe = tester.getTopLeft(find.byType(CarteClasseSeance));
      final Offset avant = tester.getTopLeft(
        find.text(t.tuteur.accueil.avantProchainCours),
      );
      expect(avant.dx, greaterThan(classe.dx + 400));
      // La pile « A faire » ouvre la colonne de droite ; « Avant le prochain
      // cours » est dessous, dans la meme bande que la carte.
      expect((avant.dy - classe.dy).abs(), lessThan(450));
      expect(find.byType(RendezVousFamille), findsOneWidget);
      expect(find.byType(NavShell), findsOneWidget);
    });
  });

  group('Le rendez-vous (cartes, 24/12/2026)', () {
    setUpAll(chargerPolicesDuDepot);

    testWidgets('le rendez-vous de l enfant : la derniere fois, la page ou '
        'l on reprend, son chemin ; « Ouvrir la page » ouvre le Coran', (
      WidgetTester tester,
    ) async {
      List<Override> lues(ReponsePoint reponse) => <Override>[
        // Le bouton suit l'adresse du lecteur, quelle qu'elle soit : une page
        // deja ouverte au parent tient ici sa place.
        cheminLectureCoranProvider.overrideWithValue(
          Routes.tuteurNotifications,
        ),
        maProgressionProvider(_a1).overrideWith(
          (Ref _) async => progressionFactice(validees: 5, page: 603),
        ),
        historiqueSeancesProvider(_a1).overrideWith(
          (Ref _) async => HistoriqueSeances.depuisLecture(<String, Object?>{
            'seances': <Object?>[
              <String, Object?>{
                'session_id': 's-passee',
                'debut': '2026-10-05T16:10:00Z',
                'presence': 'presente',
                'reponse': reponse.code,
              },
            ],
          }),
        ),
      ];
      final c = t.cartesEleve;
      for (final (String nom, Size taille, ReponsePoint reponse)
          in <(String, Size, ReponsePoint)>[
            ('390', const Size(390, 1500), ReponsePoint.aSuivi),
            ('1440', const Size(1440, 1000), ReponsePoint.aRenforcer),
          ]) {
        final GoRouter routeur = await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          taille: taille,
          autres: lues(reponse),
        );
        expect(tester.takeException(), isNull);
        expect(
          find.text(
            reponse == ReponsePoint.aSuivi
                ? c.aSuivi(prenom: isolerSens('Élève A1'))
                : c.revoirVu,
          ),
          findsOneWidget,
        );
        expect(find.text(c.page(page: 603)), findsOneWidget);
        expect(find.byKey(CarteChemin.cleCarte), findsOneWidget);
        // Ce que la carte dit deja n'a plus sa carte a part.
        expect(find.text(t.tuteur.accueil.derniereSeance), findsNothing);
        if (dossierCapture != null) await capturerVue(tester, 'parent-$nom');
        await _toucher(tester, find.text(c.ouvrirPage));
        expect(_lieu(routeur), Routes.tuteurNotifications);
        // Empile : le retour rend l'accueil.
        expect(routeur.canPop(), isTrue);
        // L'appui sur un bouton ne passe pas a la carte : derriere cette page,
        // l'accueil, jamais la classe.
        routeur.pop();
        await tester.pumpAndSettle();
        expect(_lieu(routeur), Routes.tuteurAccueil);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('Le rendez-vous : jour et heure de la meme source', () {
    // Foyer a Paris, telephone ailleurs : 22:00 UTC, c'est minuit a Paris, le
    // lendemain. L'appareil de l'essai est a une autre heure que Paris.
    final DateTime debut = DateTime.utc(2026, 9, 21, 22);
    SeanceFamille minuit() => seanceFictive(
      eleveId: _a1,
      debutUtc: debut,
      heureFoyer: heureRendue(
        'Europe/Paris',
        'Paris',
        '00:00',
        date: 'Mardi 22 septembre',
      ),
    );
    final String ville = t.tuteur.accueil.heureDe(deVille: deDevant('Paris'));

    testWidgets('foyer a Paris, telephone ailleurs : le jour de Paris, et la '
        'ville', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        maintenant: debut.subtract(const Duration(hours: 5)),
        seances: <SeanceFamille>[minuit()],
      );
      expect(
        find.text(
          LibellesGroupe.insecable(t.cartesEleve.demainA(heure: '00:00')),
        ),
        // Sur la carte et sous le prenom : la meme heure, la meme ville.
        findsNWidgets(2),
      );
      expect(find.textContaining(ville), findsOneWidget);
    });

    testWidgets('juste apres minuit : l heure du jour, jamais « demain »', (
      WidgetTester tester,
    ) async {
      // 00:10 a Paris ; le cours est a 00:30, le meme jour la-bas.
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        maintenant: debut.add(const Duration(minutes: 10)),
        seances: <SeanceFamille>[
          seanceFictive(
            eleveId: _a1,
            debutUtc: debut.add(const Duration(minutes: 30)),
            heureFoyer: heureRendue(
              'Europe/Paris',
              'Paris',
              '00:30',
              date: 'Mardi 22 septembre',
            ),
          ),
        ],
      );
      expect(find.text('00:30'), findsOneWidget);
      expect(find.text(t.cartesEleve.dansMinutes(n: 20)), findsOneWidget);
      expect(
        find.textContaining(RegExp('demain', caseSensitive: false)),
        findsNothing,
      );
    });

    testWidgets('la classe a une autre heure : les deux se lisent', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        maintenant: debut.subtract(const Duration(hours: 5)),
        seances: <SeanceFamille>[
          seanceFictive(
            eleveId: _a1,
            debutUtc: debut,
            heureFoyer: heureRendue(
              'Europe/Paris',
              'Paris',
              '00:00',
              date: 'Mardi 22 septembre',
            ),
            heureGroupe: heureRendue('Africa/Abidjan', 'Abidjan', '22:00'),
          ),
        ],
      );
      expect(find.textContaining(ville), findsOneWidget);
      expect(
        find.text(
          t.tuteur.accueil.heureClasse(heure: '22:00', ville: 'Abidjan'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('le cours commence a minuit : dans combien de minutes', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        maintenant: debut.subtract(const Duration(minutes: 20)),
        seances: <SeanceFamille>[minuit()],
      );
      expect(find.text(t.cartesEleve.dansMinutes(n: 20)), findsOneWidget);
    });
  });

  // La carte de l'accueil ne dit plus le rang, le public ni la duree : ils se
  // lisent sur la page de la classe (essais et captures P6, 24/12/2026).
  testWidgets('la page de la classe dit le rang, le public et la duree de la '
      'seance', (WidgetTester tester) async {
    final DateTime debut = instantServeurFige.add(const Duration(days: 2));
    await _monter(
      tester,
      depart: Routes.classePour('classe-a', eleveId: _a1),
      taille: const Size(390, 3000),
      seances: <SeanceFamille>[
        SeanceFamille(
          seanceId: 's14',
          eleveId: _a1,
          debutUtc: debut,
          finPrevueUtc: debut.add(const Duration(minutes: 45)),
          enseignant: const EnseignantSeance(prenom: 'Enseignant X'),
          heureFoyer: heureRendue('Europe/Paris', 'Paris', '18:00'),
          numero: 14,
        ),
      ],
    );
    expect(find.byKey(ClesSeance.numero), findsOneWidget);
    expect(find.byKey(ClesSeance.public), findsWidgets);
    expect(find.text(LibellesGroupe.dureeLibelle), findsOneWidget);
    expect(
      find.text(LibellesGroupe.dureeSeule(const Duration(minutes: 45))),
      findsOneWidget,
    );
  });

  group('Le rendez-vous : les liens que la carte remplace', () {
    final HistoriqueSeances? passee = HistoriqueSeances.depuisLecture(
      <String, Object?>{
        'seances': <Object?>[
          <String, Object?>{
            'session_id': 's-passee',
            'debut': '2026-09-19T16:00:00Z',
            'presence': 'presente',
            'reponse': ReponsePoint.aSuivi.code,
          },
        ],
      },
    );
    Future<GoRouter> monter(WidgetTester tester) => _monter(
      tester,
      depart: Routes.tuteurAccueil,
      travail: const _FauxTravail(<SlotAction>[
        SlotAction(
          id: 't1',
          libelle: 'Al-Maun, versets 1 à 7',
          intention: IntentionPedagogique.aRevoir,
        ),
      ]),
      autres: <Override>[
        historiqueSeancesProvider(_a1).overrideWith((Ref _) async => passee),
      ],
    );

    testWidgets('« Voir l historique » reste a portee', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monter(tester);
      await _toucher(tester, find.text(t.tuteur.accueil.voirHistorique));
      expect(_lieu(routeur), startsWith(Routes.tuteurSuivi));
      expect(_lieu(routeur), contains(_a1));
    });

    testWidgets('« Reprendre » ne se dit qu une fois : la page de « On '
        'reprend », jamais un second endroit', (WidgetTester tester) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        travail: const _FauxTravail(<SlotAction>[
          SlotAction(
            id: 'tc.parcours.reprendre',
            libelle: 'Reprendre le cours à la page 590',
          ),
          SlotAction(
            id: 't1',
            libelle: 'Al-Maun, versets 1 à 7',
            intention: IntentionPedagogique.aRevoir,
          ),
        ]),
        autres: <Override>[
          maProgressionProvider(_a1)
              .overrideWith((Ref _) async => progressionFactice(validees: 5)),
        ],
      );
      expect(find.text(t.cartesEleve.page(page: 602)), findsOneWidget);
      expect(find.textContaining('590'), findsNothing);
      // Il ne reste rien d'autre : la section disparait.
      expect(find.byType(ListePreparation), findsNothing);
      expect(find.text(t.cartesEleve.reviser), findsOneWidget);
    });

    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      testWidgets('sous « Page 1 », la sourate porte le nom de l application, '
          'jamais celui du serveur (${langue.languageCode})', (
        WidgetTester tester,
      ) async {
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          autres: <Override>[
            maProgressionProvider(_a1).overrideWith(
              (Ref _) async => progressionFactice(
                validees: 0,
                rang: 0,
                page: 1,
                nomsBruts: true,
              ),
            ),
          ],
        );
        // En arabe, la carte isole ces deux mots du sens de l'ecran.
        expect(
          find.textContaining(t.cartesEleve.page(page: 1)),
          findsOneWidget,
        );
        expect(find.textContaining(nomDeSourate(1)), findsOneWidget);
        expect(find.textContaining('Al-Faatiha'), findsNothing);
      });
    }

    testWidgets('« Reviser » ouvre le travail donne', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monter(tester);
      await _toucher(tester, find.text(t.cartesEleve.reviser));
      expect(
        _lieu(routeur),
        startsWith(Routes.classeSousPage('classe-a', 'travail')),
      );
    });
  });

  group('BENTO-2b/2c : la carte classe ne coupe aucun mot', () {
    // Les mesures de texte n'ont de sens qu'avec les vraies polices.
    setUpAll(chargerPolicesDuDepot);

    for (final (double, double) cas in const <(double, double)>[
      (320, 1),
      (320, 2),
      (390, 2),
      (600, 2),
      (620, 2),
      (768, 1),
      (768, 2),
      (864, 1),
      (900, 1),
      (1024, 1),
      (1200, 1),
      (1280, 1),
      (1440, 1),
      (1440, 2),
    ]) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('${cas.$1.toInt()} px, texte x${cas.$2.toInt()}, '
            '${sens.name}', (WidgetTester tester) async {
          await _monter(
            tester,
            depart: Routes.tuteurAccueil,
            taille: Size(cas.$1, 3000),
            echelle: cas.$2,
            direction: sens,
          );
          expect(tester.takeException(), isNull);
          // La grille est la, et l'heure en grand qu'elle doit proteger
          // aussi.
          final Finder grille = find.byKey(AccueilFamillePage.corpsKey);
          expect(grille, findsOneWidget);
          expect(
            find.descendant(
              of: grille,
              matching: find.byKey(EnTeteRendezVous.heureKey),
            ),
            findsOneWidget,
          );
          // La carte, « Avant le prochain cours » et « Derniere seance » ;
          // le selecteur de profils (qui defile) et la coquille sont hors
          // de cette mesure.
          verifierAucunMotCoupe(tester, grille);
        });
      }
    }

    /// Vrai si la carte classe partage sa bande (L2 : trois cinquiemes du
    /// corps, la pile « A faire » a sa droite) ; sinon, pleine largeur.
    bool coteACote(WidgetTester tester) =>
        tester.getSize(find.byType(CarteClasseSeance)).width <
        tester.getSize(find.byKey(AccueilFamillePage.corpsKey)).width * 0.75;

    // L2 (maquettes famille) : la carte partage sa bande des que la colonne de
    // droite (deux cinquiemes du corps) offre 300 px x echelle. Avec le rail
    // (80) et les gouttieres (2 x 24), le corps fait 756 px a 884 px d'ecran
    // et 772 px a 900 : bascule entre 884 et 900 ; a 1024 px la carte est deja
    // cote a cote ; a texte double, il faut un corps de 1516 px, donc 1440
    // reste en pleine largeur.
    for (final (double, double, bool) cas in const <(double, double, bool)>[
      (768, 1, false),
      (864, 1, false),
      (884, 1, false),
      (900, 1, true),
      (1024, 1, true),
      (1440, 1, true),
      (1440, 2, false),
    ]) {
      testWidgets('${cas.$1.toInt()} px, texte x${cas.$2.toInt()} : '
          '${cas.$3 ? 'cote a cote' : 'pleine largeur'}', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          taille: Size(cas.$1, 3000),
          echelle: cas.$2,
        );
        expect(find.byType(CarteClasseSeance), findsOneWidget);
        expect(coteACote(tester), cas.$3);
        if (!cas.$3) {
          expect(
            tester.getSize(find.byType(CarteClasseSeance)).width,
            moreOrLessEquals(
              tester.getSize(find.byKey(AccueilFamillePage.corpsKey)).width,
            ),
          );
        }
      });
    }
  });

  group('DUREE-INSECABLE-1 : 320 px, texte x2', () {
    setUpAll(chargerPolicesDuDepot);

    for (final TextDirection sens in TextDirection.values) {
      testWidgets('${sens.name} : « Cours dans 3 h 28 » et « Dans 3 h 28 » '
          'sur une ligne, « Aucune séance » entier a l ecran', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          taille: const Size(320, 3000),
          echelle: 2,
          direction: sens,
          seances: <SeanceFamille>[
            _prochaine(
              avant: const Duration(hours: 3, minutes: 27, seconds: 30),
            ),
          ],
        );
        expect(tester.takeException(), isNull);
        // Les durees de tout l'ecran : bloc de seance (« Cours dans 3 h 28 »,
        // « 45 min ») et selecteur (« Dans 3 h 28 »).
        final ({List<String> mesurees, List<String> coupees}) r = mesurerDurees(
          tester,
          find.byType(AccueilFamillePage),
        );
        expect(
          r.mesurees.where(
            (String m) => RegExp(r': 3[ \u00A0]h[ \u00A0]28$').hasMatch(m),
          ),
          hasLength(greaterThanOrEqualTo(2)),
        );
        expect(r.coupees, isEmpty, reason: 'Une duree scindee');
        // Le selecteur : aucun mot coupe, et l'etat « Aucune séance » de
        // l'eleve A2 (sans seance) tient entier dans l'ecran, sans etre rogne
        // au bord de la rangee.
        final Finder selecteur = find.byType(SelecteurProfils);
        verifierAucunMotCoupe(tester, selecteur);
        final Finder aucune = find.descendant(
          of: selecteur,
          matching: find.text(t.tuteur.accueil.etatCourt.aucune),
        );
        expect(aucune, findsOneWidget);
        final Rect zone = tester.getRect(aucune);
        expect(zone.left, greaterThanOrEqualTo(0));
        expect(zone.right, lessThanOrEqualTo(320));
      });
    }
  });

  group('DUREE-INSECABLE-1 : la place ne manque pas, l etat reste sur une '
      'ligne', () {
    setUpAll(chargerPolicesDuDepot);

    /// Le nombre de lignes du paragraphe [texte] dans le selecteur.
    int lignes(WidgetTester tester, String texte) {
      final Finder f = find.descendant(
        of: find.byType(SelecteurProfils),
        matching: find.text(texte),
      );
      expect(f, findsOneWidget, reason: '« $texte » absent du selecteur');
      // Sous la selection racine, `Text` pose un `MouseRegion` : le paragraphe
      // est le `RichText` en dessous.
      final RenderParagraph p = tester.renderObject<RenderParagraph>(
        find.descendant(of: f, matching: find.byType(RichText)),
      );
      return <double>{
        for (final TextBox b in p.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: texte.length),
        ))
          b.bottom.roundToDouble(),
      }.length;
    }

    for (final Size taille in const <Size>[Size(390, 844), Size(1440, 1000)]) {
      for (final TextDirection sens in TextDirection.values) {
        testWidgets('${taille.width.toInt()} px texte x1, ${sens.name} : '
            '« Dans 3 h 28 » et « Aucune séance » sur une ligne', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            depart: Routes.tuteurAccueil,
            taille: taille,
            direction: sens,
            seances: <SeanceFamille>[
              _prochaine(
                avant: const Duration(hours: 3, minutes: 27, seconds: 30),
              ),
            ],
          );
          expect(tester.takeException(), isNull);
          expect(
            lignes(
              tester,
              LibellesGroupe.insecable(
                t.tuteur.accueil.etatCourt.dansHeures(heures: 3, minutes: '28'),
              ),
            ),
            1,
          );
          expect(lignes(tester, t.tuteur.accueil.etatCourt.aucune), 1);
        });
      }
    }
  });

  group('En arabe, les jours du selecteur s ecrivent en toutes lettres', () {
    setUpAll(chargerPolicesDuDepot);

    for (final double echelle in const <double>[1, 2]) {
      for (final (int jours, String mot) in const <(int, String)>[
        (1, 'غدًا'),
        (2, 'يومين'),
        (3, 'أيام'),
        (11, 'يومًا'),
      ]) {
        testWidgets('320 px, texte x$echelle, $jours : aucun mot coupe', (
          WidgetTester tester,
        ) async {
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
          await _monter(
            tester,
            depart: Routes.tuteurAccueil,
            taille: const Size(320, 3000),
            echelle: echelle,
            direction: TextDirection.rtl,
            seances: <SeanceFamille>[
              _prochaine(avant: Duration(days: jours, hours: 2)),
            ],
          );
          expect(tester.takeException(), isNull);
          final Finder selecteur = find.byType(SelecteurProfils);
          final Finder etat = find.descendant(
            of: selecteur,
            matching: find.textContaining(mot),
          );
          expect(etat, findsOneWidget);
          final Rect zone = tester.getRect(etat);
          expect(zone.left, greaterThanOrEqualTo(0));
          expect(zone.right, lessThanOrEqualTo(320));
          verifierAucunMotCoupe(tester, selecteur);
          if (dossierCapture != null) {
            await capturerVue(
              tester,
              'jours-ar-320-x${echelle.toInt()}-$jours',
            );
          }
        });
      }
    }
  });

  group('Accueil : lectures en echec ou en cours', () {
    testWidgets('profils illisibles : etat d echec avec Reessayer', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        autres: <Override>[
          elevesDuFoyerProvider.overrideWith(
            (Ref _) => Future<List<EleveDuFoyer>>.error(StateError('reseau')),
          ),
        ],
      );
      final EtatSysteme etat = tester.widget<EtatSysteme>(
        find.byType(EtatSysteme),
      );
      expect(etat.nature, NatureEtat.echecServeur);
      expect(find.text(t.commun.etats.actions.reessayer), findsOneWidget);
    });

    testWidgets('premiere lecture : squelette', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          const AccueilFamillePage(),
          surcharges: <Override>[
            elevesDuFoyerProvider.overrideWith(
              (Ref _) => Future<List<EleveDuFoyer>>.delayed(
                const Duration(seconds: 1),
                () => const <EleveDuFoyer>[],
              ),
            ),
            portSeancesFamilleProvider.overrideWithValue(FauxSeancesFamille()),
            serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(Skeleton), findsWidgets);
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('Accueil : fonctions pures', () {
    test('un meme calcul pour le selecteur et la carte', () {
      final AffichageSeance salle = AffichageSeance.depuis(
        _prochaine(),
        maintenantServeurUtc: instantServeurFige,
      );
      // A T-10, seul l'essai est ouvert.
      expect(salle.etat, EtatSeanceFamille.salleOuverte);
      expect(salle.etatCourt, t.avantSalle.phaseCourt);
      expect(salle.point, PointStatut.neutre);
      expect(salle.ligneEtat, LibellesGroupe.dansMinutes(10));
      final AffichageSeance ouverte = AffichageSeance.depuis(
        _prochaine(avant: const Duration(minutes: 4)),
        maintenantServeurUtc: instantServeurFige,
      );
      expect(ouverte.etatCourt, t.tuteur.accueil.etatCourt.salleOuverte);
      expect(ouverte.point, PointStatut.succes);
      expect(
        salle.fuseau,
        t.tuteur.accueil.heureDe(deVille: deDevant('Paris')),
      );

      final AffichageSeance loin = AffichageSeance.depuis(
        _prochaine(avant: const Duration(hours: 3, minutes: 28)),
        maintenantServeurUtc: instantServeurFige,
      );
      expect(loin.etat, EtatSeanceFamille.aVenir);
      expect(loin.ligneEtat, LibellesGroupe.dansHeures(heures: 3, minutes: 28));
      expect(
        loin.etatCourt,
        LibellesGroupe.insecable(
          t.tuteur.accueil.etatCourt.dansHeures(heures: 3, minutes: '28'),
        ),
      );
      expect(loin.point, PointStatut.attention);
    });

    test(
      'aucun appareil pret : seulement sans appareil actif de CET eleve',
      () {
        expect(aucunAppareilPret(const <AppareilAppaire>[], _a1), isTrue);
        expect(
          aucunAppareilPret(<AppareilAppaire>[_appareilA1()], _a1),
          isFalse,
        );
        expect(
          aucunAppareilPret(<AppareilAppaire>[_appareilA1()], _a2),
          isTrue,
        );
        final AppareilAppaire revoque = AppareilAppaire(
          id: 'app-2',
          profilId: _a1,
          prenom: 'Élève A1',
          plateforme: 'Web',
          appaireA: DateTime.utc(2026, 9, 1),
          revoqueA: DateTime.utc(2026, 9, 2),
        );
        expect(aucunAppareilPret(<AppareilAppaire>[revoque], _a1), isTrue);
      },
    );

    test('classes du foyer : seules les appartenances ouvertes de l eleve', () {
      Map<String, dynamic> ligne(String id, String libelle) =>
          <String, dynamic>{
            'groupe_id': id,
            'libelle': libelle,
            'seuil_max': 6,
            'nb_membres': 3,
            'teacher_id': 't1',
            'teacher_prenom': 'Enseignant X',
            'teacher_titre': 'sayyida',
            'type_public': 'enfant',
          };
      final List<ClasseFoyer> classes = classesDepuisLignes(
        eleveId: _a1,
        appartenances: <Map<String, dynamic>>[
          <String, dynamic>{'groupe_id': 'g2'},
        ],
        groupes: <Map<String, dynamic>>[
          ligne('g1', 'Classe fictive 1'),
          ligne('g2', 'Classe fictive 2'),
        ],
      );
      expect(classes, hasLength(1));
      expect(classes.single.eleveId, _a1);
      expect(classes.single.classe.libelle, 'Classe fictive 2');
    });
  });

  group('Derniere seance : presence par la table unique', () {
    // Ce que `presence_seance_v` rend une fois l'eleve sorti.
    for (final (String cas, String etat, int? retard, String phrase)
        in <(String, String, int?, String)>[
          ('« Quitter » touche', 'sortie', null, 'Présence'),
          ('salle fermee sur lui', 'deconnectee', null, 'Présence'),
          ('arrive a 6 minutes', 'sortie', 6, 'Retard 6 min'),
        ]) {
      testWidgets('$cas : « $phrase », jamais l etat du lien', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          hote(
            LigneDerniereSeance(
              derniere: AsyncValue<SeanceFamille?>.data(_passee()),
              presence: AsyncValue<PresenceParticipant?>.data(
                PresenceParticipant.depuisJson(<String, Object?>{
                  'session_id': 's1',
                  'profile_id': _a1,
                  'role': 'student',
                  'prenom': 'Élève A1',
                  'identifiant_immuable': 'STUD-FA-000001',
                  'etat': etat,
                  'consolide': false,
                  'minutes_connectees': 52,
                  'minutes_prevues': 60,
                  'presence_temps': 'presente',
                  'retard_minutes': retard,
                }),
              ),
              maintenantServeurUtc: instantServeurFige,
              onVoirHistorique: () {},
              onDetails: (String _) {},
              onReessayer: () {},
            ),
          ),
        );
        await tester.pump();
        expect(
          find.byWidgetPredicate(
            (Widget w) =>
                w is Text && w.data?.replaceAll('\u00a0', ' ') == phrase,
          ),
          findsOneWidget,
        );
        expect(
          find.text(LignePresence.libelle(EtatPresence.sortie)),
          findsNothing,
        );
        expect(
          find.text(LignePresence.libelle(EtatPresence.deconnectee)),
          findsNothing,
        );
      });
    }

    testWidgets('presence illisible : jamais « Absence »', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        hote(
          LigneDerniereSeance(
            derniere: AsyncValue<SeanceFamille?>.data(_passee()),
            presence: const AsyncValue<PresenceParticipant?>.data(null),
            maintenantServeurUtc: instantServeurFige,
            onVoirHistorique: () {},
            onDetails: (String _) {},
            onReessayer: () {},
          ),
        ),
      );
      await tester.pump();
      expect(
        find.text(LignePresence.libelle(EtatPresence.absente)),
        findsNothing,
      );
      expect(
        find.text(LignePresence.libelle(EtatPresence.inconnu)),
        findsOneWidget,
      );
    });
  });

  group('Mes classes 30/10 : Rejoindre a T-20 pile sur l Accueil famille', () {
    testWidgets('horloge de la Classe (chemin 2) : pas de bouton a T-20 '
        'moins 1 s, le bouton a T-20 pile, sans relire toutes les 30 s', (
      WidgetTester tester,
    ) async {
      final DateTime debut = DateTime.utc(2026, 10, 30, 17);
      // T-20 moins 40 s.
      final DateTime depart = debut.subtract(
        const Duration(minutes: 20, seconds: 40),
      );
      final DateTime t0 = tester.binding.clock.now();
      DateTime serveur() =>
          depart.add(tester.binding.clock.now().difference(t0));
      final PortHorlogeSimule port = PortHorlogeSimule(
        debutUtc: debut,
        maintenant: serveur,
        sessionId: null,
      );
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        // Aucune seance connue de la famille : seule l'horloge de la Classe
        // ouvre la porte.
        seances: <SeanceFamille>[],
        horloges: port,
      );
      final int lues = port.lectures;
      expect(lues, greaterThan(0), reason: 'lue a l affichage');
      final Finder rejoindre = find.byKey(AccueilFamillePage.rejoindreKey);
      expect(rejoindre, findsNothing);

      final Duration avantOuverture = debut
          .subtract(const Duration(minutes: 20))
          .difference(serveur());
      await tester.pump(avantOuverture - const Duration(seconds: 1));
      await tester.pump();
      expect(rejoindre, findsNothing, reason: 'T-20 moins 1 s');
      expect(port.lectures, lues, reason: 'aucune relecture avant la bascule');

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(rejoindre, findsOneWidget, reason: 'T-20 pile');

      await tester.pump(margeBascule);
      await tester.pump();
      expect(port.lectures, greaterThan(lues), reason: 'relue a la bascule');
      expect(rejoindre, findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    // La seance est connue de la famille (chemin 1) : l'instant est celui de
    // l'ancre serveur, avance par l'horloge simulee du test.
    testWidgets('seance de la famille : a T-5 moins 1 s « Essayer … avec », a '
        'T-5 pile « Rejoindre la salle avec », sans recharger', (
      WidgetTester tester,
    ) async {
      final DateTime debut = instantServeurFige.add(
        const Duration(minutes: 5, seconds: 10),
      );
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        seances: <SeanceFamille>[
          _prochaine(avant: debut.difference(instantServeurFige)),
          _passee(),
        ],
        autres: <Override>[
          horlogeAppareilProvider.overrideWithValue(
            () => tester.binding.clock.now(),
          ),
        ],
      );
      final AncreServeur ancre = ProviderScope.containerOf(
        tester.element(find.byType(AccueilFamillePage)),
      ).read(ancreServeurMesureeProvider).value!;
      DateTime serveur() => ancre.a(tester.binding.clock.now());
      final Finder bouton = find.descendant(
        of: find.byKey(AccueilFamillePage.rejoindreKey),
        matching: find.byType(ActionPrincipale),
      );
      String libelle() => tester.widget<ActionPrincipale>(bouton).libelle;
      expect(libelle(), t.avantSalle.essayerAvec(prenom: 'Élève A1'));
      final Duration avantEntree = debut
          .subtract(const Duration(minutes: 5))
          .difference(serveur());
      expect(avantEntree, greaterThan(const Duration(seconds: 1)));
      await tester.pump(avantEntree - const Duration(seconds: 1));
      await tester.pump();
      expect(
        libelle(),
        t.avantSalle.essayerAvec(prenom: 'Élève A1'),
        reason: 'T-5 moins 1 s',
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(
        libelle(),
        t.classe.seance.rejoindreAvec(prenom: 'Élève A1'),
        reason: 'T-5 pile',
      );
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Captures creneaux 30/10 : Accueil famille', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    testWidgets('(4) jeudi 10:00 Paris : la seance du jeudi, une fois', (
      WidgetTester tester,
    ) async {
      final DateTime jeudi = DateTime.utc(2026, 10, 29, 17);
      final DateTime lundi = DateTime.utc(2026, 11, 2, 17);
      await _monter(
        tester,
        depart: Routes.tuteurAccueil,
        taille: const Size(390, 1200),
        maintenant: DateTime.utc(2026, 10, 29, 9),
        classes: <ClasseFoyer>[
          ClasseFoyer(
            eleveId: _a1,
            classe: classeFictive(
              groupeId: 'g-creneaux',
              libelle: 'Al-Fatiha',
              nombreMembres: 4,
              seuilMax: 5,
            ),
          ),
        ],
        seances: <SeanceFamille>[
          seanceFictive(
            seanceId: 'lundi',
            eleveId: _a1,
            debutUtc: lundi,
            heureFoyer: heureRendue(
              'Europe/Paris',
              'Paris',
              '18:00',
              date: 'Lundi 2 novembre',
            ),
          ),
          seanceFictive(
            seanceId: 'jeudi',
            eleveId: _a1,
            debutUtc: jeudi,
            heureFoyer: heureRendue(
              'Europe/Paris',
              'Paris',
              '18:00',
              date: 'Jeudi 29 octobre',
            ),
          ),
        ],
        horloges: PortHorlogeSimule(
          debutUtc: jeudi,
          maintenant: () => DateTime.utc(2026, 10, 29, 9),
          creneaux: <(DateTime, String)>[
            (lundi, 'Lundi 2 novembre'),
            (jeudi, 'Jeudi 29 octobre'),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('Fatiha', findRichText: true),
        findsOneWidget,
        reason: 'une seule fois',
      );
      // Le cours du jour se dit par son heure, sans date ; jamais celui de lundi.
      expect(find.text('18:00'), findsOneWidget);
      expect(find.textContaining('29 octobre'), findsNothing);
      expect(find.textContaining('Lundi'), findsNothing);
      // Le compte a rebours suit le jeudi : sur la carte et sous l'avatar.
      expect(
        find.textContaining(RegExp(r'8\sh\s00'), findRichText: true),
        findsNWidgets(2),
      );
      await capturerVue(tester, '4-accueil-famille');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group(
    'Heure du foyer 30/10 : « La salle ouvre a » sur l Accueil famille',
    () {
      testWidgets('foyer a Paris, cours a 18:00 Paris : 17:40, jamais l heure '
          'de l appareil', (WidgetTester tester) async {
        final DateTime debut = DateTime.utc(2026, 10, 29, 17);
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          maintenant: DateTime.utc(2026, 10, 29, 9),
          seances: <SeanceFamille>[
            seanceFictive(
              seanceId: 'jeudi',
              eleveId: _a1,
              debutUtc: debut,
              heureFoyer: heureRendue(
                'Europe/Paris',
                'Paris',
                '18:00',
                date: 'Jeudi 29 octobre',
              ),
            ),
          ],
        );
        expect(
          // L'essai a T-20, la classe a T-5.
          find.text(t.avantSalle.carteOuvre(heure: '17:40', classe: '17:55')),
          findsOneWidget,
        );
        // Sur un appareil en UTC (CI), l'heure de l'appareil serait 16:40.
        final String appareil = heureDeLAppareil(
          debut.subtract(const Duration(minutes: 20)).toLocal(),
        );
        final String classeAppareil = heureDeLAppareil(
          debut.subtract(const Duration(minutes: 5)).toLocal(),
        );
        if (appareil != '17:40') {
          expect(
            find.text(
              t.avantSalle.carteOuvre(heure: appareil, classe: classeAppareil),
            ),
            findsNothing,
          );
        }
        expect(
          find.text(t.avantSalle.carteOuvre(heure: '16:40', classe: '16:55')),
          findsNothing,
        );
        await tester.pumpWidget(const SizedBox());
      });
    },
  );

  // VT-F : la carte « Horaire a choisir » est devenue la carte statique «
  // Choisir la classe » (`CarteChoisirClasse`), sans lecture reseau ; une seule
  // carte pour l'enfant sans classe dont l'horaire reste a choisir.
  group('VT-F : une seule carte « Choisir la classe »', () {
    ParcoursApprenant aChoisir() => ParcoursApprenant(
      eleveId: _a2,
      prenom: 'Élève A2',
      diagnostic: StatutDiagnostic.aPlanifier,
      cohorteCode: 'enfants_8_12',
      langueCode: 'francais',
      onboardingFaitLe: DateTime.utc(2026, 11, 5),
      fuseauFoyer: 'Europe/Paris',
    );

    Future<void> versA2(WidgetTester tester) async {
      await _ouvrirAccueilParLaBarre(tester);
      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
    }

    testWidgets(
      'une seule carte, sans seconde carte qui dit la meme chose, et son '
      'bouton ouvre le parcours',
      (WidgetTester tester) async {
        final FauxServiceOffres offres = FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[aChoisir()],
        );
        final GoRouter routeur = await _monter(tester, offres: offres);
        await versA2(tester);
        expect(find.byType(CarteChoisirClasse), findsOneWidget);
        expect(
          find.text(t.tuteur.accueil.sansClasseTitre(prenom: 'Élève A2')),
          findsNothing,
        );
        await _toucher(
          tester,
          find
              .descendant(
                of: find.byType(CarteChoisirClasse),
                matching: find.text(t.vitrine.titre),
              )
              .last,
        );
        expect(_lieu(routeur), Routes.parcoursPour(_a2));
      },
    );

    testWidgets('une demande vivante pour l enfant retire la carte : la barre '
        'de suivi prend le relais', (WidgetTester tester) async {
      await _monter(
        tester,
        offres: FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[aChoisir()],
        ),
        autres: <Override>[
          suivisAttenteProvider.overrideWith(
            (Ref _) => Stream<List<SuiviAttente>>.value(<SuiviAttente>[
              suiviDeTest(eleveId: _a2),
            ]),
          ),
        ],
      );
      await versA2(tester);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('carte-choisir-classe')),
        findsNothing,
      );
    });

    testWidgets('l enfant qui a une classe n a pas la carte', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        offres: FauxServiceOffres(
          parcoursRendu: <ParcoursApprenant>[
            ParcoursApprenant(
              eleveId: _a1,
              prenom: 'Élève A1',
              diagnostic: StatutDiagnostic.aPlanifier,
              cohorteCode: 'enfants_8_12',
              langueCode: 'francais',
              onboardingFaitLe: DateTime.utc(2026, 11, 5),
            ),
          ],
        ),
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.byType(CarteChoisirClasse), findsNothing);
    });
  });

  // Les lumieres viennent des etats rendus par le serveur, sur l'instant du
  // serveur (voir `signauxFamille`).
  group('LUMIERE-ACCUEILS : accueil de la famille', () {
    int halos(WidgetTester tester, NatureHalo nature) => tester
        .widgetList<HaloLumiere>(find.byType(HaloLumiere))
        .where(
          (HaloLumiere h) =>
              h.nature == nature && h.forme == FormeHalo.rectangle,
        )
        .length;

    SeanceFamille recente() => seanceFictive(
      seanceId: 's0',
      eleveId: _a1,
      debutUtc: instantServeurFige.subtract(const Duration(hours: 2)),
      statut: StatutSeance.terminee,
      heureFoyer: heureRendue('Europe/Paris', 'Paris', '18:00'),
    );

    testWidgets('aucun appareil pret : lueur rouge sur le blocage', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        seances: _salleFermee,
        appareils: <AppareilAppaire>[],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.urgent), 1);
    });

    // La carte rouge « Aucun appareil pret » n'est coupee ni par les bords ni
    // par un parent, a 320 et 390, texte x1 et x2, pendant et apres la
    // rotation.
    testWidgets('aucun appareil pret : la lumiere rouge n est jamais coupee', (
      WidgetTester tester,
    ) async {
      for (final Size taille in <Size>[
        const Size(320, 900),
        const Size(390, 844),
      ]) {
        for (final double echelle in <double>[1, 2]) {
          await _monter(
            tester,
            seances: _salleFermee,
            appareils: <AppareilAppaire>[],
            taille: taille,
            echelle: echelle,
            depart: Routes.tuteurAccueil,
          );
          await tester.pump(const Duration(milliseconds: 600));
          expect(halos(tester, NatureHalo.urgent), 1);
          verifierLumieresEntieres(tester);
          await tester.pumpAndSettle();
          verifierLumieresEntieres(tester);
        }
      }
    });

    testWidgets('salle ouverte sans appareil : la tuile est « Rejoindre », '
        'aucune lueur rouge', (WidgetTester tester) async {
      await _monter(tester, appareils: <AppareilAppaire>[]);
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.urgent), 0);
    });

    testWidgets('salle ouverte : lueur verte sur « Rejoindre la salle »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        seances: <SeanceFamille>[_prochaine(avant: const Duration(minutes: 4))],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.salle), 1);
      // La lueur n'est jamais coupee.
      verifierLumieresEntieres(tester);
    });

    // De T-20 a T-5, seul l'essai de la camera et du micro est ouvert : aucun
    // vert, comme le cercle Compte et la Classe.
    testWidgets('C1-FENETRE : a T-10, l essai seulement, pas de vert', (
      WidgetTester tester,
    ) async {
      await _monter(tester, seances: <SeanceFamille>[_prochaine()]);
      await _ouvrirAccueilParLaBarre(tester);
      expect(
        find.text(t.avantSalle.essayerAvec(prenom: 'Élève A1')),
        findsOneWidget,
      );
      expect(halos(tester, NatureHalo.salle), 0);
    });

    testWidgets('salle fermee (seance dans 3 h) : pas de vert', (
      WidgetTester tester,
    ) async {
      await _monter(tester, seances: _salleFermee);
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.salle), 0);
    });

    testWidgets('un appareil pret, rien a signaler : aucune lumiere', (
      WidgetTester tester,
    ) async {
      await _monter(tester, seances: _salleFermee);
      await _ouvrirAccueilParLaBarre(tester);
      expect(
        tester
            .widgetList<HaloLumiere>(find.byType(HaloLumiere))
            .where((HaloLumiere h) => h.forme == FormeHalo.rectangle),
        isEmpty,
      );
    });

    testWidgets('seance dans 50 min avec du travail : orange', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        seances: <SeanceFamille>[
          _prochaine(avant: const Duration(minutes: 50)),
          _passee(),
        ],
        travail: const _FauxTravail(<SlotAction>[
          SlotAction(id: 'a', libelle: 'Action fictive 1'),
        ]),
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.aPreparer), 1);
    });

    testWidgets('le travail tient dans la carte : la section disparait, la '
        'lumiere passe a la carte', (WidgetTester tester) async {
      await _monter(
        tester,
        seances: <SeanceFamille>[
          _prochaine(avant: const Duration(minutes: 50)),
          _passee(),
        ],
        travail: const _FauxTravail(<SlotAction>[
          SlotAction(
            id: 'a',
            libelle: 'Al-Maun, versets 1 à 7',
            intention: IntentionPedagogique.aRevoir,
          ),
        ]),
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.byType(ListePreparation), findsNothing);
      expect(halos(tester, NatureHalo.aPreparer), 1);
      expect(
        find.ancestor(
          of: find.byType(CarteClasseSeance),
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is LumiereAutour && w.nature == NatureHalo.aPreparer,
          ),
        ),
        findsOneWidget,
      );
      verifierLumieresEntieres(tester);
    });

    testWidgets('seance dans 3 h avec du travail : pas d orange', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        seances: _salleFermee,
        travail: const _FauxTravail(<SlotAction>[
          SlotAction(id: 'a', libelle: 'Action fictive 1'),
        ]),
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.aPreparer), 0);
    });

    testWidgets('cahier partage de la seance d il y a 2 h : bleu', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        seances: <SeanceFamille>[
          _prochaine(avant: const Duration(hours: 3)),
          recente(),
        ],
        autres: <Override>[
          compteRenduFamilleProvider.overrideWith(
            (Ref ref, CleCompteRendu cle) async =>
                const CompteRenduFamille(etat: EtatCompteRendu.partage),
          ),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.nouveau), 1);
    });

    testWidgets('cahier en attente : jamais de bleu', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        seances: <SeanceFamille>[
          _prochaine(avant: const Duration(hours: 3)),
          recente(),
        ],
        autres: <Override>[
          compteRenduFamilleProvider.overrideWith(
            (Ref ref, CleCompteRendu cle) async =>
                const CompteRenduFamille(etat: EtatCompteRendu.enAttente),
          ),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(halos(tester, NatureHalo.nouveau), 0);
    });

    group('captures R3', skip: sautSansCapture, () {
      setUpAll(chargerPolicesDuDepot);
      setUp(masquerRubanDebug);
      for (final (String nom, Size taille, double echelle, ThemeMode theme)
          in <(String, Size, double, ThemeMode)>[
            ('320-x1-clair', const Size(320, 2400), 1, ThemeMode.light),
            ('320-x2-clair', const Size(320, 3600), 2, ThemeMode.light),
            ('320-x1-sombre', const Size(320, 2400), 1, ThemeMode.dark),
            ('1440-x1-clair', const Size(1440, 1200), 1, ThemeMode.light),
            ('1440-x1-sombre', const Size(1440, 1200), 1, ThemeMode.dark),
          ]) {
        testWidgets('rouge, orange et bleu ensemble : $nom, puis un autre '
            'profil', (WidgetTester tester) async {
          await _monter(
            tester,
            depart: Routes.tuteurAccueil,
            taille: taille,
            echelle: echelle,
            theme: theme,
            appareils: <AppareilAppaire>[],
            seances: <SeanceFamille>[
              _prochaine(avant: const Duration(minutes: 50)),
              recente(),
            ],
            travail: const _FauxTravail(<SlotAction>[
              SlotAction(id: 'a', libelle: 'Action fictive 1'),
            ]),
            autres: <Override>[
              compteRenduFamilleProvider.overrideWith(
                (Ref ref, CleCompteRendu cle) async =>
                    const CompteRenduFamille(etat: EtatCompteRendu.partage),
              ),
            ],
          );
          if (find.byKey(NavShell.barreBasseKey).evaluate().isNotEmpty) {
            await _ouvrirAccueilParLaBarre(tester);
          }
          expect(find.byType(AccueilFamillePage), findsOneWidget);
          expect(tester.takeException(), isNull);
          await capturerVue(tester, 'lumieres-$nom-profil-1');
          await tester.tap(
            find.descendant(
              of: find.byType(SelecteurProfils),
              matching: find.textContaining('A2'),
            ),
          );
          await stabiliser(tester);
          await capturerVue(tester, 'lumieres-$nom-profil-2');
          await tester.pumpWidget(const SizedBox());
        });
      }

      // Vert : la salle est rejoignable (seance dans 10 min, fenetre ouverte).
      for (final (String nom, Size taille, double echelle, ThemeMode theme)
          in <(String, Size, double, ThemeMode)>[
            ('320-x1-clair', const Size(320, 2000), 1, ThemeMode.light),
            ('320-x2-clair', const Size(320, 3200), 2, ThemeMode.light),
            ('320-x1-sombre', const Size(320, 2000), 1, ThemeMode.dark),
            ('1440-x1-clair', const Size(1440, 1200), 1, ThemeMode.light),
            ('1440-x1-sombre', const Size(1440, 1200), 1, ThemeMode.dark),
          ]) {
        testWidgets('vert, salle rejoignable : $nom', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            depart: Routes.tuteurAccueil,
            taille: taille,
            echelle: echelle,
            theme: theme,
          );
          if (find.byKey(NavShell.barreBasseKey).evaluate().isNotEmpty) {
            await _ouvrirAccueilParLaBarre(tester);
          }
          expect(tester.takeException(), isNull);
          await capturerVue(tester, 'lumiere-verte-$nom');
          await tester.pumpWidget(const SizedBox());
        });
      }
    });
  });

  // DEFAUT DU 11/11/2026 : l'Accueil ne montre plus un squelette, puis un etat
  // vide, puis des cartes, puis le contenu. Une seule porte (`_Contenu`).
  group('Chargement unique de l Accueil', () {
    final ClasseFoyer classeA1 = ClasseFoyer(
      eleveId: _a1,
      classe: classeFictive(),
    );

    // Le squelette de la page, pas ceux qui reservent la place d'une tuile.
    int squelettes(WidgetTester tester) =>
        find.byKey(AccueilFamillePage.squeletteKey).evaluate().length;

    testWidgets('premiere arrivee : un seul squelette tant que la classe n est '
        'pas lue, aucune carte ni etat vide, puis le contenu', (
      WidgetTester tester,
    ) async {
      final _ClassesRetenues port = _ClassesRetenues(<ClasseFoyer>[classeA1])
        ..retenues[_a1] = Completer<void>();
      await _monter(tester, portClasses: port);
      await _ouvrirAccueilParLaBarre(tester);

      expect(squelettes(tester), greaterThan(0));
      expect(find.byType(CarteClasseSeance), findsNothing);
      expect(find.byType(EtatSysteme), findsNothing);
      expect(find.byType(SelecteurProfils), findsNothing);

      port.retenues[_a1]!.complete();
      // L'horloge de la classe se lit apres la classe, puis le fondu.
      await stabiliser(tester);
      await stabiliser(tester);
      expect(find.byType(CarteClasseSeance), findsOneWidget);
      expect(find.byType(EtatSysteme), findsNothing);
      expect(squelettes(tester), 0);
    });

    testWidgets('profil sans classe : aucun « Aucune classe » avant que les '
        'regles de l academie soient lues', (WidgetTester tester) async {
      final Completer<ReglesAcademie> regles = Completer<ReglesAcademie>();
      await _monter(
        tester,
        foyer: FoyersFictifs.foyerA,
        seances: <SeanceFamille>[],
        classes: <ClasseFoyer>[],
        autres: <Override>[
          reglesAcademieProvider.overrideWith((Ref ref) => regles.future),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);

      expect(squelettes(tester), greaterThan(0));
      expect(find.byType(EtatSysteme), findsNothing);
      expect(
        find.text(t.tuteur.accueil.sansClasseTitre(prenom: 'Élève A1')),
        findsNothing,
      );

      regles.complete(FauxServiceOffres().reglesRendues);
      await stabiliser(tester);
      await stabiliser(tester);
      expect(
        find.text(t.tuteur.accueil.sansClasseTitre(prenom: 'Élève A1')),
        findsOneWidget,
      );
      expect(squelettes(tester), 0);
    });

    testWidgets('changement de profil : l affichage precedent reste, jamais le '
        'squelette, et le selecteur suit le geste', (
      WidgetTester tester,
    ) async {
      // La classe d'A2 est retenue des le depart (le halo du cercle Compte lit
      // deja la classe de chaque profil : une lecture en cache ne se retient
      // pas) ; A1, choisi, n'attend rien.
      final _ClassesRetenues port = _ClassesRetenues(<ClasseFoyer>[classeA1])
        ..retenues[_a2] = Completer<void>();
      await _monter(tester, portClasses: port);
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.byType(CarteClasseSeance), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.textContaining('A2'),
        ),
      );
      await stabiliser(tester);

      // Le contenu d'A1 reste, aucun squelette ne revient, et le selecteur
      // montre deja A2 choisi.
      expect(find.byType(CarteClasseSeance), findsOneWidget);
      expect(squelettes(tester), 0);
      expect(
        tester
            .widget<SelecteurProfils>(find.byType(SelecteurProfils))
            .selectionId,
        _a2,
      );

      port.retenues[_a2]!.complete();
      await stabiliser(tester);
      expect(squelettes(tester), 0);
      expect(find.byType(CarteClasseSeance), findsNothing);
    });

    testWidgets('rafraichissement : la classe se relit, le contenu reste', (
      WidgetTester tester,
    ) async {
      final _ClassesRetenues port = _ClassesRetenues(<ClasseFoyer>[classeA1]);
      await _monter(tester, portClasses: port);
      await _ouvrirAccueilParLaBarre(tester);
      expect(find.byType(CarteClasseSeance), findsOneWidget);

      port.retenues[_a1] = Completer<void>();
      ProviderScope.containerOf(tester.element(find.byType(AccueilFamillePage)))
          .invalidate(classeDeLEleveProvider(_a1));
      await stabiliser(tester);

      expect(find.byType(CarteClasseSeance), findsOneWidget);
      expect(squelettes(tester), 0);
      port.retenues[_a1]!.complete();
      await stabiliser(tester);
      expect(find.byType(CarteClasseSeance), findsOneWidget);
    });

    group('captures R3 du chargement', skip: sautSansCapture, () {
      setUpAll(chargerPolicesDuDepot);
      setUp(masquerRubanDebug);
      for (final (String taille, Size dim, ThemeMode theme, String th)
          in <(String, Size, ThemeMode, String)>[
            ('320', const Size(320, 1800), ThemeMode.light, 'clair'),
            ('320', const Size(320, 1800), ThemeMode.dark, 'sombre'),
            ('1440', const Size(1440, 1000), ThemeMode.light, 'clair'),
            ('1440', const Size(1440, 1000), ThemeMode.dark, 'sombre'),
          ]) {
        for (final bool avecClasse in <bool>[true, false]) {
          final String profil = avecClasse ? 'avec-classe' : 'sans-classe';
          testWidgets('chargement $profil, $taille $th', (
            WidgetTester tester,
          ) async {
            final _ClassesRetenues port = _ClassesRetenues(
              avecClasse
                  ? <ClasseFoyer>[
                      ClasseFoyer(eleveId: _a1, classe: classeFictive()),
                    ]
                  : <ClasseFoyer>[],
            )..retenues[_a1] = Completer<void>();
            final Completer<ReglesAcademie> regles =
                Completer<ReglesAcademie>();
            await _monter(
              tester,
              portClasses: port,
              taille: dim,
              theme: theme,
              seances: avecClasse ? null : <SeanceFamille>[],
              autres: <Override>[
                reglesAcademieProvider.overrideWith((Ref ref) => regles.future),
              ],
            );
            if (find.byKey(NavShell.barreBasseKey).evaluate().isNotEmpty) {
              await _ouvrirAccueilParLaBarre(tester);
            }
            await capturerVue(
              tester,
              'chargement-$profil-$taille-$th-1-profils',
            );
            port.retenues[_a1]!.complete();
            await stabiliser(tester);
            await capturerVue(
              tester,
              'chargement-$profil-$taille-$th-2-classe',
            );
            regles.complete(FauxServiceOffres().reglesRendues);
            await stabiliser(tester);
            await capturerVue(tester, 'chargement-$profil-$taille-$th-3-fin');
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    });
  });

  // PAYER-SE-VOIT (directeur, 01/01/2027 : une maman « ne voyait pas le
  // paiement, c'est hyper caché »).
  group('Payer se voit', () {
    PaiementAttendu doit(String id, int mineur) => PaiementAttendu(
      eleveId: id,
      montant: Montant(mineur, 'USD'),
      mois: <DateTime>[DateTime(2027)],
      ferme: false,
    );
    Override dus(List<PaiementAttendu> l) =>
        paiementsAttendusProvider.overrideWith(
          (Ref _) async => <String, PaiementAttendu>{
            for (final PaiementAttendu p in l) p.eleveId: p,
          },
        );
    final Finder payer = find.byKey(BandeauPaiementAttendu.payerKey);
    ActionPrincipale bouton(WidgetTester tester, Finder f) =>
        tester.widget<ActionPrincipale>(f);
    Finder rejoindre(WidgetTester tester) => find.byWidgetPredicate(
      (Widget w) =>
          w is ActionPrincipale &&
          (w.libelle == t.classe.seance.rejoindreAvec(prenom: 'Élève A1') ||
              w.libelle == t.avantSalle.essayerAvec(prenom: 'Élève A1')),
    );

    testWidgets('un paiement du : « Payer » plein, toute la largeur, avant la '
        'carte, le seul plein', (WidgetTester tester) async {
      await _monter(
        tester,
        seances: _salleFermee,
        autres: <Override>[
          dus(<PaiementAttendu>[doit(_a1, 4000)]),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(payer, findsOneWidget);
      expect(bouton(tester, payer).niveau, NiveauAction.principale);
      expect(tester.getSize(payer).width, greaterThan(300));
      expect(
        tester.getBottomLeft(payer).dy,
        lessThan(tester.getTopLeft(find.byType(CarteClasseSeance)).dy),
      );
      // Sans defiler.
      expect(tester.getBottomLeft(payer).dy, lessThan(844 - 96));
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('deux enfants doivent : deux « Payer », un seul plein', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        taille: const Size(390, 1600),
        seances: _salleFermee,
        autres: <Override>[
          dus(<PaiementAttendu>[doit(_a2, 5500), doit(_a1, 4000)]),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(payer, findsNWidgets(2));
      expect(bouton(tester, payer.first).niveau, NiveauAction.principale);
      expect(bouton(tester, payer.last).niveau, NiveauAction.secondaire);
      expect(
        tester.getBottomLeft(payer.last).dy,
        lessThan(tester.getTopLeft(find.byType(CarteClasseSeance)).dy),
      );
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('l enfant choisi n a pas de classe, son frere doit : la dette '
        'se lit quand meme', (WidgetTester tester) async {
      await _monter(
        tester,
        taille: const Size(390, 1600),
        seances: _salleFermee,
        autres: <Override>[
          dus(<PaiementAttendu>[doit(_a1, 4000)]),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      await _toucher(
        tester,
        find.descendant(
          of: find.byType(SelecteurProfils),
          matching: find.text('Élève A2'),
        ),
      );
      expect(payer, findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('a T-10 : « Essayer » au second rang, sous « Payer », jamais '
        'epingle', (WidgetTester tester) async {
      await _monter(
        tester,
        seances: <SeanceFamille>[_prochaine()],
        autres: <Override>[
          dus(<PaiementAttendu>[doit(_a1, 4000)]),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(bouton(tester, payer).niveau, NiveauAction.principale);
      final Finder essai = rejoindre(tester);
      expect(bouton(tester, essai).niveau, NiveauAction.secondaire);
      expect(
        tester.getTopLeft(essai).dy,
        greaterThan(tester.getBottomLeft(payer).dy),
      );
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('a l heure du cours : « Rejoindre la salle » garde le plein, '
        '« Payer » reste en tete, au second rang', (WidgetTester tester) async {
      await _monter(
        tester,
        seances: <SeanceFamille>[_prochaine(avant: const Duration(minutes: 4))],
        autres: <Override>[
          dus(<PaiementAttendu>[doit(_a1, 4000)]),
        ],
      );
      await _ouvrirAccueilParLaBarre(tester);
      expect(bouton(tester, payer).niveau, NiveauAction.secondaire);
      expect(bouton(tester, rejoindre(tester)).niveau, NiveauAction.principale);
      verifierUnSeulBoutonPlein(tester);
    });
  });

  group('Payer se voit : captures', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(820, 1180),
      Size(1280, 800),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        for (final (String nom, Duration avant, List<(String, int)> dus) cas
            in const <(String, Duration, List<(String, int)>)>[
              (
                '1-un-paiement',
                Duration(hours: 5),
                <(String, int)>[(_a1, 4000)],
              ),
              (
                '2-deux-paiements',
                Duration(hours: 5),
                <(String, int)>[(_a1, 4000), (_a2, 5500)],
              ),
              (
                '3-heure-du-cours',
                Duration(minutes: 4),
                <(String, int)>[(_a1, 4000)],
              ),
            ]) {
          final String nom =
              '${cas.$1}-${langue.languageCode}-${taille.width.toInt()}';
          testWidgets(nom, (WidgetTester tester) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            await _monter(
              tester,
              depart: Routes.tuteurAccueil,
              taille: taille,
              direction: langue == AppLocale.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              seances: <SeanceFamille>[_prochaine(avant: cas.$2)],
              autres: <Override>[
                paiementsAttendusProvider.overrideWith(
                  (Ref _) async => <String, PaiementAttendu>{
                    for (final (String id, int mineur) in cas.$3)
                      id: PaiementAttendu(
                        eleveId: id,
                        montant: Montant(mineur, 'USD'),
                        mois: <DateTime>[DateTime(2027)],
                        ferme: false,
                      ),
                  },
                ),
              ],
            );
            if (find.byKey(NavShell.barreBasseKey).evaluate().isNotEmpty) {
              await _ouvrirAccueilParLaBarre(tester);
            }
            expect(tester.takeException(), isNull);
            await capturerVue(tester, nom);
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });

  group('C1-FENETRE : captures R3 de l essai', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      // L'arabe se charge a la demande : hors du temps simule du test.
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[
      Size(412, 915),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final String l = '${taille.width.toInt()}x${taille.height.toInt()}';
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String code = langue.languageCode;
        for (final (String nom, Duration avant) cas in <(String, Duration)>[
          // T-30 : la carte dit l'heure de l'essai et de la salle.
          ('t30_carte_ouvre', const Duration(minutes: 30)),
          // T-10 : la pastille « Essai possible », le bouton de l'essai.
          ('t10', const Duration(minutes: 10)),
        ]) {
          testWidgets('accueil famille $l $code : ${cas.$1}', (
            WidgetTester tester,
          ) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            await _monter(
              tester,
              depart: Routes.tuteurAccueil,
              taille: taille,
              direction: langue == AppLocale.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              seances: <SeanceFamille>[_prochaine(avant: cas.$2)],
            );
            if (find.byKey(NavShell.barreBasseKey).evaluate().isNotEmpty) {
              await _ouvrirAccueilParLaBarre(tester);
            }
            expect(find.byType(AccueilFamillePage), findsOneWidget);
            expect(tester.takeException(), isNull);
            final Finder ouvre = find.byKey(CarteClasseSeance.salleOuvreKey);
            if (ouvre.evaluate().isNotEmpty) {
              await tester.ensureVisible(ouvre);
              await stabiliser(tester);
            }
            await capturerVue(
              tester,
              'c1_accueil_famille_${code}_${l}_${cas.$1}',
            );
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
    // Revue adverse finale : la pastille « Essai possible » a T-10, a 390
    // (clair et sombre) et a 1440 en sombre.
    for (final (Size taille, ThemeMode theme) vue in <(Size, ThemeMode)>[
      (const Size(390, 844), ThemeMode.light),
      (const Size(390, 844), ThemeMode.dark),
      (const Size(1440, 900), ThemeMode.dark),
    ]) {
      final String l = '${vue.$1.width.toInt()}x${vue.$1.height.toInt()}';
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String code = langue.languageCode;
        testWidgets('accueil famille $l $code ${vue.$2.name} : t10', (
          WidgetTester tester,
        ) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _monter(
            tester,
            depart: Routes.tuteurAccueil,
            taille: vue.$1,
            theme: vue.$2,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
            seances: <SeanceFamille>[
              _prochaine(avant: const Duration(minutes: 10)),
            ],
          );
          if (find.byKey(NavShell.barreBasseKey).evaluate().isNotEmpty) {
            await _ouvrirAccueilParLaBarre(tester);
          }
          expect(find.byType(AccueilFamillePage), findsOneWidget);
          expect(tester.takeException(), isNull);
          await capturerVue(
            tester,
            'c1_accueil_famille_${code}_${l}_t10_${vue.$2.name}',
          );
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });

  // Captures R3 : l'eleve A2 est place dans une classe qui attend son
  // enseignant. Sautees sans CAPTURE_DIR.
  group('captures CL-SANS-PROF', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (String nom, Size taille) in const <(String, Size)>[
      ('390', Size(390, 844)),
      ('1280', Size(1280, 800)),
      ('1440', Size(1440, 900)),
    ]) {
      testWidgets('accueil famille classe en attente $nom', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          depart: Routes.tuteurAccueil,
          taille: taille,
          autres: <Override>[
            portClassesAttenteFoyerProvider.overrideWithValue(
              _FauxAttente(<ClasseAttenteFoyer>[
                const ClasseAttenteFoyer(
                  eleveId: _a2,
                  groupeId: 'g-attente',
                  libelle: 'Al-Huda',
                  fuseau: 'Europe/Paris',
                  creneaux: <({int jour, int heure, int minute})>[
                    (jour: 1, heure: 18, minute: 0),
                    (jour: 3, heure: 18, minute: 30),
                  ],
                ),
              ]),
            ),
          ],
        );
        await _toucher(
          tester,
          find.descendant(
            of: find.byType(SelecteurProfils),
            matching: find.text('Élève A2'),
          ),
        );
        expect(find.byKey(BlocClasseAttente.cleCarte), findsOneWidget);
        // Le creneau de 18:30 se lit a 18:30.
        expect(find.textContaining('18:30'), findsOneWidget);
        await capturerVue(tester, 'accueil_famille_classe_attente_fr_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  // L2, captures R3 avant / apres. Sautees sans CAPTURE_DIR. Trois etats : une
  // chose a faire, salle ouverte, calme.
  group('captures L2 accueil famille', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    const List<(String, Size)> tailles = <(String, Size)>[
      ('390', Size(390, 844)),
      ('768', Size(768, 1024)),
      ('1280', Size(1280, 800)),
      ('1440', Size(1440, 900)),
      ('390-page', Size(390, 2600)),
      ('768-page', Size(768, 2000)),
      ('1280-page', Size(1280, 1500)),
      ('1440-page', Size(1440, 1500)),
    ];
    for (final String etat in <String>['a-faire', 'salle-ouverte', 'calme']) {
      for (final (String nom, Size taille) in tailles) {
        for (final ThemeMode theme in <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          final String th = theme == ThemeMode.light ? 'clair' : 'sombre';
          testWidgets('$etat $nom $th', (WidgetTester tester) async {
            await _monter(
              tester,
              depart: Routes.tuteurAccueil,
              taille: taille,
              theme: theme,
              appareils: etat == 'a-faire' ? <AppareilAppaire>[] : null,
              seances: <SeanceFamille>[
                _prochaine(
                  avant: etat == 'a-faire'
                      ? const Duration(minutes: 50)
                      : etat == 'calme'
                      ? const Duration(days: 2)
                      : const Duration(minutes: 10),
                ),
                _passee(),
              ],
              travail: etat == 'calme'
                  ? null
                  : const _FauxTravail(<SlotAction>[
                      SlotAction(id: 'a', libelle: 'Action fictive 1'),
                    ]),
              autres: <Override>[
                compteRenduFamilleProvider.overrideWith(
                  (Ref ref, CleCompteRendu cle) async =>
                      const CompteRenduFamille(etat: EtatCompteRendu.partage),
                ),
              ],
            );
            if (find.byKey(NavShell.barreBasseKey).evaluate().isNotEmpty) {
              await _ouvrirAccueilParLaBarre(tester);
            }
            expect(find.byType(AccueilFamillePage), findsOneWidget);
            expect(tester.takeException(), isNull);
            await capturerVue(tester, 'accueil-$etat-$nom-$th');
            await tester.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });
}
