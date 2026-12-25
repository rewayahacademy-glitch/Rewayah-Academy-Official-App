// Le point de fin de seance ne perd plus ce qui est ecrit : la liste des
// presents qui change garde les reponses, la note et la page ; quitter la page
// aussi. Une fois le point recu, plus rien ne le reclame.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/brouillon_point.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';

import '../../router/support_routeur.dart';
import '../../support/demo/enseignant_demo.dart';
import '../../support/harnais.dart';
import 'faux_point_seance.dart';

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

/// Touche [reponse] sur la ligne de [eleve].
Future<void> _toucher(
  WidgetTester tester,
  String eleve,
  ReponsePoint reponse,
) async {
  await tester.tap(
    find.descendant(
      of: _cle('point-seance-choix-$eleve'),
      matching: find.text(libelleReponsePoint(reponse)),
    ),
  );
  await tester.pump();
}

/// Le point brut avec un eleve de plus et un eleve parti.
Map<String, Object?> _listeChangee() {
  final Map<String, Object?> brut = pointAFaireBrut();
  final List<Object?> eleves =
      List<Object?>.of(brut['eleves']! as List<Object?>)
        ..removeWhere(
          (Object? e) => (e! as Map<String, Object?>)['student_id'] == 'e3',
        )
        ..add(<String, Object?>{
          'student_id': 'e5',
          'prenom': 'Eyüp',
          'etape': 'Les lettres',
          'tire': false,
          'reponse': 'a_suivi',
        });
  return <String, Object?>{...brut, 'eleves': eleves};
}

Future<GoRouter> _ouvrir(
  WidgetTester tester,
  FauxPointSeance port, {
  String? depart,
  List<Override> autres = const <Override>[],
  FauxServiceEnseignant? enseignant,
}) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    depart ?? Routes.pointSeancePour('s1'),
    source: FausseSourceSession(sessionActive(AppRole.teacher)),
    taille: const Size(390, 2400),
    enseignant: enseignant,
    surcharges: <Override>[
      portPointSeanceProvider.overrideWithValue(port),
      ...autres,
    ],
  );
  await stabiliser(tester);
  return routeur;
}

void main() {
  group('la fusion des reponses', () {
    final PointSeance avant = PointSeance.depuisLecture(pointAFaireBrut())!;
    final PointSeance apres = PointSeance.depuisLecture(_listeChangee())!;

    test(
      'une reponse touchee reste, un parti sort, un ajoute prend le defaut',
      () {
        final Map<String, ReponsePoint> touchees = <String, ReponsePoint>{
          'e1': ReponsePoint.acquis,
          'e3': ReponsePoint.aRenforcer,
        };
        expect(fusionnerReponses(avant, touchees), <String, ReponsePoint>{
          'e1': ReponsePoint.acquis,
          'e2': ReponsePoint.aSuivi,
          'e3': ReponsePoint.aRenforcer,
        });
        expect(fusionnerReponses(apres, touchees), <String, ReponsePoint>{
          'e1': ReponsePoint.acquis,
          'e2': ReponsePoint.aSuivi,
          'e5': ReponsePoint.aSuivi,
        });
      },
    );

    test('un choix reserve a l eleve tire ne passe pas a un autre', () {
      expect(
        fusionnerReponses(avant, <String, ReponsePoint>{
          'e1': ReponsePoint.aSuivi,
          'e2': ReponsePoint.acquis,
        }),
        <String, ReponsePoint>{
          'e2': ReponsePoint.aSuivi,
          'e3': ReponsePoint.aSuivi,
        },
      );
    });
  });

  testWidgets('la liste des presents change : reponses, note et page restent', (
    WidgetTester tester,
  ) async {
    final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
    await _ouvrir(tester, port);
    await _toucher(tester, 'e1', ReponsePoint.acquis);
    await _toucher(tester, 'e2', ReponsePoint.aRenforcer);
    await _toucher(tester, 'e3', ReponsePoint.aRenforcer);
    await tester.enterText(_cle('point-seance-note'), 'Revoir la page 13.');
    await tester.enterText(_cle('point-seance-page'), '15');
    await tester.pump();

    port
      ..refus = RefusPoint.presentsChanges
      ..point = _listeChangee();
    await tester.tap(_cle('point-seance-envoyer'));
    await stabiliser(tester);
    expect(find.text(t.pointSeance.refusPresents), findsOneWidget);
    expect(_cle('point-seance-choix-e3'), findsNothing);
    expect(_cle('point-seance-choix-e5'), findsOneWidget);
    expect(find.text('Revoir la page 13.'), findsOneWidget);

    port.refus = null;
    await tester.tap(_cle('point-seance-envoyer'));
    await stabiliser(tester);
    expect(port.envois.single, <String, ReponsePoint>{
      'e1': ReponsePoint.acquis,
      'e2': ReponsePoint.aRenforcer,
      'e5': ReponsePoint.aSuivi,
    });
    expect(port.notes.single, 'Revoir la page 13.');
    expect(port.pages.single, 15);
  });

  testWidgets('quitter puis revenir : la saisie est la ; le point envoye, le '
      'brouillon est oublie', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
    final GoRouter routeur = await _ouvrir(tester, port);
    await _toucher(tester, 'e1', ReponsePoint.aRenforcer);
    await tester.enterText(_cle('point-seance-note'), 'Écouter Aïcha.');
    await tester.pump();

    routeur.go(Routes.enseignantATerminer);
    await stabiliser(tester);
    expect(find.byType(PointSeancePage), findsNothing);
    routeur.go(Routes.pointSeancePour('s1'));
    await stabiliser(tester);
    expect(find.text('Écouter Aïcha.'), findsOneWidget);
    // L'eleve tire a sa reponse : l'envoi est possible sans retoucher.
    await tester.tap(_cle('point-seance-envoyer'));
    await stabiliser(tester);
    expect(port.envois.single['e1'], ReponsePoint.aRenforcer);

    // La page s'est fermee ; le brouillon est oublie.
    expect(find.byType(PointSeancePage), findsNothing);
    final ProviderContainer portee = ProviderScope.containerOf(
      tester.element(find.byType(Navigator).first),
    );
    expect(portee.read(brouillonsPointProvider), isEmpty);
  });

  testWidgets('point envoye : les seances, les cahiers et les points se '
      'relisent sans recharger', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(
      point: pointAFaireBrut(),
      etatsRendus: EtatsPoints(
        debut: DateTime(2026, 11),
        seances: const <String, EtatPoint>{'s1': EtatPoint.aEcrire},
      ),
    );
    SeanceEnseignant seance({required bool couverte}) => seanceDeTest(
      debut: DateTime(2026, 11, 12, 18),
      duree: const Duration(hours: 1),
      statut: StatutSeance.terminee,
      cahierDepose: couverte,
      groupeId: 'g1',
      groupeLibelle: 'An-Nour',
    );
    final FauxServiceEnseignant service = FauxServiceEnseignant()
      ..groupesRendus = DonneesEnseignantDemo.groupes()
      ..seancesRendues = <SeanceEnseignant>[seance(couverte: false)];
    final GoRouter routeur = await _ouvrir(
      tester,
      port,
      depart: Routes.enseignantJournee,
      enseignant: service,
      autres: <Override>[
        maintenantJourneeProvider.overrideWithValue(
          () => DateTime(2026, 11, 12, 20),
        ),
      ],
    );
    expect(find.text(t.pointSeance.ecrire), findsOneWidget);
    // Ouvert sans attendre son retour, comme depuis la salle.
    routeur.go(Routes.pointSeancePour('s1'));
    await stabiliser(tester);
    await _toucher(tester, 'e1', ReponsePoint.acquis);
    port.etatsRendus = EtatsPoints(
      debut: DateTime(2026, 11),
      seances: const <String, EtatPoint>{'s1': EtatPoint.envoye},
    );
    service.seancesRendues = <SeanceEnseignant>[seance(couverte: true)];
    await tester.tap(_cle('point-seance-envoyer'));
    await stabiliser(tester);
    routeur.go(Routes.enseignantJournee);
    await stabiliser(tester);
    expect(find.text(t.pointSeance.ecrire), findsNothing);
    expect(_cle('journee-voir-point'), findsOneWidget);
  });

  testWidgets('les points illisibles se disent, avec « Reessayer »', (
    WidgetTester tester,
  ) async {
    final FauxPointSeance port = FauxPointSeance(erreurListe: true);
    await _ouvrir(
      tester,
      port,
      depart: Routes.enseignantJournee,
      enseignant: FauxServiceEnseignant()
        ..groupesRendus = DonneesEnseignantDemo.groupes(),
    );
    final Finder phrase = find.text(
      t.enseignant.journee.erreurPartielleATerminer,
    );
    expect(phrase, findsOneWidget);
    port.erreurListe = false;
    await tester.tap(find.text(t.commun.reessayer).first);
    await stabiliser(tester);
    expect(phrase, findsNothing);
  });
}
