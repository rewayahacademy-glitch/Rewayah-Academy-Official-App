// CY-E1 : la page « Demandes de creneaux » (deux vues des memes demandes),
// un geste (fermer avec motif), la prise en charge a l'ouverture, les etats
// vide et erreur, et les largeurs 390, 1280 et 1440. Noms fictifs.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart'
    show FiltreEtatDemandes;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart'
    show DisqueRetour;
import 'package:rewayah_academy/features/admin_demandes_creneaux/demande_creneau_page.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demandes_creneaux_page.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/routes_demandes_creneaux.dart';

import '../../support/faux_demandes_creneaux.dart';
import '../../support/harnais.dart';

Future<void> _monter(
  WidgetTester tester,
  FauxDemandesCreneaux port, {
  double largeur = 1440,
  double hauteur = 900,
  String depart = Routes.adminOperationsDemandesCreneaux,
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
      surcharges: surchargesDemandesCreneaux(port),
    ),
  );
  await tester.pumpAndSettle();
}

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
        find.text(t.cy.creneau.nbSurSeuil(nb: '2', seuil: '2')),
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
      expect(port.appels, contains('creer:d1,d4:null'));
      expect(find.text(t.cy.creer.fait), findsOneWidget);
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
      await _monter(tester, FauxDemandesCreneaux());
      await _versUneParUne(tester);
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

    testWidgets('ouvrir une demande a traiter la prend en charge, une fois', (
      WidgetTester tester,
    ) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(tester, port);
      await _versUneParUne(tester);
      await tester.tap(find.byKey(const ValueKey<String>('cy-demande-d1')));
      await tester.pumpAndSettle();
      expect(port.appels.where((String a) => a == 'prendre:d1'), hasLength(1));
      expect(find.text(t.cy.detail.prise), findsOneWidget);
      // CY-E2 : la demande s'ouvre sur sa page ; au retour, la liste relit
      // une fois.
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

    testWidgets('CY-E2 : une notification regroupee ouvre la page filtree '
        '(vue et etat dans l\'adresse)', (WidgetTester tester) async {
      final FauxDemandesCreneaux port = FauxDemandesCreneaux();
      await _monter(
        tester,
        port,
        depart:
            '${Routes.adminOperationsDemandesCreneaux}?vue=une_par_une&etat=fermee',
      );
      expect(
        find.byKey(const ValueKey<String>('cy-table-file')),
        findsOneWidget,
      );
      expect(port.appels, contains('lire:fermee'));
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
      expect(find.byKey(const ValueKey<String>('cy-retour')), findsOneWidget);
      expect(find.text(t.cy.fermer.fait), findsOneWidget);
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
}
