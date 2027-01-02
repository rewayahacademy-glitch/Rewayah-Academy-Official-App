// Ecrire une lettre du doigt (directeur, 02/01/2027 : « Apres cela, comment
// elle s'ecrit »). La lettre de la police attend, pale ; le doigt suit chaque
// trait dans l'ordre ou il s'ecrit, et l'encre vient ; puis ses points.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/partie_points.dart';
import '../../core/livres_classe/traits_des_lettres.g.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import 'scene_points.dart';

/// Ou se pose une lettre, entiere avec ses points, au milieu d'une place.
({Offset origine, double em}) cadrerLettre(String lettre, Size place) {
  final FormeLettre f = formesDesLettres[lettre]!;
  final (double haut, double bas) = EcrituresPoints.etendue(lettre);
  final double em = math.min(
    place.width * 0.86 / math.max(f.largeur, 0.5),
    place.height * 0.9 / math.max(bas - haut, 0.7),
  );
  return (
    em: em,
    origine: Offset(
      place.width / 2 - (f.corps.$1 + f.corps.$3) / 2 * em,
      place.height / 2 - (haut + bas) / 2 * em,
    ),
  );
}

/// Une lettre en grand, avec ou sans ses points.
class GrandeLettre extends StatefulWidget {
  /// Cree la lettre.
  const GrandeLettre({
    required this.lettre,
    required this.points,
    required this.couleur,
    super.key,
  });

  /// La lettre.
  final String lettre;

  /// Vrai : ses points aussi.
  final bool points;

  /// Son encre.
  final Color couleur;

  @override
  State<GrandeLettre> createState() => _GrandeLettreEtat();
}

class _GrandeLettreEtat extends State<GrandeLettre> {
  final EcrituresPoints _ecritures = EcrituresPoints();

  void _police() => setState(_ecritures.vider);

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_police);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_police);
    _ecritures.liberer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _PeintreGrande(widget, _ecritures),
  );
}

class _PeintreGrande extends CustomPainter {
  _PeintreGrande(this.w, this.ecritures);

  final GrandeLettre w;
  final EcrituresPoints ecritures;

  @override
  bool shouldRepaint(_PeintreGrande ancien) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final ({Offset origine, double em}) c = cadrerLettre(w.lettre, size);
    canvas
      ..save()
      ..translate(c.origine.dx, c.origine.dy);
    ecritures.peindreLettre(
      canvas,
      w.lettre,
      c.em,
      w.couleur,
      points: w.points,
    );
    canvas.restore();
  }
}

/// La lettre a tracer.
class TraceLettre extends StatefulWidget {
  /// Cree le trace.
  const TraceLettre({
    required this.lettre,
    required this.faits,
    required this.demo,
    required this.palette,
    super.key,
    this.montrer = 0,
    this.onGeste,
  });

  /// La cle du trace.
  static const Key cle = ValueKey<String>('jeu-trace');

  /// La lettre.
  final String lettre;

  /// Combien de gestes sont faits : ses traits, puis ses points.
  final int faits;

  /// Vrai pendant qu'on montre : la lettre s'ecrit toute seule.
  final bool demo;

  /// Change quand on demande « Montre-moi » : le geste s'ecrit tout seul.
  final int montrer;

  /// Les couleurs.
  final AppPaletteJeu palette;

  /// Un geste de fini ; `null` : on regarde.
  final VoidCallback? onGeste;

  @override
  State<TraceLettre> createState() => _TraceLettreEtat();
}

class _TraceLettreEtat extends State<TraceLettre>
    with SingleTickerProviderStateMixin {
  final EcrituresPoints _ecritures = EcrituresPoints();
  late final AnimationController _seul = AnimationController(vsync: this)
    ..addListener(() => setState(() {}));

  /// Chaque trait, mesure en cadratins.
  late List<ui.PathMetric> _mesures;

  /// Jusqu'ou le doigt est alle dans le trait en cours, en cadratins.
  double _la = 0;
  int? _doigt;

  /// Le trait qui s'ecrit tout seul : [widget.montrer], ou celui que
  /// l'enseignant vient de finir.
  int? _ecrit;

  /// Les points deja poses, pour celui qui les touche un a un.
  final Set<int> _poses = <int>{};

  FormeLettre get _forme => formesDesLettres[widget.lettre]!;
  int get _traits => _mesures.length;

  void _police() => setState(_ecritures.vider);

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_police);
    _mesures = _mesurer();
    if (widget.demo) _demontrer();
  }

  List<ui.PathMetric> _mesurer() => <ui.PathMetric>[
    for (final List<(double, double)> trait in traitsDesLettres[widget.lettre]!)
      (Path()..addPolygon(<Offset>[
            for (final (double x, double y) in trait) Offset(x, y),
          ], false))
          .computeMetrics()
          .first,
  ];

  void _demontrer() =>
      unawaited(_seul.animateTo(1, duration: AppMouvement.jeuEnvol * _traits));

  @override
  void didUpdateWidget(TraceLettre ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.demo != widget.demo) {
      _seul.value = 0;
      if (widget.demo) _demontrer();
    }
    if (ancien.faits != widget.faits) {
      // Chez qui regarde, le trait de l'enseignant s'ecrit.
      if (widget.onGeste == null && ancien.faits < _traits) {
        unawaited(_ecrire(ancien.faits));
      }
      _la = 0;
      _doigt = null;
      _poses.clear();
    }
    if (ancien.montrer != widget.montrer) {
      // Apres l'image : en seance, le geste previent toute la salle, et rien ne
      // se redessine pendant qu'on dessine.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_montrer());
      });
    }
  }

  Future<void> _ecrire(int trait) async {
    _ecrit = trait;
    _seul.value = _la / _mesures[trait].length;
    await _seul
        .animateTo(1, duration: AppMouvement.jeuEnvol)
        .orCancel
        .catchError((Object _) {});
    if (mounted && _ecrit == trait) setState(() => _ecrit = null);
  }

  /// « Montre-moi » : le geste se fait tout seul, puis il est fait.
  Future<void> _montrer() async {
    if (widget.demo || _ecrit != null) return;
    final int rang = widget.faits;
    if (rang < _traits) await _ecrire(rang);
    if (mounted && widget.faits == rang) widget.onGeste?.call();
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_police);
    _seul.dispose();
    _ecritures.liberer();
    super.dispose();
  }

  // ───────── Le doigt ─────────

  Size _place = Size.zero;

  /// Un doigt d'enfant deborde : il lui faut de la marge, en cadratins.
  double _marge(double em) => math.max(30 / em, 0.13);

  void _suivre(Offset doigt, {bool debut = false}) {
    if (widget.onGeste == null || widget.demo || _ecrit != null) return;
    final ({Offset origine, double em}) c = cadrerLettre(widget.lettre, _place);
    final Offset p = (doigt - c.origine) / c.em;
    final double marge = _marge(c.em);
    if (widget.faits >= _traits) {
      if (debut) _poserPoint(p, marge);
      return;
    }
    final ui.PathMetric m = _mesures[widget.faits];
    // Le doigt n'avance que le long du trait, et pas de plus d'un pas a la fois :
    // couper tout droit ne l'ecrit pas.
    double la = _la;
    for (double s = _la; s <= math.min(_la + 0.22, m.length); s += 0.01) {
      final Offset q = m.getTangentForOffset(s)!.position;
      if ((q - p).distance < marge &&
          (q - p).distance <=
              (m.getTangentForOffset(la)!.position - p).distance) {
        la = s;
      }
    }
    if (la <= _la) return;
    setState(() => _la = la);
    if (_la > m.length - 0.05) {
      _doigt = null;
      widget.onGeste!();
    }
  }

  void _poserPoint(Offset p, double marge) {
    for (int i = 0; i < _forme.nombre; i++) {
      final (double x, double y) = _forme.place(_forme.zone, _forme.nombre, i);
      if (_poses.contains(i) || (Offset(x, y) - p).distance > marge) continue;
      // Un toucher, un point : le plus proche.
      final int libre = <int>[
        for (int k = 0; k < _forme.nombre; k++)
          if (!_poses.contains(k)) k,
      ].reduce((int a, int b) => _loin(a, p) <= _loin(b, p) ? a : b);
      setState(() => _poses.add(libre));
      if (_poses.length == _forme.nombre) widget.onGeste!();
      return;
    }
  }

  double _loin(int i, Offset p) {
    final (double x, double y) = _forme.place(_forme.zone, _forme.nombre, i);
    return (Offset(x, y) - p).distance;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      _place = c.biggest;
      final List<double> encre = <double>[
        for (int i = 0; i < _traits; i++)
          if (widget.demo)
            (_seul.value * _traits - i).clamp(0, 1) * _mesures[i].length
          else if (i == _ecrit)
            _seul.value * _mesures[i].length
          else if (i < widget.faits)
            _mesures[i].length
          else if (i == widget.faits)
            _la
          else
            0,
      ];
      final bool aPointer = !widget.demo && widget.faits >= _traits;
      return Listener(
        key: TraceLettre.cle,
        behavior: HitTestBehavior.opaque,
        onPointerDown: (PointerDownEvent e) {
          _doigt = e.pointer;
          _suivre(e.localPosition, debut: true);
        },
        onPointerMove: (PointerMoveEvent e) {
          if (e.pointer == _doigt) _suivre(e.localPosition);
        },
        onPointerUp: (_) => _doigt = null,
        onPointerCancel: (_) => _doigt = null,
        child: CustomPaint(
          size: Size.infinite,
          painter: _PeintreTrace(
            lettre: widget.lettre,
            forme: _forme,
            mesures: _mesures,
            encre: encre,
            enCours: widget.demo || _ecrit != null || widget.faits >= _traits
                ? null
                : widget.faits,
            points: <int>{
              for (int i = 0; i < _forme.nombre; i++)
                if (widget.faits > _traits ||
                    _poses.contains(i) ||
                    (widget.demo && _seul.value == 1))
                  i,
            },
            attendus: aPointer,
            palette: widget.palette,
            ecritures: _ecritures,
          ),
        ),
      );
    },
  );
}

class _PeintreTrace extends CustomPainter {
  _PeintreTrace({
    required this.lettre,
    required this.forme,
    required this.mesures,
    required this.encre,
    required this.enCours,
    required this.points,
    required this.attendus,
    required this.palette,
    required this.ecritures,
  });

  final String lettre;
  final FormeLettre forme;
  final List<ui.PathMetric> mesures;
  final List<double> encre;
  final int? enCours;
  final Set<int> points;
  final bool attendus;
  final AppPaletteJeu palette;
  final EcrituresPoints ecritures;

  @override
  bool shouldRepaint(_PeintreTrace ancien) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final ({Offset origine, double em}) c = cadrerLettre(lettre, size);
    final double em = c.em;
    final Color plein = palette.ciel.onBackground;
    canvas
      ..save()
      ..translate(c.origine.dx, c.origine.dy);
    final Rect tout = (-c.origine) & size;
    ecritures.peindreLettre(
      canvas,
      lettre,
      em,
      plein.withValues(alpha: 0.26),
      points: false,
    );
    // L'encre : la lettre de la police, la ou le doigt est passe.
    canvas.saveLayer(tout, Paint());
    final Paint large = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 0.2 * em
      ..color = plein;
    for (final (int i, ui.PathMetric m) in mesures.indexed) {
      if (encre[i] <= 0) continue;
      canvas.drawPath(
        m.extractPath(0, encre[i]).transform(_echelle(em)),
        large,
      );
    }
    canvas.saveLayer(tout, Paint()..blendMode = BlendMode.srcIn);
    ecritures.peindreLettre(canvas, lettre, em, plein, points: false);
    canvas
      ..restore()
      ..restore();
    if (enCours case final int i) _guide(canvas, mesures[i], encre[i], em);
    final Paint anneau = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, 0.014 * em)
      ..color = palette.point;
    for (int i = 0; i < forme.nombre; i++) {
      final (double x, double y) = forme.place(forme.zone, forme.nombre, i);
      final Offset ou = Offset(x, y) * em;
      if (points.contains(i)) {
        canvas.drawCircle(
          ou,
          FormeLettre.rayon * em,
          Paint()..color = palette.point,
        );
      } else if (attendus) {
        canvas.drawCircle(ou, FormeLettre.rayon * em, anneau);
      }
    }
    canvas.restore();
  }

  static Float64List _echelle(double em) =>
      Matrix4.diagonal3Values(em, em, 1).storage;

  /// Le chemin qui reste : des grains, une fleche au bout, et le depart.
  void _guide(Canvas canvas, ui.PathMetric m, double la, double em) {
    final Paint grain = Paint()..color = palette.point;
    for (double s = la + 0.07; s < m.length - 0.03; s += 0.06) {
      canvas.drawCircle(
        m.getTangentForOffset(s)!.position * em,
        math.max(1.6, 0.009 * em),
        grain,
      );
    }
    final ui.Tangent bout = m.getTangentForOffset(m.length)!;
    final Offset d = bout.vector / bout.vector.distance;
    final Offset n = Offset(-d.dy, d.dx);
    final Offset b = bout.position * em;
    final double a = math.max(7, 0.04 * em);
    canvas
      ..drawPath(
        Path()..addPolygon(<Offset>[
          b + d * a * 0.6,
          b - d * a * 0.7 + n * a * 0.75,
          b - d * a * 0.7 - n * a * 0.75,
        ], true),
        grain,
      )
      ..drawCircle(
        m.getTangentForOffset(la)!.position * em,
        math.max(9, 0.05 * em),
        grain,
      );
  }
}
