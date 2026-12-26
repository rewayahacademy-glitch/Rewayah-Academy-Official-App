// L'hote commun des tests du recrutement : un ecran dans un routeur minimal,
// dont les destinations sont des temoins.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/agent/propositions_praxis.dart';
import 'package:rewayah_academy/core/agent/travail_praxis.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';

import 'harnais.dart';
import 'propositions_praxis_vides.dart';
import 'travail_praxis_vide.dart';

/// Un reseau qui se coupe et revient pendant l'essai.
class ReseauQuiSeCoupe {
  final StreamController<bool> _horsLigne = StreamController<bool>()
    ..add(false);

  /// Ce que l'application ecoute.
  Stream<bool> get horsLigne => _horsLigne.stream;

  /// L'appareil passe hors ligne.
  void couper() => _horsLigne.add(true);

  /// Le reseau revient.
  void revenir() => _horsLigne.add(false);
}

/// Une destination qui ne dit que son nom.
GoRoute temoin(String chemin) => GoRoute(
  path: chemin,
  builder: (BuildContext _, GoRouterState _) =>
      Scaffold(body: Text('temoin:$chemin')),
);

/// Monte [chemin] (servi par [ecran]) avec les destinations [autres]. [reseau]
/// change au fil de l'essai ; sans lui, [horsLigne] du debut a la fin.
Future<void> monterRecrutement(
  WidgetTester tester, {
  required String chemin,
  required Widget Function(GoRouterState) ecran,
  List<String> autres = const <String>[],
  List<RouteBase> routes = const <RouteBase>[],
  List<Override> surcharges = const <Override>[],
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
  double largeur = 390,
  double hauteur = 3000,
  double echelle = 1,
  TextDirection? direction,
  String? depart,
  ThemeMode themeMode = ThemeMode.light,
  bool avis = false,
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: depart ?? chemin,
      echelle: echelle,
      direction: direction,
      themeMode: themeMode,
      avis: avis,
      routes: <RouteBase>[
        GoRoute(
          path: chemin,
          builder: (BuildContext _, GoRouterState etat) => ecran(etat),
        ),
        ...routes,
        for (final String a in autres) temoin(a),
      ],
      surcharges: <Override>[
        horsLigneProvider.overrideWith(
          (Ref _) => reseau?.horsLigne ?? Stream<bool>.value(horsLigne),
        ),
        // Aucune proposition de Praxis, lecture qui reussit (le bloc du dossier
        // ne montre alors rien).
        servicePropositionsPraxisProvider.overrideWithValue(
          const PropositionsPraxisVides(),
        ),
        // Rien de range ni de lu, lecture qui reussit (la carte « L'avis de
        // Praxis » dit alors « pas encore lu »).
        serviceTravailPraxisProvider.overrideWithValue(
          const TravailPraxisVide(),
        ),
        ...surcharges,
      ],
    ),
  );
  await laisser(tester);
}

/// Laisse passer les futurs en memoire et les animations courtes.
Future<void> laisser(WidgetTester tester, {int fois = 8}) async {
  for (int i = 0; i < fois; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
