import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/livres_classe/livre_lu.dart';
import '../../core/theme/app_typography.dart';

/// Peint une page d'un livre de classe, telle qu'elle a ete controlee : les
/// memes textes, aux memes places ([LivreLu]). Rien n'est mis en page ici.
///
/// Les textes composes sont gardes dans [textes] le temps que la page est a
/// l'ecran : tourner ou agrandir ne les recompose pas.
class PeintrePageLivre extends CustomPainter {
  /// Cree le peintre de [page].
  PeintrePageLivre({
    required this.livre,
    required this.page,
    required this.textes,
    this.sombre = false,
    this.polices = 0,
  });

  /// Combien de polices sont arrivees depuis que la page est a l'ecran : une de
  /// plus, elle se repeint.
  final int polices;

  /// Vrai sur un ecran sombre ([LivreLu.sombres]).
  final bool sombre;

  /// Le livre : ses couleurs, ses styles, ses dessins partages.
  final LivreLu livre;

  /// La page.
  final PageLue page;

  /// Les textes deja composes.
  final TextesPageLivre textes;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / livre.largeur, size.height / livre.hauteur);
    _suite(canvas, page.ordres);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PeintrePageLivre ancien) =>
      !identical(ancien.page, page) ||
      !identical(ancien.livre, livre) ||
      ancien.sombre != sombre ||
      ancien.polices != polices;

  late final List<Color> _couleurs = livre.couleursDe(sombre: sombre);

  void _suite(Canvas canvas, List<OrdreDessin> ordres) {
    for (final OrdreDessin o in ordres) {
      switch (o) {
        case OrdreForme():
          canvas
            ..save()
            ..translate(o.place.dx, o.place.dy)
            ..scale(o.echelle);
          _suite(canvas, livre.formes[o.forme]);
          canvas.restore();
        case OrdreTexte():
          textes.peindre(canvas, livre, o, _couleurs);
        case OrdreRect():
          _peindre(o.peinture, (Paint p) => canvas.drawRRect(o.rect, p));
        case OrdreRond():
          _peindre(
            o.peinture,
            (Paint p) => canvas.drawCircle(o.centre, o.rayon, p),
          );
        case OrdreTrace():
          _trace(canvas, o);
        case OrdreGroupe():
          _groupe(canvas, o);
        case OrdreEau():
          _eau(canvas, o);
      }
    }
  }

  void _peindre(PeintureOrdre p, void Function(Paint pinceau) dessiner) {
    if (p.fond >= 0) dessiner(_pinceauFond(p));
    if (p.trait >= 0) dessiner(_pinceauTrait(p));
  }

  Paint _pinceauFond(PeintureOrdre p) => Paint()
    ..color = _couleurs[p.fond]
    ..shader = livre.degrades[p.fond]?.pinceau;

  Paint _pinceauTrait(PeintureOrdre p) => Paint()
    ..style = PaintingStyle.stroke
    ..color = _couleurs[p.trait]
    ..strokeWidth = p.epaisseur
    ..strokeCap = p.bout
    ..strokeJoin = p.joint;

  void _trace(Canvas canvas, OrdreTrace o) {
    final PeintureOrdre p = o.peinture;
    final Path trace = livre.trace(o.trace);
    if (p.fond >= 0) {
      trace.fillType = o.pair ? PathFillType.evenOdd : PathFillType.nonZero;
      canvas.drawPath(trace, _pinceauFond(p));
    }
    if (p.trait >= 0) {
      canvas.drawPath(
        p.tirets.isEmpty ? trace : _entirets(trace, p.tirets, p.decalage),
        _pinceauTrait(p),
      );
    }
  }

  /// Le trace, coupe en tirets.
  static Path _entirets(Path trace, List<double> tirets, double decalage) {
    final Path coupe = Path();
    final double tour = tirets.fold<double>(0, (double a, double b) => a + b);
    if (tour <= 0) return trace;
    for (final ui.PathMetric m in trace.computeMetrics()) {
      double ici = -(decalage % tour);
      int i = 0;
      while (ici < m.length) {
        final double fin = ici + tirets[i % tirets.length];
        if (i.isEven && fin > 0) {
          coupe.addPath(m.extractPath(ici < 0 ? 0 : ici, fin), Offset.zero);
        }
        ici = fin;
        i++;
      }
    }
    return coupe;
  }

  void _groupe(Canvas canvas, OrdreGroupe o) {
    canvas.save();
    if (o.matrice != null) canvas.transform(o.matrice!);
    if (o.decoupe != null) {
      final Path decoupe = livre.trace(o.decoupe!)
        ..fillType = o.decoupePaire
            ? PathFillType.evenOdd
            : PathFillType.nonZero;
      canvas.clipPath(decoupe);
    }
    final double? opacite = o.opacite;
    if (opacite != null) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacite));
      _suite(canvas, o.suite);
      canvas.restore();
    } else {
      _suite(canvas, o.suite);
    }
    canvas.restore();
  }

  /// L'eau : les flots, seulement sur la peau ; puis un bord bleu, large de
  /// [OrdreEau.bord], au dedans de ce qui est mouille.
  void _eau(Canvas canvas, OrdreEau o) {
    canvas.saveLayer(null, Paint());
    _suite(canvas, o.flots);
    canvas.saveLayer(null, Paint()..blendMode = BlendMode.dstIn);
    _mouille(canvas, o);
    canvas
      ..restore()
      ..restore();

    canvas.saveLayer(
      null,
      Paint()
        ..colorFilter = ColorFilter.mode(_couleurs[o.couleur], BlendMode.srcIn),
    );
    _mouille(canvas, o);
    canvas.saveLayer(
      null,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..imageFilter = ui.ImageFilter.erode(radiusX: o.bord, radiusY: o.bord),
    );
    _mouille(canvas, o);
    canvas
      ..restore()
      ..restore();
  }

  /// La peau, sans ce qui la couvre.
  void _mouille(Canvas canvas, OrdreEau o) {
    canvas.saveLayer(null, Paint());
    _suite(canvas, o.peau);
    canvas.saveLayer(null, Paint()..blendMode = BlendMode.dstOut);
    _suite(canvas, o.sec);
    canvas
      ..restore()
      ..restore();
  }
}

/// Les textes composes d'une page, liberes avec elle.
class TextesPageLivre {
  final Map<(String, int), TextPainter> _composes =
      <(String, int), TextPainter>{};

  /// La famille de l'application pour une police de la page.
  static String famille(String police) => switch (police) {
    'UthmanicHafs' => AppFontFamily.arabeMushaf,
    'Taha' => AppFontFamily.arabeDocument,
    'DM Sans' => AppFontFamily.titre,
    'Plus Jakarta Sans' => AppFontFamily.corps,
    'Noto Sans Arabic' => AppFontFamily.arabeInterface,
    _ => throw FormatException('police inconnue : $police'),
  };

  /// Peint [o], son milieu sur son ancre.
  void peindre(
    Canvas canvas,
    LivreLu livre,
    OrdreTexte o,
    List<Color> couleurs,
  ) {
    final String dessine = o.dessine;
    final TextPainter t = _composes[(dessine, o.style)] ??= _composer(
      livre,
      dessine,
      livre.styles[o.style],
      couleurs,
    );
    t.paint(
      canvas,
      o.ancre -
          Offset(
            t.width / 2,
            t.computeDistanceToActualBaseline(TextBaseline.alphabetic),
          ),
    );
  }

  TextPainter _composer(
    LivreLu livre,
    String texte,
    StyleTexteLivre s,
    List<Color> couleurs,
  ) {
    final String police = famille(livre.polices[s.police]);
    final bool arabe =
        police == AppFontFamily.arabeMushaf ||
        police == AppFontFamily.arabeDocument ||
        police == AppFontFamily.arabeInterface;
    return TextPainter(
      text: TextSpan(
        text: texte,
        style: AppTypography.livreClasse(
          famille: police,
          taille: s.taille,
          graisse: s.graisse,
          couleur: couleurs[s.couleur],
        ),
      ),
      textDirection: arabe ? TextDirection.rtl : TextDirection.ltr,
      // La page est un dessin : elle s'agrandit d'un bloc, jamais mot a mot.
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
  }

  /// Libere les textes.
  void liberer() {
    for (final TextPainter t in _composes.values) {
      t.dispose();
    }
    _composes.clear();
  }
}
