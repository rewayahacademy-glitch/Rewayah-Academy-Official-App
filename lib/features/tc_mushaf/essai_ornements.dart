// ESSAI (24/12/2026), jamais livre : trois dessins du cartouche de sourate et
// du numero de verset, pour des images montrees au directeur.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/marque/ornement_traces.g.dart';
import '../../core/marque/peinture_ornement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/rosace_verset.dart';

/// 0 : le dessin en ligne ; 1, 2, 3 : les propositions.
int essaiOrnement = 0;

Paint _trait(Color c, double e) => Paint()
  ..color = c
  ..isAntiAlias = true
  ..style = PaintingStyle.stroke
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round
  ..strokeWidth = e;

Paint _plein(Color c) => Paint()
  ..color = c
  ..isAntiAlias = true;

/// Un panneau dont chaque bout est une arche couchee entre deux epaules.
Path _panneau(Rect r, double arche, double epaule) {
  final double cy = r.center.dy;
  final double g = r.left + arche;
  final double d = r.right - arche;
  final Radius a = Radius.circular(arche);
  return Path()
    ..moveTo(g + epaule, r.top)
    ..lineTo(d - epaule, r.top)
    ..arcToPoint(
      Offset(d, cy - arche),
      radius: Radius.circular(r.height / 2 - arche),
      clockwise: false,
    )
    ..arcToPoint(Offset(d, cy + arche), radius: a)
    ..arcToPoint(
      Offset(d - epaule, r.bottom),
      radius: Radius.circular(r.height / 2 - arche),
      clockwise: false,
    )
    ..lineTo(g + epaule, r.bottom)
    ..arcToPoint(
      Offset(g, cy + arche),
      radius: Radius.circular(r.height / 2 - arche),
      clockwise: false,
    )
    ..arcToPoint(Offset(g, cy - arche), radius: a)
    ..arcToPoint(
      Offset(g + epaule, r.top),
      radius: Radius.circular(r.height / 2 - arche),
      clockwise: false,
    )
    ..close();
}

/// Une arche debout, fermee en bas.
Path _arche(Rect r) {
  final double k = r.width / 2;
  return Path()
    ..moveTo(r.left, r.bottom)
    ..lineTo(r.left, r.top + k)
    ..arcToPoint(Offset(r.right, r.top + k), radius: Radius.circular(k))
    ..lineTo(r.right, r.bottom)
    ..close();
}

class PeintreCartoucheEssai extends CustomPainter {
  PeintreCartoucheEssai({
    required this.couleur,
    required this.fond,
    required this.largeurNom,
  });
  final Color couleur;
  final Color fond;
  final double largeurNom;

  @override
  void paint(Canvas canvas, Size size) {
    final double h = size.height;
    final double m = h * 0.06;
    final double gros = math.max(1, h * 0.032);
    final double fin = math.max(0.6, h * 0.016);
    final Rect r = Rect.fromLTRB(m, m, size.width - m, h - m);
    switch (essaiOrnement) {
      case 1:
        // Une longue porte : les deux coins du haut sont l'arche, et chaque bout
        // garde sa niche.
        final double w = h * 0.62;
        final double k = w / 2;
        final Path tour = Path()
          ..moveTo(r.left, r.bottom)
          ..lineTo(r.left, r.top + k)
          ..arcToPoint(Offset(r.left + k, r.top), radius: Radius.circular(k))
          ..lineTo(r.right - k, r.top)
          ..arcToPoint(Offset(r.right, r.top + k), radius: Radius.circular(k))
          ..lineTo(r.right, r.bottom)
          ..close();
        canvas
          ..drawPath(tour, _plein(fond))
          ..drawPath(tour, _trait(couleur, gros));
        for (final double x in <double>[r.left + k, r.right - k]) {
          final double sens = x < size.width / 2 ? 1 : -1;
          canvas.drawPath(
            Path()
              ..moveTo(x, r.top)
              ..arcToPoint(
                Offset(x + sens * k, r.top + k),
                radius: Radius.circular(k),
                clockwise: sens > 0,
              )
              ..lineTo(x + sens * k, r.bottom),
            _trait(couleur, gros),
          );
          peindreOrnement(
            canvas,
            ornementPlein,
            Offset(x, r.center.dy + h * 0.06),
            h * 0.5,
            _plein(couleur),
          );
        }
      case 2:
        // Deux filets qui se suivent ; chaque bout est une arche couchee.
        final Path tour = _panneau(r, h * 0.26, r.height / 2 - h * 0.26);
        final double e = h * 0.085;
        final Path dedans = _panneau(
          r.deflate(e),
          h * 0.26 - e * 0.55,
          r.height / 2 - h * 0.26 - e * 0.45,
        );
        canvas
          ..drawPath(tour, _plein(fond))
          ..drawPath(tour, _trait(couleur, gros))
          ..drawPath(dedans, _trait(couleur, fin));
      case 3:
        // Le nom dans un medaillon, au centre ; un filet le relie a une petite
        // arche a chaque bord.
        final double demi = math.min(
          r.width / 2 - h * 1.2,
          largeurNom / 2 + h * 0.55,
        );
        final Rect centre = Rect.fromLTRB(
          r.center.dx - demi,
          r.top,
          r.center.dx + demi,
          r.bottom,
        );
        final Path tour = _panneau(centre, h * 0.2, r.height / 2 - h * 0.2);
        canvas
          ..drawPath(tour, _plein(fond))
          ..drawPath(tour, _trait(couleur, gros));
        for (final double sens in <double>[-1, 1]) {
          final double bord = sens < 0 ? r.left : r.right;
          final double x = bord - sens * h * 0.24;
          final double debut = centre.center.dx + sens * demi;
          peindreOrnement(
            canvas,
            ornementPlein,
            Offset(x, r.center.dy),
            h * 0.62,
            _plein(couleur),
          );
          for (final double dy in <double>[-h * 0.045, h * 0.045]) {
            canvas.drawLine(
              Offset(debut + sens * h * 0.16, r.center.dy + dy),
              Offset(x - sens * h * 0.34, r.center.dy + dy),
              _trait(couleur, fin),
            );
          }
        }
    }
  }

  @override
  bool shouldRepaint(PeintreCartoucheEssai a) => true;
}

/// La marque de fin de verset, dans la largeur de la rosace actuelle.
class MarqueVersetEssai extends StatelessWidget {
  const MarqueVersetEssai({
    required this.numero,
    required this.cote,
    required this.encre,
    super.key,
  });
  final int numero;
  final double cote;
  final Color encre;

  @override
  Widget build(BuildContext context) {
    final int chiffres = '$numero'.length;
    final double corps =
        cote *
        switch ((essaiOrnement, chiffres)) {
          (_, 1) => 0.74,
          (_, 2) => 0.64,
          _ => 0.56,
        };
    return SizedBox(
      width: cote,
      height: cote * 1.3,
      child: CustomPaint(
        painter: _PeintreMarque(encre),
        child: Padding(
          padding: EdgeInsets.only(top: essaiOrnement == 1 ? cote * 0.12 : 0),
          child: Center(
            child: OverflowBox(
              maxWidth: cote * 2,
              maxHeight: cote * 2,
              child: Text(
                RosaceVerset.enChiffresArabes(numero),
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: AppPalette.of(context).inkStrong.applyTo(
                  AppTypography.graisse(
                    AppTypography.document(taille: corps, interligne: 1.1),
                    FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PeintreMarque extends CustomPainter {
  _PeintreMarque(this.encre);
  final Color encre;

  @override
  void paint(Canvas canvas, Size size) {
    final double c = size.width;
    final double gros = math.max(1, c * 0.055);
    final Offset o = size.center(Offset.zero);
    switch (essaiOrnement) {
      case 1:
        // La petite arche fermee, un peu plus haute que large.
        canvas.drawPath(
          _arche(Rect.fromCenter(center: o, width: c - gros, height: c * 1.18)),
          _trait(encre, gros),
        );
      case 2:
        // Une rosace a huit lobes, chacun une petite arche, et un filet fin.
        const int n = 8;
        final double rayon = c * 0.435;
        final Path p = Path();
        for (int i = 0; i <= n; i++) {
          final double a = -math.pi / 2 + math.pi / n + i * 2 * math.pi / n;
          final Offset q = o + Offset(math.cos(a), math.sin(a)) * rayon;
          if (i == 0) {
            p.moveTo(q.dx, q.dy);
          } else {
            p.arcToPoint(q, radius: Radius.circular(rayon * 0.46));
          }
        }
        canvas.drawPath(p..close(), _trait(encre, gros));
      case 3:
        // Un medaillon rond, une petite arche en haut et en bas.
        final double r = c * 0.47;
        canvas.drawCircle(o, r, _trait(encre, gros));
        for (final double s in <double>[-1, 1]) {
          canvas.drawPath(
            Path()
              ..addArc(
                Rect.fromCircle(center: o + Offset(0, s * r), radius: c * 0.13),
                s < 0 ? math.pi : 0,
                math.pi,
              )
              ..close(),
            _plein(encre),
          );
        }
    }
  }

  @override
  bool shouldRepaint(_PeintreMarque a) => true;
}
