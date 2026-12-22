// Apres le cours, le gros bouton de l'enseignant ouvre le point de fin de
// seance, dont depend le versement du mois ; le cahier reste pour les seances
// que la regle ne concerne pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';

import '../../router/support_routeur.dart';
import '../../support/demo/enseignant_demo.dart';
import '../../support/harnais.dart';
import 'faux_point_seance.dart';

final DateTime _debut = DateTime(2026, 12, 14, 17);
final DateTime _apres = DateTime(2026, 12, 14, 19);

/// La regle commence le 11 decembre ; la seance s1 est du 14.
EtatsPoints _etats(Map<String, EtatPoint> seances, {DateTime? debut}) =>
    EtatsPoints(debut: debut ?? DateTime(2026, 12, 11), seances: seances);

FauxServiceEnseignant _service({bool cahier = false}) => FauxServiceEnseignant()
  ..groupesRendus = DonneesEnseignantDemo.groupes()
  ..seancesRendues = <SeanceEnseignant>[
    seanceDeTest(
      debut: _debut,
      duree: const Duration(hours: 1),
      statut: StatutSeance.terminee,
      cahierDepose: cahier,
      nbParticipants: 3,
      groupeId: 'g1',
      groupeLibelle: 'An-Nour',
    ),
  ];

Future<GoRouter> _accueil(
  WidgetTester tester,
  FauxPointSeance port,
  FauxServiceEnseignant service,
) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    Routes.enseignantJournee,
    source: FausseSourceSession(sessionActive(AppRole.teacher)),
    taille: const Size(390, 2400),
    enseignant: service,
    surcharges: <Override>[
      portPointSeanceProvider.overrideWithValue(port),
      maintenantJourneeProvider.overrideWithValue(() => _apres),
    ],
  );
  await stabiliser(tester);
  return routeur;
}

void main() {
  final Finder ecrire = find.text(t.pointSeance.ecrire);
  final Finder cahier = find.text(t.enseignant.journee.remplirCahier);

  testWidgets('point attendu : le bouton le dit et ouvre le point, puis '
      'l accueil ne le reclame plus', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(
      point: pointAFaireBrut(),
      etatsRendus: _etats(<String, EtatPoint>{'s1': EtatPoint.aEcrire}),
    );
    final FauxServiceEnseignant service = _service();
    final GoRouter routeur = await _accueil(tester, port, service);
    expect(ecrire, findsOneWidget);
    expect(cahier, findsNothing);

    await tester.tap(ecrire);
    await stabiliser(tester);
    expect(find.byType(PointSeancePage), findsOneWidget);

    // Le point part : le serveur le compte comme cahier.
    port.etatsRendus = _etats(<String, EtatPoint>{'s1': EtatPoint.envoye});
    service.seancesRendues = _service(cahier: true).seancesRendues;
    routeur.pop();
    await stabiliser(tester);
    expect(ecrire, findsNothing);
    expect(
      find.byKey(const ValueKey<String>('journee-voir-point')),
      findsOneWidget,
    );
  });

  testWidgets('etats illisibles : le bouton mene au point, jamais au cahier', (
    WidgetTester tester,
  ) async {
    await _accueil(tester, FauxPointSeance(erreurListe: true), _service());
    expect(ecrire, findsOneWidget);
    expect(cahier, findsNothing);
  });

  testWidgets('seance d avant la regle : le cahier', (
    WidgetTester tester,
  ) async {
    await _accueil(
      tester,
      FauxPointSeance(
        etatsRendus: _etats(
          const <String, EtatPoint>{},
          debut: DateTime(2026, 12, 15),
        ),
      ),
      _service(),
    );
    expect(cahier, findsOneWidget);
    expect(ecrire, findsNothing);
  });

  testWidgets('personne present : pas de point, le cahier reste du', (
    WidgetTester tester,
  ) async {
    await _accueil(
      tester,
      FauxPointSeance(
        etatsRendus: _etats(<String, EtatPoint>{'s1': EtatPoint.sansPresent}),
      ),
      _service(),
    );
    expect(cahier, findsOneWidget);
    expect(ecrire, findsNothing);
  });
}
