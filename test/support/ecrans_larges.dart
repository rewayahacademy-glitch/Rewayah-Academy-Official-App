// Les ecrans de l'ordre du directeur (24/12/2026 : « pour chaque appareil, les
// elements doivent etre dessines pour cet appareil, pas adaptes ») : deux
// tablettes, deux ordinateurs, et le telephone, qui ne change pas debout.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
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

/// Un ecran, et la hauteur du clavier qui y est ouvert.
typedef EcranClavier = ({Size taille, double clavier});

/// Un telephone debout, puis le meme couche.
const EcranClavier clavierDebout = (taille: telephone, clavier: 300);
const EcranClavier clavierCouche = (taille: telephoneCouche, clavier: 200);

/// L'ordre dans lequel un appareil qui tourne annonce sa taille et son clavier.
enum Rotation {
  /// Les deux a la meme image.
  dUnCoup('d un coup'),

  /// L'ecran, puis le clavier a sa hauteur.
  ecranDabord('l ecran d abord'),

  /// Le clavier a sa hauteur, puis l'ecran.
  clavierDabord('le clavier d abord'),

  /// Le clavier se referme, l'ecran tourne, le clavier se rouvre.
  clavierReferme('le clavier referme entre les deux');

  const Rotation(this.libelle);

  /// Pour le nom d'un essai.
  final String libelle;
}

/// L'appareil tourne, clavier ouvert, jusqu'a [vers].
Future<void> tourner(
  WidgetTester tester,
  EcranClavier vers, {
  required Rotation rotation,
}) async {
  addTearDown(tester.view.resetViewInsets);
  void ecran() => tester.view.physicalSize = vers.taille;
  void clavier(double hauteur) =>
      tester.view.viewInsets = FakeViewPadding(bottom: hauteur);
  Future<void> images(int nombre) async {
    for (int i = 0; i < nombre; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  switch (rotation) {
    case Rotation.dUnCoup:
      ecran();
      clavier(vers.clavier);
    case Rotation.ecranDabord:
      ecran();
      await images(3);
      clavier(vers.clavier);
    case Rotation.clavierDabord:
      clavier(vers.clavier);
      await images(3);
      ecran();
    case Rotation.clavierReferme:
      clavier(0);
      await images(3);
      ecran();
      await images(3);
      clavier(vers.clavier);
  }
  await images(60);
}

/// La ligne ou l'on ecrit dans [champ] (un [EditableText]), sur l'ecran.
Rect ligneEcrite(WidgetTester tester, Finder champ) {
  final RenderEditable rendu = tester
      .state<EditableTextState>(champ)
      .renderEditable;
  return MatrixUtils.transformRect(
    rendu.getTransformTo(null),
    rendu.getLocalRectForCaret(rendu.selection!.extent),
  );
}

/// La ligne ou l'on ecrit dans [champ] se voit entre [haut] et [bas] : entiere,
/// ou autant qu'ils lui laissent de hauteur.
void verifierLigneVisible(
  WidgetTester tester,
  Finder champ, {
  required double haut,
  required double bas,
}) {
  final Rect ligne = ligneEcrite(tester, champ);
  expect(
    math.min(ligne.bottom, bas) - math.max(ligne.top, haut),
    moreOrLessEquals(math.min(ligne.height, bas - haut), epsilon: 0.5),
    reason: 'la ligne ${ligne.top} a ${ligne.bottom}, entre $haut et $bas',
  );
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
