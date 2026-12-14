// V1-BRANCHER-NOMS (directeur, 29/11/2026) : la pastille « Nom a verifier » sur
// les listes Eleves et Familles, la vue « Noms a verifier » et son compteur, le
// lien de l'enfant dans l'arbre de la famille.
//
// Ce que le test prouve : la pastille n'est posee que sur les lignes dont
// l'identifiant figure dans `noms_a_verifier` ; la vue liste exactement ces
// lignes et le chiffre du filtre est leur nombre (meme port factice) ; une
// ligne ouvre le dossier ou la famille ; les cinq etats de la vue ; 1280, 1440,
// 390, texte x2, arabe (RTL). Ce qu'il ne prouve pas : le serveur (les ports
// sont des faux).
//
// Captures R3 seulement avec CAPTURE_DIR (voir test/capture/LISEZ-MOI.md).
// Donnees de test seulement : aucun nom reel.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_noms.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/identite/lien_titulaire.dart';
import 'package:rewayah_academy/core/identite/nom_a_verifier.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/features/admin_eleves/bloc_nom_a_verifier.dart';
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/admin_eleves/noms_a_verifier_ui.dart';
import 'package:rewayah_academy/features/admin_familles/famille_page.dart';
import 'package:rewayah_academy/features/admin_familles/familles_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/aucun_mot_coupe.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/gestion_eleves/faux_noms.dart';
import '../../support/monter_recrutement.dart';

const MarqueFamille _benali = MarqueFamille(
  id: 'f1',
  nom: 'Benali',
  membres: 3,
  couleur: 1,
);
const MarqueFamille _sow = MarqueFamille(
  id: 'f2',
  nom: 'Sow',
  membres: 2,
  couleur: 2,
);

LigneEleve _eleve(String id, String prenom, String nom, MarqueFamille f) =>
    LigneEleve(
      id: id,
      matricule: 'RA-26-${4000 + id.codeUnitAt(1)}',
      prenom: prenom,
      nom: nom,
      genre: 'female',
      mineur: true,
      photo: true,
      phase: PhaseEleve.enClasse,
      signaux: const <SignalEleve>[],
      famille: f,
      entreLe: DateTime(2026, 11, 10),
    );

/// Trois eleves ; deux ont un nom a verifier (e1, e3), pas e2.
List<LigneEleve> _eleves() => <LigneEleve>[
  _eleve('e1', 'Yasmine Benali', 'Benali', _benali),
  _eleve('e2', 'Idriss', 'Benali', _benali),
  _eleve('e3', 'Nour', 'Sow', _sow),
];

/// Deux familles ; le titulaire de la premiere a un nom a verifier.
List<LigneFamille> _familles() => const <LigneFamille>[
  LigneFamille(
    id: 'f1',
    nom: 'Benali',
    etat: EtatFamille.active,
    titulairePrenom: 'Amina',
    titulaireNom: 'Benali Benali',
    secondAdulte: false,
    eleves: 2,
    elevesActifs: 2,
    signaux: <SignalEleve>[],
    dette: false,
    couleur: 1,
    titulaireId: 't1',
  ),
  LigneFamille(
    id: 'f2',
    nom: 'Sow',
    etat: EtatFamille.active,
    titulairePrenom: 'Karim',
    titulaireNom: 'Sow',
    secondAdulte: false,
    eleves: 1,
    elevesActifs: 1,
    signaux: <SignalEleve>[],
    dette: false,
    couleur: 2,
    titulaireId: 't2',
  ),
];

/// Ce que dit `noms_a_verifier` : deux eleves et un titulaire.
List<LigneNomAVerifier> _noms() => const <LigneNomAVerifier>[
  LigneNomAVerifier(
    id: 'e1',
    role: 'student',
    matricule: 'RA-26-4101',
    prenom: 'Yasmine Benali',
    nom: 'Benali',
    motifs: <MotifNom>[MotifNom.nomDansPrenom],
    foyer: 'f1',
  ),
  LigneNomAVerifier(
    id: 'e3',
    role: 'student',
    matricule: 'RA-26-4103',
    prenom: 'Nour',
    nom: 'Sow',
    motifs: <MotifNom>[],
    nomSuppose: true,
    foyer: 'f2',
    lienTitulaire: LienTitulaire.autre,
    lienPrecision: 'nièce',
  ),
  LigneNomAVerifier(
    id: 't1',
    role: 'guardian',
    matricule: 'RA-26-4001',
    prenom: 'Amina',
    nom: 'Benali Benali',
    motifs: <MotifNom>[MotifNom.motRepeteDansNom],
    foyer: 'f1',
  ),
];

Famille _arbre() => const Famille(
  id: 'f1',
  nom: 'Benali',
  etat: EtatFamille.active,
  couleur: 1,
  titulaire: NoeudAdulte(
    id: 't1',
    prenom: 'Amina',
    nom: 'Benali Benali',
    matricule: 'RA-26-4001',
  ),
  enfants: <NoeudEnfant>[
    NoeudEnfant(
      id: 'e1',
      prenom: 'Yasmine Benali',
      nom: 'Benali',
      phase: PhaseEleve.enClasse,
      signaux: <SignalEleve>[],
      matricule: 'RA-26-4101',
      lien: LienEnfant(lien: LienTitulaire.autre, precision: 'nièce'),
    ),
    NoeudEnfant(
      id: 'e2',
      prenom: 'Idriss',
      nom: 'Benali',
      phase: PhaseEleve.enClasse,
      signaux: <SignalEleve>[],
      matricule: 'RA-26-4102',
      lien: LienEnfant(lien: LienTitulaire.parent),
    ),
    NoeudEnfant(
      id: 'e4',
      prenom: 'Samir',
      nom: 'Benali',
      phase: PhaseEleve.enClasse,
      signaux: <SignalEleve>[],
      matricule: 'RA-26-4104',
    ),
  ],
  autresAdultes: <NoeudAdulte>[],
  echanges: EchangesEnseignant(nombre: 0),
  journal: <LigneJournal>[],
);

List<Override> _surcharges({
  FauxNomsAVerifier? noms,
  FauxFamilles? familles,
  FauxCapacites? capacites,
}) => <Override>[
  capacitesDirectionProvider.overrideWith(
    (Ref _) => (capacites ?? FauxCapacites.toutes()).lire(),
  ),
  portNomsAVerifierProvider.overrideWithValue(
    noms ?? FauxNomsAVerifier(_noms()),
  ),
  portElevesProvider.overrideWithValue(FauxEleves(eleves: _eleves())),
  portFamillesProvider.overrideWithValue(
    familles ??
        FauxFamilles(
          familles: _familles(),
          arbres: <String, Famille>{'f1': _arbre()},
        ),
  ),
  groupesProvider.overrideWith((Ref _) async => <GroupeAdmin>[]),
];

Future<void> _monterEleves(
  WidgetTester tester, {
  FauxNomsAVerifier? noms,
  double largeur = 1440,
  double hauteur = 900,
  double echelle = 1,
  TextDirection? direction,
  bool horsLigne = false,
}) => monterRecrutement(
  tester,
  chemin: '/admin/eleves',
  ecran: (_) => const ElevesPage(),
  autres: <String>['/admin/eleves/:eleveId', '/admin/familles/:foyerId'],
  surcharges: _surcharges(noms: noms),
  largeur: largeur,
  hauteur: hauteur,
  echelle: echelle,
  direction: direction,
  horsLigne: horsLigne,
);

Future<void> _monterFamilles(
  WidgetTester tester, {
  double largeur = 1440,
  double hauteur = 900,
  double echelle = 1,
  TextDirection? direction,
}) => monterRecrutement(
  tester,
  chemin: '/admin/familles',
  ecran: (_) => const FamillesPage(),
  autres: <String>['/admin/familles/:foyerId'],
  surcharges: _surcharges(),
  largeur: largeur,
  hauteur: hauteur,
  echelle: echelle,
  direction: direction,
);

/// La vue des noms a verifier seule, pour ses etats.
Future<void> _monterVue(
  WidgetTester tester,
  FauxNomsAVerifier noms, {
  String role = roleNomEleve,
  double largeur = 1440,
  double hauteur = 900,
}) => monterRecrutement(
  tester,
  chemin: '/vue',
  ecran: (_) => Scaffold(
    body: VueNomsAVerifier(role: role, tete: const Text('commandes')),
  ),
  autres: <String>['/admin/eleves/:eleveId', '/admin/familles/:foyerId'],
  surcharges: _surcharges(noms: noms),
  largeur: largeur,
  hauteur: hauteur,
);

/// Le chiffre du filtre « Noms a verifier ».
int? _compteurDuFiltre(WidgetTester tester) {
  final Finder f = find.byKey(FiltreNomsAVerifier.cle);
  if (f.evaluate().isEmpty) return null;
  return tester.widget<FilterPill>(f).compteur;
}

/// Les lignes de la vue, par identifiant.
Set<String> _lignesDeLaVue() => <String>{
  for (final String id in <String>['e1', 'e2', 'e3', 't1', 't2'])
    if (find.byKey(VueNomsAVerifier.cleLigne(id)).evaluate().isNotEmpty) id,
};

Future<void> _ouvrirLaVue(WidgetTester tester) async {
  final Finder f = find.byKey(FiltreNomsAVerifier.cle);
  await tester.ensureVisible(f.first);
  await laisser(tester);
  if (f.hitTestable().evaluate().isNotEmpty) {
    await tester.tap(f.hitTestable().first);
    await laisser(tester);
    return;
  }
  // Au telephone, la rangee est en mode liste (verificateur de #951) : le
  // filtre peut etre range sous « Plus », dans sa feuille.
  final Finder plus = find.byWidgetPredicate(
    (Widget w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('rangee-filtres-plus-'),
  );
  await tester.tap(plus.hitTestable().first);
  await laisser(tester);
  await tester.tap(find.byKey(FiltreNomsAVerifier.cle).hitTestable().last);
  await laisser(tester);
  // La feuille se ferme d'un toucher hors d'elle.
  await tester.tapAt(const Offset(4, 4));
  await laisser(tester);
}

void _enArabe() {
  LocaleSettings.setLocaleSync(AppLocale.ar);
  addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
}

void main() {
  final v = t.nomsDoubles.verif;

  setUpAll(() async {
    await chargerPolicesDuDepot();
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(masquerRubanDebug);

  group('liste Eleves', () {
    testWidgets('la pastille n\'est que sur les noms a verifier', (
      tester,
    ) async {
      await _monterEleves(tester);
      expect(find.byKey(PastilleNomAVerifier.cleDe('e1')), findsOneWidget);
      expect(find.byKey(PastilleNomAVerifier.cleDe('e3')), findsOneWidget);
      expect(find.byKey(PastilleNomAVerifier.cleDe('e2')), findsNothing);
      // Le guardian n'est pas dans la liste des eleves.
      expect(find.byKey(PastilleNomAVerifier.cleDe('t1')), findsNothing);
      expect(find.text(v.pastille), findsNWidgets(2));
    });

    testWidgets('le chiffre du filtre est le nombre de lignes de la vue', (
      tester,
    ) async {
      await _monterEleves(tester);
      final int? chiffre = _compteurDuFiltre(tester);
      expect(chiffre, 2);
      await _ouvrirLaVue(tester);
      expect(find.byKey(VueNomsAVerifier.cle), findsOneWidget);
      // Exactement les lignes du port factice pour les eleves, ni plus ni moins.
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
      expect(_lignesDeLaVue().length, chiffre);
      // Le meme chiffre, lu a la source : le port factice.
      final int attendu = _noms().where((l) => l.role == 'student').length;
      expect(chiffre, attendu);
    });

    testWidgets('la vue dit le motif en mots, pour chaque ligne', (
      tester,
    ) async {
      await _monterEleves(tester);
      await _ouvrirLaVue(tester);
      expect(find.text(v.motif.nomDansPrenom), findsOneWidget);
      expect(find.text(v.motif.nomSuppose), findsOneWidget);
      expect(find.text(v.vue.intro), findsOneWidget);
    });

    testWidgets('refermer la vue ramene la liste', (tester) async {
      await _monterEleves(tester);
      await _ouvrirLaVue(tester);
      expect(find.byKey(ElevesPage.cleLigne('e2')), findsNothing);
      await _ouvrirLaVue(tester);
      expect(find.byKey(VueNomsAVerifier.cle), findsNothing);
      expect(find.byKey(ElevesPage.cleLigne('e2')), findsOneWidget);
    });

    testWidgets('sans nom a verifier : ni pastille ni filtre', (tester) async {
      await _monterEleves(tester, noms: FauxNomsAVerifier());
      expect(find.byKey(FiltreNomsAVerifier.cle), findsNothing);
      expect(find.text(v.pastille), findsNothing);
      expect(find.byKey(ElevesPage.cleLigne('e2')), findsOneWidget);
    });

    testWidgets('la lecture echoue : la liste reste, sans pastille', (
      tester,
    ) async {
      final FauxNomsAVerifier faux = FauxNomsAVerifier(_noms())
        ..erreurLecture = Exception('hors service');
      await _monterEleves(tester, noms: faux);
      expect(find.byKey(ElevesPage.cleLigne('e2')), findsOneWidget);
      expect(find.byKey(FiltreNomsAVerifier.cle), findsNothing);
      expect(find.text(v.pastille), findsNothing);
    });

    testWidgets('hors ligne : le bandeau de la page, la vue reste lisible', (
      tester,
    ) async {
      await _monterEleves(tester, horsLigne: true);
      await _ouvrirLaVue(tester);
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
    });
  });

  group('liste Familles', () {
    testWidgets('la pastille est sur le titulaire dont le nom est a verifier', (
      tester,
    ) async {
      await _monterFamilles(tester);
      expect(find.byKey(PastilleNomAVerifier.cleDe('t1')), findsOneWidget);
      expect(find.byKey(PastilleNomAVerifier.cleDe('t2')), findsNothing);
    });

    testWidgets('le chiffre du filtre est le nombre de lignes de la vue', (
      tester,
    ) async {
      await _monterFamilles(tester);
      final int? chiffre = _compteurDuFiltre(tester);
      expect(chiffre, 1);
      await _ouvrirLaVue(tester);
      expect(_lignesDeLaVue(), <String>{'t1'});
      expect(_lignesDeLaVue().length, chiffre);
      expect(find.text(v.motif.motRepeteDansNom), findsOneWidget);
    });
  });

  group('page Famille', () {
    Future<void> monter(
      WidgetTester tester, {
      FauxCapacites? capacites,
      double largeur = 1440,
      double hauteur = 1400,
      double echelle = 1,
    }) => monterRecrutement(
      tester,
      chemin: '/admin/familles/f1',
      ecran: (_) => const FamillePage(foyerId: 'f1'),
      autres: <String>['/admin/familles', '/admin/eleves/:eleveId'],
      surcharges: _surcharges(capacites: capacites),
      largeur: largeur,
      hauteur: hauteur,
      echelle: echelle,
    );

    testWidgets('l\'arbre dit le lien de chaque enfant, sans rien supposer', (
      tester,
    ) async {
      await monter(tester);
      expect(find.text('Lien avec le titulaire : nièce'), findsOneWidget);
      expect(find.text('Lien avec le titulaire : parent'), findsOneWidget);
      // Samir n'a pas de lien : rien n'est affiche pour lui.
      expect(find.textContaining('Lien avec le titulaire'), findsNWidgets(2));
    });

    testWidgets('la pastille est sur la personne concernee de l\'arbre', (
      tester,
    ) async {
      await monter(tester);
      expect(find.byKey(PastilleNomAVerifier.cleDe('e1')), findsOneWidget);
      expect(find.byKey(PastilleNomAVerifier.cleDe('t1')), findsOneWidget);
      expect(find.byKey(PastilleNomAVerifier.cleDe('e2')), findsNothing);
    });

    testWidgets('le titulaire : le motif et le geste « Corriger le nom »', (
      tester,
    ) async {
      await monter(tester);
      expect(find.byKey(FamillePage.cleNomTitulaire), findsOneWidget);
      expect(find.byKey(BlocNomAVerifier.cleCorriger), findsOneWidget);
      expect(find.text(v.motif.motRepeteDansNom), findsOneWidget);
    });

    testWidgets('sans la capacite de corriger : le motif seulement', (
      tester,
    ) async {
      await monter(tester, capacites: FauxCapacites.aucune());
      expect(find.byKey(FamillePage.cleNomTitulaire), findsOneWidget);
      expect(find.byKey(BlocNomAVerifier.cleCorriger), findsNothing);
    });

    // Comme le test existant de l'arbre : le matricule de la ligne de role
    // est tronque a 320 px en texte x2 (cause anterieure a ce lot, signalee
    // dans la PR) ; ce test ne garde que l'absence de debordement.
    testWidgets('320 px, texte x2 : aucun debordement', (tester) async {
      await monter(tester, largeur: 320, echelle: 2, hauteur: 3000);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Lien avec le titulaire'), findsWidgets);
    });
  });

  group('la vue : les cinq etats', () {
    testWidgets('contenu', (tester) async {
      await _monterVue(tester, FauxNomsAVerifier(_noms()));
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
    });

    testWidgets('vide : une phrase, pas une page blanche', (tester) async {
      await _monterVue(tester, FauxNomsAVerifier());
      expect(find.text(v.vue.vide), findsOneWidget);
      expect(find.text(v.vue.videDetail), findsOneWidget);
    });

    testWidgets('erreur : la phrase dit quoi faire, Reessayer relit', (
      tester,
    ) async {
      final FauxNomsAVerifier faux = FauxNomsAVerifier(_noms())
        ..erreurLecture = Exception('hors service');
      await _monterVue(tester, faux);
      expect(find.text(v.vue.erreur), findsOneWidget);
      expect(find.textContaining('connexion'), findsNothing);
      faux.erreurLecture = null;
      await tester.tap(find.text(t.commun.reessayer).first);
      await laisser(tester);
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
    });

    testWidgets('chargement : un squelette, aucune ligne', (tester) async {
      final Completer<void> c = Completer<void>();
      final FauxNomsAVerifier faux = FauxNomsAVerifier(_noms())..retenue = c;
      await _monterVue(tester, faux);
      expect(_lignesDeLaVue(), isEmpty);
      expect(find.text(v.vue.vide), findsNothing);
      c.complete();
      await laisser(tester);
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
    });

    testWidgets('une identite masquee : le matricule, jamais un nom invente', (
      tester,
    ) async {
      await _monterVue(
        tester,
        FauxNomsAVerifier(const <LigneNomAVerifier>[
          LigneNomAVerifier(
            id: 'e1',
            role: 'student',
            matricule: 'RA-26-4101',
            motifs: <MotifNom>[MotifNom.motRepeteDansNom],
          ),
        ]),
      );
      expect(find.text('RA-26-4101'), findsWidgets);
    });
  });

  group('tailles, texte et sens', () {
    for (final double largeur in <double>[1280, 1440]) {
      testWidgets('eleves a $largeur x 900 : pastille et vue', (tester) async {
        await _monterEleves(tester, largeur: largeur);
        expect(find.byKey(PastilleNomAVerifier.cleDe('e1')), findsOneWidget);
        await _ouvrirLaVue(tester);
        expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('390 px : pastille et vue', (tester) async {
      await _monterEleves(tester, largeur: 390, hauteur: 3000);
      expect(find.byKey(PastilleNomAVerifier.cleDe('e1')), findsOneWidget);
      await _ouvrirLaVue(tester);
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 px, texte x2 : aucun debordement, aucun mot coupe', (
      tester,
    ) async {
      await _monterEleves(tester, largeur: 320, hauteur: 3000, echelle: 2);
      expect(tester.takeException(), isNull);
      verifierEcranSansMotCoupe(tester);
      await _ouvrirLaVue(tester);
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
      expect(tester.takeException(), isNull);
      verifierEcranSansMotCoupe(tester);
    });

    testWidgets('arabe, sens inverse : pastille et vue', (tester) async {
      _enArabe();
      await _monterEleves(tester, direction: TextDirection.rtl);
      expect(find.byKey(PastilleNomAVerifier.cleDe('e1')), findsOneWidget);
      expect(find.text(t.nomsDoubles.verif.pastille), findsWidgets);
      await _ouvrirLaVue(tester);
      expect(_lignesDeLaVue(), <String>{'e1', 'e3'});
      expect(tester.takeException(), isNull);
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
      testWidgets('eleves pastille $nom', (tester) async {
        await _monterEleves(tester, largeur: l, hauteur: h);
        await prendre(tester, 'eleves_pastille_$nom');
      });
      testWidgets('eleves vue $nom', (tester) async {
        await _monterEleves(tester, largeur: l, hauteur: h);
        await _ouvrirLaVue(tester);
        await prendre(tester, 'eleves_vue_noms_$nom');
      });
      testWidgets('familles pastille $nom', (tester) async {
        await _monterFamilles(tester, largeur: l, hauteur: h);
        await prendre(tester, 'familles_pastille_$nom');
      });
      testWidgets('famille arbre $nom', (tester) async {
        await monterRecrutement(
          tester,
          chemin: '/admin/familles/f1',
          ecran: (_) => const FamillePage(foyerId: 'f1'),
          autres: <String>['/admin/familles', '/admin/eleves/:eleveId'],
          surcharges: _surcharges(),
          largeur: l,
          hauteur: h < 1100 ? 1100 : h,
        );
        await prendre(tester, 'famille_arbre_lien_$nom');
      });
    }

    testWidgets('eleves vue, texte x2, 390', (tester) async {
      await _monterEleves(tester, largeur: 390, hauteur: 1500, echelle: 2);
      await _ouvrirLaVue(tester);
      await prendre(tester, 'eleves_vue_noms_fr_390_x2');
    });

    testWidgets('eleves vue, arabe, 1440', (tester) async {
      _enArabe();
      await _monterEleves(tester, direction: TextDirection.rtl);
      await _ouvrirLaVue(tester);
      await prendre(tester, 'eleves_vue_noms_ar_1440');
    });
  });
}
