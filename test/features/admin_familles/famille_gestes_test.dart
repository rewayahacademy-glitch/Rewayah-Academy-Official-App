// V1-FAMILLE-GESTES (directeur, 29/11/2026) : la page Famille donne a la
// direction les gestes de chaque personne.
//
// Ce que le test prouve : une personne, une carte (le profil d'eleve d'un
// adulte se lit dans sa carte, aucune carte sans nom) ; le menu « Corriger »
// de chaque carte ne propose que les gestes qui s'appliquent (tuteur qui
// apprend : « Ne suit pas de cours », jamais K1 ; adulte de role eleve : K1 et
// K2 ; tuteur sans profil : « Suit aussi des cours » ; profil retire :
// « Retablir » ; enfant : K3, K4 b, K5, « Profil en double », jamais K2) ;
// rien sans `comptes.corriger`, rien hors ligne ; la meme feuille que le
// dossier (champs, apercu, motif, confirmation), puis la famille est relue ;
// la langue de K7 ; le profil a garder et l'apercu des factures du double ; le
// refus d'un double qui porte un historique ; la ligne d'un double retire et
// son « Retablir » ; « Ajouter un enfant » dans l'en-tete ; aucun debordement
// a 320 (texte x2), 390, 1280, 1440 et en arabe ; une carte jamais etiree.
// Ce qu'il ne prouve pas : le serveur (les ports sont des faux : voir
// supabase/tests/scenarios_ge_famille_gestes.sql).
//
// Captures R3 seulement avec CAPTURE_DIR. Donnees de test seulement.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_contact_famille.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_noms.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/features/admin_familles/arbre_famille.dart';
import 'package:rewayah_academy/features/admin_familles/famille_page.dart';
import 'package:rewayah_academy/features/admin_personnes/dossier/menu_corrections_dossier.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/aucun_mot_coupe.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/gestion_eleves/faux_noms.dart';
import '../../support/monter_recrutement.dart';

/// Une famille ou chaque cas de la regle est present.
Famille _famille({
  bool avecDouble = true,
}) => Famille.depuisJson(<String, dynamic>{
  'id': 'f9',
  'nom': 'Karim Diop',
  'etat': 'active',
  'couleur': 2,
  // La titulaire, tutrice, qui apprend : son profil d'eleve est dans son noeud.
  'titulaire': <String, dynamic>{
    'id': 't1',
    'matricule': 'RA-26-5101',
    'prenom': 'Karima',
    'nom': 'Diop',
    'role': 'guardian',
    'apprend': true,
    'profilRetire': false,
    'eleve': <String, dynamic>{
      'id': 't1',
      'phase': 'en_classe',
      'signaux': <String>[],
      'classe': <String, dynamic>{
        'id': 'c1',
        'libelle': 'Lettres, samedi 10 h',
      },
    },
  },
  // Le second adulte, tuteur, qui n'a jamais eu de profil d'eleve.
  'secondAdulte': <String, dynamic>{
    'id': 'a2',
    'matricule': 'RA-26-5102',
    'prenom': 'Samir',
    'nom': 'Diop',
    'role': 'guardian',
    'apprend': false,
    'profilRetire': false,
  },
  'enfants': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'e1',
      'matricule': 'RA-26-5103',
      'prenom': 'Yasmine',
      'nom': 'Diop',
      'phase': 'en_classe',
      'anneeNaissance': 2016,
      'classe': <String, dynamic>{'id': 'c2', 'libelle': 'Lecture, mardi 18 h'},
    },
    <String, dynamic>{
      'id': 'e2',
      'matricule': 'RA-26-5104',
      'prenom': 'Yasmine',
      'nom': 'Diop',
      'phase': 'accepte_sans_classe',
    },
  ],
  'autresAdultes': <Map<String, dynamic>>[
    // Un adulte de role eleve qui apprend.
    <String, dynamic>{
      'id': 'a3',
      'matricule': 'RA-26-5105',
      'prenom': 'Hana',
      'nom': 'Diop',
      'role': 'student',
      'apprend': true,
      'profilRetire': false,
      'eleve': <String, dynamic>{'id': 'a3', 'phase': 'en_pause'},
    },
    // Un adulte dont le profil d'eleve a ete retire.
    <String, dynamic>{
      'id': 'a4',
      'matricule': 'RA-26-5106',
      'prenom': 'Nour',
      'nom': 'Diop',
      'role': 'guardian',
      'apprend': false,
      'profilRetire': true,
    },
  ],
  if (avecDouble)
    'doublesRetires': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'd9',
        'prenom': 'Anas',
        'nom': 'Diop',
        'retireLe': '2026-11-29T10:00:00Z',
        'garde': 'e1',
        'gardePrenom': 'Yasmine',
        'gardeNom': 'Diop',
      },
    ],
  'echangesEnseignant': <String, dynamic>{'nombre': 0},
  'journal': <Object>[],
})!;

/// Les familles, et combien de fois la page les a lues.
class _Familles extends FauxFamilles {
  _Familles(Famille f) : super(arbres: <String, Famille>{'f9': f});

  int lectures = 0;

  @override
  Future<Famille?> lire(String foyerId) {
    lectures++;
    return super.lire(foyerId);
  }
}

class _Monte {
  _Monte(this.familles, this.corrections);

  final _Familles familles;
  final FauxCorrectionsComptes corrections;
}

Future<_Monte> _monter(
  WidgetTester tester, {
  Famille? famille,
  FauxCapacites? capacites,
  ApercuCorrection? apercu,
  bool horsLigne = false,
  double largeur = 1440,
  double hauteur = 1800,
  double echelle = 1,
  TextDirection? direction,
}) async {
  final _Familles familles = _Familles(famille ?? _famille());
  final FauxCorrectionsComptes corrections = FauxCorrectionsComptes(
    apercuRendu:
        apercu ??
        const ApercuCorrection(effets: <String, Object?>{'classesQuittees': 1}),
  );
  await monterRecrutement(
    tester,
    chemin: '/admin/familles/f9',
    ecran: (_) => const FamillePage(foyerId: 'f9'),
    autres: <String>['/admin/familles', '/admin/eleves/:eleveId'],
    horsLigne: horsLigne,
    largeur: largeur,
    hauteur: hauteur,
    echelle: echelle,
    direction: direction,
    surcharges: <Override>[
      capacitesDirectionProvider.overrideWith(
        (Ref _) => (capacites ?? FauxCapacites.toutes()).lire(),
      ),
      portFamillesProvider.overrideWithValue(familles),
      portCorrectionsComptesProvider.overrideWithValue(corrections),
      portContactFamilleProvider.overrideWithValue(FauxContactFamille()),
      portNomsAVerifierProvider.overrideWithValue(FauxNomsAVerifier()),
      languesCoursProvider.overrideWith(
        (Ref _) async => const <LangueCours>[
          LangueCours(code: 'francais', nom: 'Français'),
          LangueCours(code: 'english', nom: 'English'),
          LangueCours(code: 'poular', nom: 'Poular'),
        ],
      ),
    ],
  );
  return _Monte(familles, corrections);
}

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await laisser(tester);
}

/// Ouvre le menu « Corriger » de la personne [id].
Future<void> _ouvrirMenu(WidgetTester tester, String id) =>
    _toucher(tester, find.byKey(ArbreFamille.cleMenu(id)));

Future<void> _fermerMenu(WidgetTester tester) async {
  await tester.tapAt(const Offset(2, 2));
  await laisser(tester);
}

Finder _champsFeuille() => find.descendant(
  of: find.byType(FeuilleCorrection),
  matching: find.byType(TextField),
);

void main() {
  final g = t.ge.comptes.gestes;

  setUpAll(() async {
    await chargerPolicesDuDepot();
    // Charge l'arabe (bibliotheque differee) puis rend le francais.
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.fr);
  });
  setUp(masquerRubanDebug);

  group('une personne, une carte', () {
    testWidgets('chaque personne a sa carte, aucune carte sans nom', (
      tester,
    ) async {
      await _monter(tester);
      for (final String id in <String>['t1', 'a2', 'e1', 'e2', 'a3', 'a4']) {
        expect(find.byKey(ArbreFamille.cleNoeud(id)), findsOneWidget);
      }
      // Six personnes, six cartes : plus aucune carte « Adulte qui apprend »
      // sans nom sous celle d'un adulte.
      final Iterable<AppCard> cartes = tester.widgetList<AppCard>(
        find.byWidgetPredicate(
          (Widget w) =>
              w is AppCard &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('arbre-'),
        ),
      );
      expect(cartes.length, 6);
      // Le profil d'eleve de la titulaire se lit dans sa carte.
      final Finder titulaire = find.byKey(ArbreFamille.cleNoeud('t1'));
      expect(
        find.descendant(of: titulaire, matching: find.text('Karima Diop')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: titulaire,
          matching: find.text(t.ge.familles.page.apprend),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: titulaire,
          matching: find.textContaining('Lettres, samedi 10 h'),
        ),
        findsOneWidget,
      );
      // Le profil retire se dit sur la carte de la personne.
      expect(
        find.descendant(
          of: find.byKey(ArbreFamille.cleNoeud('a4')),
          matching: find.text(t.ge.familles.page.profilRetire),
        ),
        findsOneWidget,
      );
    });

    testWidgets('la carte d\'un adulte qui apprend ouvre son dossier', (
      tester,
    ) async {
      await _monter(tester);
      await _toucher(tester, find.byKey(ArbreFamille.cleNoeud('t1')));
      expect(find.text('temoin:/admin/eleves/:eleveId'), findsOneWidget);
    });

    testWidgets('la carte d\'un adulte qui n\'apprend pas n\'ouvre rien', (
      tester,
    ) async {
      await _monter(tester);
      await _toucher(tester, find.byKey(ArbreFamille.cleNoeud('a2')));
      expect(find.byType(FamillePage), findsOneWidget);
      expect(find.text('temoin:/admin/eleves/:eleveId'), findsNothing);
    });
  });

  group('le menu « Corriger » selon la personne', () {
    testWidgets('tutrice qui apprend : « Ne suit pas de cours », jamais K1', (
      tester,
    ) async {
      await _monter(tester);
      await _ouvrirMenu(tester, 't1');
      expect(find.text(g.k2Tuteur.titre), findsOneWidget);
      expect(find.text(g.k3.titre), findsOneWidget);
      expect(find.text(g.k1.titre), findsNothing);
      expect(find.text(g.k2.titre), findsNothing);
      expect(find.text(g.k5.titre), findsNothing);
      // Le titulaire n'est jamais retire comme double.
      expect(find.text(g.double.menu), findsNothing);
    });

    testWidgets('adulte de role eleve : K1 et K2', (tester) async {
      await _monter(tester);
      await _ouvrirMenu(tester, 'a3');
      expect(find.text(g.k1.titre), findsOneWidget);
      expect(find.text(g.k2.titre), findsOneWidget);
      expect(find.text(g.k2Tuteur.titre), findsNothing);
      expect(find.text(g.double.menu), findsOneWidget);
    });

    testWidgets('tuteur sans profil d\'eleve : « Suit aussi des cours »', (
      tester,
    ) async {
      await _monter(tester);
      await _ouvrirMenu(tester, 'a2');
      expect(find.text(g.k7.titre), findsOneWidget);
      expect(find.text(g.retablir.titre), findsNothing);
      expect(find.text(g.k2Tuteur.titre), findsNothing);
      expect(find.text(g.double.menu), findsNothing);
    });

    testWidgets('profil retire : « Retablir », jamais un second profil', (
      tester,
    ) async {
      await _monter(tester);
      await _ouvrirMenu(tester, 'a4');
      expect(find.text(g.retablir.titre), findsOneWidget);
      expect(find.text(g.k7.titre), findsNothing);
    });

    testWidgets('enfant : K3, K4 b, K5, profil en double ; jamais K2', (
      tester,
    ) async {
      await _monter(tester);
      await _ouvrirMenu(tester, 'e1');
      expect(find.text(g.k3.titre), findsOneWidget);
      expect(find.text(g.k4b.titre), findsOneWidget);
      expect(find.text(g.k5.titre), findsOneWidget);
      expect(find.text(g.double.menu), findsOneWidget);
      expect(find.text(g.k2.titre), findsNothing);
      expect(find.text(g.k2Tuteur.titre), findsNothing);
      await _fermerMenu(tester);
    });

    testWidgets('un tuteur qui apprend n\'est jamais propose comme double '
        '(son geste est « Ne suit pas de cours »)', (tester) async {
      final Famille f = Famille.depuisJson(<String, dynamic>{
        'id': 'f9',
        'nom': 'Karim Diop',
        'etat': 'active',
        'couleur': 2,
        'titulaire': <String, dynamic>{
          'id': 't1',
          'prenom': 'Karima',
          'nom': 'Diop',
          'role': 'guardian',
        },
        'secondAdulte': <String, dynamic>{
          'id': 'a2',
          'prenom': 'Samir',
          'nom': 'Diop',
          'role': 'guardian',
          'apprend': true,
          'eleve': <String, dynamic>{'id': 'a2', 'phase': 'en_classe'},
        },
        'enfants': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'e1', 'prenom': 'Yasmine', 'nom': 'Diop'},
        ],
      })!;
      await _monter(tester, famille: f);
      await _ouvrirMenu(tester, 'a2');
      expect(find.text(g.k2Tuteur.titre), findsOneWidget);
      expect(find.text(g.double.menu), findsNothing);
    });

    testWidgets('rien sans la capacite comptes.corriger', (tester) async {
      await _monter(
        tester,
        capacites: FauxCapacites.liste(<CapaciteDirection>[
          CapaciteDirection.messagesEcrireFamilles,
        ]),
      );
      for (final String id in <String>['t1', 'a2', 'e1', 'e2', 'a3', 'a4']) {
        expect(find.byKey(ArbreFamille.cleMenu(id)), findsNothing);
      }
      expect(find.byKey(FamillePage.cleRetablirDouble('d9')), findsNothing);
      await _toucher(tester, find.byKey(FamillePage.cleMenuEntete));
      expect(find.text(g.k4a.titre), findsNothing);
      expect(find.text(t.admin.comptes.retrait.actionLigne), findsOneWidget);
    });

    testWidgets('hors ligne, aucune commande', (tester) async {
      await _monter(tester, horsLigne: true);
      for (final String id in <String>['t1', 'a2', 'e1', 'e2', 'a3', 'a4']) {
        expect(find.byKey(ArbreFamille.cleMenu(id)), findsNothing);
      }
      expect(find.byKey(FamillePage.cleRetablirDouble('d9')), findsNothing);
    });
  });

  group('une seule feuille', () {
    testWidgets('« Ne suit pas de cours » : apercu, motif, confirmation, '
        'puis la famille est relue', (tester) async {
      final _Monte m = await _monter(tester);
      final int lues = m.familles.lectures;
      await _ouvrirMenu(tester, 't1');
      await _toucher(tester, find.text(g.k2Tuteur.titre).last);
      expect(find.byType(FeuilleCorrection), findsOneWidget);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(find.byKey(FeuilleCorrection.cleApercu), findsOneWidget);
      expect(m.corrections.apercus.single.geste, 'retirer_profil_eleve');
      expect(m.corrections.apercus.single.profil, 't1');
      // Sans motif : rien ne part.
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes, isEmpty);
      await tester.enterText(_champsFeuille(), 'Tutrice seulement');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes.single.nom, 'retirer_profil_eleve');
      expect(m.corrections.gestes.single.params['profil'], 't1');
      expect(find.byKey(FeuilleCorrection.cleFait), findsOneWidget);
      expect(m.familles.lectures, greaterThan(lues));
    });

    testWidgets('« Suit aussi des cours » : la langue est demandee', (
      tester,
    ) async {
      final _Monte m = await _monter(tester);
      await _ouvrirMenu(tester, 'a2');
      await _toucher(tester, find.text(g.k7.titre).last);
      // Sans langue : la phrase dit quoi faire, rien n'est demande.
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(find.text(t.ge.comptes.etapes.langueManque), findsOneWidget);
      expect(m.corrections.apercus, isEmpty);
      await _toucher(
        tester,
        find.byKey(FeuilleCorrection.cleLangue('english')),
      );
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(m.corrections.apercus.single.geste, 'ajouter_profil_eleve_adulte');
      expect(m.corrections.apercus.single.params['langue_cours'], 'english');
      await tester.enterText(_champsFeuille(), 'Il veut aussi apprendre');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes.single.nom, 'ajouter_profil_eleve_adulte');
      expect(m.corrections.gestes.single.params['profil'], 'a2');
      expect(m.corrections.gestes.single.params['langueCours'], 'english');
    });

    testWidgets('« Profil en double » : le profil a garder, puis les factures '
        'annulees, mois et montant', (tester) async {
      final _Monte m = await _monter(
        tester,
        apercu: const ApercuCorrection(
          effets: <String, Object?>{
            'classesQuittees': 1,
            'facturesAnnulees': 1,
            'factures': <Object?>[
              <String, Object?>{
                'id': 'x',
                'mois': '2026-11-01',
                'totalMineur': 5060,
                'devise': 'USD',
              },
            ],
            'seancesConservees': 1,
          },
        ),
      );
      await _ouvrirMenu(tester, 'e2');
      await _toucher(tester, find.text(g.double.menu).last);
      // Le choix : les autres eleves de la famille, jamais un adulte qui
      // n'apprend pas, jamais la personne elle-meme.
      expect(find.byKey(FeuilleCorrection.cleGarde('e1')), findsOneWidget);
      expect(find.byKey(FeuilleCorrection.cleGarde('t1')), findsOneWidget);
      expect(find.byKey(FeuilleCorrection.cleGarde('a3')), findsOneWidget);
      expect(find.byKey(FeuilleCorrection.cleGarde('a2')), findsNothing);
      expect(find.byKey(FeuilleCorrection.cleGarde('a4')), findsNothing);
      expect(find.byKey(FeuilleCorrection.cleGarde('e2')), findsNothing);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(find.text(t.ge.comptes.etapes.gardeManque), findsOneWidget);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(m.corrections.apercus.single.params['garde'], 'e1');
      expect(
        find.text(
          t.ge.comptes.etapes.factureDetail(
            mois: '${t.commun.dates.mois[10]} 2026',
            montant: '50,60 \$',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(t.ge.comptes.etapes.seancesConservees(n: 1)),
        findsOneWidget,
      );
      await tester.enterText(_champsFeuille(), 'Inscrite deux fois');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes.single.nom, 'retirer_profil_double');
      expect(m.corrections.gestes.single.params['double'], 'e2');
      expect(m.corrections.gestes.single.params['garde'], 'e1');
    });

    testWidgets('un double qui porte un historique : la raison, ce qu\'il '
        'porte, et pas de confirmation', (tester) async {
      final _Monte m = await _monter(
        tester,
        apercu: const ApercuCorrection(
          effets: <String, Object?>{},
          blocage: BlocageCorrection(
            code: 'historique_a_fusionner',
            params: <String, Object?>{
              'facturesFinancees': 1,
              'notes': 2,
              'paiementsEnCours': 1,
            },
          ),
        ),
      );
      await _ouvrirMenu(tester, 'e2');
      await _toucher(tester, find.text(g.double.menu).last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      final h = t.ge.comptes.etapes.historique;
      expect(find.text(h.facturesFinancees(n: 1)), findsOneWidget);
      expect(find.text(h.notes(n: 2)), findsOneWidget);
      expect(find.text(h.paiementsEnCours(n: 1)), findsOneWidget);
      expect(find.byKey(FeuilleCorrection.cleConfirmer), findsNothing);
      expect(m.corrections.gestes, isEmpty);
    });

    testWidgets('V1-GESTES-SUITE : la meme bourse chez le profil garde, la '
        'bourse du double fermee se lit a l\'apercu', (tester) async {
      final _Monte m = await _monter(
        tester,
        apercu: const ApercuCorrection(
          effets: <String, Object?>{'boursesFermees': 1},
        ),
      );
      await _ouvrirMenu(tester, 'e2');
      await _toucher(tester, find.text(g.double.menu).last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(
        find.text('Bourse du profil retiré fermée (le profil gardé a la même)'),
        findsOneWidget,
      );
      expect(find.byKey(FeuilleCorrection.cleConfirmer), findsOneWidget);
      expect(m.corrections.gestes, isEmpty);
    });

    testWidgets('V1-GESTES-SUITE : une bourse a reporter, la phrase dit quoi '
        'faire, et pas de confirmation', (tester) async {
      final _Monte m = await _monter(
        tester,
        apercu: const ApercuCorrection(
          effets: <String, Object?>{'boursesFermees': 0},
          blocage: BlocageCorrection(
            code: 'bourse_a_reporter',
            params: <String, Object?>{'bourses': 1},
          ),
        ),
      );
      await _ouvrirMenu(tester, 'e2');
      await _toucher(tester, find.text(g.double.menu).last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      final String phrase = phraseDuCode(
        t,
        'bourse_a_reporter',
        const <String, Object?>{'bourses': 1},
      );
      expect(
        phrase,
        contains('Reportez d\'abord la bourse sur le profil gardé'),
      );
      expect(find.text(phrase), findsOneWidget);
      expect(find.text(t.ge.comptes.etapes.boursesFermees), findsNothing);
      expect(find.byKey(FeuilleCorrection.cleConfirmer), findsNothing);
      expect(m.corrections.gestes, isEmpty);
    });

    testWidgets('une vraie dette d\'un mois passe : le mois, et pas de '
        'confirmation', (tester) async {
      final _Monte m = await _monter(
        tester,
        apercu: const ApercuCorrection(
          effets: <String, Object?>{},
          blocage: BlocageCorrection(
            code: 'facture_sans_equivalent',
            params: <String, Object?>{
              'mois': <Object?>['2026-10-01'],
            },
          ),
        ),
      );
      await _ouvrirMenu(tester, 'e2');
      await _toucher(tester, find.text(g.double.menu).last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(
        find.text(
          t.ge.comptes.etapes.factureSansEquivalent(
            mois: '${t.commun.dates.mois[9]} 2026',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byKey(FeuilleCorrection.cleConfirmer), findsNothing);
      expect(m.corrections.gestes, isEmpty);
    });

    testWidgets('la remise de fratrie a revoir, les places hors classe et une '
        'commande en cours se disent', (tester) async {
      await _monter(
        tester,
        apercu: const ApercuCorrection(
          effets: <String, Object?>{
            'rangARevoir': <Object?>['2026-11-01'],
            'seancesAVenirHorsClasse': 2,
          },
        ),
      );
      await _ouvrirMenu(tester, 'e2');
      await _toucher(tester, find.text(g.double.menu).last);
      await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      final e = t.ge.comptes.etapes;
      expect(
        find.text(e.rangARevoir(mois: '${t.commun.dates.mois[10]} 2026')),
        findsOneWidget,
      );
      expect(find.text(e.seancesHorsClasse(n: 2)), findsOneWidget);
    });

    testWidgets('un double retire se lit sous l\'arbre, et se retablit', (
      tester,
    ) async {
      final _Monte m = await _monter(tester);
      expect(find.byKey(FamillePage.cleDouble('d9')), findsOneWidget);
      expect(find.textContaining('Anas Diop'), findsOneWidget);
      await _toucher(tester, find.byKey(FamillePage.cleRetablirDouble('d9')));
      await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
      expect(m.corrections.apercus.single.geste, 'retablir_profil_double');
      await tester.enterText(_champsFeuille(), 'Retrait fait par erreur');
      await _toucher(tester, find.byKey(FeuilleCorrection.cleConfirmer));
      expect(m.corrections.gestes.single.nom, 'retablir_profil_double');
      expect(m.corrections.gestes.single.params['double'], 'd9');
    });

    testWidgets('l\'en-tete propose « Ajouter un enfant a cette famille »', (
      tester,
    ) async {
      final _Monte m = await _monter(tester);
      await _toucher(tester, find.byKey(FamillePage.cleMenuEntete));
      expect(find.text(t.admin.comptes.retrait.actionLigne), findsOneWidget);
      await _toucher(tester, find.text(g.k4a.titre).last);
      expect(find.byType(FeuilleCorrection), findsOneWidget);
      expect(find.text(g.k4a.phrase), findsOneWidget);
      expect(m.corrections.gestes, isEmpty);
    });
  });

  group('disposition', () {
    for (final (double l, double e) in <(double, double)>[
      (390, 1),
      (1280, 1),
      (1440, 1),
      (320, 2),
    ]) {
      testWidgets('$l px, texte x$e : aucun debordement, aucun mot coupe', (
        tester,
      ) async {
        await _monter(tester, largeur: l, hauteur: 2400, echelle: e);
        expect(tester.takeException(), isNull);
        verifierEcranSansMotCoupe(tester);
        if (l >= 1280) {
          // Sur ordinateur, jamais une carte de telephone etiree.
          expect(
            tester.getSize(find.byKey(ArbreFamille.cleNoeud('t1'))).width,
            lessThanOrEqualTo(ArbreFamille.largeurCarte),
          );
        }
      });
    }

    testWidgets('en arabe, 390 px : aucun debordement', (tester) async {
      LocaleSettings.setLocaleSync(AppLocale.ar);
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      await _monter(
        tester,
        largeur: 390,
        hauteur: 2400,
        direction: TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
      await _ouvrirMenu(tester, 'e2');
      expect(tester.takeException(), isNull);
    });
  });

  group('captures R3', skip: dossierCapture == null, () {
    Future<void> prendre(WidgetTester tester, String nom) async {
      // ignore: avoid_print
      print('PNG ${await capturerVue(tester, 'v1_famille_gestes_$nom')}');
    }

    for (final (String nom, double l, double h) in <(String, double, double)>[
      ('1280', 1280, 1100),
      ('390', 390, 2000),
    ]) {
      testWidgets('avant : la titulaire qui apprend, une seule carte $nom', (
        tester,
      ) async {
        await _monter(
          tester,
          famille: _famille(avecDouble: false),
          largeur: l,
          hauteur: h,
        );
        await prendre(tester, 'famille_avant_$nom');
      });

      testWidgets('apres « Ne suit pas de cours » $nom', (tester) async {
        final Famille avant = _famille(avecDouble: false);
        final Famille apres = Famille(
          id: avant.id,
          nom: avant.nom,
          etat: avant.etat,
          couleur: avant.couleur,
          titulaire: NoeudAdulte(
            id: avant.titulaire.id,
            matricule: avant.titulaire.matricule,
            prenom: avant.titulaire.prenom,
            nom: avant.titulaire.nom,
            role: 'guardian',
            profilRetire: true,
          ),
          secondAdulte: avant.secondAdulte,
          enfants: avant.enfants,
          autresAdultes: avant.autresAdultes,
          journal: avant.journal,
          echanges: avant.echanges,
        );
        await _monter(tester, famille: apres, largeur: l, hauteur: h);
        await prendre(tester, 'famille_apres_$nom');
      });

      testWidgets('le menu d\'une carte $nom', (tester) async {
        await _monter(tester, largeur: l, hauteur: h);
        await _ouvrirMenu(tester, 't1');
        await prendre(tester, 'menu_carte_$nom');
      });

      testWidgets('la feuille a l\'apercu $nom', (tester) async {
        await _monter(
          tester,
          largeur: l,
          hauteur: h,
          apercu: const ApercuCorrection(
            effets: <String, Object?>{
              'classesQuittees': 1,
              'factures': <Object?>[
                <String, Object?>{
                  'id': 'x',
                  'mois': '2026-11-01',
                  'totalMineur': 5060,
                  'devise': 'USD',
                },
                <String, Object?>{
                  'id': 'y',
                  'mois': '2026-12-01',
                  'totalMineur': 0,
                  'devise': 'USD',
                },
              ],
              'seancesConservees': 1,
            },
          ),
        );
        await _ouvrirMenu(tester, 'e2');
        await _toucher(tester, find.text(t.ge.comptes.gestes.double.menu).last);
        await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
        await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
        await prendre(tester, 'feuille_apercu_$nom');
      });
    }
  });

  group('captures R3 V1-GESTES-SUITE', skip: dossierCapture == null, () {
    Future<void> prendre(WidgetTester tester, String nom) async {
      // ignore: avoid_print
      print('PNG ${await capturerVue(tester, 'v1_gestes_suite_$nom')}');
    }

    for (final (String nom, ApercuCorrection apercu)
        in <(String, ApercuCorrection)>[
          (
            'bourse_fermee_390',
            const ApercuCorrection(
              effets: <String, Object?>{
                'classesQuittees': 1,
                'boursesFermees': 1,
                'seancesConservees': 1,
              },
            ),
          ),
          (
            'bourse_a_reporter_390',
            const ApercuCorrection(
              effets: <String, Object?>{'boursesFermees': 0},
              blocage: BlocageCorrection(
                code: 'bourse_a_reporter',
                params: <String, Object?>{'bourses': 1},
              ),
            ),
          ),
        ]) {
      testWidgets('profil en double, $nom', (tester) async {
        await _monter(tester, largeur: 390, hauteur: 2000, apercu: apercu);
        await _ouvrirMenu(tester, 'e2');
        await _toucher(tester, find.text(t.ge.comptes.gestes.double.menu).last);
        await _toucher(tester, find.byKey(FeuilleCorrection.cleGarde('e1')));
        await _toucher(tester, find.byKey(FeuilleCorrection.cleContinuer));
        await prendre(tester, 'feuille_$nom');
      });
    }
  });
}
