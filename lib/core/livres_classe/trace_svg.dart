import 'dart:ui';

/// Lit un trace ecrit comme dans un SVG (`M0 0L10 0A5 5 0 0 1 …Z`).
///
/// Les dessins des livres de classe sont des formes, jamais des images : un
/// trace suffit, sans dependance de plus.
Path lireTrace(String d) {
  final Path trace = Path();
  final _Lecteur l = _Lecteur(d);
  double x = 0, y = 0, x0 = 0, y0 = 0;
  // Le dernier point de controle, pour les courbes qui le refletent (S et T).
  double? cx, cy, qx, qy;
  String c = '';
  while (true) {
    final String? lettre = l.commande();
    if (lettre != null) {
      c = lettre;
    } else if (!l.nombreSuit) {
      return trace;
    } else if (c.isEmpty) {
      throw FormatException('trace sans commande', d);
    } else if (c == 'M') {
      c = 'L';
    } else if (c == 'm') {
      c = 'l';
    }
    final bool rel = c == c.toLowerCase();
    final double dx = rel ? x : 0, dy = rel ? y : 0;
    switch (c.toUpperCase()) {
      case 'M':
        x = dx + l.nombre();
        y = dy + l.nombre();
        x0 = x;
        y0 = y;
        trace.moveTo(x, y);
        cx = cy = qx = qy = null;
      case 'L':
        x = dx + l.nombre();
        y = dy + l.nombre();
        trace.lineTo(x, y);
        cx = cy = qx = qy = null;
      case 'H':
        x = dx + l.nombre();
        trace.lineTo(x, y);
        cx = cy = qx = qy = null;
      case 'V':
        y = dy + l.nombre();
        trace.lineTo(x, y);
        cx = cy = qx = qy = null;
      case 'C' || 'S':
        final bool reflet = c.toUpperCase() == 'S';
        final double x1 = reflet ? 2 * x - (cx ?? x) : dx + l.nombre();
        final double y1 = reflet ? 2 * y - (cy ?? y) : dy + l.nombre();
        cx = dx + l.nombre();
        cy = dy + l.nombre();
        x = dx + l.nombre();
        y = dy + l.nombre();
        trace.cubicTo(x1, y1, cx, cy, x, y);
        qx = qy = null;
      case 'Q' || 'T':
        final bool reflet = c.toUpperCase() == 'T';
        qx = reflet ? 2 * x - (qx ?? x) : dx + l.nombre();
        qy = reflet ? 2 * y - (qy ?? y) : dy + l.nombre();
        x = dx + l.nombre();
        y = dy + l.nombre();
        trace.quadraticBezierTo(qx, qy, x, y);
        cx = cy = null;
      case 'A':
        final double rx = l.nombre(), ry = l.nombre(), angle = l.nombre();
        final bool grand = l.drapeau(), horaire = l.drapeau();
        x = dx + l.nombre();
        y = dy + l.nombre();
        trace.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx.abs(), ry.abs()),
          rotation: angle,
          largeArc: grand,
          clockwise: horaire,
        );
        cx = cy = qx = qy = null;
      case 'Z':
        trace.close();
        x = x0;
        y = y0;
        cx = cy = qx = qy = null;
      default:
        throw FormatException('commande inconnue : $c', d);
    }
  }
}

class _Lecteur {
  _Lecteur(this.d);

  final String d;
  int i = 0;

  static final RegExp _nombre = RegExp(
    r'[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?',
  );

  void _blancs() {
    while (i < d.length && (d[i] == ' ' || d[i] == ',' || d[i] == '\n')) {
      i++;
    }
  }

  /// La lettre de commande qui suit, ou `null` : la commande se repete.
  String? commande() {
    _blancs();
    if (i < d.length && RegExp('[A-Za-z]').hasMatch(d[i])) return d[i++];
    return null;
  }

  bool get nombreSuit {
    _blancs();
    return i < d.length;
  }

  double nombre() {
    _blancs();
    final Match? m = _nombre.matchAsPrefix(d, i);
    if (m == null) throw FormatException('nombre attendu', d, i);
    i = m.end;
    return double.parse(m[0]!);
  }

  /// Un drapeau d'arc : un seul chiffre, parfois colle au suivant.
  bool drapeau() {
    _blancs();
    final String c = d[i++];
    if (c != '0' && c != '1') throw FormatException('drapeau attendu', d, i);
    return c == '1';
  }
}
