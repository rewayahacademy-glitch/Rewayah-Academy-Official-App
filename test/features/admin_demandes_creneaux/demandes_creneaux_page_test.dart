// CY-E1 : la page « Demandes de creneaux » (deux vues des memes demandes), un
// geste (fermer avec motif), la prise en charge par un bouton, le dossier d'un
// creneau, les retours dans l'avis en haut, les etats vide et erreur, et les
// largeurs 390, 1280 et 1440. Noms fictifs.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/whatsapp_direction.dart';
import 'package:rewayah_academy/core/fichiers/ouvrir_onglet.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart'
    show FiltreEtatDemandes, GroupeCreneau, LigneDemandeCreneau;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart'
    show DisqueRetour;
import 'package:rewayah_academy/features/admin_demandes_creneaux/demande_creneau_page.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demandes_creneaux_page.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/dossier_creneau.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/libelles_demandes_creneaux.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/routes_demandes_creneaux.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../support/faux_demandes_creneaux.dart';
import '../../support/faux_whatsapp_direction.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_conseils.dart';
import '../../support/harnais.dart';

Future<void> _monter(
  WidgetTester tester,
  FauxDemandesCreneaux port, {
  double largeur = 1440,
  double hauteur = 900,
  String depart = Routes.adminOperationsDemandesCreneaux,
  FauxConseils? conseils,
  FauxDemandeEntiere? entiere,
  List<Override> plus = const <Override>[],
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    hoteRoutant(
      depart: depart,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.adminOperationsDemandesCreneaux,
          builder: (BuildContext _, GoRouterState _) =>
              const DemandesCreneauxPage(),
        ),
        // CY-E2 : la demande en entier est une page (elle remplace la
        // feuille de CY-E1).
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
      ],
      surcharges: <Override>[
        ...surchargesDemandesCreneaux(
          port,
          conseils: conseils,
          entiere: entiere,
        ),
        // Capacites, source du numero et ouvreur fictifs.
        ...plus,
      ],
      avis: true,
    ),
  );
  await tester.pumpAndSettle();
}

/// Le message montre dans l'avis en haut (jamais dans la page).
Finder _dansAvis(String message) => find.descendant(
  of: find.byType(AvisFlottant),
  matching: find.text(message),
);

Future<void> _versUneParUne(WidgetTester tester) async {
  await tester.tap(find.text(t.cy.uneParUne).first);
  await tester.pumpAndSettle();
}

void main() {
  group('Par creneau (la vue par defaut)', () {
    testWidgets('le creneau, ses demandes, « Prete a ouvrir » et le seuil', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux());
      expect(
        find.byKey(const ValueKey<String>('cy-table-creneaux')),
        findsOneWidget,
      );
      expect(find.text(t.cy.creneau.pret), findsOneWidget);
      expect(
        find.text(t.cy.creneau.nbSurSeuil(nb: '4', seuil: '$seuilDeTest')),
        findsWidgets,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-creneau-demande-d4')),
        findsOneWidget,
      );
      expect(find.textContaining('Zakaria'), findsWidgets);
    });

    testWidgets('« Creer la classe avec ces demandes » appelle le serveur '
        'avec les demandes du creneau, sans enseignant par defaut', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await tester.tap(find.byKey(const ValueKey<String>('cy-creer-c1')));
      await tester.pumpAndSettle();
      expect(find.text(t.cy.creer.sansEnseignantDetail), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-envoyer-creer-c1')),
      );
      await tester.pumpAndSettle();
      expect(port.appels, contains('creer:d1,d4,d5,d6:null'));
      expect(_dansAvis(t.cy.creer.fait), findsOneWidget);
    });

    testWidgets('CY-E2 : « Creer la classe » seulement quand le serveur le '
        'permet (jamais une famille seule)', (WidgetTester tester) async {
      final Map<String, Object?> g = groupesCreneaux();
      final Map<String, Object?> groupe = Map<String, Object?>.of(
        (g['groupes']! as List<Object?>).first! as Map<String, Object?>,
      )..addAll(<String, Object?>{'familles': 1, 'creer_possible': false});
      await _monter(
        tester,
        FauxDemandesCreneaux(
          groupes: groupesCreneaux(groupes: <Object?>[groupe]),
        ),
      );
      expect(find.byKey(const ValueKey<String>('cy-creer-c1')), findsNothing);
    });

    testWidgets('vide : une phrase, jamais un ecran mort', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(groupes: groupesCreneaux(groupes: <Object?>[])),
      );
      expect(
        find.byKey(const ValueKey<String>('cy-vide-creneaux')),
        findsOneWidget,
      );
    });

    testWidgets('erreur : la phrase et « Reessayer »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux(panne: true));
      expect(find.byKey(const ValueKey<String>('cy-erreur')), findsOneWidget);
      expect(find.text(t.cy.erreur), findsOneWidget);
    });
  });

  group('Une par une', () {
    testWidgets('les demandes, l\'attente passee le seuil, qui l\'a prise', (
      WidgetTester tester,
    ) async {
      // Toutes les demandes : la prise en charge par Khadija n'est plus « A
      // traiter ».
      await _monter(
        tester,
        FauxDemandesCreneaux(),
        depart:
            '${Routes.adminOperationsDemandesCreneaux}?vue=une_par_une&etat=toutes',
      );
      expect(
        find.byKey(const ValueKey<String>('cy-table-file')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-attente-depassee-d1')),
        findsOneWidget,
      );
      expect(find.textContaining('Khadija F.'), findsWidgets);
      expect(find.text('Une place de la vitrine'), findsWidgets);
      // Les filtres en champs deroulants.
      expect(
        find.byKey(const ValueKey<String>('cy-filtre-etat')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-filtre-langue')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-filtre-public')),
        findsOneWidget,
      );
    });

    testWidgets('LOT 4 : ouvrir une demande n\'ecrit rien ; au retour, '
        'la liste relit une fois', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-demande-d1')));
      await tester.pumpAndSettle();
      expect(port.appels.where((String a) => a.startsWith('prendre')), isEmpty);
      expect(
        find.byKey(const ValueKey<String>('cy-detail-page-d1')),
        findsOneWidget,
      );
      final int lectures = port.appels
          .where((String a) => a.startsWith('lire:'))
          .length;
      await tester.tap(find.byType(DisqueRetour));
      await tester.pumpAndSettle();
      expect(
        port.appels.where((String a) => a.startsWith('lire:')).length,
        lectures + 1,
      );
    });

    testWidgets('LOT 4 : « Prendre en charge » du menu : un appel, le '
        'message dans l\'avis en haut', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.cy.actions.prendre).last);
      await tester.pumpAndSettle();
      expect(port.appels.where((String a) => a == 'prendre:d1'), hasLength(1));
      expect(_dansAvis(t.cy.detail.prise), findsOneWidget);
      // L'avis est en haut de l'ecran, a la meme place sur chaque page ; la
      // page ne le fait plus descendre sous sa navigation ni sous ses
      // controles.
      expect(
        tester.getTopLeft(find.byType(AvisFlottant)).dy,
        lessThanOrEqualTo(AppSpacing.sm + 1),
      );
      // Le message disparait apres son maintien.
      await tester.pump(AppMouvement.avisMaintien);
      await tester.pumpAndSettle();
      expect(_dansAvis(t.cy.detail.prise), findsNothing);
    });

    testWidgets('LOT 4 : a 390, l\'avis entier, en haut de l\'ecran', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux(), largeur: 390, hauteur: 844);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.cy.actions.prendre).last);
      await tester.pumpAndSettle();
      // Le message entier, jamais coupe.
      final Text texte = tester.widget<Text>(_dansAvis(t.cy.detail.prise));
      expect(texte.maxLines, isNull);
      expect(texte.overflow, isNot(TextOverflow.ellipsis));
      expect(
        tester.getTopLeft(find.byType(AvisFlottant)).dy,
        lessThanOrEqualTo(AppSpacing.sm + 1),
      );
    });

    testWidgets('LOT 4 : apres la prise en charge, la ligne quitte « A '
        'traiter », le compteur suit, et la ligne dit qui l\'a prise', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await _versUneParUne(tester);
      expect(
        find.byKey(const ValueKey<String>('cy-demande-d1')),
        findsOneWidget,
      );
      expect(
        find.textContaining('${filtreEnMots(FiltreEtatDemandes.aTraiter)} · 2'),
        findsWidgets,
      );
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.cy.actions.prendre).last);
      await tester.pumpAndSettle();
      // Le filtre « A traiter » ne garde pas une ligne traitee.
      expect(find.byKey(const ValueKey<String>('cy-demande-d1')), findsNothing);
      expect(
        find.textContaining('${filtreEnMots(FiltreEtatDemandes.aTraiter)} · 1'),
        findsWidgets,
      );
      // Dans « Prises en charge », la ligne dit qui et depuis quand.
      await _monter(
        tester,
        port,
        depart:
            '${Routes.adminOperationsDemandesCreneaux}'
            '?vue=une_par_une&etat=prise_en_charge',
      );
      final Finder ligne = find.byKey(const ValueKey<String>('cy-demande-d1'));
      expect(ligne, findsOneWidget);
      expect(
        find.descendant(
          of: ligne,
          matching: find.textContaining('Prise en charge par Khadija F., le'),
        ),
        findsWidgets,
      );
    });

    testWidgets('LOT 4 : le menu sans reponse : « Resultat inconnu » et '
        '« Verifier la demande » sur la ligne', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux()
        ..erreurPrendre = TimeoutException('lent');
      await _monter(tester, port);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.cy.actions.prendre).last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('cy-inconnu-d1')),
        findsOneWidget,
      );
      // Ni reussite ni echec dans l'avis : le resultat n'est pas connu.
      expect(find.byType(AvisFlottant), findsNothing);
      final int lectures = port.appels
          .where((String a) => a.startsWith('lire:'))
          .length;
      await tester.tap(find.byKey(const ValueKey<String>('cy-verifier-d1')));
      await tester.pumpAndSettle();
      expect(
        port.appels.where((String a) => a.startsWith('lire:')).length,
        greaterThan(lectures),
      );
      expect(find.byKey(const ValueKey<String>('cy-inconnu-d1')), findsNothing);
    });

    test('LOT 4 : le projet d\'un creneau envoie la minute (19 h 30 n\'est '
        'pas 19 h)', () {
      final GroupeCreneau g = GroupeCreneau.depuisJson(<String, dynamic>{
        ...creneauPretDeTest(),
        'creneau_famille': const <String, Object?>{
          'fuseau': 'America/Toronto',
          'creneaux': <Object?>[
            <String, Object?>{'jour': 2, 'heure': 13, 'minute': 30},
          ],
        },
      });
      expect(projetDuCreneau(g)['creneaux'], <Map<String, int>>[
        <String, int>{'jour': 2, 'heure': 13, 'minute': 30},
      ]);
    });

    test('LOT 4 : la prise en charge reste ecrite apres la '
        'contre-proposition, le placement ou la fermeture', () {
      for (final String etat in <String>[
        'contre_proposee',
        'placee',
        'fermee',
      ]) {
        final LigneDemandeCreneau l = LigneDemandeCreneau.depuisJson(
          <String, dynamic>{
            ...ligneDemandeCreneau('d9', etat: 'prise_en_charge'),
            'etat': etat,
          },
        );
        expect(
          phraseEtatDemande(l),
          allOf(
            startsWith(etatEnMots(l.etat)),
            contains('Prise en charge par Khadija F., le'),
          ),
          reason: etat,
        );
      }
    });

    testWidgets('CY-E2 : une notification regroupee ouvre la page filtree '
        '(vue et etat dans l\'adresse)', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(
        tester,
        port,
        depart:
            '${Routes.adminOperationsDemandesCreneaux}'
            '?vue=une_par_une&etat=prise_en_charge',
      );
      expect(
        find.byKey(const ValueKey<String>('cy-table-file')),
        findsOneWidget,
      );
      expect(port.appels, contains('lire:prise_en_charge'));
      expect(port.appels, isNot(contains('lire:a_traiter')));
    });

    test('CY-E2 : le filtre lu dans l\'adresse', () {
      expect(filtreDepuisAdresse('a_traiter'), FiltreEtatDemandes.aTraiter);
      expect(
        filtreDepuisAdresse('avant_vitrine'),
        FiltreEtatDemandes.avantVitrine,
      );
      expect(filtreDepuisAdresse('vivantes'), FiltreEtatDemandes.vivantes);
      expect(filtreDepuisAdresse('n_importe'), isNull);
      expect(filtreDepuisAdresse(null), isNull);
    });

    testWidgets('fermer : un motif choisi, la famille prevenue', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.cy.actions.fermer).last);
      await tester.pumpAndSettle();
      // Sans motif, rien ne part.
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-envoyer-fermer-d1')),
      );
      await tester.pumpAndSettle();
      expect(port.appels.where((String a) => a.startsWith('fermer')), isEmpty);
      expect(find.text(t.cy.motifRequis), findsOneWidget);
      await tester.tap(find.text(t.cy.fermer.motifs.first));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-envoyer-fermer-d1')),
      );
      await tester.pumpAndSettle();
      expect(port.appels, contains('fermer:d1:${t.cy.fermer.motifs.first}'));
      // Le retour est dans l'avis en haut, plus dans la page.
      expect(find.byKey(const ValueKey<String>('cy-retour')), findsNothing);
      expect(_dansAvis(t.cy.fermer.fait), findsOneWidget);
    });

    testWidgets('« Avant la vitrine » : la demande sans creneau, et '
        '« Inviter a choisir dans la vitrine »', (WidgetTester tester) async {
      await _monter(tester, FauxDemandesCreneaux());
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d3')));
      await tester.pumpAndSettle();
      expect(find.text(t.cy.actions.inviter), findsOneWidget);
      expect(find.text(t.cy.actions.proposer), findsNothing);
    });

    testWidgets('vide : une phrase', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(
          file: fileDemandesCreneaux(lignes: <Map<String, Object?>>[]),
        ),
      );
      await _versUneParUne(tester);
      expect(find.byKey(const ValueKey<String>('cy-vide')), findsOneWidget);
    });
  });

  group('Dossier d\'un creneau (LOT 4, maquette B)', () {
    const String cleMd5 = '0123456789abcdef0123456789abcdef';

    /// Deux creneaux : le premier pret (c1), le second qui attend
    /// (une famille, aucun enseignant libre, une demande sur deux).
    Map<String, Object?> deuxCreneaux() {
      final Map<String, Object?> g = groupesCreneaux();
      final Map<String, Object?> premier =
          (g['groupes']! as List<Object?>).first! as Map<String, Object?>;
      final Map<String, Object?> second = Map<String, Object?>.of(premier)
        ..addAll(<String, Object?>{
          'cle': cleMd5,
          'cote': 'filles',
          'nb_demandes': 1,
          'enseignants_possibles': 0,
          'enseignants_actifs': 0,
          'candidats_a_recevoir': 0,
          'pret_a_ouvrir': false,
          'seuil_atteint': false,
          'familles': 1,
          'creer_possible': false,
          'demandes': <Object?>[
            demandeDuCreneau('d7', 'e7', 'Maryam', minutes: 120),
          ],
        });
      return groupesCreneaux(groupes: <Object?>[premier, second]);
    }

    FauxConseils conseilsAvec() => FauxConseils(const <Conseil>[])
      ..enseignantsCreneau = const EnseignantsDuCreneau(
        lignes: <EnseignantPossible>[
          EnseignantPossible(
            id: 'p1',
            prenom: 'Ibrahim',
            nom: 'Exemple',
            bande: BandeConseil.conseille,
            dossier: 'admis',
            classes: 2,
          ),
          EnseignantPossible(
            id: 'p2',
            titrePublic: 'Ustadh',
            bande: BandeConseil.possible,
            dossier: 'a_recevoir_en_entretien',
          ),
        ],
        aRecevoir: 1,
      )
      // Le creneau des filles (aucun enseignant libre) : personne, jamais
      // un homme.
      ..enseignantsCreneauFemmes = const EnseignantsDuCreneau(
        lignes: <EnseignantPossible>[],
      );

    Future<void> ouvrirPremier(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey<String>('cy-creneau-c1')));
      await tester.pumpAndSettle();
    }

    testWidgets('la ligne ouvre le dossier dans la page : ses eleves, ses '
        'enseignants possibles, son etat en une phrase ; ouvrir n\'ecrit '
        'rien', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      final FauxConseils conseils = conseilsAvec();
      await _monter(tester, port, conseils: conseils);
      final List<String> avant = List<String>.of(port.appels);
      await ouvrirPremier(tester);
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-etat')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-table-creneaux')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-eleve-d1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-eleve-d4')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-enseignant-p1')),
        findsOneWidget,
      );
      expect(find.textContaining('Ibrahim Exemple'), findsOneWidget);
      expect(find.textContaining(t.cy.dossier.conseille), findsWidgets);
      // L'identite masquee : le titre public, jamais un nom invente.
      expect(find.textContaining('Ustadh'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-a-recevoir')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-rien-ne-manque')),
        findsOneWidget,
      );
      // Le projet envoye au serveur : public, cote, langue, creneaux, eleves.
      final Map<String, Object?> projet = conseils.dernierProjet!;
      expect(projet['type_public'], 'enfant');
      expect(projet['genre_public'], 'hommes');
      expect(projet['langue_code'], 'francais');
      expect(projet['eleves'], <String>['e1', 'e4', 'e5', 'e6']);
      // Regarder n'ecrit jamais : aucune ecriture depuis l'ouverture.
      final Iterable<String> ecritures = port.appels
          .skip(avant.length)
          .where(
            (String a) => !a.startsWith('lire') && !a.startsWith('groupes'),
          );
      expect(ecritures, isEmpty);
    });

    testWidgets('les enseignants en une phrase, la meme dans la ligne et '
        'le dossier : « 1 enseignant libre, 1 candidat a recevoir »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux(), conseils: conseilsAvec());
      // La ligne : les deux nombres du serveur, en mots, jamais leur somme.
      expect(
        find.text(phraseEnseignantsCreneau(1, candidats: 1)),
        findsOneWidget,
      );
      await ouvrirPremier(tester);
      expect(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('cy-dossier-enseignants-phrase'),
          ),
          matching: find.text(phraseEnseignantsCreneau(1, candidats: 1)),
        ),
        findsOneWidget,
      );
      expect(
        phraseEnseignantsCreneau(1, candidats: 1),
        '1\u00a0enseignant libre, 1\u00a0candidat à recevoir',
      );
    });

    // CANDIDATS-A-RECEVOIR (25/12/2026) : quatre demandes, aucun enseignant
    // actif, trois candidats prets. Le creneau n'est jamais dit « Prete ».
    testWidgets('des candidats seuls : jamais « enseignants libres », jamais '
        '« Prete a ouvrir », et ce qui manque est un enseignant', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(
          groupes: groupesCreneaux(
            groupes: <Object?>[
              <String, Object?>{
                ...creneauPretDeTest(),
                'enseignants_possibles': 3,
                'enseignants_actifs': 0,
                'candidats_a_recevoir': 3,
              },
            ],
          ),
        ),
        conseils: conseilsAvec(),
      );
      const String phrase =
          'Aucun enseignant libre, 3\u00a0candidats à recevoir';
      expect(phraseEnseignantsCreneau(0, candidats: 3), phrase);
      expect(find.text(phrase), findsOneWidget);
      expect(find.text(t.cy.creneau.pret), findsNothing);
      await ouvrirPremier(tester);
      // Un seul nombre sur le dossier : celui du moteur, dit par la liste.
      expect(
        find.text(phraseEnseignantsCreneau(0, candidats: 3, candidatsLus: 1)),
        findsOneWidget,
      );
      expect(find.text(phrase), findsNothing);
      expect(find.text(t.cy.creneau.pret), findsNothing);
      expect(find.text(t.cy.dossier.manqueEnseignantCreer), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('cy-dossier-phrase')),
            )
            .data,
        allOf(
          contains('aucun enseignant libre'),
          contains('candidat à recevoir'),
        ),
      );
    });

    test(
      'au-dela de 20, le nombre arrete du serveur se dit « plus de 20 » ; le '
      'nombre du moteur se dit entier',
      () {
        expect(
          phraseEnseignantsCreneau(21, candidats: 21),
          LibellesGroupe.insecable(
            'Plus de 20 enseignants libres, plus de 20 candidats à recevoir',
          ),
        );
        expect(
          phraseEnseignantsCreneau(0, candidats: 21, candidatsLus: 26),
          LibellesGroupe.insecable(
            'Aucun enseignant libre, 26 candidats à recevoir',
          ),
        );
        expect(
          phraseEnseignantsCreneau(1, candidats: 3, candidatsLus: 0),
          LibellesGroupe.insecable('1 enseignant libre'),
        );
      },
    );

    test('un serveur qui ne separe pas les deux parts : le nombre entier', () {
      final GroupeCreneau g = GroupeCreneau.depuisJson(
        <String, dynamic>{...creneauPretDeTest()}
          ..remove('enseignants_actifs')
          ..remove('candidats_a_recevoir'),
      );
      expect(g.enseignantsActifs, 2);
      expect(g.candidatsARecevoir, 0);
      expect(g.pretAvecActif, isTrue);
    });

    testWidgets('le seuil vient du serveur (le reglage, 4) : « 1 sur 4 », '
        'il manque 3 demandes', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(groupes: deuxCreneaux()),
        conseils: conseilsAvec(),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-creneau-$cleMd5')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          LibellesGroupe.insecable(
            t.cy.dossier.manqueEleves(n: 3, nb: '1', seuil: '4'),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ce qui manque, en mots : eleves, famille, enseignant ; '
        'jamais « Creer la classe » quand le serveur ne le permet pas', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(groupes: deuxCreneaux()),
        conseils: conseilsAvec(),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-creneau-$cleMd5')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-manque-0')),
        findsOneWidget,
      );
      expect(find.text(t.cy.dossier.manqueFamille), findsOneWidget);
      expect(find.text(t.cy.dossier.manqueEnseignant), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-creer-$cleMd5')),
        findsNothing,
      );
    });

    testWidgets('precedent, suivant et retour a la liste', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(groupes: deuxCreneaux()),
        conseils: conseilsAvec(),
      );
      await ouvrirPremier(tester);
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-creer-c1')),
        findsOneWidget,
      );
      // Au premier creneau, « Precedent » ne laisse aucun trou.
      expect(find.byKey(const ValueKey<String>('nav-precedent')), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-eleve-d7')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('nav-suivant')), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('nav-precedent')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-eleve-d1')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('cy-dossier-retour')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('cy-table-creneaux')),
        findsOneWidget,
      );
    });

    testWidgets('« Creer la classe » depuis le dossier : le meme geste que '
        'la liste, le retour dans l\'avis en haut', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port, conseils: conseilsAvec());
      await ouvrirPremier(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-dossier-creer-c1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-envoyer-creer-c1')),
      );
      await tester.pumpAndSettle();
      expect(port.appels, contains('creer:d1,d4,d5,d6:null'));
      expect(_dansAvis(t.cy.creer.fait), findsOneWidget);
    });

    testWidgets('un eleve du creneau ouvre sa demande', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port, conseils: conseilsAvec());
      await ouvrirPremier(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('cy-dossier-eleve-d4')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('cy-dossier-eleve-d4')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('cy-detail-page-d4')),
        findsOneWidget,
      );
      expect(port.appels.where((String a) => a.startsWith('prendre')), isEmpty);
    });

    testWidgets('les enseignants illisibles : la phrase et « Reessayer », '
        'le reste du dossier visible', (WidgetTester tester) async {
      final FauxConseils conseils = conseilsAvec()
        ..erreurLecture = Exception('panne');
      await _monter(tester, FauxDemandesCreneaux(), conseils: conseils);
      await ouvrirPremier(tester);
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-enseignants-erreur')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-eleves')),
        findsOneWidget,
      );
    });

    testWidgets('aucun enseignant possible : une phrase', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(),
        conseils: FauxConseils(const <Conseil>[]),
      );
      await ouvrirPremier(tester);
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-enseignants-vide')),
        findsOneWidget,
      );
    });

    testWidgets('l\'adresse « ?creneau= » (la notification « peut ouvrir ») '
        'ouvre le dossier du creneau', (WidgetTester tester) async {
      await _monter(
        tester,
        FauxDemandesCreneaux(groupes: deuxCreneaux()),
        conseils: conseilsAvec(),
        depart:
            '${Routes.adminOperationsDemandesCreneaux}'
            '?vue=par_creneau&creneau=$cleMd5',
      );
      expect(
        find.byKey(const ValueKey<String>('cy-dossier-eleve-d7')),
        findsOneWidget,
      );
    });

    test('la cle du creneau lue dans l\'adresse : une empreinte, rien '
        'd\'autre', () {
      expect(cleCreneauDepuisAdresse(cleMd5), cleMd5);
      expect(cleCreneauDepuisAdresse('c1'), isNull);
      expect(cleCreneauDepuisAdresse('<script>'), isNull);
      expect(cleCreneauDepuisAdresse(null), isNull);
    });

    for (final double largeur in <double>[390, 1280, 1440]) {
      testWidgets('$largeur : le dossier sans debordement', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          FauxDemandesCreneaux(),
          conseils: conseilsAvec(),
          largeur: largeur,
        );
        await ouvrirPremier(tester);
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey<String>('cy-dossier-enseignants')),
          findsOneWidget,
        );
      });
    }
  });

  group('Largeurs (390, 1280, 1440) : aucun debordement', () {
    for (final double largeur in <double>[390, 1280, 1440]) {
      testWidgets('$largeur : les deux vues', (WidgetTester tester) async {
        await _monter(tester, FauxDemandesCreneaux(), largeur: largeur);
        expect(tester.takeException(), isNull);
        await _versUneParUne(tester);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Yusuf'), findsWidgets);
      });
    }
  });

  group('captures LOT 4', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    FauxConseils conseils() => FauxConseils(const <Conseil>[])
      ..enseignantsCreneau = const EnseignantsDuCreneau(
        lignes: <EnseignantPossible>[
          EnseignantPossible(
            id: 'p1',
            prenom: 'Ibrahim',
            nom: 'Exemple',
            bande: BandeConseil.conseille,
            dossier: 'admis',
            classes: 2,
          ),
          EnseignantPossible(
            id: 'p2',
            prenom: 'Bilal',
            nom: 'Fictif',
            bande: BandeConseil.possible,
            dossier: 'a_recevoir_en_entretien',
          ),
        ],
        aRecevoir: 1,
      )
      // Le creneau des filles : des enseignantes seulement.
      ..enseignantsCreneauFemmes = const EnseignantsDuCreneau(
        lignes: <EnseignantPossible>[
          EnseignantPossible(
            id: 'p3',
            prenom: 'Khadija',
            nom: 'Exemple',
            bande: BandeConseil.conseille,
            dossier: 'admis',
            classes: 1,
          ),
        ],
      );

    const String cleAttente = 'fedcba9876543210fedcba9876543210';

    /// Le creneau pret (4 sur 4) et un creneau qui attend : 2 demandes sur
    /// le seuil du reglage (4), deux familles, un enseignant libre.
    Map<String, Object?> creneaux() => groupesCreneaux(
      groupes: <Object?>[
        creneauPretDeTest(),
        <String, Object?>{
          ...creneauPretDeTest(),
          'cle': cleAttente,
          'cote': 'filles',
          'nb_demandes': 2,
          'places_restantes': 3,
          'pret_a_ouvrir': false,
          'seuil_atteint': false,
          'familles': 2,
          'creer_possible': false,
          'demandes': <Object?>[
            demandeDuCreneau('d7', 'e7', 'Maryam', minutes: 300),
            demandeDuCreneau('d8', 'e8', 'Sara', minutes: 200),
          ],
        },
      ],
    );

    for (final (String nom, double largeur, double hauteur)
        in const <(String, double, double)>[
          ('390', 390, 844),
          ('1280', 1280, 800),
          ('1440', 1440, 900),
        ]) {
      testWidgets('dossier du creneau $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          FauxDemandesCreneaux(groupes: creneaux()),
          conseils: conseils(),
          largeur: largeur,
          hauteur: hauteur,
        );
        await capturerVue(tester, 'lot4_01_par_creneau_$nom');
        await tester.tap(find.byKey(const ValueKey<String>('cy-creneau-c1')));
        await tester.pumpAndSettle();
        await capturerVue(tester, 'lot4_02_dossier_creneau_$nom');
        await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
        await tester.pumpAndSettle();
        await capturerVue(tester, 'lot4_05_creneau_en_attente_$nom');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('candidats a recevoir $nom', (WidgetTester tester) async {
        await _monter(
          tester,
          FauxDemandesCreneaux(
            groupes: groupesCreneaux(
              groupes: <Object?>[
                <String, Object?>{
                  ...creneauPretDeTest(),
                  'enseignants_possibles': 1,
                  'enseignants_actifs': 0,
                  'candidats_a_recevoir': 1,
                },
                <String, Object?>{...creneauPretDeTest(), 'cle': cleAttente},
              ],
            ),
          ),
          // Le seul possible est un candidat.
          conseils: FauxConseils(const <Conseil>[])
            ..enseignantsCreneau = const EnseignantsDuCreneau(
              lignes: <EnseignantPossible>[
                EnseignantPossible(
                  id: 'p2',
                  prenom: 'Bilal',
                  nom: 'Fictif',
                  bande: BandeConseil.possible,
                  dossier: 'a_recevoir_en_entretien',
                ),
              ],
              aRecevoir: 1,
            ),
          largeur: largeur,
          hauteur: hauteur,
        );
        await capturerVue(tester, 'car_01_par_creneau_$nom');
        await tester.tap(find.byKey(const ValueKey<String>('cy-creneau-c1')));
        await tester.pumpAndSettle();
        await capturerVue(tester, 'car_02_dossier_$nom');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('demande a traiter, puis prise en charge $nom', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          FauxDemandesCreneaux(),
          conseils: conseils(),
          largeur: largeur,
          hauteur: hauteur,
        );
        await _versUneParUne(tester);
        await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.cy.actions.prendre).last);
        await tester.pumpAndSettle();
        await capturerVue(tester, 'lot4_03_prise_avis_$nom');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('page de la demande a traiter $nom', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          FauxDemandesCreneaux(),
          conseils: conseils(),
          largeur: largeur,
          hauteur: hauteur,
          depart: '${Routes.adminOperationsDemandesCreneaux}/d1',
          // La meme attente que dans la file (« 2 j »), la meme reception.
          entiere: FauxDemandeEntiere(
            demandes: <String, Map<String, Object?>>{
              'd1': demandeEntiereJson('d1', depassee: true),
            },
          ),
        );
        await capturerVue(tester, 'lot4_04_demande_bouton_$nom');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  // « Ecrire sur WhatsApp » dans le menu d'une demande, avant « Fermer » ; la
  // famille lue au toucher seulement.
  group('WHATSAPP-LISTES', () {
    testWidgets('l’entree avant « Fermer », rien lu avant le toucher, '
        'puis la conversation de la famille de l’eleve', (
      WidgetTester tester,
    ) async {
      final FauxWhatsappDirection whatsapp = FauxWhatsappDirection(
        const FicheWhatsapp(candidatureId: 'cand-1', numero: '+33612345678'),
      );
      final List<Uri> ouverts = <Uri>[];
      Future<bool> ouvrir(Uri u) async {
        ouverts.add(u);
        return true;
      }

      await _monter(
        tester,
        FauxDemandesCreneaux(),
        plus: <Override>[
          capacitesDirectionProvider.overrideWith(
            (Ref _) => FauxCapacites.toutes().lire(),
          ),
          portWhatsappDirectionProvider.overrideWithValue(whatsapp),
          systemeAppareilProvider.overrideWithValue(SystemeAppareil.autre),
          ouvreurOngletProvider.overrideWithValue(ouvrir),
        ],
      );
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      final Finder entree = find.text(t.whatsapp.ecrire);
      expect(entree, findsOneWidget);
      final Finder fermer = find.text(t.cy.actions.fermer);
      if (fermer.evaluate().isNotEmpty) {
        expect(
          tester.getTopLeft(entree).dy,
          lessThan(tester.getTopLeft(fermer.last).dy),
        );
      }
      expect(whatsapp.lectures, isEmpty);
      await tester.tap(entree);
      await tester.pumpAndSettle();
      expect(whatsapp.lectures, hasLength(1));
      expect(whatsapp.lectures.single.profilId, isNotEmpty);
      expect(ouverts, <Uri>[
        lienOuvertureWhatsapp('+33612345678', SystemeAppareil.autre),
      ]);
    });

    testWidgets('sans capacite de contact : aucune entree', (
      WidgetTester tester,
    ) async {
      await _monter(tester, FauxDemandesCreneaux());
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-menu-d1')));
      await tester.pumpAndSettle();
      expect(find.text(t.whatsapp.ecrire), findsNothing);
    });
  });
}
