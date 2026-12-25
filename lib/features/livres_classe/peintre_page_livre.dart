import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/livres_classe/lignes_page.dart';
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
    this.sans = const <OrdreDessin>{},
  });

  /// Vrai sur un ecran sombre ([LivreLu.sombres]).
  final bool sombre;

  /// Ce qui ne se peint pas ici : les mots que [PeintrePassages] cache.
  final Set<OrdreDessin> sans;

  /// Le livre : ses couleurs, ses styles, ses dessins partages.
  final LivreLu livre;

  /// La page.
  final PageLue page;

  /// Les textes deja composes.
  final TextesPageLivre textes;

  @override
  void paint(Canvas canvas, Size size) {
    _aLaPage(canvas, size);
    _suite(
      canvas,
      sans.isEmpty
          ? page.ordres
          : page.ordres.where((OrdreDessin o) => !sans.contains(o)),
    );
    canvas.restore();
  }

  /// Compte dans les unites de la page, jusqu'au `restore`.
  void _aLaPage(Canvas canvas, Size size) => canvas
    ..save()
    ..clipRect(Offset.zero & size)
    ..scale(size.width / livre.largeur, size.height / livre.hauteur);

  @override
  bool shouldRepaint(PeintrePageLivre ancien) =>
      !identical(ancien.page, page) ||
      !identical(ancien.livre, livre) ||
      !identical(ancien.sans, sans) ||
      ancien.sombre != sombre;

  late final List<Color> _couleurs = livre.couleursDe(sombre: sombre);

  /// La couleur du papier : le premier ordre est le fond de la page.
  Color get papier => _couleurs[(page.ordres.first as OrdreRect).peinture.fond];

  void _suite(Canvas canvas, Iterable<OrdreDessin> ordres) {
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
    if (p.fond >= 0) dessiner(Paint()..color = _couleurs[p.fond]);
    if (p.trait >= 0) dessiner(_pinceauTrait(p));
  }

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
      canvas.drawPath(trace, Paint()..color = _couleurs[p.fond]);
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

/// Peint ce qui se recite dans une page, chaque passage plus ou moins visible.
/// D'un mot cache, il reste un trait a sa place : on voit combien il y en a, pas
/// lesquels.
class PeintrePassages extends CustomPainter {
  /// Cree le peintre ; [visible] dit, de 0 a 1, ou en est chaque passage.
  PeintrePassages({
    required this.peintre,
    required this.passages,
    required this.visible,
    required this.trait,
    required Listenable anime,
  }) : super(repaint: anime);

  /// Le peintre de la page : ses textes, ses couleurs.
  final PeintrePageLivre peintre;

  /// Les passages de la page.
  final List<PassageLu> passages;

  /// De 0, cache, a 1, montre.
  final double Function(int rang) visible;

  /// La couleur d'un trait.
  final Color trait;

  /// Le trait, en parts de la taille du mot : sous sa ligne d'ecriture.
  static const double _sousLeMot = 0.08;
  static const double _epaisseur = 0.05;

  @override
  void paint(Canvas canvas, Size size) {
    peintre._aLaPage(canvas, size);
    for (final (int i, PassageLu p) in passages.indexed) {
      final double v = visible(i);
      if (v < 1) _traits(canvas, p, 1 - v);
      if (v > 0) {
        if (v < 1) {
          canvas.saveLayer(null, Paint()..color = trait.withValues(alpha: v));
        }
        peintre._suite(canvas, p.ordres);
        if (v < 1) canvas.restore();
      }
    }
    canvas.restore();
  }

  void _traits(Canvas canvas, PassageLu p, double force) {
    for (final OrdreTexte mot in <OrdreTexte>[...p.mots, ...p.lecture]) {
      final double taille = peintre.livre.styles[mot.style].taille;
      final double large = peintre.textes.largeur(
        peintre.livre,
        mot,
        peintre._couleurs,
      );
      final Offset milieu = mot.ancre + Offset(0, taille * _sousLeMot);
      final Offset demi = Offset((large - taille * _epaisseur) / 2, 0);
      canvas.drawLine(
        milieu - demi,
        milieu + demi,
        Paint()
          ..color = trait.withValues(alpha: trait.a * force)
          ..strokeWidth = taille * _epaisseur
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(PeintrePassages ancien) =>
      !identical(ancien.passages, passages) ||
      ancien.trait != trait ||
      ancien.peintre.shouldRepaint(peintre);
}

/// Le voile d'une ligne a la fois : la page s'efface un peu, sauf la ligne
/// claire.
class PeintreVoile extends CustomPainter {
  /// Cree le peintre.
  PeintreVoile({
    required this.voile,
    required this.largeur,
    required this.papier,
    required Listenable anime,
  }) : super(repaint: anime);

  /// Ou en est le voile, de 0 a 1 : hors de la ligne claire, et sur elle.
  final ({double dehors, double dedans, RRect? claire}) Function() voile;

  /// La largeur de la page, dans ses unites.
  final double largeur;

  /// La couleur du papier.
  final Color papier;

  /// Assez pour ne plus attirer l'oeil ; on devine encore la page.
  static const double force = 0.76;

  @override
  void paint(Canvas canvas, Size size) {
    final (:double dehors, :double dedans, :RRect? claire) = voile();
    if (dehors == 0 && dedans == 0) return;
    final double k = size.width / largeur;
    final RRect page = RRect.fromRectAndRadius(
      Offset.zero & (size / k),
      Radius.zero,
    );
    canvas
      ..save()
      ..scale(k);
    if (claire == null) {
      canvas.drawRRect(page, _encre(dehors));
    } else {
      canvas
        ..drawDRRect(page, claire, _encre(dehors))
        ..drawRRect(claire, _encre(dedans));
    }
    canvas.restore();
  }

  Paint _encre(double part) =>
      Paint()..color = papier.withValues(alpha: force * part);

  @override
  bool shouldRepaint(PeintreVoile ancien) =>
      ancien.papier != papier || ancien.largeur != largeur;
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
    _ => throw FormatException('police inconnue : $police'),
  };

  /// Peint [o], son milieu sur son ancre.
  void peindre(
    Canvas canvas,
    LivreLu livre,
    OrdreTexte o,
    List<Color> couleurs,
  ) {
    final TextPainter t = _compose(livre, o, couleurs);
    t.paint(
      canvas,
      o.ancre -
          Offset(
            t.width / 2,
            t.computeDistanceToActualBaseline(TextBaseline.alphabetic),
          ),
    );
  }

  /// La largeur de [o], dans les unites de la page.
  double largeur(LivreLu livre, OrdreTexte o, List<Color> couleurs) =>
      _compose(livre, o, couleurs).width;

  TextPainter _compose(LivreLu livre, OrdreTexte o, List<Color> couleurs) {
    final String dessine = o.dessine;
    return _composes[(dessine, o.style)] ??= _composer(
      livre,
      dessine,
      livre.styles[o.style],
      couleurs,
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
        police == AppFontFamily.arabeDocument;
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
