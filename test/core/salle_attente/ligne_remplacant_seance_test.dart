// Chez le parent, la zone de la seance dit qui remplace l'enseignant ; rien sans
// remplacant, ni pour une autre seance.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/salle_attente/ligne_remplacant_seance.dart';

import '../../support/harnais.dart';

Seance _seance({required bool remplacee}) =>
    Seance.depuisJson(<String, dynamic>{
      'session_id': 's1',
      'started_at': '2026-12-23T18:00:00+00:00',
      'ended_at': '2026-12-23T19:00:00+00:00',
      'status': 'planned',
      'teacher_id': 'p1',
      'teacher_first_name': 'Idris',
      if (remplacee) ...<String, dynamic>{
        'remplacant_id': 'p2',
        'remplacant_first_name': 'Salim',
        'remplacant_titre': 'sayyid',
      },
    });

void main() {
  for (final (String nom, bool remplacee, String id, bool attendu)
      in <(String, bool, String, bool)>[
        ('la seance remplacee', true, 's1', true),
        ('une autre seance', true, 's2', false),
        ('sans remplacant', false, 's1', false),
      ]) {
    testWidgets(nom, (WidgetTester tester) async {
      await tester.pumpWidget(
        hote(
          Scaffold(body: LigneRemplacantSeance(seanceId: id)),
          surcharges: <Override>[
            seancesProvider.overrideWith(
              (Ref _) async => <Seance>[_seance(remplacee: remplacee)],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          t.classe.enseignantEnClasse.seanceRemplacee(nomme: 'Sayyid Salim'),
        ),
        attendu ? findsOneWidget : findsNothing,
      );
    });
  }
}
