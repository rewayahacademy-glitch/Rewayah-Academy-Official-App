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

/// Comment le clavier d'un appareil s'ouvre, puis se referme.
enum OuvertureClavier {
  /// Un navigateur peut ne le dire qu'une fois ouvert.
  dUnCoup('d un coup'),

  /// Sa hauteur change d'image en image.
  parPas('par pas'),

  /// D'un coup, sur un appareil qui met une demi-seconde a rendre l'image du
  /// changement, puis 120 ms chacune des suivantes.
  surUnAppareilLent('sur un appareil lent');

  const OuvertureClavier(this.libelle);

  /// Pour le nom d'un essai.
  final String libelle;
}

/// Le clavier de [hauteur] s'ouvre ; la page a ensuite le temps de se poser.
Future<void> ouvrirClavier(
  WidgetTester tester,
  double hauteur, {
  OuvertureClavier ouverture = OuvertureClavier.dUnCoup,
}) => _changerClavier(tester, de: 0, a: hauteur, facon: ouverture);

/// Le clavier de [hauteur], ouvert, se referme de la meme facon.
Future<void> fermerClavier(
  WidgetTester tester,
  double hauteur, {
  OuvertureClavier ouverture = OuvertureClavier.dUnCoup,
}) => _changerClavier(tester, de: hauteur, a: 0, facon: ouverture);

Future<void> _changerClavier(
  WidgetTester tester, {
  required double de,
  required double a,
  required OuvertureClavier facon,
}) async {
  addTearDown(tester.view.resetViewInsets);
  final bool lent = facon == OuvertureClavier.surUnAppareilLent;
  int temps = 0;
  for (int rang = 1; temps < 1500; rang++) {
    tester.view.viewInsets = FakeViewPadding(
      bottom: facon == OuvertureClavier.parPas
          ? de + (a - de) * math.min(rang, 8) / 8
          : a,
    );
    final int image = lent ? (rang == 2 ? 500 : 120) : 16;
    await tester.pump(Duration(milliseconds: image));
    temps += image;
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
