// CY-E2 : la page d'une demande de creneau en entier. Ce qu'elle montre
// (enfant, famille, creneau, demandes du meme creneau, historique), le geste
// juste selon l'origine (jamais « Creer la classe » pour une famille seule ; «
// Inviter a choisir dans la vitrine » avant la vitrine), la prise en charge une
// fois, la minute d'un autre creneau propose, les etats (introuvable, droit,
// erreur), un seul bouton plein, et les largeurs 390, 1280 et 1440. Noms
// fictifs.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart'
    show EnseignantDuCours;
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart' show Routes;
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart'
    show LibellesGroupe;
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demande_creneau_page.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/libelles_demandes_creneaux.dart'
    show dateCourte, dateDansPhrase;
import 'package:rewayah_academy/features/admin_demandes_creneaux/routes_demandes_creneaux.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart'
    show
        capturerVue,
        chargerPolicesDuDepot,
        dossierCapture,
        masquerRubanDebug,
        sautSansCapture;
import '../../support/faux_demandes_creneaux.dart';
import '../../support/faux_whatsapp_direction.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

Future<void> _monter(
  WidgetTester tester, {
  FauxDemandesCreneaux? port,
  FauxDemandeEntiere? entiere,
  String id = 'd1',
  double largeur = 1440,
  double hauteur = 900,
  List<Override> autres = const <Override>[],
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    hoteRoutant(
      depart: RoutesDemandesCreneaux.demandePour(id),
      routes: <RouteBase>[
        GoRoute(
          path: RoutesDemandesCreneaux.liste,
          builder: (BuildContext _, GoRouterState etat) =>
              Text('liste:${etat.uri}'),
        ),
        GoRoute(
          path: RoutesDemandesCreneaux.demande,
          builder: (BuildContext _, GoRouterState etat) =>
              DemandeCreneauPage(demandeId: etat.pathParameters['demandeId']!),
        ),
        GoRoute(
          path: '/admin/eleves/:id',
          builder: (BuildContext _, GoRouterState etat) =>
              Text('temoin:${etat.uri.path}'),
        ),
        GoRoute(
          path: '/admin/familles/:id',
          builder: (BuildContext _, GoRouterState etat) =>
              Text('temoin:${etat.uri.path}'),
        ),
        GoRoute(
          path: Routes.adminPersonnesCandidatures,
          builder: (BuildContext _, GoRouterState etat) =>
              Text('temoin:${etat.uri}'),
        ),
      ],
      surcharges: <Override>[
        ...surchargesDemandesCreneaux(
          port ?? FauxDemandesCreneaux(),
          entiere: entiere,
        ),
        ...autres,
      ],
      avis: true,
    ),
  );
  await tester.pumpAndSettle();
}

/// Le droit de lire les candidatures, rendu par le serveur.
List<Override> _litCandidatures({required bool lit}) => <Override>[
  capacitesCandidaturesProvider.overrideWith(
    (Ref _) async => CapacitesCandidatures(peutLire: lit),
  ),
];

/// Une demande que seuls des candidats tiendraient.
FauxDemandeEntiere _sansActif() => FauxDemandeEntiere(
  demandes: <String, Map<String, Object?>>{
    'd1': <String, Object?>{
      ...demandeEntiereJson('d1'),
      'enseignants_disponibles': 3,
      'enseignants_actifs': 0,
      'candidats_a_recevoir': 3,
    },
  },
);

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  group('Contenu', () {
    testWidgets('l\'enfant, la famille, le creneau, les demandes du meme '
        'creneau et ce qui a deja ete fait, en un appel', (
      WidgetTester tester,
    ) async {
      final FauxDemandeEntiere entiere = FauxDemandeEntiere(
        demandes: <String, Map<String, Object?>>{
          'd1': demandeEntiereJson('d1', etat: 'prise_en_charge'),
        },
      );
      await _monter(tester, entiere: entiere);
      expect(entiere.lectures, <String>['d1']);
      for (final String c in <String>[
        'cy-detail-creneau',
        'cy-detail-eleve',
        'cy-detail-famille',
        'cy-detail-groupe',
        'cy-detail-historique',
        'cy-detail-gestes',
      ]) {
        expect(_cle(c), findsOneWidget, reason: c);
      }
      expect(
        find.text(LibellesGroupe.insecable(t.cy.detail.age(n: 8))),
        findsOneWidget,
      );
      expect(find.text(t.cy.detail.genres.garcon), findsOneWidget);
      expect(find.textContaining('famille@example.org'), findsOneWidget);
      for (final String geste in <String>[
        t.cy.detail.hist.envoyee,
        t.cy.detail.hist.prendreEnCharge,
      ]) {
        expect(
          find.descendant(
            of: _cle('cy-detail-historique'),
            matching: find.text(geste),
          ),
          findsOneWidget,
          reason: geste,
        );
      }
      expect(find.text(t.cy.detail.creerPossible), findsOneWidget);
      // L'autre demande du meme creneau s'ouvre d'un toucher.
      expect(_cle('cy-detail-groupe-d4'), findsOneWidget);
    });

    testWidgets('sans le droit de voir le contact : une phrase, aucune '
        'coordonnee', (WidgetTester tester) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': demandeEntiereJson('d1', contact: false),
          },
        ),
      );
      expect(_cle('cy-detail-contact-reserve'), findsOneWidget);
      expect(find.textContaining('example.org'), findsNothing);
    });

    testWidgets('un cours individuel : ce que la famille a lu, jamais un '
        'creneau partage ; un enseignant choisi, et le cours se cree', (
      WidgetTester tester,
    ) async {
      if (dossierCapture != null) {
        await tester.runAsync(chargerPolicesDuDepot);
        masquerRubanDebug();
      }
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(
        tester,
        port: port,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': <String, Object?>{
              ...demandeEntiereJson(
                'd1',
                etat: 'prise_en_charge',
                avecGroupe: false,
                creerPossible: false,
                gestes: <Object?>[
                  'contre_proposer',
                  'fermer_demande',
                  'creer_cours_individuel_depuis_demande',
                ],
              ),
              'source_mots': 'Un cours individuel',
              'format': 'individuel',
              'individuel': <String, Object?>{
                'duree_minutes': 45,
                'seances_semaine': 3,
                'prix_mineur': 7900,
                'devise': 'USD',
              },
            },
          },
        ),
      );
      expect(_cle('cy-detail-individuel'), findsOneWidget);
      // Le titre de la carte, et l'origine de la demande.
      expect(find.text(t.choixCours.individuel), findsNWidgets(2));
      expect(_cle('cy-detail-groupe'), findsNothing);
      expect(
        find.text(t.choixCours.seances(n: 3, minutes: 45)),
        findsOneWidget,
      );
      if (dossierCapture != null) {
        await capturerVue(tester, 'direction-01-demande');
      }
      await _toucher(tester, _cle('cy-detail-principal-creerIndividuel'));
      final Finder envoyer = _cle('cy-envoyer-individuel');
      // Sans enseignant, rien ne part.
      await _toucher(tester, envoyer);
      expect(port.appels.where((String x) => x.startsWith('ind')), isEmpty);
      // Les libres d'abord ; un enseignant pris se voit, et ne se choisit pas.
      expect(find.textContaining(t.cy.individuel.etats.libre), findsOneWidget);
      expect(
        find.textContaining(t.cy.individuel.etats.horsDisponibilites),
        findsOneWidget,
      );
      expect(find.textContaining(t.cy.individuel.etats.pris), findsOneWidget);
      if (dossierCapture != null) {
        await capturerVue(tester, 'direction-02-enseignant');
      }
      await _toucher(tester, find.text('Zaynab Fictive'));
      await _toucher(tester, envoyer);
      expect(port.appels.where((String x) => x.startsWith('ind')), isEmpty);
      await _toucher(tester, find.text('Maryam Fictive'));
      // Pris entre-temps : la phrase nomme l'autre cours, son jour, son heure.
      port.refusIndividuel = const GesteRefuse(
        'enseignant_occupe',
        <String, Object?>{
          'classe': 'Classe Fictive',
          'jour': 2,
          'heure': 18,
          'minute': 30,
          'fuseau': 'Europe/Paris',
        },
      );
      await _toucher(tester, envoyer);
      expect(find.textContaining('Classe Fictive'), findsOneWidget);
      expect(find.textContaining('mardi'), findsWidgets);
      port
        ..refusIndividuel = null
        ..appels.clear();
      await _toucher(tester, find.text('Maryam Fictive'));
      await _toucher(tester, envoyer);
      expect(
        port.appels.where((String x) => x.startsWith('individuel:d1:')),
        hasLength(1),
      );
      expect(find.text(t.cy.individuel.succes), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 10));
    });

    for (final (String cas, Object lus, String Function() phrase)
        in <(String, Object, String Function())>[
          (
            'aucun enseignant',
            const <EnseignantDuCours>[],
            () => t.cy.individuel.videTitre,
          ),
          (
            'liste pas lue',
            'panne',
            () => t.commun.selecteurPersonne.erreurEnseignantTitre,
          ),
        ]) {
      testWidgets('creer le cours individuel, $cas : la phrase, et rien ne '
          'part', (WidgetTester tester) async {
        final FauxDemandesCreneaux port = FauxDemandesCreneaux()
          ..enseignantsDuCours = lus;
        await _monter(
          tester,
          port: port,
          entiere: FauxDemandeEntiere(
            demandes: <String, Map<String, Object?>>{
              'd1': <String, Object?>{
                ...demandeEntiereJson(
                  'd1',
                  etat: 'prise_en_charge',
                  avecGroupe: false,
                  creerPossible: false,
                  gestes: <Object?>['creer_cours_individuel_depuis_demande'],
                ),
                'format': 'individuel',
                'individuel': <String, Object?>{
                  'duree_minutes': 45,
                  'seances_semaine': 3,
                  'prix_mineur': 7900,
                  'devise': 'USD',
                },
              },
            },
          ),
        );
        await _toucher(tester, _cle('cy-detail-principal-creerIndividuel'));
        await tester.pumpAndSettle(const Duration(seconds: 10));
        expect(find.text(phrase()), findsOneWidget);
        if (lus is String) {
          // « Reessayer » relit la liste, elle seule.
          port.enseignantsDuCours = FauxDemandesCreneaux().enseignantsDuCours;
          await _toucher(tester, find.text(t.commun.reessayer).last);
          expect(find.text('Maryam Fictive'), findsOneWidget);
        }
        await _toucher(tester, _cle('cy-envoyer-individuel'));
        expect(port.appels.where((String x) => x.startsWith('ind')), isEmpty);
      });
    }

    testWidgets('un creneau a la minute : la phrase qui dit qu\'il ne se '
        'regroupe pas', (WidgetTester tester) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': demandeEntiereJson(
              'd1',
              aLaMinute: true,
              avecGroupe: false,
              creerPossible: false,
            ),
          },
        ),
      );
      expect(_cle('cy-detail-a-la-minute'), findsOneWidget);
      expect(find.text(t.cy.detail.sansGroupe), findsOneWidget);
    });

    testWidgets('RESTES-CL R-07b : l\'attente depassee se dit sur la demande, '
        'avec le delai prevu ; sinon rien', (WidgetTester tester) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': <String, Object?>{
              ...demandeEntiereJson('d1'),
              'attente_depassee': true,
              'alerte_heures': 72,
            },
          },
        ),
      );
      expect(_cle('cy-detail-attente-depassee'), findsOneWidget);
      expect(
        find.text(
          LibellesGroupe.insecable(t.cy.ligne.attenteDepassee(heures: '72')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('RESTES-CL R-07b : pas de delai depasse, pas de phrase', (
      WidgetTester tester,
    ) async {
      await _monter(tester);
      expect(_cle('cy-detail-attente-depassee'), findsNothing);
    });

    testWidgets('les liens vers le dossier de l\'eleve et la page de la '
        'famille', (WidgetTester tester) async {
      await _monter(tester);
      await _toucher(tester, _cle('cy-detail-dossier-eleve'));
      expect(find.text('temoin:/admin/eleves/eleve-d1'), findsOneWidget);
      GoRouter.of(tester.element(find.textContaining('temoin:'))).pop();
      await tester.pumpAndSettle();
      await _toucher(tester, _cle('cy-detail-dossier-famille'));
      expect(find.text('temoin:/admin/familles/foyer-1'), findsOneWidget);
    });
  });

  // CANDIDATS-A-RECEVOIR (25/12/2026) : la cloche ouvre la demande, la demande
  // mene aux entretiens quand aucun enseignant actif ne tient le creneau.
  group('Candidats a recevoir', () {
    testWidgets('aucun enseignant actif : la phrase vraie et « Entretiens a '
        'faire en premier »', (WidgetTester tester) async {
      await _monter(
        tester,
        entiere: _sansActif(),
        autres: _litCandidatures(lit: true),
      );
      expect(
        find.text('Aucun enseignant libre, 3\u00a0candidats à recevoir'),
        findsOneWidget,
      );
      // Assez de demandes, mais jamais « la classe peut ouvrir ».
      expect(find.text(t.cy.creneau.seuilAtteint), findsOneWidget);
      expect(find.text(t.cy.detail.creerPossible), findsNothing);
      await _toucher(tester, _cle('cy-detail-entretiens-premier'));
      expect(
        find.text('temoin:${Routes.adminPersonnesCandidatures}?vue=entretiens'),
        findsOneWidget,
      );
    });

    testWidgets('sans le droit de lire les candidatures : la phrase, pas le '
        'lien', (WidgetTester tester) async {
      await _monter(
        tester,
        entiere: _sansActif(),
        autres: _litCandidatures(lit: false),
      );
      expect(
        find.text('Aucun enseignant libre, 3\u00a0candidats à recevoir'),
        findsOneWidget,
      );
      expect(_cle('cy-detail-entretiens-premier'), findsNothing);
    });

    testWidgets('un enseignant actif : aucun lien vers les entretiens', (
      WidgetTester tester,
    ) async {
      await _monter(tester, autres: _litCandidatures(lit: true));
      expect(_cle('cy-detail-entretiens-premier'), findsNothing);
    });
  });

  // Ligne 40 : regarder n'ecrit jamais ; la prise en charge est un bouton.
  group('Prise en charge par un bouton', () {
    testWidgets('ouvrir une demande a traiter n\'ecrit rien : aucune prise '
        'en charge, une seule lecture', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      final FauxDemandeEntiere entiere = FauxDemandeEntiere();
      await _monter(tester, port: port, entiere: entiere);
      expect(port.appels.where((String a) => a.startsWith('prendre')), isEmpty);
      expect(entiere.lectures, <String>['d1']);
      await tester.pump(const Duration(minutes: 2));
      expect(port.appels.where((String a) => a.startsWith('prendre')), isEmpty);
      // L'etat se lit sur la demande, en une phrase ; le geste est le seul
      // bouton plein, et il porte son verbe.
      expect(find.text(t.cy.detail.phraseATraiter), findsOneWidget);
      expect(_cle('cy-detail-principal-prendre'), findsOneWidget);
      expect(
        find.descendant(
          of: _cle('cy-detail-principal-prendre'),
          matching: find.text(t.cy.actions.prendre),
        ),
        findsOneWidget,
      );
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('toucher « Prendre en charge » : un appel, une relecture, '
        'l\'avis en haut le redit', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      final FauxDemandeEntiere entiere = FauxDemandeEntiere();
      await _monter(tester, port: port, entiere: entiere);
      await _toucher(tester, _cle('cy-detail-principal-prendre'));
      expect(port.appels.where((String a) => a == 'prendre:d1'), hasLength(1));
      expect(entiere.lectures, <String>['d1', 'd1']);
      // Le message est dans l'avis flottant, pas dans le contenu.
      expect(
        find.descendant(
          of: find.byType(AvisFlottant),
          matching: find.text(t.cy.detail.prise),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(DemandeCreneauPage),
          matching: find.text(t.cy.detail.prise),
        ),
        findsNothing,
      );
      // Six secondes, puis il part.
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pumpAndSettle();
      expect(find.text(t.cy.detail.prise), findsNothing);
      expect(entiere.lectures, hasLength(2));
    });

    testWidgets('la demande prise montre qui la suit, et depuis quand', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': demandeEntiereJson('d1', etat: 'prise_en_charge'),
          },
        ),
      );
      expect(
        find.descendant(
          of: _cle('cy-detail-phrase-etat'),
          matching: find.textContaining('Khadija F.'),
          matchRoot: true,
        ),
        findsOneWidget,
      );
      expect(_cle('cy-detail-principal-prendre'), findsNothing);
    });

    testWidgets('refus du serveur : le bouton revient, l\'avis reste '
        'jusqu\'a sa fermeture', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux()
        ..erreurPrendre = const GesteRefuse('deja_pris');
      await _monter(tester, port: port);
      await _toucher(tester, _cle('cy-detail-principal-prendre'));
      expect(find.byType(AvisFlottant), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.byType(AvisFlottant), findsOneWidget);
      expect(_cle('cy-detail-principal-prendre'), findsOneWidget);
      await _toucher(tester, find.byKey(AvisFlottant.cleFermer));
      expect(find.byType(AvisFlottant), findsNothing);
    });

    testWidgets('aucune reponse : « Resultat inconnu », et « Verifier la '
        'demande » relit', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux()
        ..erreurPrendre = TimeoutException('lent');
      final FauxDemandeEntiere entiere = FauxDemandeEntiere();
      await _monter(tester, port: port, entiere: entiere);
      await _toucher(tester, _cle('cy-detail-principal-prendre'));
      expect(_cle('cy-detail-inconnu'), findsOneWidget);
      await _toucher(tester, _cle('cy-detail-verifier'));
      expect(entiere.lectures, <String>['d1', 'd1']);
      expect(_cle('cy-detail-inconnu'), findsNothing);
    });
  });

  group('Le geste juste selon l\'origine', () {
    testWidgets('creneau pret (plusieurs familles) : « Creer la classe avec '
        'ces demandes », le seul bouton plein', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(
        tester,
        port: port,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': demandeEntiereJson(
              'd1',
              etat: 'prise_en_charge',
              gestes: <Object?>[
                'contre_proposer',
                'fermer_demande',
                'creer_classe_depuis_demandes',
              ],
            ),
          },
        ),
      );
      verifierUnSeulBoutonPlein(tester);
      final Finder creer = _cle('cy-detail-principal-creer');
      expect(creer, findsOneWidget);
      await _toucher(tester, creer);
      await _toucher(tester, _cle('cy-envoyer-creer-c1'));
      expect(port.appels, contains('creer:d1,d4,d5,d6:null'));
      expect(find.text(t.cy.creer.fait), findsOneWidget);
    });

    testWidgets('une seule famille : jamais « Creer la classe »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': demandeEntiereJson(
              'd1',
              familles: 1,
              creerPossible: false,
              etat: 'prise_en_charge',
            ),
          },
        ),
      );
      expect(_cle('cy-detail-principal-creer'), findsNothing);
      expect(find.text(t.cy.creneau.creer), findsNothing);
      expect(find.text(t.cy.detail.uneFamille), findsOneWidget);
      // Le geste mis en avant devient « Proposer un autre creneau ».
      expect(_cle('cy-detail-principal-proposer'), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('meme si le serveur rendait le geste, rien sans '
        '« creer_possible »', (WidgetTester tester) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd1': demandeEntiereJson(
              'd1',
              familles: 1,
              creerPossible: false,
              etat: 'prise_en_charge',
              gestes: <Object?>[
                'contre_proposer',
                'fermer_demande',
                'creer_classe_depuis_demandes',
              ],
            ),
          },
        ),
      );
      expect(_cle('cy-detail-principal-creer'), findsNothing);
    });

    testWidgets('avant la vitrine : « Inviter a choisir dans la vitrine », '
        'ni creneau a proposer ni regroupement', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(
        tester,
        port: port,
        id: 'd3',
        entiere: FauxDemandeEntiere(
          demandes: <String, Map<String, Object?>>{
            'd3': demandeEntiereJson(
              'd3',
              prenom: 'Idris',
              origine: 'avant_vitrine',
            ),
          },
        ),
      );
      expect(_cle('cy-detail-principal-inviter'), findsOneWidget);
      expect(_cle('cy-detail-proposer'), findsNothing);
      expect(_cle('cy-detail-groupe'), findsNothing);
      await _toucher(tester, _cle('cy-detail-principal-inviter'));
      await _toucher(tester, find.text(t.cy.inviter.motifs.first));
      await _toucher(tester, _cle('cy-envoyer-inviter-d3'));
      expect(port.appels, contains('inviter:d3'));
      expect(find.text(t.cy.inviter.fait), findsOneWidget);
    });

    testWidgets('proposer un autre creneau a la minute (CY-S2)', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port: port);
      await _toucher(tester, _cle('cy-detail-proposer'));
      for (final int j in <int>[2, 4, 6]) {
        await _toucher(tester, _cle('cy-proposer-jour-$j'));
      }
      // L'heure et ses minutes dans un seul champ. Depuis 20261210216000, une
      // demande a la minute se regroupe : plus aucune phrase « ne se regroupe
      // pas encore ».
      final Finder champ = find.descendant(
        of: find.byKey(ChampHeure.champKey),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(champ);
      await tester.enterText(champ, '19:20');
      await tester.pumpAndSettle();
      expect(find.text(t.horairesMinutes.invalide), findsWidgets);
      await tester.enterText(champ, '19:30');
      await tester.pumpAndSettle();
      expect(find.text(t.horairesMinutes.invalide), findsNothing);
      await _toucher(tester, find.text(t.cy.proposer.motifs.first));
      await _toucher(tester, _cle('cy-envoyer-proposer-d1'));
      expect(port.appels, contains('proposer:d1:2,4,6:19:30'));
    });
  });

  group('Etats', () {
    testWidgets('introuvable : une phrase et le retour aux demandes', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          demandes: const <String, Map<String, Object?>>{},
        ),
      );
      expect(_cle('cy-detail-introuvable'), findsOneWidget);
      await _toucher(tester, find.text(t.cy.detail.retour));
      expect(find.textContaining('liste:'), findsOneWidget);
    });

    testWidgets('droit manquant : l\'etat du droit, pas une erreur', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          erreur: const PostgrestException(message: 'refus', code: '42501'),
        ),
      );
      expect(_cle('cy-detail-droit'), findsOneWidget);
    });

    testWidgets('erreur : l echec commun du serveur et « Reessayer »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        entiere: FauxDemandeEntiere(
          erreur: const PostgrestException(message: 'panne', code: '500'),
        ),
      );
      final EtatSysteme etat = tester.widget<EtatSysteme>(
        find.byType(EtatSysteme),
      );
      expect(etat.nature, NatureEtat.echecServeur);
      expect(
        find.text(EtatSysteme.libelleActionPar(NatureEtat.echecServeur)),
        findsOneWidget,
      );
    });
  });

  group('Largeurs (390, 1280, 1440)', () {
    for (final double largeur in <double>[390, 1280, 1440]) {
      testWidgets('$largeur : aucun debordement, deux colonnes au bureau', (
        WidgetTester tester,
      ) async {
        await _monter(tester, largeur: largeur);
        expect(tester.takeException(), isNull);
        final double gauche = tester.getTopLeft(_cle('cy-detail-creneau')).dx;
        final double gestes = tester.getTopLeft(_cle('cy-detail-gestes')).dx;
        if (largeur >= 1280) {
          // Le volet des gestes est a cote de la demande, jamais dessous.
          expect(gestes, greaterThan(gauche));
          expect(
            tester.getSize(_cle('cy-detail-creneau')).width,
            lessThan(largeur * 0.75),
          );
        } else {
          expect(gestes, gauche);
        }
        verifierUnSeulBoutonPlein(tester);
      });
    }
  });

  test(
    'une date au milieu d une phrase : « le dimanche 29 novembre »',
    () async {
      final DateTime d = DateTime(2026, 11, 29, 12);
      expect(dateCourte(d), startsWith('Dimanche'));
      expect(dateDansPhrase(d), startsWith('dimanche 29'));
      await LocaleSettings.setLocale(AppLocale.en);
      addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      expect(dateDansPhrase(d), startsWith('Sunday'));
    },
  );

  // Captures R3 : R-07b, la demande dont l'attente a depasse le delai prevu.
  group('captures R3 RESTES-CL', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 844),
          ('1440', 1440, 900),
        ]) {
      testWidgets('attente depassee $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          largeur: largeur,
          hauteur: hauteur,
          entiere: FauxDemandeEntiere(
            demandes: <String, Map<String, Object?>>{
              'd1': <String, Object?>{
                ...demandeEntiereJson('d1'),
                'attente_depassee': true,
                'attente_minutes': 3 * 24 * 60 + 5 * 60,
                'alerte_heures': 48,
              },
            },
          ),
        );
        await capturerVue(tester, 'r07b_attente_depassee_fr_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  group('captures CANDIDATS-A-RECEVOIR', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 2300),
          ('1440', 1440, 900),
        ]) {
      testWidgets('demande sans enseignant actif $nom', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          largeur: largeur,
          hauteur: hauteur,
          entiere: _sansActif(),
          autres: _litCandidatures(lit: true),
        );
        await capturerVue(tester, 'car_03_demande_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  // La demande de creneau pose le composant WhatsApp unique (numero jamais
  // donne, gestes offerts).
  group('captures LOT 5A demande', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 2000),
          ('1280', 1280, 1500),
        ]) {
      testWidgets('lot5a demande $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          largeur: largeur,
          hauteur: hauteur,
          autres: <Override>[
            portWhatsappDirectionProvider.overrideWithValue(
              FauxWhatsappDirection(
                const FicheWhatsapp(
                  candidatureId: 'c1',
                  peutDemander: true,
                  peutAjouter: true,
                ),
              ),
            ),
          ],
        );
        await capturerVue(tester, 'lot5a_demande_creneau_fr_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });
}
