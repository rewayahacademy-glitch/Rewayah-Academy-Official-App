import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/i18n/isolat_bidi.dart';
import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/partie_points.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_typography.dart';
import 'moteur_points.dart';
import 'peintre_page_livre.dart';
import 'plan_points.dart';

/// La scene du jeu « Les points » : la mer (ou les arches), les lettres, leurs
/// points, et le doigt qui les porte.
class ScenePoints extends StatefulWidget {
  /// Cree la scene.
  const ScenePoints({
    required this.moteur,
    required this.palette,
    required this.dessins,
    required this.nom,
    required this.actif,
    required this.onDepose,
    super.key,
    this.onToucher,
    this.mentions = const <int, String>{},
    this.polices = 0,
  });

  /// Change quand une police arrive : les noms se recomposent.
  final int polices;

  /// Ce qui bouge.
  final MoteurPoints moteur;

  /// Ce qui s'ecrit sous le nom d'une lettre, a la fin : « A renforcer ».
  final Map<int, String> mentions;

  /// Les couleurs.
  final AppPaletteJeu palette;

  /// La main qui montre.
  final LivreLu dessins;

  /// Le nom d'une lettre, dans la langue de la personne.
  final String Function(String lettre) nom;

  /// Vrai quand c'est a l'enfant de jouer ; sinon un toucher passe la phrase
  /// ([onToucher]).
  final bool actif;

  /// Un point lache : sur une lettre, ou `null` a cote.
  final void Function(int point, PosePoint? ou) onDepose;

  /// Un toucher pendant l'histoire.
  final VoidCallback? onToucher;

  @override
  State<ScenePoints> createState() => _ScenePointsEtat();
}

class _ScenePointsEtat extends State<ScenePoints>
    with SingleTickerProviderStateMixin {
  late final Ticker _horloge = createTicker(_avancer);
  Duration _avant = Duration.zero;
  final EcrituresPoints _ecritures = EcrituresPoints();

  int? _doigt;
  Offset _depart = Offset.zero;
  bool _glisse = false;
  bool _souris = false;
  bool _pris = false;

  MoteurPoints get _m => widget.moteur;

  @override
  void initState() {
    super.initState();
    _m.addListener(_reveiller);
    _reveiller();
  }

  @override
  void didUpdateWidget(ScenePoints ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.polices != widget.polices) _ecritures.vider();
    if (!identical(ancien.moteur, widget.moteur)) {
      ancien.moteur.removeListener(_reveiller);
      _m.addListener(_reveiller);
      _reveiller();
    }
  }

  @override
  void dispose() {
    _m.removeListener(_reveiller);
    _horloge.dispose();
    _ecritures.liberer();
    super.dispose();
  }

  void _reveiller() {
    if (_horloge.isActive || _m.repos) return;
    _avant = Duration.zero;
    _horloge.start();
  }

  void _avancer(Duration t) {
    final double dt = (t - _avant).inMicroseconds / 1e6;
    _avant = t;
    if (dt <= 0) return;
    _m.avancer(dt);
    if (_m.repos) _horloge.stop();
  }

  /// La souris dit ce qu'elle peut faire : prendre un point, toucher une
  /// lettre, passer la phrase.
  MouseCursor _curseur = MouseCursor.defer;

  void _survoler(PointerHoverEvent e) => _pointer(
    !widget.actif
        ? MouseCursor.defer
        : _m.pointSous(e.localPosition) != null
        ? SystemMouseCursors.grab
        : _m.zoneSous(e.localPosition) != null
        ? SystemMouseCursors.click
        : MouseCursor.defer,
  );

  void _pointer(MouseCursor c) {
    if (c != _curseur) setState(() => _curseur = c);
  }

  void _bas(PointerDownEvent e) {
    if (_doigt != null) return;
    if (!widget.actif) {
      widget.onToucher?.call();
      return;
    }
    _souris = e.kind == PointerDeviceKind.mouse;
    _depart = e.localPosition;
    _glisse = false;
    _doigt = e.pointer;
    final int? point = _m.pointSous(e.localPosition);
    if (point != null) {
      _pris = true;
      _m.prendre(point);
      if (_souris) _pointer(SystemMouseCursors.grabbing);
      return;
    }
    // Sans glisser : toucher au-dessus ou au-dessous d'une lettre y pose le
    // premier point libre.
    _pris = false;
  }

  void _bouge(PointerMoveEvent e) {
    if (e.pointer != _doigt || !_pris) return;
    if (!_glisse && (e.localPosition - _depart).distance > 8) _glisse = true;
    if (_glisse) _m.suivre(e.localPosition, souris: _souris);
  }

  void _haut(PointerUpEvent e) {
    if (e.pointer != _doigt) return;
    _doigt = null;
    if (!_pris) {
      final int? libre = _m.partie.libre;
      final PosePoint? ou = _m.zoneSous(e.localPosition);
      if (libre != null && ou != null) widget.onDepose(libre, ou);
      return;
    }
    _pris = false;
    final int point = _m.tenu!;
    final PosePoint? ou = _glisse
        ? _m.lacher(e.localPosition, souris: _souris)
        // Un simple toucher : un point pose revient ; un point libre reste.
        : null;
    _m.liberer();
    if (_souris) _pointer(MouseCursor.defer);
    widget.onDepose(point, ou);
  }

  void _annule(PointerCancelEvent e) {
    if (e.pointer != _doigt) return;
    _doigt = null;
    if (!_pris) return;
    _pris = false;
    final int point = _m.tenu!;
    _m
      ..lacher(e.localPosition, souris: _souris)
      ..liberer();
    widget.onDepose(point, null);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: _curseur,
    onHover: _survoler,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _bas,
      onPointerMove: _bouge,
      onPointerUp: _haut,
      onPointerCancel: _annule,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _PeintreScene(
            moteur: _m,
            palette: widget.palette,
            dessins: widget.dessins,
            ecritures: _ecritures,
            nom: widget.nom,
            mentions: widget.mentions,
            polices: widget.polices,
          ),
        ),
      ),
    ),
  );
}

/// Les lettres et leurs noms, composes une fois.
class EcrituresPoints {
  final Map<(String, Color), TextPainter> _lettres =
      <(String, Color), TextPainter>{};
  final Map<(String, Color), TextPainter> _noms =
      <(String, Color), TextPainter>{};
  final TextesPageLivre textes = TextesPageLivre();

  /// La taille a laquelle les lettres sont composees ; la scene les agrandit.
  static const double corps = 200;

  /// Une lettre, dans la police du Coran, jamais redessinee.
  TextPainter lettre(String signe, Color couleur) =>
      _lettres[(signe, couleur)] ??= TextPainter(
        text: TextSpan(
          text: signe,
          style: AppTypography.livreClasse(
            famille: AppFontFamily.arabeMushaf,
            taille: corps,
            graisse: 400,
            couleur: couleur,
          ),
        ),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();

  /// Le nom d'une lettre.
  TextPainter nom(String texte, Color couleur) =>
      _noms[(texte, couleur)] ??= TextPainter(
        text: TextSpan(
          text: texte,
          style: AppTypography.nomDeLettre(taille: 100, couleur: couleur),
        ),
        textDirection: sensDuTexte(texte) ?? TextDirection.ltr,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();

  /// Du haut au bas d'une lettre avec ses points, en cadratins depuis sa
  /// ligne.
  static (double, double) etendue(String signe) {
    final FormeLettre f = formesDesLettres[signe]!;
    double haut = f.corps.$2, bas = f.corps.$4;
    for (int i = 0; i < f.nombre; i++) {
      final double y = f.place(f.zone, f.nombre, i).$2;
      haut = math.min(haut, y - FormeLettre.rayon);
      bas = math.max(bas, y + FormeLettre.rayon);
    }
    return (haut, bas);
  }

  /// Oublie les textes : une police vient d'arriver, ils se recomposent.
  void vider() {
    for (final TextPainter t in <TextPainter>[
      ..._lettres.values,
      ..._noms.values,
    ]) {
      t.dispose();
    }
    _lettres.clear();
    _noms.clear();
  }

  /// Libere les textes.
  void liberer() {
    vider();
    textes.liberer();
  }

  /// Peint la lettre [signe], son milieu et sa ligne a l'origine : le dessin de
  /// la police sans ses points ; et les notres, ronds, si [points].
  void peindreLettre(
    Canvas canvas,
    String signe,
    double em,
    Color couleur, {
    required bool points,
  }) {
    final FormeLettre f = formesDesLettres[signe]!;
    final TextPainter t = lettre(signe, couleur);
    canvas.save();
    // Un cache un peu plus large que le point : a ras, il en restait un filet.
    for (final (double g, double h, double d, double b) in f.trous) {
      canvas.clipRect(
        Rect.fromLTRB(g * em, h * em, d * em, b * em).inflate(0.012 * em),
        clipOp: ui.ClipOp.difference,
      );
    }
    canvas.scale(em / corps);
    t.paint(
      canvas,
      Offset(
        -t.width / 2,
        -t.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
    canvas.restore();
    if (!points) return;
    for (int i = 0; i < f.nombre; i++) {
      final (double x, double y) = f.place(f.zone, f.nombre, i);
      canvas.drawCircle(
        Offset(x, y) * em,
        FormeLettre.rayon * em,
        Paint()..color = couleur,
      );
    }
  }
}

class _PeintreScene extends CustomPainter {
  _PeintreScene({
    required this.moteur,
    required this.palette,
    required this.dessins,
    required this.ecritures,
    required this.nom,
    required this.mentions,
    required this.polices,
  }) : super(repaint: moteur);

  final int polices;

  final MoteurPoints moteur;
  final AppPaletteJeu palette;
  final LivreLu dessins;
  final EcrituresPoints ecritures;
  final String Function(String lettre) nom;
  final Map<int, String> mentions;

  @override
  bool shouldRepaint(_PeintreScene ancien) =>
      !identical(ancien.moteur, moteur) ||
      ancien.palette != palette ||
      ancien.polices != polices ||
      !mapEquals(ancien.mentions, mentions);

  @override
  void paint(Canvas canvas, Size size) {
    final MoteurPoints m = moteur;
    if (m.souffle case final double s) _souffle(canvas, size, s);
    if (m.vise case (lettre: final int l, zone: final ZonePoints z)) {
      _zones(canvas, l, z);
    }
    for (final LettrePoints l in m.lettres) {
      _lettre(canvas, size, l);
    }
    for (final PointPoints p in m.points) {
      if (p.rang != m.tenu) _point(canvas, p);
    }
    // Celui qu'on tient passe devant tout, avec son ombre dessous.
    if (m.tenu case final int t) {
      final PointPoints p = m.points[t];
      final double r = math.max(0, p.taille.valeur);
      canvas.drawCircle(
        p.place + Offset(0, r * 0.42),
        r,
        Paint()..color = palette.sol.background.withValues(alpha: 0.55),
      );
      _point(canvas, p);
    }
    final Paint eau = Paint()..color = palette.accent.background;
    for (final GouttePoints g in m.gouttes) {
      canvas.drawCircle(
        g.place,
        g.rayon * (1 - g.age / g.duree).clamp(0, 1),
        eau,
      );
    }
    if (m.geste case final GesteMontre g) _main(canvas, g);
  }

  void _lettre(Canvas canvas, Size size, LettrePoints l) {
    final double o = l.opacite.valeur.clamp(0, 1).toDouble();
    if (o < 0.01) return;
    final MoteurPoints m = moteur;
    final String signe = m.partie.lettres[l.rang];
    final double em = l.taille.valeur;
    canvas.save();
    if (o < 0.995) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, o));
    }
    canvas
      ..save()
      ..translate(l.place.dx, l.place.dy)
      ..rotate(l.radians);
    ecritures.peindreLettre(canvas, signe, em, palette.lettre, points: false);
    canvas.restore();
    if (m.nommees.contains(l.rang)) _nom(canvas, size, l, nom(signe));
    if (o < 0.995) canvas.restore();
    canvas.restore();
  }

  /// Le nom, sous la lettre, ou a cote d'elle quand elle est seule devant
  /// ([PlanPoints.nom]). Il tient toujours : il se resserre plutot que de
  /// sortir de l'ecran.
  void _nom(Canvas canvas, Size size, LettrePoints l, String texte) {
    final bool seule = moteur.arrangement == ArrangementPoints.seule;
    if (seule && l.rang != moteur.devant) return;
    final TextPainter t = ecritures.nom(texte, palette.accent.background);
    final PlaceNom p = moteur.plan.nom(
      moteur.partie.formes[l.rang],
      l.place,
      l.taille.valeur,
      seule: seule,
    );
    // Un mot s'ecrit sous l'un d'eux : s'il n'a pas sa place, tous la lui font.
    final double hauteur =
        p.hauteur -
        (mentions.isNotEmpty && moteur.plan.nomsSerres
            ? EtenduePoints.hauteurMention * l.taille.valeur
            : 0);
    final double k = math.min(hauteur / t.height, p.permis / t.width);
    _ecrire(
      canvas,
      t,
      p.ancre -
          (p.centre ? Offset(t.width * k / 2, 0) : Offset(0, t.height * k / 2)),
      k,
    );
    final String? mention = mentions[l.rang];
    if (mention == null) return;
    final TextPainter m = ecritures.nom(mention, palette.lettre);
    final double km = math.min(
      EtenduePoints.hauteurMention * l.taille.valeur / m.height,
      p.permis / m.width,
    );
    _ecrire(canvas, m, p.ancre + Offset(-m.width * km / 2, hauteur), km);
  }

  /// Un mot, son coin en [ou], a l'echelle [k].
  static void _ecrire(Canvas canvas, TextPainter t, Offset ou, double k) {
    canvas
      ..save()
      ..translate(ou.dx, ou.dy)
      ..scale(k);
    t.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _point(Canvas canvas, PointPoints p) {
    final double o = p.opacite.valeur.clamp(0, 1).toDouble();
    if (o < 0.01) return;
    final MoteurPoints m = moteur;
    final PosePoint? pose = m.partie.pose(p.rang);
    final bool fini =
        m.entieres || (pose != null && m.partie.finie(pose.lettre));
    final Color c = fini ? palette.lettre : palette.point;
    canvas.drawCircle(
      p.place,
      math.max(0, p.taille.valeur),
      Paint()..color = o < 0.995 ? c.withValues(alpha: o) : c,
    );
  }

  /// Ou le point peut aller : au-dessus, au-dessous ; celle qu'on vise plus
  /// claire.
  void _zones(Canvas canvas, int lettre, ZonePoints visee) {
    final LettrePoints l = moteur.lettres[lettre];
    final FormeLettre f = moteur.partie.formes[lettre];
    final double em = l.taille.valeur;
    for (final ZonePoints z in ZonePoints.values) {
      final (double x, double y) = f.place(z, 1, 0);
      canvas.drawOval(
        Rect.fromCenter(
          center: l.point(x, y),
          width: em * 0.5,
          height: em * (z == ZonePoints.dessus ? 0.34 : 0.26),
        ),
        Paint()
          ..color = palette.lettre.withValues(alpha: z == visee ? 0.3 : 0.1),
      );
    }
  }

  /// Le vent de l'eternuement : six traits qui traversent, de Bilal vers le
  /// large.
  void _souffle(Canvas canvas, Size size, double s) {
    final double u = moteur.plan.em / 330;
    final Paint trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 10 * u;
    for (int i = 0; i < 6; i++) {
      final double t = (s * 1.35 - i * 0.06).clamp(0, 1).toDouble();
      if (t <= 0 || t >= 1) continue;
      final double y =
          moteur.plan.zone.top + (moteur.plan.zone.height * (0.16 + i * 0.13));
      final double tete = size.width * (1.1 - 1.5 * t);
      final double long = size.width * 0.34;
      final Path p = Path()
        ..moveTo(tete, y)
        ..relativeQuadraticBezierTo(long / 4, -34 * u, long / 2, 0)
        ..relativeQuadraticBezierTo(long / 4, 34 * u, long / 2, 0);
      canvas.drawPath(
        p,
        trait
          ..color = palette.lettre.withValues(
            alpha: 0.5 * math.sin(math.pi * t),
          ),
      );
    }
  }

  /// La main, son index sur le bout du geste.
  void _main(Canvas canvas, GesteMontre g) {
    final double u = moteur.plan.main;
    final double o = g.opacite.clamp(0, 1).toDouble();
    if (o < 0.01) return;
    if (g.appui > 0.01) {
      canvas.drawCircle(
        g.bout,
        (22 + 34 * g.appui) * u,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9 * u
          ..color = palette.accent.background.withValues(
            alpha: 0.9 * g.appui * o,
          ),
      );
    }
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, o));
    final double k = u * (1 - 0.14 * g.appui);
    canvas
      ..translate(g.bout.dx, g.bout.dy)
      ..rotate(-g.angle)
      ..scale(k)
      ..translate(-120, -60);
    PeintrePageLivre(
      livre: dessins,
      page: dessins.page('', DessinJeu.main.index + 1),
      textes: ecritures.textes,
    ).paint(canvas, Size(dessins.largeur, dessins.hauteur));
    canvas.restore();
  }
}

/// Le decor : la mer d'un enfant ; les arches d'un adolescent ou d'un adulte.
class DecorPoints extends CustomPainter {
  /// Cree le decor.
  DecorPoints({
    required this.plan,
    required this.palette,
    required this.marges,
    required this.titreADroite,
    this.moteur,
  }) : super(repaint: moteur);

  /// Le plan.
  final PlanPoints plan;

  /// Les couleurs.
  final AppPaletteJeu palette;

  /// Ce que le systeme garde autour de la scene (encoche, barre du bas) : le
  /// decor va jusqu'au bord de l'ecran.
  final EdgeInsets marges;

  /// Vrai en arabe : le titre est a droite, le soleil passe a gauche.
  final bool titreADroite;

  /// L'horloge des vagues et des nuages ; `null` : pas de mer.
  final MoteurPoints? moteur;

  @override
  bool shouldRepaint(DecorPoints ancien) =>
      !identical(ancien.plan, plan) ||
      ancien.palette != palette ||
      ancien.titreADroite != titreADroite ||
      ancien.marges != marges;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect tout = Rect.fromLTRB(
      -marges.left,
      -marges.top,
      size.width + marges.right,
      size.height + marges.bottom,
    );
    canvas
      ..save()
      ..clipRect(tout)
      ..drawRect(tout, Paint()..color = palette.ciel.background);
    if (palette == AppPaletteJeu.mer) {
      _mer(canvas, tout);
    } else {
      _arches(canvas, tout);
    }
    canvas.restore();
  }

  void _mer(Canvas canvas, Rect tout) {
    final List<Color> c = palette.fond;
    final double t = moteur?.temps ?? 0;
    final double u = plan.em / 330;
    final double sol = plan.sol, mer = plan.horizon;
    final double clair = moteur?.nuages ?? 1;
    final bool debout =
        plan.forme == FormePoints.telephone ||
        plan.forme == FormePoints.tabletteDebout;
    canvas.drawCircle(
      plan.soleil(moteur?.soleil ?? 0, titreADroite: titreADroite),
      plan.rayonSoleil,
      // Debout, celles qui attendent sont dans le ciel : il s'efface avec les
      // nuages, le temps d'une lettre seule.
      Paint()..color = c[3].withValues(alpha: debout ? clair : 1),
    );
    final Paint nuage = Paint()..color = c[4].withValues(alpha: clair);
    void nuages(double x, double y, double k, double periode) {
      final double pas = math.sin(t * 2 * math.pi / periode) * 40 * u;
      canvas
        ..save()
        ..translate(tout.left + tout.width * x + pas, y)
        ..scale(k * u)
        ..drawPath(_nuage, nuage)
        ..restore();
    }

    final double haut = plan.barre + 44 * u;
    switch (plan.forme) {
      // Sur deux rangs, les lettres ont tout le ciel.
      case FormePoints.telephone when plan.rangs == 2:
        break;
      case FormePoints.telephone:
      case FormePoints.tabletteDebout:
        nuages(0.05, haut + 40 * u, 1, 46);
        nuages(0.52, haut, 0.7, 60);
      case FormePoints.telephoneCouche:
        nuages(0.015, haut + 40 * u, 0.8, 46);
        nuages(0.86, haut + 20 * u, 0.8, 58);
      // Le milieu est aux lettres et a la consigne : les nuages restent de
      // cote, jamais derriere un point.
      case FormePoints.large:
        nuages(0.03, haut + 40 * u, 0.9, 46);
        nuages(0.86, haut + 60 * u, 0.9, 58);
    }
    void vague(double y, double a, double l, Color couleur, double periode) {
      final double decalage = -(t / periode % 1) * l * u;
      final Path p = Path()..moveTo(tout.left - l * u + decalage, y);
      for (
        double x = tout.left - l * u;
        x < tout.right + 2 * l * u;
        x += l * u
      ) {
        p
          ..relativeQuadraticBezierTo(l * u / 4, -a * u, l * u / 2, 0)
          ..relativeQuadraticBezierTo(l * u / 4, a * u, l * u / 2, 0);
      }
      p
        ..lineTo(tout.right + 2 * l * u, tout.bottom)
        ..lineTo(tout.left - l * u, tout.bottom)
        ..close();
      canvas.drawPath(p, Paint()..color = couleur);
    }

    final double fond = sol - mer;
    vague(mer, 10, 460, c[0], 15);
    vague(mer + fond * 0.24, 13, 560, c[1], 11);
    vague(mer + fond * 0.56, 16, 680, c[2], 8);
    canvas
      ..drawRect(
        Rect.fromLTRB(tout.left, sol, tout.right, tout.bottom),
        Paint()..color = palette.sol.background,
      )
      ..drawRect(
        Rect.fromLTWH(tout.left, sol, tout.width, math.max(4, 12 * u)),
        Paint()..color = c[5],
      );
  }

  void _arches(Canvas canvas, Rect tout) {
    final double sol = plan.sol;
    // Une seule arche derriere les trois lettres : son cintre passe au-dessus
    // de la premiere et de la derniere, il ne les coupe jamais.
    final double haut = plan.forme == FormePoints.telephone
        ? plan.barre + 4
        : plan.barre * 0.4;
    final double loin =
        ((plan.lettres.nombre - plan.rangs) / 2 * plan.lettres.pas +
                plan.lettres.cote) *
            plan.em +
        14;
    final double sous = math.max(
      40,
      plan.ligne - plan.lettres.hautJuste * plan.em - haut - 8,
    );
    final double l =
        2 * math.max(loin + 16, (loin * loin + sous * sous) / (2 * sous));
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            plan.zone.center.dx - l / 2,
            haut,
            plan.zone.center.dx + l / 2,
            sol,
          ),
          topLeft: Radius.circular(l / 2),
          topRight: Radius.circular(l / 2),
        ),
        Paint()..color = palette.fond[0],
      )
      ..drawRect(
        Rect.fromLTRB(tout.left, sol, tout.right, tout.bottom),
        Paint()..color = palette.sol.background,
      );
  }

  static final Path _nuage = Path()
    ..moveTo(0, 0)
    ..relativeArcToPoint(
      const Offset(34, -34),
      radius: const Radius.circular(34),
    )
    ..relativeArcToPoint(
      const Offset(98, -14),
      radius: const Radius.circular(52),
    )
    ..relativeArcToPoint(
      const Offset(66, 22),
      radius: const Radius.circular(40),
    )
    ..relativeArcToPoint(const Offset(4, 52), radius: const Radius.circular(26))
    ..lineTo(30, 26)
    ..arcToPoint(Offset.zero, radius: const Radius.circular(26))
    ..close();
}
