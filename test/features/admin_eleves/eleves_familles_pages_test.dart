// Pages Eleves, Familles et Famille (GESTION-ELEVES, V1-E-ELEVES-FAMILLES).
//
// Ce que le test prouve : la liste des eleves (vue, marque de famille,
// recherche envoyee au serveur, suite par curseur, regroupement par famille
// repliable, ouverture du dossier) ; la liste des familles ; l'arbre de la
// famille (titulaire, second adulte, enfants, adulte qui apprend, chaque
// carte ouvre la personne) ; les cinq etats (chargement, contenu, vide,
// erreur avec « Reessayer », hors ligne) ; le nombre de lignes entieres
// visibles a 1280, 1366 et 1440 ; 320 px et texte x2 sans debordement.
//
// Captures R3 seulement avec CAPTURE_DIR (voir test/capture/LISEZ-MOI.md).
// Donnees de test seulement : aucun nom reel.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_retraits_comptes.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_contact_famille.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/widgets/case_a_cocher.dart';
import 'package:rewayah_academy/core/widgets/controle_segmente.dart'
    show Segment;
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/core/widgets/selecteur_section.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_admissions/ligne_whatsapp_direction.dart';
import 'package:rewayah_academy/features/admin_comptes/gestes_compte.dart'
    show cleBilanSuppression;
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/admin_eleves/libelles_eleves.dart'
    show libelleSignal, ligneIdentite, nomComplet, nomLangueConnu, phraseEtat;
import 'package:rewayah_academy/features/admin_eleves/volet_eleve.dart';
import 'package:rewayah_academy/features/admin_familles/arbre_famille.dart';
import 'package:rewayah_academy/features/admin_familles/famille_page.dart';
import 'package:rewayah_academy/features/admin_familles/familles_page.dart';
import 'package:rewayah_academy/features/admin_familles/feuille_ecrire_famille.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/section_placement_dossier.dart'
    show PanneauPlacement;
import 'package:rewayah_academy/features/mfa_controleur/double_verification.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_mfa.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart'
    show
        capturerVue,
        chargerPolicesDuDepot,
        dossierCapture,
        masquerRubanDebug,
        sautSansCapture;
import '../../support/aucun_mot_coupe.dart';
import '../../support/faux_whatsapp_direction.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/monter_recrutement.dart';
import '../../support/selecteur_section.dart';

const List<String> _prenoms = <String>[
  'Amine',
  'Salma',
  'Yasmine',
  'Ismael',
  'Maryam',
  'Hamza',
  'Lina',
  'Zaynab',
  'Idriss',
  'Nadia',
  'Bilal',
  'Sara',
  'Anas',
  'Hana',
];
const List<String> _noms = <String>[
  'Diop',
  'Benali',
  'Camara',
  'Kone',
  'Rahmani',
  'Sow',
  'Barry',
];

/// Quatorze eleves dans cinq familles, de phases et de signaux varies.
List<LigneEleve> _eleves() => <LigneEleve>[
  for (int i = 0; i < 14; i++)
    LigneEleve(
      id: 'e$i',
      matricule: 'RA-26-${4000 + i * 37}',
      prenom: _prenoms[i],
      nom: _noms[i % 5],
      genre: i.isEven ? 'female' : 'male',
      mineur: i % 4 != 3,
      photo: i % 3 != 0,
      phase: i % 5 == 0
          ? PhaseEleve.accepteSansClasse
          : i % 7 == 3
          ? PhaseEleve.enPause
          : PhaseEleve.enClasse,
      signaux: <SignalEleve>[
        if (i % 4 == 1) SignalEleve.paiementRetard,
        if (i % 6 == 2) SignalEleve.photoManquante,
        if (i == 7) SignalEleve.dossierIncomplet,
        if (i == 7) SignalEleve.demandeFamille,
        if (i == 7) SignalEleve.departPrevu,
      ],
      classe: i % 5 == 0
          ? null
          : ClasseCourte(
              id: 'c${i % 3}',
              libelle: const <String>[
                'Lecture, mardi 18 h',
                'Lettres, samedi 10 h',
                'Mémorisation, dimanche 15 h',
              ][i % 3],
              numero: 1,
            ),
      famille: MarqueFamille(
        id: 'f${i % 5}',
        nom: _noms[i % 5],
        membres: 2 + (i % 5 == 0 ? 1 : 0),
        couleur: i % 5,
      ),
      entreLe: DateTime(2026, 9, 1 + i),
    ),
];

List<LigneFamille> _familles() => <LigneFamille>[
  for (int i = 0; i < 5; i++)
    LigneFamille(
      id: 'f$i',
      nom: _noms[i],
      etat: i == 1 ? EtatFamille.activeSignal : EtatFamille.active,
      titulairePrenom: 'Karim',
      titulaireNom: _noms[i],
      secondAdulte: i.isEven,
      eleves: i == 4 ? 1 : 3,
      elevesActifs: 2,
      elevesEnClasse: i == 4 ? 0 : (i == 2 ? 2 : 1),
      signaux: i == 1 ? <SignalEleve>[SignalEleve.paiementRetard] : const [],
      titulaireId: 'tit$i',
      dette: i == 1,
      couleur: i,
      responsable: i == 0 ? 'Leila B.' : null,
    ),
];

Famille _arbre() => Famille(
  id: 'f0',
  nom: 'Diop',
  etat: EtatFamille.activeSignal,
  couleur: 0,
  langue: 'fr',
  fuseau: 'Europe/Paris',
  responsable: 'Leila B.',
  demandeReference: 'CAND-2026-0042',
  titulaire: const NoeudAdulte(
    id: 'a1',
    prenom: 'Karim',
    nom: 'Diop',
    matricule: 'RA-26-1111',
    courriel: 'karim@example.org',
    whatsapp: '+33600000000',
    apprend: true,
    eleve: NoeudEnfant(
      id: 'e100',
      prenom: 'Karim',
      nom: 'Diop',
      phase: PhaseEleve.enClasse,
      signaux: <SignalEleve>[],
      matricule: 'RA-26-1112',
      classe: ClasseCourte(id: 'c1', libelle: 'Lettres, samedi 10 h'),
    ),
  ),
  secondAdulte: const NoeudAdulte(
    id: 'a2',
    prenom: 'Salma',
    nom: 'Diop',
    invitationStatut: 'en attente',
  ),
  enfants: const <NoeudEnfant>[
    NoeudEnfant(
      id: 'e1',
      prenom: 'Yasmine',
      nom: 'Diop',
      phase: PhaseEleve.enClasse,
      signaux: <SignalEleve>[SignalEleve.paiementRetard],
      matricule: 'RA-26-1113',
      anneeNaissance: 2016,
      classe: ClasseCourte(id: 'c0', libelle: 'Lecture, mardi 18 h'),
    ),
    NoeudEnfant(
      id: 'e2',
      prenom: 'Anas',
      nom: 'Diop',
      phase: PhaseEleve.accepteSansClasse,
      signaux: <SignalEleve>[],
      matricule: 'RA-26-1114',
      anneeNaissance: 2018,
    ),
  ],
  autresAdultes: const <NoeudAdulte>[
    NoeudAdulte(
      id: 'a3',
      prenom: 'Hana',
      nom: 'Diop',
      apprend: true,
      eleve: NoeudEnfant(
        id: 'e3',
        prenom: 'Hana',
        nom: 'Diop',
        phase: PhaseEleve.enPause,
        signaux: <SignalEleve>[],
      ),
    ),
  ],
  echanges: EchangesEnseignant(nombre: 12, dernierLe: DateTime(2026, 11, 20)),
  journal: <LigneJournal>[
    LigneJournal(
      le: DateTime(2026, 11, 25, 14, 30),
      geste: 'placer_eleve',
      par: 'Leila B.',
      parAgent: false,
      code: 'fait',
    ),
  ],
);

GroupeAdmin _groupe(String id, String libelle) => GroupeAdmin(
  id: id,
  libelle: libelle,
  type: TypePublicGroupe.enfant,
  seuilMax: 5,
  teacherId: 't1',
  teacherIdentifiant: 'RA-T-1',
  teacherPrenom: 'Omar',
  teacherNom: 'Sy',
  creneau: const Creneau(jour: 2, heure: 18, fuseau: 'Europe/Paris'),
  nombreMembres: 3,
  actif: true,
);

/// Le port de la double verification : garde les codes saisis.
class _PortMfa implements PortMfa {
  final List<String> codes = <String>[];

  @override
  Future<SituationMfa> situation() async => const MfaAVerifier('f1');

  @override
  Future<EnrolementTotp> enroler() => throw UnimplementedError();

  @override
  Future<void> verifier({
    required String facteurId,
    required String code,
  }) async => codes.add(code);
}

/// La direction, en `aal1` : le serveur refuse puis accepte apres le code.
class _SessionDirection extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.admin,
    profileId: 'p1',
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
    doubleVerificationFaite: false,
  );
}

/// Le port des retraits de comptes : garde les identifiants envoyes.
class _PortRetraits implements PortRetraitsComptes {
  /// Refus de droit (double verification) a rendre avant d'accepter.
  int refusAvant = 0;

  /// Tous les appels recus, refuses compris.
  int appels = 0;

  /// Les envois acceptes.
  final List<List<String>> envois = <List<String>>[];

  @override
  Future<List<ResultatRetrait>> retirer(
    List<String> ids, {
    String? motif,
    bool anonymiserMaintenant = false,
  }) async {
    appels++;
    if (refusAvant > 0) {
      refusAvant--;
      throw const PermissionInsuffisante('aal2');
    }
    envois.add(ids);
    return <ResultatRetrait>[
      for (final String id in ids)
        ResultatRetrait(
          id: id,
          retire: true,
          anonymiserLe: DateTime(2026, 12, 3),
        ),
    ];
  }

  @override
  Future<PageRetraits> lister({
    EtatRetraits etat = EtatRetraits.enCours,
    CurseurRetraits? apres,
  }) => throw UnimplementedError();

  @override
  Future<List<ResultatRestauration>> restaurer(List<String> ids) =>
      throw UnimplementedError();

  @override
  Future<ResultatSuppressionEnfant> supprimerProfilEnfant(String eleveId) =>
      throw UnimplementedError();
}

List<Override> _surcharges({
  FauxEleves? eleves,
  FauxFamilles? familles,
  FauxCapacites? capacites,
  FauxContactFamille? contact,
  _PortRetraits? retraits,
  FicheWhatsapp? whatsapp,
}) => <Override>[
  if (whatsapp != null)
    portWhatsappDirectionProvider.overrideWithValue(
      FauxWhatsappDirection(whatsapp),
    ),
  portRetraitsComptesProvider.overrideWithValue(retraits ?? _PortRetraits()),
  capacitesDirectionProvider.overrideWith(
    (Ref _) => (capacites ?? FauxCapacites.toutes()).lire(),
  ),
  portContactFamilleProvider.overrideWithValue(contact ?? FauxContactFamille()),
  portElevesProvider.overrideWithValue(eleves ?? FauxEleves(eleves: _eleves())),
  portFamillesProvider.overrideWithValue(
    familles ??
        FauxFamilles(
          familles: _familles(),
          arbres: <String, Famille>{'f0': _arbre()},
        ),
  ),
  groupesProvider.overrideWith(
    (Ref _) async => <GroupeAdmin>[
      _groupe('c0', 'Lecture, mardi 18 h'),
      _groupe('c1', 'Lettres, samedi 10 h'),
    ],
  ),
];

/// Un faux des familles dont la recherche attend `bloc`.
class _FauxFamillesLent extends FauxFamilles {
  _FauxFamillesLent({super.familles});

  /// Retient toute lecture qui porte une recherche.
  Completer<void>? bloc;

  /// Les recherches recues, dans l'ordre.
  final List<String> recherches = <String>[];

  @override
  Future<PageCurseur<LigneFamille>> lister(
    VueFamilles vue, {
    String? recherche,
    bool mesDossiers = false,
    SignalEleve? signal,
    String? curseur,
    int taille = 50,
  }) async {
    if (recherche != null && recherche.isNotEmpty) {
      recherches.add(recherche);
      await bloc?.future;
    }
    return super.lister(
      vue,
      recherche: recherche,
      mesDossiers: mesDossiers,
      signal: signal,
      curseur: curseur,
      taille: taille,
    );
  }
}

/// Un faux dont la recherche attend `bloc` : la liste d'avant doit rester
/// visible pendant ce temps. `recherches` garde les textes cherches.
class _FauxElevesLent extends FauxEleves {
  _FauxElevesLent({super.eleves});

  /// Retient toute lecture qui porte une recherche.
  Completer<void>? bloc;

  /// Les recherches recues, dans l'ordre.
  final List<String> recherches = <String>[];

  @override
  Future<PageCurseur<LigneEleve>> lister(
    VueEleves vue, {
    String? recherche,
    FiltreEleves filtre = const FiltreEleves(),
    TriEleves tri = TriEleves.nom,
    String? curseur,
    int taille = 50,
  }) async {
    if (recherche != null && recherche.isNotEmpty) {
      recherches.add(recherche);
      await bloc?.future;
    }
    return super.lister(
      vue,
      recherche: recherche,
      filtre: filtre,
      tri: tri,
      curseur: curseur,
      taille: taille,
    );
  }
}

Future<void> _monterEleves(
  WidgetTester tester, {
  FauxEleves? eleves,
  double largeur = 390,
  double hauteur = 3000,
  double echelle = 1,
  TextDirection? direction,
  bool horsLigne = false,
  ThemeMode themeMode = ThemeMode.light,
  List<Override> plus = const <Override>[],
  ElevesPage page = const ElevesPage(),
}) => monterRecrutement(
  tester,
  chemin: '/admin/eleves',
  ecran: (_) => page,
  autres: <String>['/admin/eleves/:eleveId', '/admin/familles/:foyerId'],
  surcharges: <Override>[
    ..._surcharges(eleves: eleves),
    ...plus,
  ],
  largeur: largeur,
  hauteur: hauteur,
  echelle: echelle,
  direction: direction,
  horsLigne: horsLigne,
  themeMode: themeMode,
);

/// Les lignes d'eleves entierement visibles dans la vue.
int _lignesVisibles(WidgetTester tester) {
  final Size vue = tester.view.physicalSize;
  int n = 0;
  for (int i = 0; i < 14; i++) {
    final Finder f = find.byKey(ElevesPage.cleLigne('e$i'));
    if (f.evaluate().isEmpty) continue;
    final Rect r = tester.getRect(f.first);
    if (r.top >= 0 && r.bottom <= vue.height) n++;
  }
  return n;
}

/// Passe l'interface en arabe pour la duree du test, puis rend le francais.
void _enArabe() {
  LocaleSettings.setLocaleSync(AppLocale.ar);
  addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
}

void main() {
  final e = t.ge.eleves;
  final f = t.ge.familles;

  setUpAll(() async {
    await chargerPolicesDuDepot();
    // Charge l'arabe (bibliotheque differee) puis rend le francais.
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(masquerRubanDebug);

  group('page Eleves', () {
    testWidgets('contenu : lignes, marque de famille, phase et signaux', (
      tester,
    ) async {
      await _monterEleves(tester, largeur: 1440, hauteur: 900);
      expect(find.byKey(ElevesPage.clePage), findsOneWidget);
      expect(find.text('Amine Diop'), findsWidgets);
      // La marque de famille : nom court et nombre de membres.
      expect(find.text(e.marque(nom: 'Diop', n: '3')), findsWidgets);
      expect(find.text(t.ge.eleves.signal.paiementRetard), findsWidgets);
    });

    testWidgets('vue A placer : le serveur filtre, la page dit la vue', (
      tester,
    ) async {
      final FauxEleves faux = FauxEleves(eleves: _eleves());
      await _monterEleves(tester, eleves: faux, largeur: 1440, hauteur: 900);
      await choisirSection(tester, e.vue.aPlacer);
      await laisser(tester);
      expect(faux.appels.last.$1, VueEleves.aPlacer);
    });

    testWidgets('recherche : transmise au serveur apres un delai', (
      tester,
    ) async {
      final FauxEleves faux = FauxEleves(eleves: _eleves());
      await _monterEleves(tester, eleves: faux, largeur: 1440, hauteur: 900);
      await tester.enterText(
        find.byKey(const ValueKey<String>('eleves-recherche')),
        'Yasmine',
      );
      await laisser(tester, fois: 8);
      expect(faux.appels.last.$2, 'Yasmine');
      expect(find.text('Yasmine Camara'), findsWidgets);
      expect(find.text('Amine Diop'), findsNothing);
    });

    testWidgets('recherche sans resultat : phrase et effacer', (tester) async {
      await _monterEleves(tester, largeur: 1440, hauteur: 900);
      await tester.enterText(
        find.byKey(const ValueKey<String>('eleves-recherche')),
        'Zzzz',
      );
      await laisser(tester, fois: 8);
      expect(find.text(e.videRecherche), findsOneWidget);
      expect(find.text(e.effacerFiltres), findsOneWidget);
    });

    testWidgets('une ligne ouvre son apercu, puis « Ouvrir le dossier »', (
      tester,
    ) async {
      await _monterEleves(tester, largeur: 1440, hauteur: 900);
      await tester.tap(find.byKey(ElevesPage.cleLigne('e0')));
      await laisser(tester);
      // Regarder n'ecrit jamais : l'apercu s'ouvre, la page reste.
      expect(find.byKey(VoletEleve.cle), findsOneWidget);
      expect(find.text('temoin:/admin/eleves/:eleveId'), findsNothing);
      await tester.tap(find.byKey(VoletEleve.cleOuvrirDossier));
      await laisser(tester);
      expect(find.text('temoin:/admin/eleves/:eleveId'), findsOneWidget);
    });

    group('par famille : une carte par famille', () {
      /// Les quatorze eleves, plus une famille d'un seul eleve (f9) et un
      /// eleve sans famille.
      List<LigneEleve> avecCasLimites() {
        final LigneEleve modele = _eleves().first;
        return <LigneEleve>[
          ..._eleves(),
          LigneEleve(
            id: 'e20',
            matricule: modele.matricule,
            prenom: 'Samir',
            nom: 'Seul',
            genre: 'male',
            mineur: true,
            photo: true,
            phase: PhaseEleve.enClasse,
            signaux: const <SignalEleve>[],
            classe: _eleves()[1].classe,
            famille: const MarqueFamille(
              id: 'f9',
              nom: 'Seul',
              membres: 1,
              couleur: 2,
            ),
            entreLe: DateTime(2026, 9, 20),
          ),
          LigneEleve(
            id: 'e21',
            matricule: modele.matricule,
            prenom: 'Orphe',
            nom: 'Isole',
            genre: 'male',
            mineur: false,
            photo: true,
            phase: PhaseEleve.accepteSansClasse,
            signaux: const <SignalEleve>[],
            classe: null,
            famille: null,
            entreLe: DateTime(2026, 9, 21),
          ),
        ];
      }

      Future<void> monterParFamille(
        WidgetTester tester, {
        double largeur = 1440,
        double hauteur = 2400,
        TextDirection? direction,
        double echelle = 1,
      }) async {
        await _monterEleves(
          tester,
          eleves: FauxEleves(eleves: avecCasLimites()),
          largeur: largeur,
          hauteur: hauteur,
          direction: direction,
          echelle: echelle,
        );
        await tester.tap(find.byKey(ElevesPage.cleParFamille));
        await laisser(tester);
      }

      for (final (int n, String attendu) in <(int, String)>[
        (1, '1 élève affiché sur 1'),
        (3, '3 élèves affichés sur 3'),
      ]) {
        testWidgets('pied de liste : pluriel juste pour $n', (tester) async {
          await _monterEleves(
            tester,
            eleves: FauxEleves(eleves: _eleves().take(n).toList()),
            largeur: 1440,
            hauteur: 1200,
          );
          await tester.tap(find.byKey(ElevesPage.cleParFamille));
          await laisser(tester);
          expect(find.text(attendu), findsOneWidget);
          expect(find.textContaining('1 élèves'), findsNothing);
        });
      }

      testWidgets('une carte par famille, une famille absente a la sienne', (
        tester,
      ) async {
        await monterParFamille(tester);
        for (final String id in <String>['f0', 'f1', 'f2', 'f3', 'f4', 'f9']) {
          expect(find.byKey(ElevesPage.cleGroupe(id)), findsOneWidget);
        }
        final Finder sans = find.byKey(ElevesPage.cleGroupe('sans'));
        expect(sans, findsOneWidget);
        expect(
          find.descendant(of: sans, matching: find.text(e.sansFamille)),
          findsOneWidget,
        );
        expect(find.byKey(ElevesPage.cleLigne('e21')), findsOneWidget);
      });

      testWidgets('plus de « Voir la famille » ni de pli, un pluriel juste', (
        tester,
      ) async {
        await monterParFamille(tester);
        expect(find.textContaining('Voir la famille'), findsNothing);
        expect(find.textContaining(' · '), findsNothing);
        final Finder f0 = find.byKey(ElevesPage.cleGroupe('f0'));
        expect(
          find.descendant(
            of: f0,
            matching: find.text(e.familleNom(nom: 'Diop')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: f0, matching: find.text('3 élèves')),
          findsOneWidget,
        );
        final Finder f9 = find.byKey(ElevesPage.cleGroupe('f9'));
        expect(
          find.descendant(of: f9, matching: find.text('1 élève')),
          findsOneWidget,
        );
        expect(find.text('1 élèves'), findsNothing);
      });

      testWidgets('l’en-tete ouvre la famille', (tester) async {
        await monterParFamille(tester);
        await tester.tap(
          find.descendant(
            of: find.byKey(ElevesPage.cleGroupe('f0')),
            matching: find.text(e.familleNom(nom: 'Diop')),
          ),
        );
        await laisser(tester);
        expect(find.text('temoin:/admin/familles/:foyerId'), findsOneWidget);
      });

      testWidgets('une ligne ouvre le dossier de l’eleve', (tester) async {
        await monterParFamille(tester);
        await tester.tap(find.byKey(ElevesPage.cleLigne('e1')));
        await laisser(tester);
        expect(find.byKey(VoletEleve.cle), findsOneWidget);
        await tester.tap(find.byKey(VoletEleve.cleOuvrirDossier));
        await laisser(tester);
        expect(find.text('temoin:/admin/eleves/:eleveId'), findsOneWidget);
      });

      testWidgets('l’en-tete de « Sans famille » n’ouvre rien', (tester) async {
        await monterParFamille(tester);
        await tester.tap(
          find.descendant(
            of: find.byKey(ElevesPage.cleGroupe('sans')),
            matching: find.text(e.sansFamille),
          ),
        );
        await laisser(tester);
        expect(find.textContaining('temoin:'), findsNothing);
        expect(find.byKey(ElevesPage.cleGroupe('sans')), findsOneWidget);
      });

      testWidgets('ni « Sans classe » sous la pastille sans date, la classe '
          'quand il y en a une', (tester) async {
        await monterParFamille(tester);
        final Finder ligne0 = find.byKey(ElevesPage.cleLigne('e0'));
        // Point 2 du verificateur de #951 : la pastille dit la situation ;
        // la phrase ne s'ajoute que si elle porte une date ou une classe.
        expect(
          find.descendant(of: ligne0, matching: find.text(e.sansClasse)),
          findsNothing,
        );
        final Finder ligne1 = find.byKey(ElevesPage.cleLigne('e1'));
        expect(
          find.descendant(
            of: ligne1,
            matching: find.text('Lettres, samedi 10 h'),
          ),
          findsOneWidget,
        );
        // La classe porte « En classe » : la phase n'est pas redite.
        expect(
          find.descendant(of: ligne1, matching: find.text(e.phase.enClasse)),
          findsNothing,
        );
      });

      /// Le nombre de rangees distinctes des sept cartes.
      int rangees(WidgetTester tester) =>
          <String>['f0', 'f1', 'f2', 'f3', 'f4', 'f9', 'sans']
              .map(
                (String id) =>
                    tester.getTopLeft(find.byKey(ElevesPage.cleGroupe(id))).dy,
              )
              .toSet()
              .length;

      testWidgets(
        'grille : trois colonnes a 1440 (sept cartes, trois rangees)',
        (tester) async {
          await monterParFamille(tester);
          expect(rangees(tester), 3);
        },
      );

      testWidgets('grille : deux colonnes a 1280 (quatre rangees)', (
        tester,
      ) async {
        await monterParFamille(tester, largeur: 1280);
        expect(rangees(tester), 4);
      });

      testWidgets('une colonne a 390, la carte prend la largeur', (
        tester,
      ) async {
        await monterParFamille(tester, largeur: 390, hauteur: 6000);
        expect(rangees(tester), 7);
        expect(
          tester.getSize(find.byKey(ElevesPage.cleGroupe('f0'))).width,
          greaterThan(300),
        );
      });

      for (final double largeur in <double>[390, 1280, 1440]) {
        testWidgets('aucun debordement a $largeur', (tester) async {
          await monterParFamille(tester, largeur: largeur, hauteur: 6000);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('320 px, texte x2 : aucun debordement', (tester) async {
        await monterParFamille(tester, largeur: 320, hauteur: 8000, echelle: 2);
        expect(tester.takeException(), isNull);
      });

      testWidgets('arabe : aucun debordement, de droite a gauche', (
        tester,
      ) async {
        _enArabe();
        await monterParFamille(
          tester,
          direction: TextDirection.rtl,
          hauteur: 6000,
        );
        expect(tester.takeException(), isNull);
        await monterParFamille(
          tester,
          largeur: 1440,
          direction: TextDirection.rtl,
        );
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('« Supprimer ce compte » : le geste de l\u2019ancienne page '
        'Comptes, confirme, avec le profil de l\u2019eleve', (tester) async {
      final _PortRetraits port = _PortRetraits();
      await monterRecrutement(
        tester,
        chemin: '/admin/eleves',
        ecran: (_) => const ElevesPage(),
        surcharges: _surcharges(retraits: port),
        largeur: 1440,
        hauteur: 900,
      );
      await tester.tap(find.byType(MenuActions).first);
      await laisser(tester);
      await tester.tap(find.text('Supprimer ce compte'));
      await laisser(tester);
      // La confirmation dit de qui il s'agit ; rien n'est parti avant.
      expect(port.envois, isEmpty);
      await tester.tap(find.text('Supprimer le compte').last);
      await laisser(tester);
      expect(port.envois.single, <String>['e0']);
    });

    testWidgets('« Supprimer ce compte » de bout en bout : menu de la ligne, '
        'confirmation, double verification, le serveur recoit le bon '
        'identifiant une seule fois', (tester) async {
      final _PortRetraits port = _PortRetraits()..refusAvant = 1;
      final _PortMfa mfa = _PortMfa();
      await monterRecrutement(
        tester,
        chemin: '/admin/eleves',
        ecran: (_) => const ElevesPage(),
        surcharges: <Override>[
          ..._surcharges(retraits: port),
          portMfaProvider.overrideWithValue(mfa),
          sessionProvider.overrideWith(_SessionDirection.new),
        ],
        largeur: 1440,
        hauteur: 900,
      );
      await tester.tap(find.byType(MenuActions).first);
      await laisser(tester);
      await tester.tap(find.text('Supprimer ce compte'));
      await laisser(tester);
      expect(port.appels, 0);
      await tester.tap(find.text('Supprimer le compte').last);
      await laisser(tester);
      // Le serveur a refuse (aal1) : le code est demande, rien n'a ete accepte.
      expect(port.appels, 1);
      expect(port.envois, isEmpty);
      expect(find.text('Code de vérification'), findsWidgets);
      await tester.enterText(find.byKey(CleDoubleVerification.champ), '123456');
      await tester.tap(find.byKey(CleDoubleVerification.confirmer));
      await laisser(tester);
      expect(mfa.codes, <String>['123456']);
      expect(port.appels, 2);
      expect(port.envois, hasLength(1));
      expect(port.envois.single, <String>['e0']);
    });

    testWidgets(
      '« Supprimer ce compte » : annuler la confirmation n\u2019envoie '
      'rien',
      (tester) async {
        final _PortRetraits port = _PortRetraits();
        await monterRecrutement(
          tester,
          chemin: '/admin/eleves',
          ecran: (_) => const ElevesPage(),
          surcharges: _surcharges(retraits: port),
          largeur: 1440,
          hauteur: 900,
        );
        await tester.tap(find.byType(MenuActions).first);
        await laisser(tester);
        await tester.tap(find.text('Supprimer ce compte'));
        await laisser(tester);
        await tester.tap(find.text(t.admin.comptes.retrait.rester).last);
        await laisser(tester);
        expect(port.appels, 0);
      },
    );

    Finder caseDe(LigneEleve e) => find.byWidgetPredicate(
      (Widget w) =>
          w is CaseACocher &&
          w.libelle ==
              t.commun.listes.cocherLigne(objet: nomComplet(e.prenom, e.nom)),
    );

    Future<_PortRetraits> monterAvecRetraits(
      WidgetTester tester, {
      int refusAvant = 0,
      _PortMfa? mfa,
      FauxEleves? faux,
    }) async {
      final _PortRetraits port = _PortRetraits()..refusAvant = refusAvant;
      await monterRecrutement(
        tester,
        chemin: '/admin/eleves',
        ecran: (_) => const ElevesPage(),
        surcharges: <Override>[
          ..._surcharges(retraits: port, eleves: faux),
          if (mfa != null) portMfaProvider.overrideWithValue(mfa),
          if (mfa != null) sessionProvider.overrideWith(_SessionDirection.new),
        ],
        largeur: 1440,
        hauteur: 900,
      );
      return port;
    }

    testWidgets(
      'suppression groupee : deux eleves coches, « Supprimer » part '
      'une fois avec les deux, apres la confirmation ; la page dit le bilan',
      (tester) async {
        final List<LigneEleve> lignes = _eleves();
        final _PortRetraits port = await monterAvecRetraits(tester);
        await tester.tap(caseDe(lignes[0]));
        await laisser(tester);
        await tester.tap(caseDe(lignes[1]));
        await laisser(tester);
        expect(find.byKey(ElevesPage.cleBarreSelection), findsOneWidget);
        await tester.tap(find.byKey(ElevesPage.cleSupprimerSelection));
        await laisser(tester);
        expect(port.envois, isEmpty);
        await tester.tap(
          find.text(t.admin.comptes.retrait.supprimerSelection(n: 2)).last,
        );
        await laisser(tester);
        expect(port.envois.single.toSet(), <String>{'e0', 'e1'});
        expect(find.byKey(cleBilanSuppression), findsOneWidget);
        expect(find.byKey(ElevesPage.cleBarreSelection), findsNothing);
      },
    );

    testWidgets('suppression groupee de bout en bout : 2 lignes cochees, '
        '« Supprimer », confirmation, double verification, un seul appel '
        'accepte avec les 2 identifiants', (tester) async {
      final List<LigneEleve> lignes = _eleves();
      final _PortMfa mfa = _PortMfa();
      final _PortRetraits port = await monterAvecRetraits(
        tester,
        refusAvant: 1,
        mfa: mfa,
      );
      await tester.tap(caseDe(lignes[2]));
      await laisser(tester);
      await tester.tap(caseDe(lignes[3]));
      await laisser(tester);
      await tester.tap(find.byKey(ElevesPage.cleSupprimerSelection));
      await laisser(tester);
      expect(port.appels, 0);
      await tester.tap(
        find.text(t.admin.comptes.retrait.supprimerSelection(n: 2)).last,
      );
      await laisser(tester);
      expect(port.appels, 1);
      expect(port.envois, isEmpty);
      await tester.enterText(find.byKey(CleDoubleVerification.champ), '123456');
      await tester.tap(find.byKey(CleDoubleVerification.confirmer));
      await laisser(tester);
      expect(mfa.codes, <String>['123456']);
      expect(port.appels, 2);
      expect(port.envois, hasLength(1));
      expect(port.envois.single.toSet(), <String>{'e2', 'e3'});
    });

    testWidgets(
      'suppression groupee : 60 eleves, la case d\u2019en-tete retient '
      'la seule page affichee, la barre dit ce nombre',
      (tester) async {
        final List<LigneEleve> beaucoup = <LigneEleve>[
          for (int i = 0; i < 60; i++)
            LigneEleve(
              id: 'x$i',
              matricule: 'RA-26-${9000 + i}',
              prenom: 'Eleve$i',
              nom: 'Essai',
              genre: 'female',
              mineur: true,
              photo: true,
              phase: PhaseEleve.enClasse,
              signaux: const <SignalEleve>[],
            ),
        ];
        await monterAvecRetraits(tester, faux: FauxEleves(eleves: beaucoup));
        await tester.tap(
          find.byWidgetPredicate(
            (Widget w) =>
                w is CaseACocher && w.libelle == t.commun.listes.cocherPage,
          ),
        );
        await laisser(tester);
        const int n = 60;
        expect(find.text(t.ge.eleves.choisis(n: n)), findsOneWidget);
        expect(
          find.text(t.admin.comptes.retrait.supprimerSelection(n: n)),
          findsOneWidget,
        );
      },
    );

    testWidgets('suppression groupee : changer de tri garde la selection, '
        'changer de vue la vide', (tester) async {
      final List<LigneEleve> lignes = _eleves();
      await monterAvecRetraits(tester);
      await tester.tap(caseDe(lignes[0]));
      await laisser(tester);
      expect(find.byKey(ElevesPage.cleBarreSelection), findsOneWidget);
      await tester.tap(find.byKey(ElevesPage.cleParFamille));
      await laisser(tester);
      await tester.tap(find.byKey(ElevesPage.cleParFamille));
      await laisser(tester);
      expect(find.byKey(ElevesPage.cleBarreSelection), findsOneWidget);
      await choisirSection(tester, t.ge.eleves.vue.aPlacer);
      await laisser(tester);
      expect(find.byKey(ElevesPage.cleBarreSelection), findsNothing);
      expect(find.byKey(ElevesPage.cleSupprimerSelection), findsNothing);
    });

    testWidgets('vide : une phrase, pas un tableau vide', (tester) async {
      await _monterEleves(
        tester,
        eleves: FauxEleves(),
        largeur: 1440,
        hauteur: 900,
      );
      expect(find.text(e.vide), findsOneWidget);
    });

    testWidgets('chargement : un squelette, aucune ligne', (tester) async {
      final Completer<void> c = Completer<void>();
      await _monterEleves(
        tester,
        eleves: FauxEleves(eleves: _eleves(), retenue: c),
        largeur: 1440,
        hauteur: 900,
      );
      expect(find.byKey(ElevesPage.cleLigne('e0')), findsNothing);
      c.complete();
      await laisser(tester);
      expect(find.byKey(ElevesPage.cleLigne('e0')), findsOneWidget);
    });

    testWidgets('erreur : la phrase dit quoi faire, Reessayer relit', (
      tester,
    ) async {
      await _monterEleves(
        tester,
        eleves: FauxEleves(erreurLecture: StateError('hors service')),
        largeur: 1440,
        hauteur: 900,
      );
      expect(find.text(e.erreur), findsOneWidget);
    });

    testWidgets('hors ligne : le bandeau de la page, la liste reste', (
      tester,
    ) async {
      await _monterEleves(tester, largeur: 1440, hauteur: 900, horsLigne: true);
      expect(find.text('Amine Diop'), findsWidgets);
    });

    for (final double largeur in <double>[1280, 1366, 1440]) {
      testWidgets('au moins 10 lignes entieres a $largeur x 900', (
        tester,
      ) async {
        await _monterEleves(tester, largeur: largeur, hauteur: 900);
        final int n = _lignesVisibles(tester);
        // ignore: avoid_print
        print('LIGNES-VISIBLES $largeur x 900 : $n');
        expect(n, greaterThanOrEqualTo(10));
      });
    }

    testWidgets('320 px, texte x2 : aucun debordement, aucun mot coupe', (
      tester,
    ) async {
      await _monterEleves(tester, largeur: 320, echelle: 2);
      expect(tester.takeException(), isNull);
      verifierEcranSansMotCoupe(tester);
    });

    testWidgets('arabe, 390 px : de droite a gauche, sans debordement', (
      tester,
    ) async {
      _enArabe();
      await _monterEleves(tester, direction: TextDirection.rtl);
      expect(tester.takeException(), isNull);
    });
  });

  group('recherche : le champ reste, la liste d’avant reste', () {
    final Finder champ = find.byKey(const ValueKey<String>('eleves-recherche'));

    Future<_FauxElevesLent> monter(
      WidgetTester tester, {
      double largeur = 390,
      double hauteur = 1400,
      bool retenir = false,
    }) async {
      final _FauxElevesLent faux = _FauxElevesLent(eleves: _eleves());
      if (retenir) faux.bloc = Completer<void>();
      await _monterEleves(
        tester,
        eleves: faux,
        largeur: largeur,
        hauteur: hauteur,
      );
      return faux;
    }

    Future<void> taper(WidgetTester tester, String texte) async {
      await tester.enterText(champ, texte);
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('trois lettres : le champ n’est pas detruit, le focus reste', (
      tester,
    ) async {
      final _FauxElevesLent faux = await monter(tester, retenir: true);
      await tester.showKeyboard(champ);
      final Element avant = tester.element(champ);
      final FocusNode? noeud = FocusManager.instance.primaryFocus;
      expect(noeud, isNotNull);
      await taper(tester, 'c');
      await taper(tester, 'ca');
      await taper(tester, 'cam');
      // La recherche part (500 ms), reste en attente : la page ne passe pas
      // par le squelette, le champ est le meme et garde le focus.
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(Skeleton), findsNothing);
      expect(faux.recherches, <String>['cam']);
      expect(tester.element(champ), same(avant));
      expect(FocusManager.instance.primaryFocus, same(noeud));
      expect(noeud!.hasFocus, isTrue);
      faux.bloc!.complete();
      await laisser(tester);
      expect(tester.element(champ), same(avant));
      expect(FocusManager.instance.primaryFocus, same(noeud));
      expect(noeud.hasFocus, isTrue);
    });

    testWidgets('la liste d’avant reste visible pendant le chargement', (
      tester,
    ) async {
      final _FauxElevesLent faux = await monter(tester, retenir: true);
      await laisser(tester);
      expect(find.byKey(ElevesPage.cleLigne('e0')), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('barre-rechargement')),
        findsNothing,
      );
      await taper(tester, 'cam');
      await tester.pump(const Duration(milliseconds: 600));
      // En attente de la reponse : la liste d'avant, une barre fine, aucun
      // squelette.
      expect(faux.recherches, <String>['cam']);
      expect(find.byKey(ElevesPage.cleLigne('e0')), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('barre-rechargement')),
        findsOneWidget,
      );
      faux.bloc!.complete();
      await laisser(tester);
      expect(
        find.byKey(const ValueKey<String>('barre-rechargement')),
        findsNothing,
      );
      // Seuls les Camara restent.
      expect(find.byKey(ElevesPage.cleLigne('e2')), findsOneWidget);
      expect(find.byKey(ElevesPage.cleLigne('e0')), findsNothing);
    });

    testWidgets('une seule requete apres la pause de frappe', (tester) async {
      final _FauxElevesLent faux = await monter(tester);
      for (final String s in <String>['c', 'ca', 'cam', 'cama']) {
        await taper(tester, s);
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(faux.recherches, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      await laisser(tester);
      expect(faux.recherches, <String>['cama']);
    });

    testWidgets('en dessous de deux lettres, rien ne part', (tester) async {
      final _FauxElevesLent faux = await monter(tester);
      await taper(tester, 'c');
      await tester.pump(const Duration(milliseconds: 900));
      expect(faux.recherches, isEmpty);
    });

    testWidgets('la touche « Rechercher » du clavier envoie tout de suite', (
      tester,
    ) async {
      final _FauxElevesLent faux = await monter(tester);
      await taper(tester, 'cam');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump(const Duration(milliseconds: 50));
      expect(faux.recherches, <String>['cam']);
    });

    testWidgets('« Safi1 » : le texte reste tel quel, l’etat vide habituel', (
      tester,
    ) async {
      await monter(tester);
      await taper(tester, 'Safi1');
      await tester.pump(const Duration(milliseconds: 600));
      await laisser(tester);
      expect(find.text('Safi1'), findsOneWidget);
      expect(find.text(e.videRecherche), findsOneWidget);
    });

    for (final (double l, double h) in <(double, double)>[
      (390, 1400),
      (1280, 900),
      (1440, 900),
    ]) {
      testWidgets('recherche en cours a $l : aucun debordement', (
        tester,
      ) async {
        final _FauxElevesLent faux = await monter(
          tester,
          largeur: l,
          hauteur: h,
          retenir: true,
        );
        await taper(tester, 'cam');
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
        faux.bloc!.complete();
        await laisser(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('vue en liste : la pastille seule, sans « Sans classe » '
        'redit', (tester) async {
      await monter(tester);
      await laisser(tester);
      final Finder ligne = find.byKey(ElevesPage.cleLigne('e0'));
      expect(
        find.descendant(of: ligne, matching: find.text(e.sansClasse)),
        findsNothing,
      );
    });
  });

  group('LOT 3 : une liste par situation', () {
    LigneEleve ligne({
      PhaseEleve phase = PhaseEleve.accepteSansClasse,
      EtatEleve? etat,
      String? langue = 'francais',
      String? fuseau = 'Africa/Dakar',
      bool fuseauAConfirmer = false,
      int? annee = 2016,
      DateTime? demandeLe,
      bool photo = true,
      SituationEleve situation = SituationEleve.inconnue,
    }) => LigneEleve(
      id: 'x1',
      matricule: 'RA-26-0001',
      prenom: 'Fixture',
      nom: 'Eleve',
      genre: 'female',
      mineur: true,
      photo: photo,
      phase: phase,
      signaux: const <SignalEleve>[],
      anneeNaissance: annee,
      etat: etat,
      langue: langue,
      fuseau: fuseau,
      fuseauAConfirmer: fuseauAConfirmer,
      demandeLe: demandeLe,
      situation: situation,
    );

    test('ligne 20-21 : la ligne lit sa situation et ses champs', () {
      final LigneEleve l = LigneEleve.depuisJson(<String, dynamic>{
        'id': 'a',
        'phase': 'accepte_sans_classe',
        'situation': 'demandes',
        'demandeLe': '2026-12-01T10:00:00Z',
        'langue': 'english',
        'fuseau': 'Europe/London',
        'fuseauAConfirmer': false,
        'responsable': <String, Object?>{'id': 'r', 'nom': 'Fixture Equipe'},
        'etat': <String, Object?>{
          'phase': 'accepte_sans_classe',
          'depuis': '2026-11-20',
        },
      });
      expect(l.situation, SituationEleve.demandes);
      expect(l.demandeLe, isNotNull);
      expect(l.langue, 'english');
      expect(l.responsable, 'Fixture Equipe');
      expect(l.etat?.depuis, DateTime(2026, 11, 20));
      expect(situationDepuisSql('bloques'), SituationEleve.bloques);
      expect(situationDepuisSql('autre'), SituationEleve.inconnue);
    });

    test(
      'ligne 16 : une seule phrase, composee de ce que le serveur ecrit',
      () {
        expect(
          phraseEtat(
            EtatEleve(
              phase: PhaseEleve.enClasse,
              depuis: DateTime(2026, 10, 4),
              classe: 'Lecture, mardi 18 h',
            ),
          ),
          allOf(contains('Lecture, mardi 18 h'), contains('2026')),
        );
        expect(
          phraseEtat(
            EtatEleve(
              phase: PhaseEleve.enPause,
              depuis: DateTime(2026, 12, 1),
              jusqua: DateTime(2026, 12, 20),
            ),
          ),
          contains('20'),
        );
        expect(
          phraseEtat(
            EtatEleve(
              phase: PhaseEleve.enClasse,
              classe: 'C',
              departPrevu: DateTime(2027, 1, 31),
            ),
          ),
          contains('31'),
        );
        // Sans etat serveur, la phase seule ; jamais une date inventee.
        expect(phraseEtat(null, phase: PhaseEleve.suspendu), e.etat.bloque);
      },
    );

    test('lignes 9 et 11 : identite sans code de langue, pays seulement '
        's’il est confirme', () {
      final DateTime m = DateTime(2026, 12, 13);
      expect(
        ligneIdentite(ligne(), maintenant: m),
        '${LibellesGroupe.insecable(e.identite.age(n: 10))} · '
        '${nomLangueConnu('francais')} · Sénégal',
      );
      // Un code inconnu n'est jamais affiche.
      expect(nomLangueConnu('zz'), isNull);
      expect(
        ligneIdentite(ligne(langue: 'zz'), maintenant: m),
        isNot(contains('zz')),
      );
      // Fuseau par defaut non confirme : aucun pays affiche (ligne 73).
      expect(
        ligneIdentite(
          ligne(fuseau: 'Europe/Paris', fuseauAConfirmer: true),
          maintenant: m,
        ),
        isNot(contains('France')),
      );
      expect(
        ligneIdentite(ligne(annee: null), maintenant: m),
        startsWith(e.enfant),
      );
    });

    test('ligne 80 : absences repetees et seances a rattraper ont un nom', () {
      expect(
        libelleSignal(SignalEleve.absencesRepetees),
        e.signal.absencesRepetees,
      );
      expect(
        libelleSignal(SignalEleve.seanceARattraper),
        e.signal.seanceARattraper,
      );
    });

    test('compteurs : eleves.situations lus une fois', () {
      final CompteursGestion c = CompteursGestion.depuisJson(<String, Object?>{
        'eleves': <String, Object?>{
          'sansClasse': 5,
          'situations': <String, Object?>{
            'aPlacer': 3,
            'demandes': 2,
            'bloques': 1,
            'enClasse': 40,
            'enPause': 4,
            'partis': 9,
            'tous': 50,
          },
        },
      });
      expect(c.situations.aPlacer, 3);
      expect(c.situations.bloques, 1);
      expect(c.situations.tous, 50);
      expect(
        CompteursGestion.depuisJson(const <String, Object?>{}).situations.vide,
        isTrue,
      );
    });

    testWidgets('ligne 20 : un onglet par situation, avec son nombre', (
      tester,
    ) async {
      final FauxEleves faux = FauxEleves(eleves: _eleves());
      await _monterEleves(
        tester,
        eleves: faux,
        largeur: 1440,
        hauteur: 900,
        plus: <Override>[
          compteursGestionProvider.overrideWith(
            (Ref _) async => const CompteursGestion(
              situations: SituationsEleves(
                aPlacer: 31,
                demandes: 32,
                bloques: 33,
                enClasse: 34,
                enPause: 35,
                partis: 36,
                tous: 37,
              ),
            ),
          ),
        ],
      );
      await laisser(tester);
      final SelecteurSection<VueEleves> selecteur = tester
          .widget<SelecteurSection<VueEleves>>(
            find.byKey(const ValueKey<String>('eleves-vues')),
          );
      final Map<VueEleves, int?> nombres = <VueEleves, int?>{
        for (final Segment<VueEleves> s in selecteur.sections)
          s.valeur: s.compteur,
      };
      expect(nombres, <VueEleves, int?>{
        VueEleves.tous: 37,
        VueEleves.aPlacer: 31,
        VueEleves.demandes: 32,
        VueEleves.suspendus: 33,
        VueEleves.enClasse: 34,
        VueEleves.enPause: 35,
        VueEleves.partis: 36,
      });
      expect(
        selecteur.sections.map((Segment<VueEleves> s) => s.libelle),
        containsAll(<String>[e.vue.aPlacer, e.vue.demandes, e.vue.suspendus]),
      );
      await choisirSection(tester, e.vue.demandes);
      await laisser(tester);
      expect(faux.appels.last.$1, VueEleves.demandes);
    });

    testWidgets('lignes 73 et 86 : « Fuseau a confirmer » et « Mes dossiers » '
        'filtrent au serveur', (tester) async {
      final FauxEleves faux = FauxEleves(eleves: _eleves());
      await _monterEleves(tester, eleves: faux, largeur: 1440, hauteur: 900);
      await tester.tap(find.byKey(ElevesPage.cleFuseau));
      await laisser(tester);
      expect(faux.filtres.last.fuseauAConfirmer, isTrue);
      await tester.tap(find.byKey(ElevesPage.cleMesDossiers));
      await laisser(tester);
      expect(faux.filtres.last.mesDossiers, isTrue);
      expect(faux.filtres.last.versJson()['fuseauAConfirmer'], isTrue);
    });

    testWidgets('lignes 15-17 : l’apercu dit la phrase et ce qui manque, '
        'chaque manque avec son geste ; regarder n’ecrit rien', (tester) async {
      final FauxEleves faux = FauxEleves(eleves: _eleves());
      await _monterEleves(tester, eleves: faux, largeur: 1440, hauteur: 900);
      final int appels = faux.appels.length;
      // e0 : sans classe, sans demande, sans photo.
      await tester.tap(find.byKey(ElevesPage.cleLigne('e0')));
      await laisser(tester);
      expect(find.byKey(VoletEleve.cle), findsOneWidget);
      // Sans date, la pastille suffit : pas de phrase redite (point 2).
      expect(find.byKey(VoletEleve.clePhrase), findsNothing);
      expect(find.byKey(VoletEleve.clePhoto), findsOneWidget);
      expect(find.byKey(VoletEleve.cleManqueDe('classe')), findsOneWidget);
      expect(find.byKey(VoletEleve.cleManqueDe('photo')), findsOneWidget);
      expect(find.text(e.volet.gestePlacer), findsOneWidget);
      expect(find.text(e.volet.gestePhoto), findsOneWidget);
      expect(faux.appels.length, appels, reason: 'ouvrir ne relit ni n’ecrit');
      // MANQUES-GESTES (14/12/2026) : le geste ouvre le placement lui-meme,
      // jamais le dossier (l'ancien comportement, une action fantome).
      await tester.tap(find.text(e.volet.gestePlacer));
      await laisser(tester);
      expect(find.byKey(PanneauPlacement.cle), findsOneWidget);
      expect(find.text('temoin:/admin/eleves/:eleveId'), findsNothing);
    });

    testWidgets('?volet= ouvre l’apercu de l’eleve lu', (tester) async {
      await _monterEleves(
        tester,
        largeur: 1440,
        hauteur: 900,
        page: const ElevesPage(voletInitial: 'e1'),
      );
      await laisser(tester);
      expect(find.byKey(VoletEleve.cle), findsOneWidget);
    });

    testWidgets('telephone : l’apercu est une feuille, sans debordement', (
      tester,
    ) async {
      await _monterEleves(tester, largeur: 390, hauteur: 844);
      await tester.tap(
        find
            .descendant(
              of: find.byKey(ElevesPage.cleLigne('e0')),
              matching: find.text(nomComplet(_prenoms[0], _noms[0])),
            )
            .first,
      );
      await laisser(tester);
      expect(find.byKey(VoletEleve.cle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('page Familles', () {
    Future<void> monter(
      WidgetTester tester, {
      FauxFamilles? faux,
      double largeur = 1440,
      double hauteur = 900,
    }) => monterRecrutement(
      tester,
      chemin: '/admin/familles',
      ecran: (_) => const FamillesPage(),
      autres: <String>['/admin/familles/:foyerId'],
      surcharges: _surcharges(familles: faux),
      largeur: largeur,
      hauteur: hauteur,
    );

    testWidgets('recherche : la liste d\u2019avant reste, le champ aussi', (
      tester,
    ) async {
      final _FauxFamillesLent faux = _FauxFamillesLent(familles: _familles());
      await monter(tester, faux: faux, largeur: 390, hauteur: 1400);
      await laisser(tester);
      final Finder champ = find.byKey(
        const ValueKey<String>('familles-recherche'),
      );
      await tester.showKeyboard(champ);
      final Element avant = tester.element(champ);
      final FocusNode? noeud = FocusManager.instance.primaryFocus;
      faux.bloc = Completer<void>();
      await tester.enterText(champ, 'ben');
      await tester.pump(const Duration(milliseconds: 300));
      expect(faux.recherches, isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      expect(faux.recherches, <String>['ben']);
      expect(find.byType(Skeleton), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('barre-rechargement')),
        findsOneWidget,
      );
      expect(tester.element(champ), same(avant));
      expect(FocusManager.instance.primaryFocus, same(noeud));
      faux.bloc!.complete();
      await laisser(tester);
      expect(tester.takeException(), isNull);
      expect(tester.element(champ), same(avant));
    });

    testWidgets('contenu : famille, titulaire, etat, responsable', (
      tester,
    ) async {
      await monter(tester);
      expect(find.byKey(FamillesPage.cleLigne('f0')), findsOneWidget);
      expect(find.text('Karim Diop'), findsWidgets);
      expect(find.text('Leila B.'), findsOneWidget);
      expect(find.text(f.etat.activeSignal), findsWidgets);
    });

    testWidgets('LOT 1-B (ligne 4) : « en classe » lit elevesEnClasse, '
        'jamais les eleves actifs, et le pluriel est accorde', (tester) async {
      await monter(tester);
      expect(find.text('3 élèves, 1 en classe'), findsWidgets);
      expect(find.text('3 élèves, 2 en classe'), findsOneWidget);
      expect(find.text('1 élève, aucun en classe'), findsWidgets);
      // Les eleves actifs (2 partout) ne sont plus montres « en classe ».
      expect(find.textContaining('2 en classe'), findsOneWidget);
    });

    testWidgets('une ligne ouvre la famille', (tester) async {
      await monter(tester);
      await tester.tap(find.byKey(FamillesPage.cleLigne('f0')));
      await laisser(tester);
      expect(find.text('temoin:/admin/familles/:foyerId'), findsOneWidget);
    });

    LigneFamille ligneAcces(String id, String nom, {required bool echu}) =>
        LigneFamille(
          id: id,
          nom: nom,
          etat: EtatFamille.active,
          titulairePrenom: 'Karim',
          titulaireNom: nom,
          secondAdulte: false,
          eleves: 1,
          elevesActifs: 1,
          signaux: echu ? <SignalEleve>[SignalEleve.accesEchu] : const [],
          dette: false,
          couleur: 0,
        );

    testWidgets('LOT 1-B : sans elevesEnClasse (serveur pas encore a jour), '
        'la ligne se tait au lieu de dire « aucun en classe »', (tester) async {
      final FauxFamilles faux = FauxFamilles(
        familles: <LigneFamille>[ligneAcces('a', 'Ancien', echu: false)],
      );
      await monterRecrutement(
        tester,
        chemin: '/admin/familles',
        ecran: (_) => const FamillesPage(),
        autres: <String>['/admin/familles/:foyerId'],
        surcharges: _surcharges(familles: faux),
      );
      expect(find.byKey(FamillesPage.cleLigne('a')), findsOneWidget);
      expect(find.textContaining('1 élève'), findsWidgets);
      expect(find.textContaining('en classe'), findsNothing);
    });

    testWidgets('« Acces echus » : le filtre est visible, retenu depuis '
        'l\'adresse (`?signal=acces_echu`), le serveur recoit le signal et '
        'la liste se reduit ; le relacher rend toute la liste', (tester) async {
      final FauxFamilles faux = FauxFamilles(
        familles: <LigneFamille>[
          ligneAcces('a', 'Echeance', echu: true),
          ligneAcces('b', 'Tranquille', echu: false),
        ],
      );
      await monterRecrutement(
        tester,
        chemin: '/admin/familles',
        ecran: (_) => const FamillesPage(signalInitial: 'acces_echu'),
        autres: <String>['/admin/familles/:foyerId'],
        surcharges: _surcharges(familles: faux),
      );
      final Finder pilule = find.byKey(FamillesPage.cleAccesEchus);
      expect(pilule, findsOneWidget);
      expect(find.text(f.filtreAccesEchu), findsOneWidget);
      expect(tester.widget<FilterPill>(pilule).retenue, isTrue);
      expect(faux.signauxDemandes.last, SignalEleve.accesEchu);
      expect(find.byKey(FamillesPage.cleLigne('a')), findsOneWidget);
      expect(find.byKey(FamillesPage.cleLigne('b')), findsNothing);
      // La ligne porte le mot du signal.
      expect(find.text(t.ge.eleves.signal.accesEchu), findsWidgets);
      await tester.tap(pilule);
      await laisser(tester);
      expect(faux.signauxDemandes.last, isNull);
      expect(find.byKey(FamillesPage.cleLigne('a')), findsOneWidget);
      expect(find.byKey(FamillesPage.cleLigne('b')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans signal dans l\'adresse : le filtre est la, relache, et '
        'le serveur ne recoit aucun signal', (tester) async {
      final FauxFamilles faux = FauxFamilles(
        familles: <LigneFamille>[ligneAcces('a', 'Echeance', echu: true)],
      );
      await monter(tester, faux: faux);
      expect(
        tester
            .widget<FilterPill>(find.byKey(FamillesPage.cleAccesEchus))
            .retenue,
        isFalse,
      );
      expect(faux.signauxDemandes.last, isNull);
    });

    testWidgets('suppression groupee des familles : deux familles cochees, '
        'confirmation, double verification, un seul appel accepte avec les '
        'deux comptes de titulaire', (tester) async {
      final _PortRetraits port = _PortRetraits()..refusAvant = 1;
      final _PortMfa mfa = _PortMfa();
      await monterRecrutement(
        tester,
        chemin: '/admin/familles',
        ecran: (_) => const FamillesPage(),
        autres: <String>['/admin/familles/:foyerId'],
        surcharges: <Override>[
          ..._surcharges(retraits: port),
          portMfaProvider.overrideWithValue(mfa),
          sessionProvider.overrideWith(_SessionDirection.new),
        ],
      );
      final List<LigneFamille> lignes = _familles();
      Finder caseDeF(LigneFamille l) => find.byWidgetPredicate(
        (Widget w) =>
            w is CaseACocher &&
            w.libelle == t.commun.listes.cocherLigne(objet: l.nom),
      );
      await tester.tap(caseDeF(lignes[0]));
      await laisser(tester);
      await tester.tap(caseDeF(lignes[2]));
      await laisser(tester);
      expect(find.byKey(FamillesPage.cleBarreSelection), findsOneWidget);
      await tester.tap(find.byKey(FamillesPage.cleSupprimerSelection));
      await laisser(tester);
      expect(port.appels, 0);
      await tester.tap(
        find.text(t.admin.comptes.retrait.supprimerSelection(n: 2)).last,
      );
      await laisser(tester);
      expect(port.appels, 1);
      expect(port.envois, isEmpty);
      await tester.enterText(find.byKey(CleDoubleVerification.champ), '123456');
      await tester.tap(find.byKey(CleDoubleVerification.confirmer));
      await laisser(tester);
      expect(port.appels, 2);
      expect(port.envois.single.toSet(), <String>{'tit0', 'tit2'});
      expect(find.byKey(cleBilanSuppression), findsOneWidget);
    });

    testWidgets('vide et erreur', (tester) async {
      await monter(tester, faux: FauxFamilles());
      expect(find.text(f.vide), findsOneWidget);
      await monter(
        tester,
        faux: FauxFamilles(erreurLecture: StateError('hors service')),
      );
      expect(find.text(f.erreur), findsOneWidget);
    });
  });

  group('page Famille : l’arbre', () {
    Future<void> monter(
      WidgetTester tester, {
      FauxFamilles? faux,
      FauxCapacites? capacites,
      FauxContactFamille? contact,
      double largeur = 1440,
      double hauteur = 1800,
      double echelle = 1,
      ThemeMode themeMode = ThemeMode.light,
      FicheWhatsapp? whatsapp,
      TextDirection? direction,
    }) => monterRecrutement(
      tester,
      chemin: '/admin/familles/f0',
      ecran: (_) => const FamillePage(foyerId: 'f0'),
      autres: <String>['/admin/familles', '/admin/eleves/:eleveId'],
      surcharges: _surcharges(
        familles: faux,
        capacites: capacites,
        contact: contact,
        whatsapp: whatsapp,
      ),
      largeur: largeur,
      hauteur: hauteur,
      echelle: echelle,
      themeMode: themeMode,
      direction: direction,
    );

    testWidgets('titulaire, second adulte, enfants, adulte qui apprend', (
      tester,
    ) async {
      await monter(tester);
      expect(find.byKey(ArbreFamille.cleNoeud('a1')), findsOneWidget);
      expect(find.byKey(ArbreFamille.cleNoeud('a2')), findsOneWidget);
      expect(find.byKey(ArbreFamille.cleNoeud('e1')), findsOneWidget);
      expect(find.byKey(ArbreFamille.cleNoeud('e2')), findsOneWidget);
      expect(find.byKey(ArbreFamille.cleNoeud('a3')), findsOneWidget);
      // V1-FAMILLE-GESTES (directeur, 29/11/2026) : une personne, une carte.
      // Le profil d'eleve d'un adulte qui apprend se lit DANS sa carte ; plus
      // aucune seconde carte sans nom sous la sienne.
      expect(find.byKey(ArbreFamille.cleNoeud('e3')), findsNothing);
      expect(find.byKey(ArbreFamille.cleNoeud('e100')), findsNothing);
      expect(find.text(f.page.apprend), findsOneWidget);
      expect(find.textContaining(f.page.roleTitulaire), findsOneWidget);
      expect(find.textContaining(f.page.roleSecondAdulte), findsOneWidget);
      expect(find.textContaining(f.page.roleEnfant), findsNWidgets(2));
    });

    testWidgets('un enfant ouvre son dossier', (tester) async {
      await monter(tester);
      await tester.ensureVisible(find.byKey(ArbreFamille.cleNoeud('e1')));
      await tester.tap(find.byKey(ArbreFamille.cleNoeud('e1')));
      await laisser(tester);
      expect(find.text('temoin:/admin/eleves/:eleveId'), findsOneWidget);
    });

    testWidgets('contact, echanges (nombre et date seulement) et journal', (
      tester,
    ) async {
      await monter(tester);
      expect(find.text('karim@example.org'), findsOneWidget);
      expect(find.byKey(FamillePage.cleCopier), findsOneWidget);
      expect(find.textContaining('12'), findsWidgets);
      expect(find.byKey(FamillePage.cleJournal), findsOneWidget);
      // LOT 3 (ligne 84) : le journal dit le geste en mots, comme le dossier.
      expect(find.textContaining('Placement dans une classe'), findsOneWidget);
    });

    testWidgets('contact masque : la page le dit, rien n’est invente', (
      tester,
    ) async {
      const Famille sans = Famille(
        id: 'f0',
        nom: 'Diop',
        etat: EtatFamille.active,
        couleur: 0,
        titulaire: NoeudAdulte(id: 'a1', prenom: 'Karim', nom: 'Diop'),
        enfants: <NoeudEnfant>[],
        autresAdultes: <NoeudAdulte>[],
        journal: <LigneJournal>[],
        echanges: EchangesEnseignant(nombre: 0),
      );
      await monter(
        tester,
        faux: FauxFamilles(arbres: <String, Famille>{'f0': sans}),
        // Le serveur seul dit que le contact est masque (les droits).
        whatsapp: const FicheWhatsapp(masque: true),
      );
      expect(find.text(f.page.contactMasque), findsOneWidget);
      expect(find.text(f.page.echangesAucun), findsOneWidget);
      expect(find.text(f.page.journalVide), findsOneWidget);
    });

    // LOT 5A (revue du 14/12) : un titulaire sans courriel ni numero n'est
    // pas un contact masque : le composant WhatsApp est la, avec « Demander
    // le numero » quand le serveur le permet.
    testWidgets(
      'titulaire sans contact : le composant WhatsApp, pas « masque »',
      (tester) async {
        const Famille sans = Famille(
          id: 'f0',
          nom: 'Diop',
          etat: EtatFamille.active,
          couleur: 0,
          titulaire: NoeudAdulte(id: 'a1', prenom: 'Karim', nom: 'Diop'),
          enfants: <NoeudEnfant>[],
          autresAdultes: <NoeudAdulte>[],
          journal: <LigneJournal>[],
          echanges: EchangesEnseignant(nombre: 0),
        );
        await monter(
          tester,
          faux: FauxFamilles(arbres: <String, Famille>{'f0': sans}),
          whatsapp: const FicheWhatsapp(
            candidatureId: 'c1',
            peutDemander: true,
            peutAjouter: true,
          ),
        );
        expect(find.text(f.page.contactMasque), findsNothing);
        expect(find.byKey(LigneWhatsappDirection.cleLigne), findsOneWidget);
        expect(find.byKey(LigneWhatsappDirection.cleDemander), findsOneWidget);
      },
    );

    Future<void> ouvrirFeuille(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(FamillePage.cleEcrire));
      await tester.tap(find.byKey(FamillePage.cleEcrire));
      await laisser(tester);
    }

    testWidgets('« Supprimer ce compte » : le compte du titulaire, confirme', (
      tester,
    ) async {
      final _PortRetraits port = _PortRetraits();
      await monterRecrutement(
        tester,
        chemin: '/admin/familles/f0',
        ecran: (_) => const FamillePage(foyerId: 'f0'),
        autres: <String>['/admin/familles', '/admin/eleves/:eleveId'],
        surcharges: _surcharges(retraits: port),
        largeur: 1440,
        hauteur: 1800,
      );
      await tester.tap(find.byType(MenuActions).first);
      await laisser(tester);
      await tester.tap(find.text('Supprimer ce compte'));
      await laisser(tester);
      expect(port.envois, isEmpty);
      await tester.tap(find.text('Supprimer le compte').last);
      await laisser(tester);
      expect(port.envois.single, <String>['a1']);
    });

    testWidgets('« Supprimer ce compte » de bout en bout depuis l\u2019en-tete '
        'de la famille : confirmation, double verification, le titulaire, une '
        'seule fois', (tester) async {
      final _PortRetraits port = _PortRetraits()..refusAvant = 1;
      final _PortMfa mfa = _PortMfa();
      await monterRecrutement(
        tester,
        chemin: '/admin/familles/f0',
        ecran: (_) => const FamillePage(foyerId: 'f0'),
        autres: <String>['/admin/familles', '/admin/eleves/:eleveId'],
        surcharges: <Override>[
          ..._surcharges(retraits: port),
          portMfaProvider.overrideWithValue(mfa),
          sessionProvider.overrideWith(_SessionDirection.new),
        ],
        largeur: 1440,
        hauteur: 1800,
      );
      await tester.tap(find.byType(MenuActions).first);
      await laisser(tester);
      await tester.tap(find.text('Supprimer ce compte'));
      await laisser(tester);
      expect(port.appels, 0);
      await tester.tap(find.text('Supprimer le compte').last);
      await laisser(tester);
      expect(port.appels, 1);
      expect(port.envois, isEmpty);
      await tester.enterText(find.byKey(CleDoubleVerification.champ), '654321');
      await tester.tap(find.byKey(CleDoubleVerification.confirmer));
      await laisser(tester);
      expect(mfa.codes, <String>['654321']);
      expect(port.appels, 2);
      expect(port.envois.single, <String>['a1']);
    });

    testWidgets('e-mail : sans la capacite, aucun bouton', (tester) async {
      await monter(tester, capacites: FauxCapacites.aucune());
      expect(find.byKey(FamillePage.cleEcrire), findsNothing);
    });

    testWidgets('e-mail : la feuille envoie un e-mail avec une cle', (
      tester,
    ) async {
      final FauxContactFamille faux = FauxContactFamille();
      await monter(tester, contact: faux);
      await ouvrirFeuille(tester);
      expect(find.text(f.ecrire.titre), findsWidgets);
      await tester.enterText(find.byType(TextField).at(0), 'Rentree');
      await tester.enterText(
        find.byType(TextField).at(1),
        'Bonjour, le cours reprend lundi.',
      );
      await tester.tap(find.byKey(FeuilleEcrireFamille.cleEnvoyer));
      await laisser(tester);
      expect(faux.envois.length, 1);
      expect(faux.envois.single.foyer, 'f0');
      expect(faux.envois.single.sujet, 'Rentree');
      expect(faux.envois.single.cle.length, greaterThanOrEqualTo(8));
      expect(find.text(f.ecrire.envoye), findsOneWidget);
    });

    testWidgets('e-mail : champs vides, rien ne part', (tester) async {
      final FauxContactFamille faux = FauxContactFamille();
      await monter(tester, contact: faux);
      await ouvrirFeuille(tester);
      await tester.tap(find.byKey(FeuilleEcrireFamille.cleEnvoyer));
      await laisser(tester);
      expect(faux.envois, isEmpty);
      expect(find.text(f.ecrire.champsRequis), findsOneWidget);
    });

    testWidgets('e-mail : envoi non confirme, la feuille reste', (
      tester,
    ) async {
      await monter(
        tester,
        contact: FauxContactFamille(erreur: StateError('reseau')),
      );
      await ouvrirFeuille(tester);
      await tester.enterText(find.byType(TextField).at(0), 'S');
      await tester.enterText(find.byType(TextField).at(1), 'M');
      await tester.tap(find.byKey(FeuilleEcrireFamille.cleEnvoyer));
      await laisser(tester);
      expect(find.text(f.ecrire.nonConfirme), findsOneWidget);
    });

    testWidgets('introuvable et erreur', (tester) async {
      await monter(tester, faux: FauxFamilles());
      expect(find.text(f.page.introuvable), findsOneWidget);
      await monter(
        tester,
        faux: FauxFamilles(erreurLecture: StateError('hors service')),
      );
      expect(find.text(f.page.erreur), findsOneWidget);
    });

    // LOT 5A (revue du 14/12) : la page Famille et son composant WhatsApp
    // (demande faite la veille, gestes offerts).
    group('captures LOT 5A famille', skip: dossierCapture == null, () {
      setUpAll(() async {
        await chargerPolicesDuDepot();
        await LocaleSettings.setLocale(AppLocale.ar);
        await LocaleSettings.setLocale(AppLocale.fr);
      });
      setUp(masquerRubanDebug);
      for (final (String l, AppLocale langue, double largeur, double hauteur)
          in <(String, AppLocale, double, double)>[
            ('fr', AppLocale.fr, 390, 2400),
            ('fr', AppLocale.fr, 1280, 1500),
            ('ar', AppLocale.ar, 1280, 1500),
          ]) {
        testWidgets('lot5a famille $l ${largeur.toInt()}', (tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await monter(
            tester,
            largeur: largeur,
            hauteur: hauteur,
            direction: l == 'ar' ? TextDirection.rtl : null,
            whatsapp: FicheWhatsapp(
              candidatureId: 'c1',
              demande: (par: 'Amina K.', le: DateTime.utc(2026, 12, 13, 17)),
              peutDemander: true,
              peutAjouter: true,
            ),
          );
          // ignore: avoid_print
          print(
            'PNG ${await capturerVue(tester, 'lot5a_famille_${l}_${largeur.toInt()}')}',
          );
        });
      }
    });

    testWidgets('320 px, texte x2 : aucun debordement', (tester) async {
      await monter(tester, largeur: 320, echelle: 2);
      expect(tester.takeException(), isNull);
      verifierEcranSansMotCoupe(tester);
    });
  });

  group('captures R3', skip: dossierCapture == null, () {
    Future<void> prendre(WidgetTester tester, String nom) async {
      // ignore: avoid_print
      print('PNG ${await capturerVue(tester, nom)}');
    }

    for (final (String nom, double l, double h) in <(String, double, double)>[
      ('fr_1440', 1440, 900),
      ('fr_1280', 1280, 800),
      ('fr_390', 390, 1500),
    ]) {
      testWidgets('eleves $nom', (tester) async {
        await _monterEleves(tester, largeur: l, hauteur: h);
        await prendre(tester, 'eleves_$nom');
      });
      testWidgets('familles $nom', (tester) async {
        await monterRecrutement(
          tester,
          chemin: '/admin/familles',
          ecran: (_) => const FamillesPage(),
          surcharges: _surcharges(),
          largeur: l,
          hauteur: h,
        );
        await prendre(tester, 'familles_$nom');
      });
      testWidgets('famille $nom', (tester) async {
        await monterRecrutement(
          tester,
          chemin: '/admin/familles/f0',
          ecran: (_) => const FamillePage(foyerId: 'f0'),
          surcharges: _surcharges(),
          largeur: l,
          hauteur: h < 1200 ? 1500 : h,
        );
        await prendre(tester, 'famille_arbre_$nom');
      });
    }

    testWidgets('recherche en cours 390 : liste d’avant, barre, clavier', (
      tester,
    ) async {
      final _FauxElevesLent faux = _FauxElevesLent(eleves: _eleves())
        ..bloc = Completer<void>();
      await _monterEleves(tester, eleves: faux, largeur: 390, hauteur: 844);
      await laisser(tester);
      await prendre(tester, 'eleves_liste_fr_390');
      await tester.showKeyboard(
        find.byKey(const ValueKey<String>('eleves-recherche')),
      );
      // Le clavier est simule par sa hauteur seulement (pas d'image de touches).
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(
        find.byKey(const ValueKey<String>('eleves-recherche')),
        'cam',
      );
      await tester.pump(const Duration(milliseconds: 700));
      await prendre(tester, 'eleves_recherche_en_cours_fr_390');
    });

    for (final (String nom, double l, double h) in <(String, double, double)>[
      ('fr_1440', 1440, 1000),
      ('fr_1280', 1280, 1000),
      ('fr_390', 390, 2600),
    ]) {
      testWidgets('eleves par famille $nom', (tester) async {
        await _monterEleves(tester, largeur: l, hauteur: h);
        await tester.tap(find.byKey(ElevesPage.cleParFamille));
        await laisser(tester);
        await prendre(tester, 'eleves_par_famille_$nom');
      });
    }

    testWidgets('eleves ar 390', (tester) async {
      _enArabe();
      await _monterEleves(tester, direction: TextDirection.rtl, hauteur: 1500);
      await prendre(tester, 'eleves_ar_390');
    });

    testWidgets('famille ar 390', (tester) async {
      _enArabe();
      await monterRecrutement(
        tester,
        chemin: '/admin/familles/f0',
        ecran: (_) => const FamillePage(foyerId: 'f0'),
        surcharges: _surcharges(),
        largeur: 390,
        hauteur: 1800,
        direction: TextDirection.rtl,
      );
      await prendre(tester, 'famille_arbre_ar_390');
    });

    testWidgets('eleves sombre 1440', (tester) async {
      await _monterEleves(
        tester,
        largeur: 1440,
        hauteur: 900,
        themeMode: ThemeMode.dark,
      );
      await prendre(tester, 'eleves_sombre_1440');
    });

    testWidgets('famille sombre 1440', (tester) async {
      await monterRecrutement(
        tester,
        chemin: '/admin/familles/f0',
        ecran: (_) => const FamillePage(foyerId: 'f0'),
        surcharges: _surcharges(),
        largeur: 1440,
        hauteur: 1500,
        themeMode: ThemeMode.dark,
      );
      await prendre(tester, 'famille_arbre_sombre_1440');
    });
  });

  // LOT 1-B (13/12/2026) : la colonne Eleves de la page Familles lit
  // elevesEnClasse et accorde le pluriel. Captures dans
  // docs/current/captures/E2E/LOT1B-MOTEUR/ (CAPTURE_DIR). Noms fictifs.
  group('captures LOT1B-MOTEUR familles', skip: dossierCapture == null, () {
    setUp(masquerRubanDebug);
    for (final (String nom, double l, double h) in <(String, double, double)>[
      ('390', 390, 844),
      ('1280', 1280, 800),
      ('1440', 1440, 900),
    ]) {
      testWidgets('familles en classe $nom', (tester) async {
        await monterRecrutement(
          tester,
          chemin: '/admin/familles',
          ecran: (_) => const FamillesPage(),
          surcharges: _surcharges(),
          largeur: l,
          hauteur: h,
        );
        // ignore: avoid_print
        print('PNG ${await capturerVue(tester, 'familles_en_classe_$nom')}');
      });
    }
  });

  // LOT 3 (13/12/2026) : la page Eleves par situation et le volet d'apercu.
  // Captures dans docs/current/captures/E2E/LOT3-ELEVES/ (CAPTURE_DIR). Noms
  // fictifs.
  group('captures LOT3-ELEVES', skip: dossierCapture == null, () {
    setUp(masquerRubanDebug);
    final List<Override> compteurs = <Override>[
      compteursGestionProvider.overrideWith(
        (Ref _) async => const CompteursGestion(
          situations: SituationsEleves(
            aPlacer: 3,
            demandes: 2,
            bloques: 1,
            enClasse: 8,
            enPause: 1,
            partis: 2,
            tous: 15,
          ),
        ),
      ),
    ];
    for (final (String nom, double l, double h) in <(String, double, double)>[
      ('390', 390, 844),
      ('1280', 1280, 800),
      ('1440', 1440, 900),
    ]) {
      testWidgets('liste $nom', (tester) async {
        await _monterEleves(tester, largeur: l, hauteur: h, plus: compteurs);
        await laisser(tester);
        // ignore: avoid_print
        print('PNG ${await capturerVue(tester, 'eleves_situations_$nom')}');
      });
      testWidgets('apercu $nom', (tester) async {
        await _monterEleves(tester, largeur: l, hauteur: h, plus: compteurs);
        await laisser(tester);
        await tester.tap(
          find
              .descendant(
                of: find.byKey(ElevesPage.cleLigne('e0')),
                matching: find.text(nomComplet(_prenoms[0], _noms[0])),
              )
              .first,
        );
        await laisser(tester);
        // ignore: avoid_print
        print('PNG ${await capturerVue(tester, 'eleves_apercu_$nom')}');
      });
    }
  });

  // WHATSAPP-LISTES (15/12/2026, plan WHATSAPP-LIENS partie 2) : « Ecrire
  // sur WhatsApp » dans le menu de chaque ligne. Le numero n'est jamais dans
  // la ligne ; il est lu au toucher, par la lecture existante
  // (whatsapp_fiche_direction), puis la conversation s'ouvre par l'ouvreur
  // unique. Donnees fictives.
  group('WHATSAPP-LISTES : « Ecrire sur WhatsApp » d’une ligne', () {
    const String numero = '+33612345678';
    const FicheWhatsapp avecNumero = FicheWhatsapp(
      candidatureId: 'cand-1',
      numero: numero,
    );

    Future<({FauxWhatsappDirection port, List<Uri> ouverts})> monter(
      WidgetTester tester, {
      FicheWhatsapp fiche = avecNumero,
      Exception? erreur,
      FauxCapacites? capacites,
      bool horsLigne = false,
      double largeur = 1440,
      String depart = '/admin/eleves',
    }) async {
      final FauxWhatsappDirection port = FauxWhatsappDirection(
        fiche,
        erreur: erreur,
      );
      final List<Uri> ouverts = <Uri>[];
      Future<bool> ouvrir(Uri u) async {
        ouverts.add(u);
        return true;
      }

      await monterRecrutement(
        tester,
        chemin: '/admin/eleves',
        depart: depart,
        ecran: (_) => const ElevesPage(),
        autres: <String>['/admin/eleves/:eleveId'],
        surcharges: <Override>[
          ..._surcharges(capacites: capacites),
          portWhatsappDirectionProvider.overrideWithValue(port),
          systemeAppareilProvider.overrideWithValue(SystemeAppareil.autre),
          ouvreurOngletProvider.overrideWithValue(ouvrir),
          ouvreurFenetreProvider.overrideWithValue(ouvrir),
        ],
        horsLigne: horsLigne,
        largeur: largeur,
        hauteur: 900,
      );
      return (port: port, ouverts: ouverts);
    }

    String? avis(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(ElevesPage)))
            .read(avisEphemereProvider);

    Future<void> ouvrirMenu(WidgetTester tester) async {
      await tester.tap(find.byType(MenuActions).first);
      await laisser(tester);
    }

    Future<void> ecrire(WidgetTester tester) async {
      await ouvrirMenu(tester);
      await tester.tap(find.text(t.whatsapp.ecrire).last);
      await laisser(tester, fois: 3);
    }

    testWidgets('l’entree vient apres les autres, juste avant '
        '« Supprimer ce compte » ; la liste n’a lu aucun numero', (
      tester,
    ) async {
      final r = await monter(tester);
      // Aucun numero dans une ligne, aucune lecture a l'affichage.
      expect(find.text(numero), findsNothing);
      expect(r.port.lectures, isEmpty);
      await ouvrirMenu(tester);
      final Finder entree = find.text(t.whatsapp.ecrire);
      final Finder supprimer = find.text('Supprimer ce compte');
      expect(entree, findsOneWidget);
      expect(supprimer, findsOneWidget);
      expect(
        tester.getTopLeft(entree).dy,
        lessThan(tester.getTopLeft(supprimer).dy),
      );
      // Ouvrir le menu ne lit rien non plus.
      expect(r.port.lectures, isEmpty);
    });

    testWidgets('le toucher lit la famille de l’eleve une fois et ouvre '
        'la conversation, sans rien dire', (tester) async {
      final r = await monter(tester);
      await ecrire(tester);
      expect(r.port.lectures, <CibleWhatsapp>[
        (candidatureId: null, profilId: 'e0'),
      ]);
      expect(r.ouverts, <Uri>[
        lienOuvertureWhatsapp(numero, SystemeAppareil.autre),
      ]);
      expect(avis(tester), isNull);
    });

    testWidgets('la liste filtree « Paiement en retard » porte la meme '
        'entree', (tester) async {
      final r = await monter(
        tester,
        depart: '/admin/eleves?signal=paiement_retard',
      );
      await ecrire(tester);
      expect(r.port.lectures, hasLength(1));
      expect(r.ouverts, hasLength(1));
    });

    testWidgets('aucun numero : la phrase dit ou le demander, rien ne '
        's’ouvre', (tester) async {
      final r = await monter(
        tester,
        fiche: const FicheWhatsapp(candidatureId: 'cand-1'),
      );
      await ecrire(tester);
      expect(r.ouverts, isEmpty);
      expect(avis(tester), t.whatsapp.absentDossier);
    });

    testWidgets('aucune demande d’admission : la phrase dit pourquoi', (
      tester,
    ) async {
      final r = await monter(
        tester,
        fiche: const FicheWhatsapp(raison: RaisonWhatsapp.sansDemandeAdmission),
      );
      await ecrire(tester);
      expect(r.ouverts, isEmpty);
      expect(
        avis(tester),
        '${t.whatsapp.absent} ${t.whatsapp.raisonSansDemande}',
      );
    });

    testWidgets('refus du serveur (42501) ou masquage : le refus, jamais '
        '« connexion »', (tester) async {
      final r = await monter(
        tester,
        erreur: const PostgrestException(message: 'refus', code: '42501'),
      );
      await ecrire(tester);
      expect(r.ouverts, isEmpty);
      expect(avis(tester), t.whatsapp.refus);
    });

    testWidgets('masque par le serveur : le refus', (tester) async {
      final r = await monter(tester, fiche: const FicheWhatsapp(masque: true));
      await ecrire(tester);
      expect(r.ouverts, isEmpty);
      expect(avis(tester), t.whatsapp.refus);
    });

    testWidgets('lecture impossible : la phrase dit de reessayer', (
      tester,
    ) async {
      final r = await monter(tester, erreur: Exception('panne'));
      await ecrire(tester);
      expect(r.ouverts, isEmpty);
      expect(avis(tester), t.whatsapp.lectureEchec);
    });

    testWidgets('hors ligne : l’entree n’est pas proposee', (tester) async {
      await monter(tester, horsLigne: true);
      await ouvrirMenu(tester);
      expect(find.text(t.whatsapp.ecrire), findsNothing);
      expect(find.text('Supprimer ce compte'), findsOneWidget);
    });

    testWidgets('sans eleves.voir_contact ni inscriptions.contacter : '
        'aucune entree (la capacite, jamais le role)', (tester) async {
      await monter(
        tester,
        capacites: FauxCapacites.liste(const <CapaciteDirection>[
          CapaciteDirection.elevesVoir,
          CapaciteDirection.comptesSupprimer,
        ]),
      );
      await ouvrirMenu(tester);
      expect(find.text(t.whatsapp.ecrire), findsNothing);
    });

    testWidgets('inscriptions.contacter seule suffit', (tester) async {
      await monter(
        tester,
        capacites: FauxCapacites.liste(const <CapaciteDirection>[
          CapaciteDirection.elevesVoir,
          CapaciteDirection.inscriptionsContacter,
        ]),
      );
      await ouvrirMenu(tester);
      expect(find.text(t.whatsapp.ecrire), findsOneWidget);
    });

    // Captures R3 : CAPTURE_DIR=docs/current/captures/E2E/WHATSAPP-LISTES
    // flutter test --name 'capture WHATSAPP-LISTES' <ce fichier>.
    group('capture WHATSAPP-LISTES', skip: sautSansCapture, () {
      for (final double largeur in <double>[390, 1440]) {
        for (final AppLocale langue in <AppLocale>[
          AppLocale.fr,
          AppLocale.ar,
        ]) {
          testWidgets('eleves ${langue.languageCode} ${largeur.toInt()}', (
            tester,
          ) async {
            LocaleSettings.setLocaleSync(langue);
            addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
            await monter(tester, largeur: largeur);
            await ouvrirMenu(tester);
            // ignore: avoid_print
            print(
              'PNG ${await capturerVue(tester, 'eleves_menu_${langue.languageCode}_${largeur.toInt()}')}',
            );
          });
        }
      }
    });
  });
}
