// LISTES-SANS-FIN, point 5 (directeur, 25/12/2026 : « elle ne se finit
// jamais ») : « A terminer » de l'enseignant, vingt seances a la fois.
//
// - la page montre vingt lignes, le nombre de toutes et la suite ; une ligne
// ouverte depuis la deuxieme page y ramene ;
// - un cahier depose depuis la liste la quitte ; un cahier plus ancien que la
// premiere page garde le nom de sa classe ;
// - l'accueil lit une seule page pour ses trois lignes, le nombre compte tout ;
// - la grande carte sait qu'une seance d'aujourd'hui y figure, meme quand la
// premiere page ne la porte pas (la plus ancienne vient en tete) ;
// - Mes classes dit quelles classes attendent, meme au-dela de vingt ;
// - l'adaptateur demande une page et lit ce que le serveur ajoute.
import 'dart:convert';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/carte_seance.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Creneau;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/groupe_reglages.dart';
import 'package:rewayah_academy/features/enseignant_classes/mes_classes_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../../support/listes_par_pages.dart';

/// [n] seances sans point, une par jour, la plus ancienne « s1 », et une seance
/// sans eleve (son cahier), plus ancienne encore.
List<LigneATerminer> _lignes(int n) => <LigneATerminer>[
  LigneATerminer(
    seanceId: 'cahier',
    debut: DateTime(2026, 8, 1, 17),
    groupeId: 'g-cahier',
    classe: 'Al-Ikhlas',
  ),
  for (int i = n; i >= 1; i--)
    LigneATerminer(
      seanceId: 's$i',
      debut: DateTime(2026, 8, 1 + i, 18),
      point: true,
      groupeId: i == n ? 'g-recente' : 'g-ancienne',
      classe: 'An-Nour',
    ),
];

GroupeEnseignant _classe(String id, String nom) => GroupeEnseignant(
  id: id,
  libelle: nom,
  type: TypePublicGroupe.enfant,
  seuilMax: 5,
  creneau: const Creneau(jour: 1, heure: 18, fuseau: 'Europe/Paris'),
  nbMembres: 3,
  creeLe: DateTime.utc(2026),
);

/// Un service qui compte les pages demandees.
class _Service extends FauxServiceEnseignant {
  final List<String?> pages = <String?>[];

  /// Vrai : le serveur ne repond plus.
  bool panne = false;

  @override
  Future<PageATerminer> aTerminer({String? curseur}) async {
    pages.add(curseur);
    if (panne) throw TimeoutException('panne');
    return super.aTerminer(curseur: curseur);
  }
}

Future<GoRouter> _ouvrir(
  WidgetTester tester,
  _Service service, {
  required String route,
  Size taille = const Size(390, 844),
}) => monterRouteur(
  tester,
  route,
  source: FausseSourceSession(sessionActive(AppRole.teacher)),
  taille: taille,
  enseignant: service,
);

Finder _point(String id) =>
    find.byKey(ValueKey<String>('a-terminer-point-$id'));

int _montrees(WidgetTester tester) =>
    tester.widget<GroupeReglages>(find.byType(GroupeReglages)).lignes.length;

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('La page', () {
    testWidgets('cinquante-sept seances : vingt a la fois, les points d abord, '
        'le cahier a la fin', (WidgetTester tester) async {
      final _Service service = _Service()..aTerminerRendu = _lignes(56);
      await _ouvrir(tester, service, route: Routes.enseignantATerminer);
      await stabiliser(tester);
      expect(trancheMontree(tester), '1-20 sur 57');
      expect(_montrees(tester), 20);
      expect(_point('s1'), findsOneWidget);
      expect(_point('s21'), findsNothing);
      for (int page = 2; page <= 3; page++) {
        await tester.ensureVisible(pageSuivante);
        await tester.tap(pageSuivante);
        await stabiliser(tester);
      }
      expect(trancheMontree(tester), '41-57 sur 57');
      expect(_point('s56'), findsOneWidget);
      expect(
        find.text(t.enseignant.journee.cahierLigne(classe: "d'Al-Ikhlas")),
        findsOneWidget,
        reason: 'le cahier, apres tous les points',
      );
      expect(pageSuivante, findsNothing);
      expect(service.pages, <String?>[null, '20', '40']);
    });

    testWidgets('en ligne, une relecture qui echoue garde les lignes et la '
        'suite', (WidgetTester tester) async {
      final _Service service = _Service()..aTerminerRendu = _lignes(30);
      await _ouvrir(tester, service, route: Routes.enseignantATerminer);
      await stabiliser(tester);
      service.panne = true;
      ProviderScope.containerOf(tester.element(find.byType(GroupeReglages)))
          .invalidate(aTerminerProvider);
      await stabiliser(tester);
      expect(_point('s1'), findsOneWidget);
      expect(find.text(t.enseignant.journee.aTerminerEchec), findsNothing);
      expect(trancheMontree(tester), '1-20 sur 31');
      expect(pageSuivante, findsOneWidget);
    });

    testWidgets('rien a terminer : le point de fin de seance, plus le cahier', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, _Service(), route: Routes.enseignantATerminer);
      await stabiliser(tester);
      expect(
        find.text('Tous vos points de fin de séance sont faits.'),
        findsOneWidget,
      );
    });

    testWidgets('un point ecrit depuis la deuxieme page : on y revient, la '
        'ligne n y est plus', (WidgetTester tester) async {
      final _Service service = _Service()..aTerminerRendu = _lignes(30);
      final GoRouter routeur = await _ouvrir(
        tester,
        service,
        route: Routes.enseignantATerminer,
      );
      await stabiliser(tester);
      await tester.ensureVisible(pageSuivante);
      await tester.tap(pageSuivante);
      await stabiliser(tester);
      await tester.ensureVisible(_point('s25'));
      await tester.tap(_point('s25'));
      await stabiliser(tester);
      expect(
        routeur.routerDelegate.currentConfiguration.last.matchedLocation,
        Routes.pointSeancePour('s25'),
      );
      service.aTerminerRendu = <LigneATerminer>[
        for (final LigneATerminer l in _lignes(30))
          if (l.seanceId != 's25') l,
      ];
      routeur.pop();
      await stabiliser(tester);
      expect(trancheMontree(tester), '21-30 sur 30');
      expect(_point('s25'), findsNothing);
      expect(_point('s26'), findsOneWidget);
    });

    testWidgets('un cahier depose depuis la liste : au retour, la ligne n y '
        'est plus', (WidgetTester tester) async {
      final _Service service = _Service()..aTerminerRendu = _lignes(2);
      final GoRouter routeur = await _ouvrir(
        tester,
        service,
        route: Routes.enseignantATerminer,
      );
      await stabiliser(tester);
      final Finder cahier = find.text(
        t.enseignant.journee.cahierLigne(classe: "d'Al-Ikhlas"),
      );
      await tester.tap(cahier);
      await stabiliser(tester);
      expect(
        routeur.routerDelegate.currentConfiguration.last.matchedLocation,
        Routes.cahierPour('cahier'),
      );
      service.aTerminerRendu = <LigneATerminer>[
        for (final LigneATerminer l in _lignes(2))
          if (l.point) l,
      ];
      routeur.pop();
      await stabiliser(tester);
      expect(cahier, findsNothing);
      expect(_montrees(tester), 2);
    });

    testWidgets('un cahier que la premiere page ne porte pas : le nom de sa '
        'classe et son jour', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        _Service()
          ..aTerminerRendu = _lignes(56)
          ..groupesRendus = <GroupeEnseignant>[
            _classe('g-ancienne', 'An-Nour'),
            _classe('g-cahier', 'Al-Ikhlas'),
          ]
          ..brouillonRendu = BrouillonCahier(
            seanceId: 'cahier',
            groupeId: 'g-cahier',
            debut: DateTime(2026, 8, 1, 17),
            fin: DateTime(2026, 8, 1, 18),
            statut: StatutSeance.terminee,
            dureeMinutes: 60,
            minutesInterruption: 0,
            dejaDepose: false,
            participants: const <ParticipantBrouillon>[],
            evenements: const <EvenementSeance>[],
          ),
        route: Routes.cahierPour('cahier'),
        // Au large, le titre tient en entier.
        taille: const Size(1280, 900),
      );
      await stabiliser(tester);
      expect(
        find.text(t.enseignant.journee.cahierLigne(classe: "d'Al-Ikhlas")),
        findsOneWidget,
      );
      expect(find.textContaining('samedi 1 août à 17:00'), findsOneWidget);
    });

    testWidgets('trois seances : toutes, sans pied', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        _Service()..aTerminerRendu = _lignes(2),
        route: Routes.enseignantATerminer,
      );
      await stabiliser(tester);
      expect(_montrees(tester), 3);
      expect(piedDeListe, findsNothing);
    });
  });

  group('L accueil', () {
    testWidgets('trois lignes et « Voir tout », une seule page lue', (
      WidgetTester tester,
    ) async {
      final _Service service = _Service()..aTerminerRendu = _lignes(56);
      await _ouvrir(
        tester,
        service,
        route: Routes.enseignantJournee,
        taille: const Size(390, 3000),
      );
      await stabiliser(tester);
      for (final String id in <String>['s1', 's2', 's3']) {
        expect(_point(id), findsOneWidget, reason: id);
      }
      expect(_point('s4'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('journee-a-terminer-voir-tout')),
        findsOneWidget,
      );
      expect(service.pages.toSet(), <String?>{null});
    });

    test('la grande carte : une seance d aujourd hui que la premiere page ne '
        'porte pas y figure quand meme', () async {
      final DateTime maintenant = DateTime(2026, 9, 28, 15);
      SeanceEnseignant seance(String id, int heure, StatutSeance statut) =>
          seanceDeTest(
            id: id,
            debut: DateTime(2026, 9, 28, heure),
            statut: statut,
            groupeId: 'g-recente',
            groupeLibelle: 'An-Nour',
          );
      final List<SeanceEnseignant> seances = <SeanceEnseignant>[
        seance('s57', 10, StatutSeance.terminee),
        seance('ce-soir', 19, StatutSeance.planifiee),
      ];
      Future<String?> carte(List<LigneATerminer> lignes) async {
        final ProviderContainer app = ProviderContainer(
          overrides: [
            serviceEnseignantProvider.overrideWithValue(
              _Service()
                ..seancesRendues = seances
                ..aTerminerRendu = lignes,
            ),
          ],
        );
        addTearDown(app.dispose);
        final sub = app.listen(
          carteSeanceEnseignantProvider(maintenant),
          (_, _) {},
        );
        await app.read(seancesEnseignantProvider.future);
        await app.read(aTerminerProvider(null).future);
        await pumpEventQueue();
        return sub.read()?.seance.id;
      }

      final List<LigneATerminer> dues = <LigneATerminer>[
        ..._lignes(56),
        LigneATerminer(
          seanceId: 's57',
          debut: DateTime(2026, 9, 28, 10),
          point: true,
          groupeId: 'g-recente',
        ),
      ];
      expect(
        PageATerminer.enMemoire(dues).lignes
            .map((LigneATerminer l) => l.seanceId),
        isNot(contains('s57')),
      );
      // Rappelee par « A terminer », elle laisse la carte au cours du soir.
      expect(await carte(dues), 'ce-soir');
      // Sans rappel, elle garde la carte : le rappel ne se perd jamais.
      expect(await carte(_lignes(56)), 's57');
    });
  });

  test('Mes classes : les classes qui attendent, au-dela de vingt seances', () {
    final PageATerminer page = PageATerminer.enMemoire(_lignes(56));
    final Map<String, ClasseListee> lues = <String, ClasseListee>{
      for (final ClasseListee l in classesTriees(
        groupes: <GroupeEnseignant>[
          for (final String id in <String>[
            'g-ancienne', 'g-recente', 'g-cahier', 'g-a-jour', //
          ])
            _classe(id, id),
        ],
        seances: const <SeanceEnseignant>[],
        aTerminer: page,
        details: const <String, DetailClasse>{},
        maintenant: DateTime(2026, 10),
      ))
        l.groupe.id: l,
    };
    expect(
      <String, (bool, bool)>{
        for (final MapEntry<String, ClasseListee> e in lues.entries)
          e.key: (e.value.pointAEcrire, e.value.cahierAValider),
      },
      <String, (bool, bool)>{
        'g-ancienne': (true, false),
        'g-recente': (true, false),
        'g-cahier': (false, true),
        'g-a-jour': (false, false),
      },
    );
  });

  test('l adaptateur : une page, son total, sa suite, et ce que l accueil et '
      'Mes classes en lisent', () async {
    final List<http.Request> requetes = <http.Request>[];
    final ServiceEnseignant service = ServiceEnseignantSupabase(
      SupabaseClient(
        'https://exemple.supabase.co',
        'cle-anonyme',
        httpClient: MockClient((http.Request r) async {
          requetes.add(r);
          return http.Response(
            jsonEncode(<String, Object?>{
              'lignes': <Object?>[
                <String, Object?>{
                  'session_id': 's1',
                  'geste': 'point',
                  'debut': '2026-12-20T17:00:00+00:00',
                  'groupe_id': 'g1',
                  'classe': 'An-Nour',
                },
                <String, Object?>{
                  'session_id': 's2',
                  'geste': 'cahier',
                  'debut': '2026-12-19T17:00:00+00:00',
                  'groupe_id': 'g2',
                  'classe': 'Al-Fajr',
                },
              ],
              'total': 57,
              'suivant': 'la-suite',
              'taille': 20,
              'classes': <String, Object?>{
                'g1': <String, Object?>{'point': true, 'cahier': false},
                'g2': <String, Object?>{'point': true, 'cahier': true},
              },
              'recentes': <String, Object?>{'s9': true, 's8': false},
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
            request: r,
          );
        }),
      ),
    );
    final PageATerminer page = await service.aTerminer();
    expect(
      <(String, bool, String?)>[
        for (final LigneATerminer l in page.lignes)
          (l.seanceId, l.point, l.classe),
      ],
      <(String, bool, String?)>[
        ('s1', true, 'An-Nour'),
        ('s2', false, 'Al-Fajr'),
      ],
    );
    expect(page.lignes.first.debut.toUtc(), DateTime.utc(2026, 12, 20, 17));
    expect((page.total, page.suivant, page.taille), (57, 'la-suite', 20));
    expect(page.classesPoint, <String>{'g1', 'g2'});
    expect(page.classesCahier, <String>{'g2'});
    expect(page.recentes, <String, bool>{'s9': true, 's8': false});
    await service.aTerminer(curseur: page.suivant);
    expect(
      <String>{for (final http.Request r in requetes) r.url.path},
      <String>{'/rest/v1/rpc/enseignant_a_terminer_page'},
    );
    expect(
      <Object?>[for (final http.Request r in requetes) jsonDecode(r.body)],
      <Object?>[
        <String, Object?>{'p_curseur': null},
        <String, Object?>{'p_curseur': 'la-suite'},
      ],
    );
  });
}
