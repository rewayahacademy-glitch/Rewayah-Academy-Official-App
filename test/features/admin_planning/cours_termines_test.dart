// Un cours termine dit, sur sa ligne du planning, les presents et le point de
// fin de seance (lot COURS-TERMINES). Un bilan illisible ne cache jamais le
// planning.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/absences_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_planning/planning_libelles.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';

import '../../support/banc_absences_eleve.dart';
import '../../support/faux_absences_eleve.dart';

class _Planning extends PlanningEssai implements PortCoursTermines {
  _Planning({this.echec = false})
    : super(<SeancePlanning>[
        SeancePlanning(
          id: 's1',
          classe: 'Classe du jasmin',
          debut: DateTime(2027, 1, 4, 18),
          dureeMinutes: 60,
          statut: StatutSeance.terminee,
          enseignant: 'Salma I.',
        ),
      ]);

  final bool echec;

  @override
  Future<Map<String, CoursTermine>> coursTermines(DateTime lundi) async => echec
      ? throw StateError('lecture impossible')
      : const <String, CoursTermine>{
          's1': CoursTermine(
            presents: 2,
            inscrits: 3,
            point: PointCoursTermine.aEcrire,
          ),
        };
}

Future<void> _monter(WidgetTester tester, _Planning planning) async {
  await monterAbsences(
    tester,
    PlanningPage(semaineInitiale: DateTime(2027, 1, 4)),
    port: FauxAbsencesEleve(const AbsencesLues(eleves: <EleveEtAbsences>[])),
    plus: <Override>[portPlanningDirectionProvider.overrideWithValue(planning)],
  );
  await laisserAbsences(tester);
}

void main() {
  testWidgets('la ligne dit les presents et le point attendu', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Planning());
    expect(
      find.textContaining(
        '2 élèves présents sur 3. Point de fin de séance pas encore envoyé.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('bilan illisible : le planning reste', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Planning(echec: true));
    expect(find.text('Classe du jasmin'), findsOneWidget);
    expect(find.text(t.admin.planning.statutTerminee), findsOneWidget);
    expect(find.textContaining('présents'), findsNothing);
  });

  test('les phrases', () {
    expect(libelleCoursTermine(null), isNull);
    expect(
      libelleCoursTermine(const CoursTermine(presents: 0, inscrits: 2)),
      'Aucun élève présent.',
    );
    expect(
      libelleCoursTermine(
        const CoursTermine(
          presents: 1,
          inscrits: 1,
          point: PointCoursTermine.envoye,
        ),
      ),
      '1 élève présent sur 1. Point de fin de séance envoyé.',
    );
  });
}
