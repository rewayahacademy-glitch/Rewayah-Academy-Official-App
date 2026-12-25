// Les ecrans de l'ordre du directeur (24/12/2026 : « pour chaque appareil, les
// elements doivent etre dessines pour cet appareil, pas adaptes ») : deux
// tablettes, deux ordinateurs, et le telephone, qui ne change pas debout.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Le telephone, debout.
const Size telephone = Size(390, 844);

/// Le telephone, couche : plus de 600 points de large, donc range comme une
/// tablette.
const Size telephoneCouche = Size(844, 390);

/// La tablette debout.
const Size tabletteDebout = Size(768, 1024);

/// La tablette couchee.
const Size tabletteCouchee = Size(1024, 768);

/// L'ordinateur.
const Size ordinateur = Size(1280, 800);

/// Le grand ordinateur.
const Size grandOrdinateur = Size(1440, 900);

/// Le clavier de [hauteur] s'ouvre, d'un coup (un navigateur peut ne le dire
/// qu'une fois ouvert) ou [parPas] ; la page a ensuite le temps de se poser.
Future<void> ouvrirClavier(
  WidgetTester tester,
  double hauteur, {
  bool parPas = false,
}) async {
  addTearDown(tester.view.resetViewInsets);
  for (int image = 1; image <= 48; image++) {
    tester.view.viewInsets = FakeViewPadding(
      bottom: parPas ? hauteur * math.min(image, 8) / 8 : hauteur,
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Le plus grand nombre de cartes posees sur une meme rangee.
int cartesParRangee(Iterable<Rect> places) {
  final Map<int, int> rangees = <int, int>{};
  for (final Rect r in places) {
    rangees.update(r.top.round(), (int n) => n + 1, ifAbsent: () => 1);
  }
  return rangees.values.fold(0, (int a, int b) => a > b ? a : b);
}

/// Toutes ont la largeur de la premiere : une carte seule sur la derniere
/// rangee ne s'etire pas.
void verifierMemeLargeur(Iterable<Rect> places) => expect(
  places.map((Rect r) => r.width),
  everyElement(moreOrLessEquals(places.first.width, epsilon: 0.01)),
);
