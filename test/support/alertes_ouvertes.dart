// Les alertes ouvertes de la direction, qu'un essai fait arriver ou disparaitre
// pendant qu'une page est ouverte.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/alertes/alerte.dart';
import 'package:rewayah_academy/core/alertes/port_alertes.dart';

import 'monter_admin_demo.dart';

/// Remplace la source des alertes ; rien n'y est encore dit.
class AlertesOuvertes {
  AlertesOuvertes() {
    addTearDown(_flux.close);
  }

  final StreamController<List<Alerte>> _flux =
      StreamController<List<Alerte>>.broadcast();

  Override get surcharge =>
      alertesProvider.overrideWith((Ref _) => _flux.stream);

  /// La source a repondu, rien d'ouvert : la cloche des alertes est la.
  Future<void> aucune(WidgetTester tester) => _dire(tester, <Alerte>[]);

  /// Une alerte urgente est ouverte.
  Future<void> urgente(WidgetTester tester) => _dire(tester, <Alerte>[
    Alerte(
      id: 'a1',
      gravite: GraviteAlerte.urgent,
      titre: 'Classe sans enseignant',
      creeeLe: DateTime(2026, 10, 9, 16, 50),
    ),
  ]);

  Future<void> _dire(WidgetTester tester, List<Alerte> alertes) async {
    _flux.add(alertes);
    await stabiliser(tester, fois: 12);
  }
}

/// Ce qui defile verticalement avec le plus de contenu : la page.
ScrollPosition defilementDeLaPage(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .map((ScrollableState s) => s.position)
    .where((ScrollPosition p) => p.axis == Axis.vertical)
    .reduce(
      (ScrollPosition a, ScrollPosition b) =>
          a.maxScrollExtent > b.maxScrollExtent ? a : b,
    );
