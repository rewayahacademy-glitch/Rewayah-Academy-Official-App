// CLASSE-ET-PAIEMENT C (directeur, 31/12/2026) : l'interrupteur « Alertes
// d'absence et de retard » d'une classe.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_classe.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_groupes/interrupteurs_classe.dart';

import '../../support/harnais.dart';

class _Port implements PortReglagesClasse {
  bool alertes = true;
  bool? paiement;
  final List<bool> envois = <bool>[];
  Exception? panne;

  @override
  Future<ReglagesClasse> lire(String classeId) async {
    if (panne case final Exception e) throw e;
    return ReglagesClasse(alertes: alertes, paiement: paiement);
  }

  @override
  Future<ReglagesClasse> reglerPaiement(
    String classeId, {
    required bool demande,
  }) async {
    paiement = demande;
    return ReglagesClasse(alertes: alertes, paiement: demande);
  }

  @override
  Future<ReglagesClasse> reglerAlertes(
    String classeId, {
    required bool actives,
  }) async {
    envois.add(actives);
    alertes = actives;
    return ReglagesClasse(alertes: actives);
  }
}

void main() {
  final l = t.admin.groupes.interrupteurs;

  Future<void> monter(WidgetTester tester, _Port port) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sansPersonneConnectee(),
          portReglagesClasseProvider.overrideWithValue(port),
        ],
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: InterrupteursClasse(classeId: 'c1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('allumees d office ; eteindre demande confirmation, et la classe '
      'le dit', (WidgetTester tester) async {
    final _Port port = _Port();
    await monter(tester, port);
    expect(find.text(l.alertesAllumees), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text(l.eteindreConsequence), findsOneWidget);
    expect(port.envois, isEmpty);
    await tester.tap(find.text(l.eteindreAction));
    await tester.pumpAndSettle();
    expect(port.envois, <bool>[false]);
    expect(find.text(l.alertesEteintes), findsOneWidget);
    // Rallumer : aucune question.
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(port.envois, <bool>[false, true]);
    expect(find.text(l.alertesAllumees), findsOneWidget);
  });

  testWidgets('le paiement se confirme dans les deux sens', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port()..paiement = true;
    await monter(tester, port);
    expect(find.text(l.paiementAllume), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.text(l.paiementConsequence), findsOneWidget);
    expect(port.paiement, isTrue);
    await tester.tap(find.text(l.paiementAction));
    await tester.pumpAndSettle();
    expect(port.paiement, isFalse);
    expect(find.text(l.paiementEteint), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.text(l.rallumerConsequence), findsOneWidget);
    expect(port.paiement, isFalse);
  });

  testWidgets('serveur d avant ce reglage : aucun interrupteur devine', (
    WidgetTester tester,
  ) async {
    await monter(tester, _Port()..panne = const CapaciteIndisponible('x'));
    expect(find.byType(Switch), findsNothing);
    expect(find.text(l.titre), findsNothing);
  });
}
