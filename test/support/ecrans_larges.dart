// Les ecrans de l'ordre du directeur (24/12/2026 : « pour chaque appareil, les
// elements doivent etre dessines pour cet appareil, pas adaptes ») : deux
// tablettes, deux ordinateurs, et le telephone, qui ne change pas debout.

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
