// La taille d'une page a imprimer, en millimetres : la seule mesure qui compte
// sur le papier. Le PDF, l'impression et le dessin partent tous d'elle.
library;

import 'package:flutter/widgets.dart';

/// Une taille de page et la grille sur laquelle elle se dessine.
@immutable
class FormatPage {
  /// Cree un format de [largeurMm] sur [hauteurMm], dessine a
  /// [unitesParMm] unites par millimetre.
  const FormatPage({
    required this.largeurMm,
    required this.hauteurMm,
    required this.unitesParMm,
  });

  /// La carte bancaire (ISO/IEC 7810, ID-1), au dixieme de millimetre.
  static const FormatPage carte = FormatPage(
    largeurMm: 85.6,
    hauteurMm: 54,
    unitesParMm: 10,
  );

  /// La feuille A4, a 6 unites par millimetre.
  static const FormatPage a4 = FormatPage(
    largeurMm: 210,
    hauteurMm: 297,
    unitesParMm: 6,
  );

  /// La feuille A4 couchee, pour un tableau large.
  static const FormatPage a4Couchee = FormatPage(
    largeurMm: 297,
    hauteurMm: 210,
    unitesParMm: 6,
  );

  /// La largeur, en millimetres.
  final double largeurMm;

  /// La hauteur, en millimetres.
  final double hauteurMm;

  /// Les unites de dessin dans un millimetre.
  final double unitesParMm;

  /// Les millimetres d'un pouce.
  static const double mmParPouce = 25.4;

  /// Les points typographiques d'un pouce : l'unite d'un PDF.
  static const double pointsParPouce = 72;

  /// La surface de dessin.
  Size get taille => Size(largeurMm * unitesParMm, hauteurMm * unitesParMm);

  /// Les pixels par unite de dessin pour sortir a [ppp] points par pouce au
  /// moins. Arrondi au quart superieur : les deux cotes tombent alors sur un
  /// nombre entier de pixels, et le bord de la page n'est jamais a demi peint.
  double echellePour(double ppp) =>
      (ppp / mmParPouce / unitesParMm * 4).ceil() / 4;

  /// La taille, en unites de dessin, d'un texte de [points] points.
  double texte(double points) =>
      points / pointsParPouce * mmParPouce * unitesParMm;

  /// Une longueur en millimetres, en points de PDF.
  static double enPoints(double mm) => mm / mmParPouce * pointsParPouce;
}
