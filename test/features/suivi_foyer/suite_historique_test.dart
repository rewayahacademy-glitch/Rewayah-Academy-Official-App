// L'historique se lit par pages : « Afficher la suite » ajoute la page
// suivante sans vider la liste, et disparait quand tout est lu.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/features/suivi_foyer/composants_historique.dart';

import '../../support/harnais.dart';

List<Seance> _seances(int nombre) => <Seance>[
  for (int i = 0; i < nombre; i++)
    Seance(
      id: 's$i',
      eleveId: 'e1',
      elevePrenom: 'Yasmine',
      eleveIdentifiant: 'RA-1',
      enseignantId: 'p1',
      enseignantPrenom: 'Omar',
      enseignantIdentifiant: 'RA-2',
      debut: DateTime(2026, 12).subtract(Duration(days: i)),
      fin: DateTime(2026, 12, 1, 1).subtract(Duration(days: i)),
      statut: StatutSeance.terminee,
    ),
];

void main() {
  late FauxServiceSuivi service;

  Future<void> monter(WidgetTester tester) async {
    await tester.pumpWidget(
      hote(
        Scaffold(
          body: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) {
              final AsyncValue<List<Seance>> lues = ref.watch(
                seancesDuSuiviProvider,
              );
              return Column(
                children: <Widget>[
                  Text('lues ${lues.value?.length}'),
                  SuiteHistorique(lues: lues),
                ],
              );
            },
          ),
        ),
        surcharges: <Override>[
          sansPersonneConnectee(),
          serviceSuiviProvider.overrideWithValue(service),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('une page pleine propose la suite, la derniere non', (
    WidgetTester tester,
  ) async {
    service = FauxServiceSuivi(seancesRendues: _seances(plafondSuiviFoyer));
    await monter(tester);
    expect(find.byKey(SuiteHistorique.lienKey), findsOneWidget);

    service
      ..seancesRendues = _seances(plafondSuiviFoyer + 30)
      ..delai = const Duration(seconds: 1);
    await tester.tap(find.byKey(SuiteHistorique.lienKey));
    await tester.pump(const Duration(milliseconds: 100));
    // La liste deja lue reste a l'ecran pendant l'attente.
    expect(find.text('lues $plafondSuiviFoyer'), findsOneWidget);
    expect(find.byKey(SuiteHistorique.lienKey), findsOneWidget);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(service.pagesDemandees, <int>[1, 2]);
    expect(find.text('lues ${plafondSuiviFoyer + 30}'), findsOneWidget);
    expect(find.byKey(SuiteHistorique.lienKey), findsNothing);
  });

  testWidgets('une page incomplete ne propose rien', (
    WidgetTester tester,
  ) async {
    service = FauxServiceSuivi(seancesRendues: _seances(12));
    await monter(tester);
    expect(find.byKey(SuiteHistorique.lienKey), findsNothing);
  });
}
