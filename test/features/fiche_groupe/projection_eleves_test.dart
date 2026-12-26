// La page de reprise et le travail en cours de chaque eleve, pour son
// enseignant (`groupe_roster_enseignant`).
//
// Rouge sans le lot : sur `main` bd5c4e2f, `projectionElevesProvider` rend
// toujours une table vide hors demonstration.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_outils/intention_pedagogique.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/preparation_seance.dart';
import 'package:rewayah_academy/features/fiche_groupe/projection_eleves_supabase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/harnais.dart';
import '../../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;

const String _groupeId = 'g1';

class _Port implements PortProjectionsEleves {
  _Port(this.reponse, {this.panne = false});

  final Map<String, LigneProjectionEleve> reponse;
  final bool panne;
  final List<String> lues = <String>[];

  @override
  Future<Map<String, LigneProjectionEleve>> projectionsDeLaClasse(
    String groupeId,
  ) async {
    lues.add(groupeId);
    if (panne) throw StateError('reseau');
    return reponse;
  }
}

List<Override> _surcharges(PortProjectionsEleves port) => <Override>[
  serviceEnseignantProvider.overrideWithValue(
    FauxServiceEnseignant()
      ..groupesRendus = <GroupeEnseignant>[
        GroupeEnseignant(
          id: _groupeId,
          libelle: 'Perles du Coran',
          type: TypePublicGroupe.enfant,
          seuilMax: 5,
          creneau: const Creneau(jour: 3, heure: 17, fuseau: 'Europe/Paris'),
          nbMembres: 1,
          creeLe: DateTime.now(),
        ),
      ]
      ..membresRendus = <String, List<MembreSeance>>{
        _groupeId: <MembreSeance>[membreDeTest(niveau: 'Debutant')],
      },
  ),
  serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
  groupeProvider(_groupeId).overrideWith((Ref _) async => null),
  portHorlogeSeanceProvider.overrideWithValue(const PortHorlogeMuet()),
  portProjectionsElevesProvider.overrideWithValue(port),
];

Future<void> _page(WidgetTester tester, PortProjectionsEleves port) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      FicheGroupePage(groupeId: _groupeId, onOuvrirEleve: (String _) {}),
      surcharges: _surcharges(port),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _ouvrirFiche(WidgetTester tester) async {
  await tester.tap(find.text('RA-0001'));
  await tester.pumpAndSettle();
}

String _page24() => t.tc.classe.fiche.page(page: 24);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('lecture : page et intentions ; ligne illisible et intention inconnue '
      'ecartees', () {
    final Map<String, LigneProjectionEleve> lignes = projectionsDepuisReponse(
      <Object?>[
        <String, Object?>{
          'student_id': 'e1',
          'level': 'ignore',
          'curriculum_path': 'ignore',
          'resume_page': 24,
          'active_goals': <Object?>['learn', 'inconnu', null, 'review'],
        },
        <String, Object?>{'student_id': 'e2', 'resume_page': 0},
        <String, Object?>{'resume_page': 3},
        'pas une ligne',
      ],
    );
    expect(lignes.keys, <String>['e1', 'e2']);
    expect(lignes['e1']!.pageReprise, 24);
    expect(lignes['e1']!.intentions, <IntentionPedagogique>[
      IntentionPedagogique.aApprendre,
      IntentionPedagogique.aRevoir,
    ]);
    // Une page 0 n'est pas une page : rien n'est suppose.
    expect(lignes['e2']!.pageReprise, isNull);
    expect(lignes['e2']!.intentions, isEmpty);
    expect(projectionsDepuisReponse(null), isEmpty);
  });

  test('projection : « Page 24 » et les intentions sans doublon ; rien '
      'd invente sans valeur', () {
    final ProjectionEleve p = projectionDepuisLigne(
      const LigneProjectionEleve(
        studentId: 'e1',
        pageReprise: 24,
        intentions: <IntentionPedagogique>[
          IntentionPedagogique.aApprendre,
          IntentionPedagogique.aApprendre,
          IntentionPedagogique.aRevoir,
        ],
      ),
    );
    expect(p.pageReprise, _page24());
    // Jamais sous « Objectif » : ce n'est pas un objectif du programme.
    expect(p.objectif, isNull);
    expect(
      p.travailAPreparer,
      '${t.tc.parcours.intention.apprendre}${LibellesGroupe.separateur}'
      '${t.tc.parcours.intention.revoir}',
    );
    final ProjectionEleve vide = projectionDepuisLigne(
      const LigneProjectionEleve(studentId: 'e1'),
    );
    expect(vide.pageReprise, isNull);
    expect(vide.objectif, isNull);
    expect(vide.travailAPreparer, isNull);
    expect(vide.lectureEchouee, isFalse);
  });

  group('une page lue avec un parent (pilote, 24/12/2026 : « pour que '
      'l enseignant ne la prenne pas pour une lecture de l eleve seul »)', () {
    final String avecParent = t.tc.classe.fiche.pageAvecUnParent(page: 24);

    test('la reponse du serveur dit de qui ; rien d autre n est suppose', () {
      const List<Object?> eleves = <Object?>[
        <String, Object?>{'student_id': 'e1', 'resume_page': 24},
        <String, Object?>{'student_id': 'e2', 'resume_page': 24},
      ];
      Map<String, String?> phrases(Object? avecUnParent) => <String, String?>{
        for (final LigneProjectionEleve l in projectionsDepuisReponse(
          eleves,
          avecUnParent: avecUnParent,
        ).values)
          l.studentId: projectionDepuisLigne(l).pageReprise,
      };
      expect(phrases(<Object?>['e1']), <String, String?>{
        'e1': avecParent,
        'e2': _page24(),
      });
      for (final Object? sans in <Object?>[null, <Object?>[], 'e1', 3]) {
        expect(phrases(sans).values, everyElement(_page24()));
      }
    });

    testWidgets('la liste et la fiche de l eleve le disent', (
      WidgetTester tester,
    ) async {
      await _page(
        tester,
        _Port(<String, LigneProjectionEleve>{
          'e1': const LigneProjectionEleve(
            studentId: 'e1',
            pageReprise: 24,
            avecUnParent: true,
          ),
        }),
      );
      expect(find.textContaining(avecParent), findsOneWidget);
      await _ouvrirFiche(tester);
      expect(
        find.text(
          t.enseignant.eleve.travailReprise(page: avecParent.toLowerCase()),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    for (final (String cas, int statut, Object corps, bool? attendu)
        in const <(String, int, Object, bool?)>[
          (
            'le serveur dit que oui : la page le dit',
            200,
            <String>['e1'],
            true,
          ),
          (
            'la base ne connait pas encore la fonction : comme avant',
            404,
            <String, String>{'code': 'PGRST202', 'message': 'non'},
            false,
          ),
          (
            'la lecture echoue : rien ne s affiche plutot que « lue seul »',
            500,
            <String, String>{'code': 'XX000', 'message': 'non'},
            null,
          ),
        ]) {
      test(cas, () async {
        final List<String> appels = <String>[];
        final SupabaseClient client = SupabaseClient(
          'https://faux-projet.supabase.co',
          'cle-factice',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          httpClient: MockClient((http.Request r) async {
            appels.add(r.url.pathSegments.last);
            http.Response rendre(Object? rendu, [int s = 200]) => http.Response(
              jsonEncode(rendu),
              s,
              request: r,
              headers: <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
            return r.url.path.endsWith('coran_lu_avec_un_parent')
                ? rendre(corps, statut)
                : rendre(<Object?>[
                    <String, Object?>{'student_id': 'e1', 'resume_page': 24},
                  ]);
          }),
        );
        addTearDown(client.dispose);
        final Future<Map<String, LigneProjectionEleve>> lues =
            ProjectionsElevesSupabase(client).projectionsDeLaClasse('g1');
        if (attendu == null) {
          await expectLater(lues, throwsA(isA<PostgrestException>()));
        } else {
          expect((await lues)['e1']!.avecUnParent, attendu);
        }
        expect(
          appels,
          unorderedEquals(<String>[
            'groupe_roster_enseignant',
            'coran_lu_avec_un_parent',
          ]),
        );
      });
    }
  });

  testWidgets('la liste des eleves dit la page de reprise lue au serveur', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port(<String, LigneProjectionEleve>{
      'e1': const LigneProjectionEleve(studentId: 'e1', pageReprise: 24),
    });
    await _page(tester, port);
    expect(port.lues, contains(_groupeId));
    expect(
      find.textContaining(
        t.enseignant.ficheGroupe.repriseEleve(page: _page24()),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('la fiche de l eleve dit sa reprise et son travail en cours', (
    WidgetTester tester,
  ) async {
    await _page(
      tester,
      _Port(<String, LigneProjectionEleve>{
        'e1': const LigneProjectionEleve(
          studentId: 'e1',
          pageReprise: 24,
          intentions: <IntentionPedagogique>[IntentionPedagogique.aRenforcer],
        ),
      }),
    );
    await _ouvrirFiche(tester);
    expect(
      find.text(
        t.enseignant.eleve.travailReprise(page: _page24().toLowerCase()),
      ),
      findsOneWidget,
    );
    expect(find.text(t.admin.groupes.cahiers.rubriqueTravail), findsOneWidget);
    expect(find.text(t.tc.parcours.intention.renforcer), findsOneWidget);
    expect(find.text(t.compte.nonDisponible), findsNothing);
  });

  testWidgets('aucune ligne rendue (une seance de remplacement passee, par '
      'exemple) : rien de vide, jamais une erreur', (
    WidgetTester tester,
  ) async {
    await _page(tester, _Port(const <String, LigneProjectionEleve>{}));
    expect(find.textContaining(_page24()), findsNothing);
    await _ouvrirFiche(tester);
    expect(find.text(t.enseignant.eleve.nonRenseigne), findsNothing);
    expect(find.text(t.enseignant.eleve.objectif), findsNothing);
    expect(find.text(t.compte.nonDisponible), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lecture en panne : la fiche dit « Non disponible », jamais '
      '« Non renseigne », et la Classe reste lisible', (
    WidgetTester tester,
  ) async {
    await _page(
      tester,
      _Port(const <String, LigneProjectionEleve>{}, panne: true),
    );
    expect(find.text('Khadija'), findsOneWidget);
    await _ouvrirFiche(tester);
    // La reprise et le travail a preparer seulement : le niveau
    // (« Debutant ») et l'objectif viennent d'autres sources.
    expect(find.text(t.compte.nonDisponible), findsNWidgets(2));
    expect(find.text('Debutant'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
