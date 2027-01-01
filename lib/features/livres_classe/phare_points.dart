import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import 'histoire_points.dart';
import 'plan_points.dart';
import 'scene_points.dart';

/// La fin d'un enfant, reprise de la maquette : la nuit, le port, et le phare
/// qu'il rallume. Un etage par lettre ; sa fenetre s'allume quand elle a ete
/// faite sans aide ; la grande lampe, quand elles le sont toutes. Une fenetre
/// eteinte porte « A renforcer » : ni note, ni classement.
class PharePoints extends StatefulWidget {
  /// Cree le phare.
  const PharePoints({
    required this.plan,
    required this.marges,
    required this.resultat,
    required this.nom,
    required this.aRenforcer,
    required this.titreADroite,
    super.key,
    this.polices = 0,
  });

  /// Change quand une police arrive : les noms se recomposent.
  final int polices;

  /// Le plan de l'ecran.
  final PlanPoints plan;

  /// Ce que le systeme garde autour de la scene : la nuit va jusqu'au bord.
  final EdgeInsets marges;

  /// Chaque lettre, sue ou non.
  final List<ResultatLettre> resultat;

  /// Le nom d'une lettre.
  final String Function(String lettre) nom;

  /// « A renforcer ».
  final String aRenforcer;

  /// Vrai en arabe : le titre est a droite, aucune etoile ne s'y pose.
  final bool titreADroite;

  @override
  State<PharePoints> createState() => _PharePointsEtat();
}

class _PharePointsEtat extends State<PharePoints>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lumieres = AnimationController(
    vsync: this,
    duration: AppMouvement.jeuPhrase,
  );
  final EcrituresPoints _ecritures = EcrituresPoints();
  bool _parti = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_parti) return;
    _parti = true;
    if (AppMouvement.mouvementReduit(context)) {
      _lumieres.value = 1;
    } else {
      _lumieres.forward();
    }
  }

  @override
  void didUpdateWidget(PharePoints ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.polices != widget.polices) setState(_ecritures.vider);
  }

  @override
  void dispose() {
    _lumieres.dispose();
    _ecritures.liberer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: <String>[
      for (final ResultatLettre r in widget.resultat)
        r.sue
            ? widget.nom(r.lettre)
            : '${widget.nom(r.lettre)}, ${widget.aRenforcer}',
    ].join('. '),
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _PeintrePhare(
          plan: widget.plan,
          marges: widget.marges,
          resultat: widget.resultat,
          nom: widget.nom,
          aRenforcer: widget.aRenforcer,
          titreADroite: widget.titreADroite,
          ecritures: _ecritures,
          lumieres: _lumieres,
          polices: widget.polices,
        ),
      ),
    ),
  );
}

class _PeintrePhare extends CustomPainter {
  _PeintrePhare({
    required this.plan,
    required this.marges,
    required this.resultat,
    required this.nom,
    required this.aRenforcer,
    required this.titreADroite,
    required this.ecritures,
    required this.lumieres,
    required this.polices,
  }) : super(repaint: lumieres);

  final int polices;

  final PlanPoints plan;
  final EdgeInsets marges;
  final List<ResultatLettre> resultat;
  final String Function(String lettre) nom;
  final String aRenforcer;
  final bool titreADroite;
  final EcrituresPoints ecritures;
  final Animation<double> lumieres;

  static const List<Color> _c = AppPaletteJeu.phare;
  static final Color _encre = AppPaletteJeu.lavande.onBackground;

  /// La hauteur d'un etage, dans le dessin.
  static const double _etage = 84;

  /// La fenetre d'un etage, depuis le milieu de sa base.
  static const Rect _fenetre = Rect.fromLTRB(-58, 7 - _etage, 58, 0);

  /// Ce qui reste libre au-dessus et au-dessous d'une lettre : un point au bord
  /// se perd dans le mur, et ghayn se lit « 'ayn ».
  static const double _air = 5;

  /// La taille des lettres : la plus grande ou toutes tiennent entieres dans
  /// leur fenetre, points compris. La meme pour les trois, comme sur la page.
  late final double _corps = resultat.fold(82, (double c, ResultatLettre r) {
    final (double haut, double bas) = EcrituresPoints.etendue(r.lettre);
    return math.min(c, (_fenetre.height - 2 * _air) / (bas - haut));
  });

  @override
  bool shouldRepaint(_PeintrePhare ancien) =>
      !identical(ancien.plan, plan) ||
      !identical(ancien.resultat, resultat) ||
      ancien.polices != polices ||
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
    final Rect place = plan.phare;
    final double u = place.height / PlanPoints.phareHaut;
    final double base = place.bottom;
    // La tour, un peu a droite : a gauche, les noms de ses etages.
    final double x = plan.tour;
    canvas
      ..save()
      ..clipRect(tout)
      ..drawRect(tout, Paint()..color = _c[0]);
    _etoiles(canvas, tout, base, x, u);
    final bool toutSu = resultat.every((ResultatLettre r) => r.sue);
    if (toutSu) {
      _faisceau(canvas, Offset(x, base - 326 * u), tout, u);
    }
    _port(canvas, tout, base, u);
    canvas
      ..translate(x, base)
      ..scale(u);
    _tour(canvas, toutSu);
    canvas.restore();
    for (int i = 0; i < resultat.length; i++) {
      _legende(
        canvas,
        resultat[i],
        Offset(x - 146 * u, base - (2 - i + 0.5) * _etage * u),
        place.left,
        u,
      );
    }
  }

  /// Des etoiles, jamais pres d'un mot : a cote d'une lettre, un point se
  /// lirait comme le sien.
  void _etoiles(Canvas canvas, Rect tout, double base, double x, double u) {
    final Paint blanc = Paint()..color = _c[4].withValues(alpha: 0.75);
    const double titre = 300;
    final List<Rect> mots = <Rect>[
      Rect.fromLTRB(
        titreADroite ? plan.taille.width - titre : tout.left,
        tout.top,
        titreADroite ? tout.right : titre,
        plan.barre + 12,
      ),
      // Sur un telephone couche, ce qu'ils disent se lit dans le ciel.
      if (plan.bulleBilal == null) plan.texte.inflate(4),
      Rect.fromLTRB(
        plan.phare.left - 40,
        base - 3 * _etage * u - 16,
        x + 170 * u,
        base,
      ),
    ];
    for (int i = 0; i < 26; i++) {
      final double a = (i * 0.7549 + 0.31) % 1, b = (i * 0.5698 + 0.17) % 1;
      final Offset e = Offset(
        tout.left + tout.width * a,
        tout.top + (base - tout.top) * 0.82 * b + 8,
      );
      if (mots.any((Rect r) => r.contains(e))) continue;
      canvas.drawCircle(e, 1.2 + 1.3 * ((i * 7) % 3) / 2, blanc);
    }
  }

  /// La lumiere de la grande lampe, vers le large.
  void _faisceau(Canvas canvas, Offset lampe, Rect tout, double u) {
    final double k = _part(3);
    if (k <= 0) return;
    canvas.drawPath(
      Path()
        ..moveTo(lampe.dx, lampe.dy)
        ..lineTo(tout.left, lampe.dy - (lampe.dx - tout.left) * 0.17)
        ..lineTo(tout.left, lampe.dy + (lampe.dx - tout.left) * 0.13)
        ..close(),
      Paint()
        ..color = AppPaletteJeu.lavande.background.withValues(alpha: 0.24 * k),
    );
  }

  /// La mer derriere lui, d'un bord a l'autre ; puis le quai ou il se tient.
  void _port(Canvas canvas, Rect tout, double base, double u) {
    final double long = 210 * u, creux = 6 * u;
    final Path mer = Path()..moveTo(tout.left, base - 34 * u);
    for (double a = tout.left; a < tout.right; a += long) {
      mer
        ..relativeQuadraticBezierTo(long / 4, -creux, long / 2, 0)
        ..relativeQuadraticBezierTo(long / 4, creux, long / 2, 0);
    }
    mer
      ..lineTo(tout.right + long, tout.bottom)
      ..lineTo(tout.left, tout.bottom)
      ..close();
    canvas
      ..drawPath(mer, Paint()..color = _c[1])
      ..drawRect(
        Rect.fromLTRB(tout.left, base - 2 * u, tout.right, tout.bottom),
        Paint()..color = _c[2],
      )
      ..drawRect(
        Rect.fromLTRB(tout.left, base - 2 * u, tout.right, base + 5 * u),
        Paint()..color = _c[3],
      );
  }

  /// De 0 a 1 : la lumiere de rang [i] s'allume, l'une apres l'autre.
  double _part(int i) =>
      ((lumieres.value - i * 0.22) / 0.3).clamp(0, 1).toDouble();

  void _tour(Canvas canvas, bool toutSu) {
    final Paint p = Paint();
    for (int e = 0; e < 3; e++) {
      final double y = -e * _etage;
      final double l0 = 262 - e * 11, l1 = l0 - 11;
      canvas.drawPath(
        Path()
          ..moveTo(-l0 / 2, y)
          ..lineTo(l0 / 2, y)
          ..lineTo(l1 / 2, y - _etage)
          ..lineTo(-l1 / 2, y - _etage)
          ..close(),
        p..color = e.isOdd ? _c[5] : _c[4],
      );
      // La premiere lettre est en haut.
      final int i = 2 - e;
      if (i >= resultat.length) continue;
      final ResultatLettre r = resultat[i];
      final double feu = r.sue ? _part(e) : 0;
      final Rect f = _fenetre.translate(0, y);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          f,
          topLeft: const Radius.circular(40),
          topRight: const Radius.circular(40),
        ),
        p..color = Color.lerp(_c[0], _c[6], feu)!,
      );
      // Son dessin entier, points compris, au milieu de la fenetre.
      final (double haut, double bas) = EcrituresPoints.etendue(r.lettre);
      canvas
        ..save()
        ..translate(0, f.center.dy - (haut + bas) / 2 * _corps);
      final Color encre = feu > 0.5 ? _encre : _c[4];
      if (r.lettre.length > 1) {
        ecritures.peindreMot(canvas, r.lettre, _corps, encre, f.width - 12);
      } else {
        ecritures.peindreLettre(canvas, r.lettre, _corps, encre, points: true);
      }
      canvas.restore();
    }
    const double h = -3 * _etage;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-124, h - 13, 124, h),
          const Radius.circular(5),
        ),
        p..color = _c[4],
      )
      ..drawRect(const Rect.fromLTRB(-47, h - 82, 47, h - 13), p..color = _c[4])
      ..drawRect(const Rect.fromLTRB(-39, h - 74, 39, h - 13), p..color = _c[2])
      ..drawCircle(
        const Offset(0, h - 45),
        21,
        p..color = Color.lerp(_c[3], _c[7], toutSu ? _part(3) : 0)!,
      )
      ..drawPath(
        Path()
          ..moveTo(-66, h - 80)
          ..arcToPoint(
            const Offset(66, h - 80),
            radius: const Radius.elliptical(66, 54),
          )
          ..close(),
        p..color = _c[5],
      )
      ..drawCircle(const Offset(0, h - 139), 7, p..color = _c[4]);
  }

  /// Le nom de l'etage ; dessous, « A renforcer » quand il est eteint.
  void _legende(
    Canvas canvas,
    ResultatLettre r,
    Offset bord,
    double gauche,
    double u,
  ) {
    final TextPainter n = ecritures.nom(nom(r.lettre), _c[4]);
    final TextPainter? m = r.sue
        ? null
        : ecritures.nom(aRenforcer, AppPaletteJeu.lavande.background);
    final double permis = bord.dx - gauche;
    void ecrire(TextPainter t, double corps, double y) {
      final double k = math.min(corps / 100, permis / t.width);
      canvas
        ..save()
        ..translate(bord.dx - t.width * k, y - t.height * k / 2)
        ..scale(k);
      t.paint(canvas, Offset.zero);
      canvas.restore();
    }

    final double corps = (30 * u).clamp(16, 60).toDouble();
    if (m == null) {
      ecrire(n, corps, bord.dy);
      return;
    }
    ecrire(n, corps, bord.dy - corps * 0.48);
    ecrire(m, corps * 0.62, bord.dy + corps * 0.52);
  }
}
