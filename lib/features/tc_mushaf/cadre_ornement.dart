import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/marque/ornement_traces.g.dart';
import '../../core/marque/peinture_ornement.dart';

/// Les cotes du cadre ornemental d'une page du Mushaf de Medine.
///
/// **Un seul cadre, le plus simple** : un ornement de la marque en haut et en
/// bas de la page, entre deux filets, sans bords lateraux. Il vit dans la marge
/// et reste mince : chaque bande prend [epaisseurRelative] de la hauteur de la
/// page, soit 4 % en tout.
@immutable
class GeometrieCadreMushaf {
  /// Cree la geometrie du cadre d'une page haute de [hauteurPage].
  const GeometrieCadreMushaf({required double hauteurPage})
    : epaisseur = hauteurPage * epaisseurRelative;

  /// La part de la hauteur de page que prend chaque bande, en haut et en bas.
  static const double epaisseurRelative = 0.02;

  /// L'epaisseur des bandes du haut et du bas.
  final double epaisseur;

  /// Ce que le cadre retire de la hauteur utile, en haut et en bas.
  double get hauteurPrise => 2 * epaisseur;
}

/// Le cadre d'une page : un dessin dans son propre `RepaintBoundary`, separe du
/// texte, repeint seulement quand sa taille ou sa couleur changent.
///
/// Aucune couleur n'est ecrite ici : [couleur] vient de la palette. Aucun
/// degrade, aucune ombre, rien derriere le texte : le cadre reste dans la
/// marge ([GeometrieCadreMushaf]).
class CadreMushaf extends StatelessWidget {
  /// Cree le cadre de la page.
  const CadreMushaf({
    required this.geometrie,
    required this.couleur,
    this.ferme = false,
    super.key,
  });

  /// Le cadre est ferme sur les quatre cotes, deux filets (le second plus fin,
  /// a 55 %). Les ornements du haut et du bas restent ceux de la marque (03/12
  /// : « ne supprime pas non plus tout le branding »). Faux : le cadre
  /// d'origine, en haut et en bas seulement (la salle).
  final bool ferme;

  /// Les cotes du cadre.
  final GeometrieCadreMushaf geometrie;

  /// L'unique couleur du cadre.
  final Color couleur;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _PeintreCadre(
        epaisseur: geometrie.epaisseur,
        couleur: couleur,
        ferme: ferme,
      ),
      size: Size.infinite,
    ),
  );
}

class _PeintreCadre extends CustomPainter {
  _PeintreCadre({
    required this.epaisseur,
    required this.couleur,
    required this.ferme,
  });

  final double epaisseur;
  final Color couleur;
  final bool ferme;

  /// Un ornement plein entre deux contours, un filet de chaque cote, en haut et
  /// en bas. Les ornements sont peints dans leur sens d'origine, jamais
  /// retournes : le cadre ne suit ni le haut et le bas, ni la directionnalite.
  @override
  void paint(Canvas canvas, Size size) {
    final double e = epaisseur;
    final Paint plein = Paint()
      ..color = couleur
      ..isAntiAlias = true;
    final Paint filet = Paint()
      ..color = couleur
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.75, e * 0.07);
    final double centre = size.width / 2;
    final double hauteur = e * 0.8;
    final double largeur = hauteur * ornementPlein.proportion;
    final double petite = hauteur * 0.68;
    final double ecart = largeur * 1.5;
    for (final bool haut in <bool>[true, false]) {
      final double y = haut ? e / 2 : size.height - e / 2;
      peindreOrnement(canvas, ornementPlein, Offset(centre, y), hauteur, plein);
      for (final int sens in <int>[-1, 1]) {
        peindreOrnement(
          canvas,
          ornementContour,
          Offset(centre + sens * ecart, y),
          petite,
          plein,
        );
        canvas.drawLine(
          Offset(centre + sens * (ecart + largeur * 0.9), y),
          Offset(sens < 0 ? e * 0.5 : size.width - e * 0.5, y),
          filet,
        );
      }
    }
    if (ferme) {
      // Les deux cotes du premier filet, puis le second filet, fin et clair,
      // ferme sur les quatre cotes, sous les ornements.
      for (final double x in <double>[e * 0.5, size.width - e * 0.5]) {
        canvas.drawLine(
          Offset(x, e * 0.5),
          Offset(x, size.height - e * 0.5),
          filet,
        );
      }
      final Paint second = Paint()
        ..color = couleur.withValues(alpha: couleur.a * 0.55)
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.5, e * 0.035);
      canvas.drawRect(
        Rect.fromLTRB(
          e * 0.95,
          e * 0.95,
          size.width - e * 0.95,
          size.height - e * 0.95,
        ),
        second,
      );
    }
  }

  @override
  bool shouldRepaint(_PeintreCadre ancien) =>
      ancien.epaisseur != epaisseur ||
      ancien.couleur != couleur ||
      ancien.ferme != ferme;
}

/// L'en-tete d'une sourate : le nom dans un medaillon au centre, deux filets, et
/// l'ornement de la marque a chaque bord (directeur, 24/12/2026 : « L'entête de
/// la 3 mais le conteneur du nom doit avoir la même largeur pour toutes les
/// sourates avec n'importe quel nom »).
///
/// Tout se mesure sur la largeur de la ligne, jamais sur le nom ni sur le corps
/// de la page (il change un peu d'une page a l'autre) : le medaillon a **une
/// seule largeur**, celle qu'il faut au nom le plus long, et les filets la meme
/// longueur partout. Un nom ne se reduit jamais. Meme couleur
/// et meme regle que le cadre de la page : un dessin dans son propre
/// `RepaintBoundary`.
class EnteteSourateOrnee extends StatelessWidget {
  /// Cree l'en-tete du nom [titre], ecrit en [style].
  const EnteteSourateOrnee({
    required this.titre,
    required this.style,
    required this.couleur,
    required this.fond,
    this.nomLePlusLong = nomLePlusLongMushaf,
    this.taille,
    super.key,
  });

  /// Le nom, tel que la page l'ecrit.
  final String titre;

  /// Son style ; la taille vient de la ligne ([tailleDuNom]).
  final TextStyle style;

  /// La couleur du trait.
  final Color couleur;

  /// Le fond du medaillon.
  final Color fond;

  /// La largeur du plus long des 114 noms, en tailles de texte.
  final double nomLePlusLong;

  /// La taille du nom, quand la page la choisit ([tailleReglee]) ; sinon elle
  /// vient de la ligne ([tailleDuNom]).
  final double? taille;

  /// Dans la police du mushaf : « سُورَةُ المُرسَلات ». Un test mesure les 114 noms.
  static const double nomLePlusLongMushaf = 4.76;

  /// Dans la police arabe de l'application (page sans la composition de
  /// l'edition).
  static const double nomLePlusLongDocument = 4.88;

  /// Le medaillon (tests).
  static const Key medaillonKey = ValueKey<String>('mushaf-medaillon-sourate');

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final double taille = this.taille ?? tailleDuNom(c.biggest);
      final double unite = taille * _uniteParTaille;
      final double largeur = taille * nomLePlusLong + unite;
      final double hauteur = math.min(c.maxHeight, taille * _hauteurParTaille);
      return Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _PeintreEntete(
                  couleur: couleur,
                  fond: fond,
                  unite: unite,
                  medaillon: Size(largeur, hauteur),
                ),
              ),
            ),
          ),
          SizedBox(
            key: medaillonKey,
            width: largeur,
            height: hauteur,
            child: Center(
              child: Text(
                titre,
                softWrap: false,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: style.copyWith(fontSize: taille),
              ),
            ),
          ),
        ],
      );
    },
  );

  /// La taille du nom sur une ligne [ligne] : une part de sa largeur, et jamais
  /// plus que sa hauteur ne permet.
  static double tailleDuNom(Size ligne) => math.min(
    ligne.width * _tailleParLargeur,
    ligne.height / _hauteurMinimale,
  );

  /// La taille [voulue] (celle du reglage du texte), au plus celle ou le plus
  /// long des noms remplit une ligne de [largeur].
  static double tailleReglee(
    double voulue, {
    required double largeur,
    required double nomLePlusLong,
  }) => math.min(voulue, largeur / (nomLePlusLong + _uniteParTaille));

  /// La hauteur d'un en-tete dont le nom a la taille [taille].
  static double hauteurPour(double taille) => taille * _hauteurParTaille;

  static const double _tailleParLargeur = 0.062;
  static const double _hauteurMinimale = 1.3;

  /// La hauteur du medaillon, meme sur les lignes tres hautes des deux premieres
  /// pages.
  static const double _hauteurParTaille = 1.85;

  /// L'unite des portes, des filets et des marges du medaillon.
  static const double _uniteParTaille = 1.6;
}

class _PeintreEntete extends CustomPainter {
  _PeintreEntete({
    required this.couleur,
    required this.fond,
    required this.unite,
    required this.medaillon,
  });

  final Color couleur;
  final Color fond;
  final double unite;
  final Size medaillon;

  @override
  void paint(Canvas canvas, Size size) {
    final double u = unite;
    final Offset centre = size.center(Offset.zero);
    final Paint plein = Paint()
      ..color = couleur
      ..isAntiAlias = true;
    Paint trait(double epaisseur) => Paint()
      ..color = couleur
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = epaisseur;

    final Path tour = _tour(
      Rect.fromCenter(
        center: centre,
        width: medaillon.width,
        height: medaillon.height - u * 0.06,
      ),
    );
    canvas
      ..drawPath(
        tour,
        Paint()
          ..color = fond
          ..isAntiAlias = true,
      )
      ..drawPath(tour, trait(math.max(1, u * 0.032)));

    final Paint filet = trait(math.max(0.6, u * 0.016));
    // Un nom agrandi par le reglage du texte garde la ligne pour lui.
    if ((size.width - medaillon.width) / 2 < u * 0.7) return;
    for (final int sens in <int>[-1, 1]) {
      final double porte = centre.dx + sens * (size.width / 2 - u * 0.3);
      // Dans leur sens d'origine, jamais retournees.
      peindreOrnement(
        canvas,
        ornementPlein,
        Offset(porte, centre.dy),
        u * 0.62,
        plein,
      );
      final double debut = centre.dx + sens * (medaillon.width / 2 + u * 0.16);
      final double fin = porte - sens * u * 0.34;
      if ((fin - debut) * sens <= 0) continue;
      for (final double dy in <double>[-u * 0.045, u * 0.045]) {
        canvas.drawLine(
          Offset(debut, centre.dy + dy),
          Offset(fin, centre.dy + dy),
          filet,
        );
      }
    }
  }

  /// Un panneau dont chaque bout est une arche couchee entre deux epaules.
  static Path _tour(Rect r) {
    final double arche = r.height * 0.23;
    final double epaule = r.height / 2 - arche;
    final Radius rond = Radius.circular(arche);
    final Radius creux = Radius.circular(epaule);
    final double g = r.left + arche;
    final double d = r.right - arche;
    final double y = r.center.dy;
    return Path()
      ..moveTo(g + epaule, r.top)
      ..lineTo(d - epaule, r.top)
      ..arcToPoint(Offset(d, y - arche), radius: creux, clockwise: false)
      ..arcToPoint(Offset(d, y + arche), radius: rond)
      ..arcToPoint(
        Offset(d - epaule, r.bottom),
        radius: creux,
        clockwise: false,
      )
      ..lineTo(g + epaule, r.bottom)
      ..arcToPoint(Offset(g, y + arche), radius: creux, clockwise: false)
      ..arcToPoint(Offset(g, y - arche), radius: rond)
      ..arcToPoint(Offset(g + epaule, r.top), radius: creux, clockwise: false)
      ..close();
  }

  @override
  bool shouldRepaint(_PeintreEntete ancien) =>
      ancien.couleur != couleur ||
      ancien.fond != fond ||
      ancien.unite != unite ||
      ancien.medaillon != medaillon;
}
