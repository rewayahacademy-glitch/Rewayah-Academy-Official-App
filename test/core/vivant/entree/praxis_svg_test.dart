// C6-CHARGEMENT (directeur, 03/12/2026 : « les pages de chargement, tout ce
// qui est lie a Praxis ») : le Praxis de l'ecran d'ouverture HTML
// (`web/index.html`, avant que Flutter ne demarre) n'est pas redessine a la
// main. Il est ENREGISTRE depuis le dessin de reference (`peindrePraxis`, de
// `lib/core/vivant/entree/praxis_reference.dart`) par une toile qui ecrit du
// SVG au lieu de peindre : memes yeux, meme toque, memes mains, memes pieds,
// au trait pres (competence `praxis-rewayah`, regle « on ne le redessine
// jamais de memoire »).
//
// Ce test verifie que le SVG pose dans `web/index.html` est exactement celui
// que produit le dessin de reference. Si le dessin change, le test echoue ;
// pour reecrire le SVG :
//   flutter test test/core/vivant/entree/praxis_svg_test.dart \
//     --dart-define=REECRIRE_PRAXIS_SVG=true
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/vivant/entree/gestes_praxis.dart';
import 'package:rewayah_academy/core/vivant/entree/lumiere_entree.dart';
import 'package:rewayah_academy/core/vivant/entree/outils_entree.dart';
import 'package:rewayah_academy/core/vivant/entree/praxis_reference.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';

const bool _reecrire = bool.fromEnvironment('REECRIRE_PRAXIS_SVG');

/// Les marqueurs qui encadrent le SVG dans `web/index.html`.
const String _debut =
    '<!-- praxis:debut (genere par test/core/vivant/entree/praxis_svg_test.dart) -->';
const String _fin = '<!-- praxis:fin -->';

/// Les marqueurs des couleurs du ciel et de l'encre, dans la feuille de style.
const String _cielDebut =
    '/* ciel:debut (genere par test/core/vivant/entree/praxis_svg_test.dart) */';
const String _cielFin = '/* ciel:fin */';

/// La force du contre-jour au premier plan, porte allumee : celle de
/// `Theatre.eclairage` pour q = 1 et une lumiere de 1 (0,9).
const double _force = 0.9;

void main() {
  test('le Praxis et le ciel de web/index.html sont ceux de la scene', () {
    // Deux Praxis : celui du theme clair et celui du theme sombre, dont le
    // contre-jour change avec la lumiere (revue du 04/12/2026).
    final String clair = praxisSvg(), sombreSvg = praxisSvg(sombre: true);
    final String svg = '$clair\n$sombreSvg';
    final String ciel = cielCss();
    final File index = File('web/index.html');
    String html = index.readAsStringSync();
    final int a = html.indexOf(_debut), b = html.indexOf(_fin);
    expect(
      a,
      greaterThan(0),
      reason: 'marqueur praxis:debut absent de web/index.html',
    );
    expect(
      b,
      greaterThan(a),
      reason: 'marqueur praxis:fin absent de web/index.html',
    );
    final int c = html.indexOf(_cielDebut), d = html.indexOf(_cielFin);
    expect(
      c,
      greaterThan(0),
      reason: 'marqueur ciel:debut absent de web/index.html',
    );
    expect(
      d,
      greaterThan(c),
      reason: 'marqueur ciel:fin absent de web/index.html',
    );
    if (_reecrire) {
      html =
          '${html.substring(0, a + _debut.length)}\n$svg\n    ${html.substring(b)}';
      final int c2 = html.indexOf(_cielDebut), d2 = html.indexOf(_cielFin);
      html =
          '${html.substring(0, c2 + _cielDebut.length)}\n$ciel\n    ${html.substring(d2)}';
      index.writeAsStringSync(html);
      return;
    }
    expect(
      html.substring(a + _debut.length, b).trim(),
      svg,
      reason: 'relancer avec --dart-define=REECRIRE_PRAXIS_SVG=true',
    );
    expect(
      html.substring(c + _cielDebut.length, d).trim(),
      ciel.trim(),
      reason: 'relancer avec --dart-define=REECRIRE_PRAXIS_SVG=true',
    );
    // Leger : quelques kilo-octets chacun, pas une image.
    expect(clair.length, lessThan(14 * 1024));
    expect(sombreSvg.length, lessThan(14 * 1024));
  });
}

/// Les couleurs du ciel de la scene (clair, sombre) et l'encre de ses mots,
/// en variables CSS : l'ouverture HTML peint le meme degrade que
/// `CielPeintre` (aux hauteurs que son script calcule comme `Geo`).
String cielCss() {
  String bloc(bool sombre) {
    T.s = sombre;
    final List<Color> cs = couleursCiel();
    final String v = <String>[
      for (int i = 0; i < cs.length; i++) '--ciel-$i: ${_hex(cs[i])};',
    ].join(' ');
    final String r =
        '$v --ciel-encre: ${_hex(T.encre)}; --ciel-accent: ${_hex(sombre ? T.lavande : T.violet)};';
    T.s = false;
    return r;
  }

  final String clair = bloc(false), sombre = bloc(true);
  return '    :root { $clair }\n'
      '    @media (prefers-color-scheme: dark) { :root { $sombre } }\n'
      '    html[data-theme="clair"] { $clair }\n'
      '    html[data-theme="sombre"] { $sombre }';
}

/// Praxis au repos, de face, souriant, porte allumee au-dessus de lui : la
/// pose de l'ouverture, celle que l'ecran Flutter qui suit reprend
/// (`RegiePraxis.poser`).
String praxisSvg({bool sombre = false}) {
  T.s = sombre;
  final Corps px = Corps()
    ..placer(1)
    ..poser(Expr.sourire);
  reposerPraxis(px);
  final _ToileSvg toile = _ToileSvg(sombre: sombre);
  peindrePraxis(
    toile,
    px,
    const Offset(100, 206),
    200,
    Eclairage(couleur: Teinte.coeur, dir: const Offset(0, -1), contre: _force),
  );
  final String svg = toile.svg();
  T.s = false;
  return svg;
}

String _n(double v) {
  final double r = (v * 10).roundToDouble() / 10;
  if (r == r.truncateToDouble()) return r.toInt().toString();
  return r.toStringAsFixed(1);
}

String _hex(Color c) {
  String h(double v) =>
      (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${h(c.r)}${h(c.g)}${h(c.b)}'.toUpperCase();
}

/// Une transformation affine du plan : x' = a x + c y + e, y' = b x + d y + f.
class _Affine {
  const _Affine(this.a, this.b, this.c, this.d, this.e, this.f);
  static const _Affine id = _Affine(1, 0, 0, 1, 0, 0);
  final double a, b, c, d, e, f;
  _Affine fois(_Affine m) => _Affine(
    a * m.a + c * m.b,
    b * m.a + d * m.b,
    a * m.c + c * m.d,
    b * m.c + d * m.d,
    a * m.e + c * m.f + e,
    b * m.e + d * m.f + f,
  );
  bool get identite => a == 1 && b == 0 && c == 0 && d == 1 && e == 0 && f == 0;
  String get attr => identite
      ? ''
      : ' transform="matrix(${_n4(a)} ${_n4(b)} ${_n4(c)} ${_n4(d)} ${_n(e)} ${_n(f)})"';
  static String _n4(double v) {
    final String s = ((v * 10000).roundToDouble() / 10000).toString();
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }
}

class _Etat {
  _Etat(this.m, this.clips);
  _Affine m;
  List<String> clips;
}

/// Une toile qui ecrit du SVG. Seuls les appels du dessin de Praxis sont
/// pris en charge ; tout autre appel echoue (on le saurait).
class _ToileSvg implements Canvas {
  _ToileSvg({this.sombre = false});

  /// Le Praxis du theme sombre : ses identifiants commencent par `s`, pour
  /// ne croiser aucun de ceux du clair dans la meme page.
  final bool sombre;
  String get _p => sombre ? 's' : '';
  final List<_Etat> _pile = <_Etat>[_Etat(_Affine.id, <String>[])];
  final StringBuffer _defs = StringBuffer();
  final StringBuffer _corps = StringBuffer();
  final Map<ui.Shader, String> _degrades = <ui.Shader, String>{};
  int _ids = 0;
  double _x0 = double.infinity,
      _y0 = double.infinity,
      _x1 = -double.infinity,
      _y1 = -double.infinity;

  _Etat get _e => _pile.last;

  @override
  void save() => _pile.add(_Etat(_e.m, List<String>.of(_e.clips)));

  @override
  void restore() => _pile.removeLast();

  @override
  int getSaveCount() => _pile.length;

  @override
  void translate(double dx, double dy) =>
      _e.m = _e.m.fois(_Affine(1, 0, 0, 1, dx, dy));

  @override
  void scale(double sx, [double? sy]) =>
      _e.m = _e.m.fois(_Affine(sx, 0, 0, sy ?? sx, 0, 0));

  @override
  void rotate(double r) {
    if (r == 0) return;
    _e.m = _e.m.fois(
      _Affine(math.cos(r), math.sin(r), -math.sin(r), math.cos(r), 0, 0),
    );
  }

  void _etendre(Rect local) {
    final _Affine m = _e.m;
    for (final Offset p in <Offset>[
      local.topLeft,
      local.topRight,
      local.bottomLeft,
      local.bottomRight,
    ]) {
      final double x = m.a * p.dx + m.c * p.dy + m.e,
          y = m.b * p.dx + m.d * p.dy + m.f;
      _x0 = math.min(_x0, x);
      _y0 = math.min(_y0, y);
      _x1 = math.max(_x1, x);
      _y1 = math.max(_y1, y);
    }
  }

  String _clip(String forme) {
    final String id = '${_p}c${_ids++}';
    _defs.write('<clipPath id="$id">$forme</clipPath>');
    return id;
  }

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      _e.clips.add(_clip('<path${_e.m.attr} d="${_trace(path)}"/>'));

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) => _e.clips.add(
    _clip(
      '<rect${_e.m.attr} x="${_n(rect.left)}" y="${_n(rect.top)}" width="${_n(rect.width)}" height="${_n(rect.height)}"/>',
    ),
  );

  String _peinture(Paint p, {bool trait = false}) {
    final ui.Shader? s = p.shader;
    // Une ligne est toujours un trait (drawLine ignore le style de la peinture).
    if (trait || p.style == PaintingStyle.stroke) {
      final String cap = p.strokeCap == StrokeCap.round
          ? ' stroke-linecap="round"'
          : '';
      final String join = p.strokeJoin == StrokeJoin.round
          ? ' stroke-linejoin="round"'
          : '';
      final String op = p.color.a < 0.999
          ? ' stroke-opacity="${_n4(p.color.a)}"'
          : '';
      return ' fill="none" stroke="${_hex(p.color)}"$op stroke-width="${_n(p.strokeWidth)}"$cap$join';
    }
    if (s != null) return ' fill="url(#${_degrades[s] ??= _nouveauDegrade()})"';
    final String op = p.color.a < 0.999
        ? ' fill-opacity="${_n4(p.color.a)}"'
        : '';
    return ' fill="${_hex(p.color)}"$op';
  }

  static String _n4(double v) => _Affine._n4(v);

  /// Les degrades du dessin, dans l'ordre ou il les emploie au repos, porte
  /// au-dessus de lui : volume d'encre et contre-jour des pieds, volume lilas
  /// et contre-jour du corps, ombre sous la toque, contre-jour de la calotte,
  /// dessus du plateau, contre-jour des mains. Memes parametres que `_volume`,
  /// `_contreJour` et l'ombre de `peindrePraxis`.
  String _nouveauDegrade() {
    final int rang = _degrades.length;
    final String id = '${_p}g$rang';
    final Color lilas = T.lilas,
        nuit = T.nuit,
        blanc = T.blanc,
        lum = Teinte.coeur;
    String volume(Color clair, Color base, Color mi, Color ombre) {
      final List<Color> cs = <Color>[
        clair,
        melange(clair, base, 0.6),
        base,
        melange(base, mi, 0.6),
        mi,
        ombre,
      ];
      const List<double> ss = <double>[0, 0.2, 0.40, 0.58, 0.76, 1];
      return '<radialGradient id="$id" gradientUnits="userSpaceOnUse" cx="-0.24" cy="-0.4" r="1.78">'
          '${<String>[for (int i = 0; i < 6; i++) '<stop offset="${_n4(ss[i])}" stop-color="${_hex(cs[i])}"/>'].join()}</radialGradient>';
    }

    // `_contreJour`, direction de la porte (0, -1).
    String contre(Color ombre, double force, double epais) {
      const double d = 0.10;
      final double a = (math.atan2(-1, 0) * 60).round() / 60;
      final double cx = -math.cos(a) * d, cy = -math.sin(a) * d;
      const int n = 22;
      final double t0 = 0.74, debut = 1 - epais;
      final StringBuffer b = StringBuffer(
        '<radialGradient id="$id" gradientUnits="userSpaceOnUse" cx="${_n4(cx)}" cy="${_n4(cy)}" r="${_n4(1 + d)}">',
      );
      b.write(
        '<stop offset="${_n4(t0)}" stop-color="${_hex(ombre)}" stop-opacity="0"/>',
      );
      for (int i = 2; i <= n; i += 2) {
        final double t = t0 + (1 - t0) * i / n;
        final double bande =
            math.sin(math.pi * cl((t - t0) / (debut + 0.03 - t0))) *
            0.34 *
            math.min(1, force);
        final double lis = math.pow(lisse2(debut, 1.0, t), 1.25) * cl(force);
        final double al = bande * (1 - lis) + lis;
        final Color teinte = al < 0.001
            ? ombre
            : Color.lerp(ombre, lum, cl(lis / al))!;
        b.write(
          '<stop offset="${_n4(t)}" stop-color="${_hex(teinte)}" stop-opacity="${_n4(cl(al))}"/>',
        );
      }
      b.write('</radialGradient>');
      return b.toString();
    }

    final Color cClair = melange(lilas, blanc, 0.34),
        cMi = melange(lilas, nuit, 0.10),
        cOmbre = melange(lilas, nuit, 0.24);
    switch (rang) {
      case 0:
        _defs.write(volume(melange(nuit, lilas, 0.22), nuit, nuit, nuit));
      case 1:
        _defs.write(contre(nuit, _force * 0.8, 0.2));
      case 2:
        _defs.write(volume(cClair, lilas, cMi, cOmbre));
      case 3:
        _defs.write(contre(cOmbre, _force, 0.085));
      case 4:
        const int n = 24;
        _defs.write(
          '<radialGradient id="$id" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="1">',
        );
        for (int i = 0; i <= n; i++) {
          final double al =
              0.42 * math.exp(-math.pow((i / n - 0.735) / 0.085, 2));
          final bool voisin = <int>[i - 1, i + 1].any(
            (int j) =>
                0.42 * math.exp(-math.pow((j / n - 0.735) / 0.085, 2)) >= 0.002,
          );
          if (al < 0.002 && !voisin) continue;
          _defs.write(
            '<stop offset="${_n4(i / n)}" stop-color="${_hex(nuit)}" stop-opacity="${_n4(al)}"/>',
          );
        }
        _defs.write('</radialGradient>');
      case 5:
        _defs.write(contre(nuit, _force * 1.25, 0.10));
      case 6:
        // Le dessus du plateau : du coin le plus loin (en haut, vers la
        // porte, plus clair) au plus pres.
        _defs.write(
          '<linearGradient id="$id" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${_hex(melange(lilas, lum, 0.55 * _force))}"/>'
          '<stop offset="0.55" stop-color="${_hex(lilas)}"/><stop offset="1" stop-color="${_hex(melange(lilas, cMi, 0.7))}"/></linearGradient>',
        );
      case 7:
        _defs.write(contre(cOmbre, _force, 0.16));
      default:
        throw StateError(
          'degrade inattendu ($rang) : le dessin de Praxis a change, revoir ce test',
        );
    }
    return id;
  }

  void _ecrire(String element, Rect local) {
    _etendre(local);
    final List<String> clips = _e.clips;
    for (final String c in clips) {
      _corps.write('<g clip-path="url(#$c)">');
    }
    _corps.write(element);
    for (int i = 0; i < clips.length; i++) {
      _corps.write('</g>');
    }
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) => _ecrire(
    '<circle${_e.m.attr} cx="${_n(c.dx)}" cy="${_n(c.dy)}" r="${_n(radius)}"${_peinture(paint)}/>',
    Rect.fromCircle(center: c, radius: radius),
  );

  @override
  void drawOval(Rect r, Paint paint) => _ecrire(
    '<ellipse${_e.m.attr} cx="${_n(r.center.dx)}" cy="${_n(r.center.dy)}" rx="${_n(r.width / 2)}" ry="${_n(r.height / 2)}"${_peinture(paint)}/>',
    r,
  );

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => _ecrire(
    '<line${_e.m.attr} x1="${_n(p1.dx)}" y1="${_n(p1.dy)}" x2="${_n(p2.dx)}" y2="${_n(p2.dy)}"${_peinture(paint, trait: true)}/>',
    Rect.fromPoints(p1, p2),
  );

  @override
  void drawRRect(RRect rr, Paint paint) => _ecrire(
    '<rect${_e.m.attr} x="${_n(rr.left)}" y="${_n(rr.top)}" width="${_n(rr.width)}" height="${_n(rr.height)}" rx="${_n(rr.tlRadiusX)}"${_peinture(paint)}/>',
    rr.outerRect,
  );

  @override
  void drawPath(Path path, Paint paint) => _ecrire(
    '<path${_e.m.attr} d="${_trace(path)}"${_peinture(paint)}/>',
    path.getBounds(),
  );

  /// Le trace d'un chemin, echantillonne le long de ses contours, puis
  /// simplifie (les segments droits redeviennent un seul trait ; ecart
  /// toleré : 0,12 unite, moins d'un pixel a toute taille d'usage).
  String _trace(Path path) {
    final StringBuffer d = StringBuffer();
    for (final ui.PathMetric pm in path.computeMetrics()) {
      final int n = math.max(8, math.min(160, (pm.length / 1.5).ceil()));
      final List<Offset> pts = <Offset>[];
      for (int i = 0; i <= n; i++) {
        if (pm.isClosed && i == n) break;
        final ui.Tangent? t = pm.getTangentForOffset(pm.length * i / n);
        if (t != null) pts.add(t.position);
      }
      final List<Offset> garde = _simplifier(pts, 0.12);
      for (int i = 0; i < garde.length; i++) {
        d.write('${i == 0 ? 'M' : 'L'}${_n(garde[i].dx)} ${_n(garde[i].dy)}');
      }
      if (pm.isClosed) d.write('Z');
    }
    return d.toString();
  }

  /// Ramer-Douglas-Peucker.
  static List<Offset> _simplifier(List<Offset> pts, double eps) {
    if (pts.length < 3) return pts;
    double loin = 0;
    int k = 0;
    final Offset a = pts.first, b = pts.last, ab = b - a;
    final double l = ab.distance;
    for (int i = 1; i < pts.length - 1; i++) {
      final Offset p = pts[i] - a;
      final double dist = l < 1e-9
          ? p.distance
          : (p.dx * ab.dy - p.dy * ab.dx).abs() / l;
      if (dist > loin) {
        loin = dist;
        k = i;
      }
    }
    if (loin <= eps) return <Offset>[a, b];
    final List<Offset> g = _simplifier(pts.sublist(0, k + 1), eps),
        dr = _simplifier(pts.sublist(k), eps);
    return <Offset>[...g.sublist(0, g.length - 1), ...dr];
  }

  /// Le SVG complet, cadre sur le dessin (unites de la boite de 200), avec
  /// le point du sol entre les pieds (100, 206) note dans `data-pied`.
  String svg() {
    final double x0 = (_x0 - 2).floorToDouble(), y0 = (_y0 - 2).floorToDouble();
    final double w = (_x1 + 2).ceilToDouble() - x0,
        h = (_y1 + 2).ceilToDouble() - y0;
    final String nom = sombre ? 'sombre' : 'clair';
    return '<svg id="ouverture-praxis${sombre ? '-sombre' : ''}" class="ouverture-praxis ouverture-praxis-$nom" aria-hidden="true" focusable="false" xmlns="http://www.w3.org/2000/svg" '
        'viewBox="${_n(x0)} ${_n(y0)} ${_n(w)} ${_n(h)}" data-x0="${_n(x0)}" data-y0="${_n(y0)}" data-l="${_n(w)}" data-h="${_n(h)}">'
        '<defs>$_defs</defs>$_corps</svg>';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'Toile SVG : ${invocation.memberName} non pris en charge',
  );
}
