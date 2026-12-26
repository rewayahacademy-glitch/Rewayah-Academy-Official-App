// Les observations de la famille, vingt seances a la fois (directeur,
// 25/12/2026 : « elle ne se finit jamais »). La liste s'arretait a 200 visites
// sans le dire, et ses filtres ne cherchaient que dans ces 200.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_observation/historique_observations_supabase.dart';
import 'package:rewayah_academy/core/tc_observation/port_historique_observations.dart';
import 'package:rewayah_academy/core/widgets/menu_filtre.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/suivi_foyer/composants_historique.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../fixtures/tuteur/faux_observation.dart';
import '../../fixtures/tuteur/foyers.dart';
import '../../router/support_routeur.dart';
import '../../support/listes_par_pages.dart';
import '../../support/rangee_plus.dart';
import 'support_historique.dart';

const DemandeObservations _tout = (
  enfantId: 'e1',
  groupeId: null,
  depuis: null,
  ouvertes: null,
);

/// [nombre] seances observees de [eleve], une tous les trois jours, la plus
/// recente hier : la classe fermee au-dela de la trentieme, une sortie qui
/// manque a la neuvieme et a la quarante-cinquieme.
List<Map<String, dynamic>> _visites(
  int nombre, {
  EleveDuFoyer eleve = FoyersFictifs.a1,
}) => <Map<String, dynamic>>[
  for (int n = 1; n <= nombre; n++)
    if (DateTime(
          maintenantHistorique.year,
          maintenantHistorique.month,
          maintenantHistorique.day - (n - 1) * 3 - 1,
          18,
        )
        case final DateTime entree)
      ligneVisite(
        id: 'v-${eleve.id}-$n',
        seanceId: 's$n',
        groupeId: n > 30 ? 'fermee' : classeA.groupeId,
        enfantId: eleve.id,
        entree: entree.toUtc().toIso8601String(),
        sortie: n == 9 || n == 45
            ? null
            : entree.add(const Duration(minutes: 2)).toUtc().toIso8601String(),
        duree: n == 9 || n == 45 ? null : 120,
      ),
];

FauxHistoriqueObservations _faux(int nombre) =>
    FauxHistoriqueObservations(lignes: _visites(nombre))
      ..classes = const <String, String>{'fermee': 'An-Nour (2025)'};

Future<void> _ouvrir(
  WidgetTester tester,
  FauxHistoriqueObservations faux, {
  Size taille = const Size(390, 844),
}) => monterHistorique(
  tester,
  depart: Routes.tuteurSuiviObservations,
  observations: faux,
  taille: taille,
);

Finder _ligne(int n, {String eleve = 'foyer-a-eleve-1'}) =>
    find.byKey(ValueKey<String>('observation-s$n-$eleve'));

int _lignes(WidgetTester tester) =>
    tester.widget<ListeHistorique>(find.byType(ListeHistorique)).entrees.length;

Future<void> _tourner(WidgetTester tester, Finder fleche) async {
  await tester.ensureVisible(fleche);
  await stabiliser(tester);
  await tester.tap(fleche);
  await stabiliser(tester);
}

Finder _menu(String axe) =>
    find.byWidgetPredicate((Widget w) => w is MenuFiltre && w.libelle == axe);

Future<void> _filtrer(WidgetTester tester, String axe, String entree) async {
  await ouvrirMenuFiltre(tester, _menu(axe));
  await tester.tap(find.text(entree).last);
  await stabiliser(tester);
  await fermerPlus(tester);
}

void main() {
  tearDown(() => poserMonHorlogePourTest(null));

  group('ce qui est demande au serveur', () {
    late HttpServer serveur;
    late SupabaseClient client;
    late List<(String, Object?)> requetes;

    setUp(() async {
      requetes = <(String, Object?)>[];
      serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      serveur.listen((HttpRequest r) async {
        requetes.add((
          r.uri.pathSegments.last,
          jsonDecode(await utf8.decoder.bind(r).join()),
        ));
        r.response
          ..headers.contentType = ContentType.json
          ..write('{"lignes": [], "total": 0, "suivant": null, "taille": 20}');
        await r.response.close();
      });
      client = SupabaseClient(
        'http://${serveur.address.address}:${serveur.port}',
        'cle-d-essai',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
    });

    tearDown(() async {
      await client.dispose();
      await serveur.close(force: true);
    });

    test('une page, avec tous les filtres', () async {
      final HistoriqueObservationsSupabase port =
          HistoriqueObservationsSupabase(() => client);
      await port.page(_tout);
      await port.page((
        enfantId: 'e1',
        groupeId: 'g1',
        depuis: DateTime.utc(2026, 12, 18, 23),
        ouvertes: true,
      ), curseur: 'suite');
      expect(requetes.map(((String, Object?) r) => r.$1).toSet(), <String>{
        'mes_observations_page',
      });
      expect(requetes.map(((String, Object?) r) => r.$2), <Object?>[
        <String, Object?>{
          'p_enfant_id': 'e1',
          'p_groupe_id': null,
          'p_depuis': null,
          'p_ouvertes': null,
          'p_curseur': null,
        },
        <String, Object?>{
          'p_enfant_id': 'e1',
          'p_groupe_id': 'g1',
          'p_depuis': '2026-12-18T23:00:00.000Z',
          'p_ouvertes': true,
          'p_curseur': 'suite',
        },
      ]);
    });
  });

  group('ce que le serveur rend', () {
    test('les seances, leur classe, les nombres et la suite', () {
      final PageObservations page = PageObservations.depuisJson(
        <String, Object?>{
          'lignes': <Object?>[
            <String, Object?>{
              'classe': 'An-Nour',
              'visites': <Object?>[
                ligneVisite(id: 'a', rang: 2, sortie: null, duree: null),
                ligneVisite(id: 'b'),
              ],
            },
            // Une visite incomplete n'est jamais completee.
            <String, Object?>{
              'classe': null,
              'visites': <Object?>[ligneVisite()..remove('entered_at')],
            },
          ],
          'total': 47,
          'suivant': 'suite',
          'taille': 20,
          'classes': const <Object?>[
            <String, Object?>{'groupe_id': 'g1', 'nom': 'An-Nour'},
          ],
          'terminees': 45,
          'ouvertes': 2,
        },
      );
      expect(page.lignes.single.classe, 'An-Nour');
      expect(page.lignes.single.ouverte, isTrue);
      expect(page.lignes.single.nombreVisites, 2);
      expect((page.total, page.suivant, page.taille), (47, 'suite', 20));
      expect((page.terminees, page.ouvertes), (45, 2));
      expect(page.classes, <String, String>{'g1': 'An-Nour'});
    });
  });

  group('l ecran', () {
    testWidgets('vingt seances a la fois ; la page ne s allonge pas avec les '
        'annees', (WidgetTester tester) async {
      double fin() => tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .maxScrollExtent;
      await _ouvrir(tester, _faux(47));
      expect(_lignes(tester), 20);
      expect(trancheMontree(tester), '1-20 sur 47');
      final double hauteur = fin();
      await _tourner(tester, pageSuivante);
      expect(trancheMontree(tester), '21-40 sur 47');
      expect(_ligne(21), findsOneWidget);
      expect(_ligne(20), findsNothing);
      await _tourner(tester, pageSuivante);
      expect(trancheMontree(tester), '41-47 sur 47');
      expect(pageSuivante, findsNothing);
      await _tourner(tester, pagePrecedente);
      expect(trancheMontree(tester), '21-40 sur 47');

      // Trois ans de visites : la meme hauteur, au point pres.
      await _ouvrir(tester, _faux(470));
      expect(trancheMontree(tester), '1-20 sur 470');
      expect(fin(), closeTo(hauteur, 1));
    });

    testWidgets('peu de visites : aucun pied', (WidgetTester tester) async {
      await _ouvrir(tester, _faux(5));
      expect(_lignes(tester), 5);
      expect(piedDeListe, findsNothing);
    });

    testWidgets('une classe fermee garde son nom, et se choisit', (
      WidgetTester tester,
    ) async {
      final FauxHistoriqueObservations faux = _faux(47);
      await _ouvrir(tester, faux);
      await _tourner(tester, pageSuivante);
      await _filtrer(tester, t.historique.filtres.classe, 'An-Nour (2025)');
      // Le filtre cherche partout, et la liste repart de sa premiere page.
      expect(faux.demandes.last.$1.groupeId, 'fermee');
      expect(faux.demandes.last.$2, isNull);
      expect(_lignes(tester), 17);
      expect(_ligne(47), findsOneWidget);
      expect(
        find.descendant(of: _ligne(31), matching: find.text('An-Nour (2025)')),
        findsOneWidget,
      );
    });

    testWidgets('les nombres du menu Statut sont ceux du serveur, pas ceux de '
        'la page', (WidgetTester tester) async {
      final FauxHistoriqueObservations faux = _faux(47);
      await _ouvrir(tester, faux);
      final BarreFiltresHistorique<Object?> barre = tester.widget(
        find.byWidgetPredicate((Widget w) => w is BarreFiltresHistorique),
      );
      expect(barre.statuts.map(((Object?, int) s) => s.$2), <int>[45, 2]);
      await _filtrer(
        tester,
        t.historique.filtres.statut,
        t.historique.observations.nonRefermee,
      );
      expect(faux.demandes.last.$1.ouvertes, isTrue);
      expect(_lignes(tester), 2);
      expect(_ligne(45), findsOneWidget);
    });

    for (final (String cas, FuseauVu? moi) in <(String, FuseauVu?)>[
      ('a l heure de cet appareil', null),
      (
        'a l heure de sa ville',
        const FuseauVu(fuseau: 'Asia/Riyadh', decalage: Duration(hours: 3)),
      ),
    ]) {
      testWidgets('« 7 derniers jours » commence a minuit, $cas', (
        WidgetTester tester,
      ) async {
        final FauxHistoriqueObservations faux = _faux(47);
        await _ouvrir(tester, faux);
        poserMonHorlogePourTest(
          moi == null
              ? null
              : MonHorloge(
                  maintenantServeur: maintenantHistorique.toUtc(),
                  moi: moi,
                ),
        );
        await _filtrer(
          tester,
          t.historique.filtres.periode,
          t.historique.filtres.septJours,
        );
        final DateTime jour = chezMoi(DateTime.now());
        expect(
          faux.demandes.last.$1.depuis!.toUtc(),
          instantChezMoi(jour.year, jour.month, jour.day - 7).toUtc(),
        );
        expect(_lignes(tester), lessThan(4));
      });
    }

    testWidgets('un filtre sans resultat le dit, et se retire', (
      WidgetTester tester,
    ) async {
      // Une seule visite, il y a plus de trois mois.
      await _ouvrir(
        tester,
        FauxHistoriqueObservations(
          lignes: <Map<String, dynamic>>[_visites(40).last],
        ),
      );
      await _filtrer(
        tester,
        t.historique.filtres.periode,
        t.historique.filtres.septJours,
      );
      expect(
        find.text(t.historique.observations.filtreVideTitre),
        findsOneWidget,
      );
      await tester.tap(find.text(t.commun.etats.actions.reinitialiserFiltres));
      await stabiliser(tester);
      expect(_lignes(tester), 1);
    });

    testWidgets('une page qui echoue ne perd pas la place', (
      WidgetTester tester,
    ) async {
      final FauxHistoriqueObservations faux = _faux(47);
      await _ouvrir(tester, faux);
      faux.echec = StateError('panne');
      await _tourner(tester, pageSuivante);
      expect(find.text(t.historique.observations.echec), findsOneWidget);
      expect(trancheMontree(tester), '21-40 sur 47');
      await _tourner(tester, find.text(t.commun.etats.actions.reessayer));
      expect(_ligne(21), findsOneWidget);
      expect(trancheMontree(tester), '21-40 sur 47');
    });

    testWidgets('un autre enfant : rien du premier ne reste a l ecran, meme '
        'pendant la lecture', (WidgetTester tester) async {
      final FauxHistoriqueObservations faux = FauxHistoriqueObservations(
        lignes: <Map<String, dynamic>>[
          ..._visites(47),
          ..._visites(3, eleve: FoyersFictifs.a2),
        ],
      );
      await _ouvrir(tester, faux);
      await _tourner(tester, pageSuivante);
      final Finder menus = find.byWidgetPredicate(
        (Widget w) => w is BarreFiltresHistorique,
      );
      expect(menus, findsOneWidget);
      final Finder frere = find.descendant(
        of: find.byType(SelecteurProfils),
        matching: find.text(FoyersFictifs.a2.prenom),
      );
      await tester.ensureVisible(frere);
      await stabiliser(tester);
      faux.delai = const Duration(seconds: 2);
      await tester.tap(frere);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ListeHistorique), findsNothing);
      expect(menus, findsNothing);
      expect(piedDeListe, findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await stabiliser(tester);
      expect(_lignes(tester), 3);
      expect(_ligne(1, eleve: FoyersFictifs.a2.id), findsOneWidget);
      expect(piedDeListe, findsNothing);
    });
  });
}
