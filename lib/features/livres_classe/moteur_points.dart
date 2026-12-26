import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../core/livres_classe/partie_points.dart';
import 'plan_points.dart';

/// Une valeur qui rejoint sa cible comme un ressort. On change la cible quand
/// on veut : rien ne saute, rien ne casse.
class Ressort {
  /// Cree un ressort au repos sur [valeur]. [vivacite] : a quelle vitesse ;
  /// [retenue] : 1 sans rebond, moins avec.
  Ressort(this.valeur, [this.vivacite = 14, this.retenue = 0.82])
    : cible = valeur;

  /// Ou il est.
  double valeur;

  /// Ou il va.
  double cible;

  /// Son elan.
  double elan = 0;

  /// La vivacite.
  double vivacite;

  /// La retenue.
  double retenue;

  /// Vrai quand il ne bouge plus.
  bool get repos => valeur == cible && elan == 0;

  /// Le pose sur [v], sans mouvement.
  void poser(double v) {
    valeur = cible = v;
    elan = 0;
  }

  /// Avance de [dt] secondes.
  void avancer(double dt) {
    if (repos) return;
    final int n = math.max(1, (dt / 0.008).ceil());
    final double h = dt / n;
    for (int i = 0; i < n; i++) {
      elan +=
          (-vivacite * vivacite * (valeur - cible) -
              2 * retenue * vivacite * elan) *
          h;
      valeur += elan * h;
    }
    if ((valeur - cible).abs() < 0.01 && elan.abs() < 0.05) poser(cible);
  }
}

/// Une chose de la scene : sa place, sa taille, son angle.
sealed class CorpsPoints {
  CorpsPoints(Offset p, double taille)
    : x = Ressort(p.dx),
      y = Ressort(p.dy),
      taille = Ressort(taille, 16, 0.7);

  /// L'abscisse.
  final Ressort x;

  /// L'ordonnee.
  final Ressort y;

  /// Le cadratin d'une lettre, le rayon d'un point.
  final Ressort taille;

  /// L'angle, en degres.
  final Ressort angle = Ressort(0, 13, 0.7);

  /// L'opacite.
  final Ressort opacite = Ressort(1, 16, 1);

  /// Ce que la mer ajoute.
  Offset _houle = Offset.zero;
  double _roulis = 0;

  /// Ou elle est.
  Offset get place => Offset(x.valeur, y.valeur) + _houle;

  /// Son angle, en radians.
  double get radians => (angle.valeur + _roulis) * math.pi / 180;

  Iterable<Ressort> get _ressorts => <Ressort>[x, y, taille, angle, opacite];

  /// Vrai quand rien n'y bouge.
  bool get repos => _ressorts.every((Ressort r) => r.repos);

  /// L'envoie en [p].
  void vers(Offset p, {double? taille, double? vivacite, double? retenue}) {
    x.cible = p.dx;
    y.cible = p.dy;
    if (taille != null) this.taille.cible = taille;
    if (vivacite != null) x.vivacite = y.vivacite = vivacite;
    if (retenue != null) x.retenue = y.retenue = retenue;
  }

  /// Un petit saut.
  void bondir([double force = 1]) => taille.elan += taille.valeur * 4.2 * force;
}

/// Une lettre de la scene.
class LettrePoints extends CorpsPoints {
  /// Cree la lettre de rang [rang].
  LettrePoints(this.rang, super.p, super.taille);

  /// Son rang dans la partie.
  final int rang;

  /// Un non de la tete : jamais de rouge, jamais de croix. Elle penche plus
  /// qu'elle ne bouge : pres du bord, elle ne sort pas de l'ecran.
  void refuser() {
    angle.elan += 210;
    x.elan += taille.valeur * 0.35;
  }

  /// Une place de la lettre ([dx], [dy] en cadratins), dans la scene.
  Offset point(double dx, double dy) {
    final double a = radians, k = taille.valeur;
    return place +
        Offset(
          (dx * math.cos(a) - dy * math.sin(a)) * k,
          (dx * math.sin(a) + dy * math.cos(a)) * k,
        );
  }
}

/// Un point : dans la reserve, sur une lettre, ou sous le doigt.
class PointPoints extends CorpsPoints {
  /// Cree le point de rang [rang].
  PointPoints(this.rang, super.p, super.taille) {
    x
      ..vivacite = 17
      ..retenue = 0.66;
    y
      ..vivacite = 17
      ..retenue = 0.66;
  }

  /// Son rang dans la partie.
  final int rang;
}

/// Une goutte, ou un eclat : elle part, retombe, s'efface.
class GouttePoints {
  /// Cree une goutte.
  GouttePoints(
    this.place,
    this.elan,
    this.rayon,
    this.duree, {
    required this.fond,
    required this.droite,
  });

  /// Plus bas, ou plus a droite, elle disparait : sur un nom, elle se lirait
  /// comme un accent.
  final double fond;

  /// Voir [fond].
  final double droite;

  /// Ou elle est.
  Offset place;

  /// Son elan.
  Offset elan;

  /// Son rayon.
  final double rayon;

  /// Combien elle dure, en secondes.
  final double duree;

  /// Son age.
  double age = 0;
}

/// Ou sont les lettres.
enum ArrangementPoints {
  /// Pas encore la.
  dehors,

  /// Cote a cote.
  rangee,

  /// L'une sur l'autre : c'est le meme dessin.
  superposees,

  /// Une seule devant, les autres au large.
  seule,

  /// Reparties.
  parties,
}

/// Ce qui bouge dans le jeu « Les points » : les lettres, leurs points, les
/// gouttes, la main qui montre. Porte de la maquette
/// (`outils/supports-vivants/moteur/scene.ts`), en pixels de l'ecran.
///
/// Il ne decide de rien : la partie dit ou est chaque point
/// ([PartiePoints.pose]), le plan dit ou sont les places ([PlanPoints]) ; lui
/// conduit chaque chose de l'une a l'autre.
class MoteurPoints extends ChangeNotifier {
  /// Cree la scene de [lettres]. [berce] : les lettres flottent ; [calme] :
  /// l'appareil demande moins d'animations, tout arrive d'un coup.
  MoteurPoints(
    List<String> lettres,
    PlanPoints plan, {
    required this.berce,
    this.calme = false,
    math.Random? hasard,
  }) : partie = PartiePoints(lettres),
       _plan = plan,
       _hasard = hasard ?? math.Random() {
    this.lettres = <LettrePoints>[
      for (int i = 0; i < lettres.length; i++)
        LettrePoints(i, _placeLettre(i), _tailleLettre(i)),
    ];
    points = <PointPoints>[
      for (int i = 0; i < partie.total; i++)
        PointPoints(i, Offset.zero, plan.rayon),
    ];
    _installer();
  }

  /// La partie.
  PartiePoints partie;

  /// Vrai : les lettres flottent sur l'eau.
  final bool berce;

  /// Vrai : pas d'animation.
  final bool calme;

  final math.Random _hasard;
  PlanPoints _plan;

  /// Les lettres.
  late final List<LettrePoints> lettres;

  /// Leurs points.
  late final List<PointPoints> points;

  /// Les gouttes.
  final List<GouttePoints> gouttes = <GouttePoints>[];

  /// Ou sont les lettres.
  ArrangementPoints arrangement = ArrangementPoints.dehors;

  /// Celle qui est devant ([ArrangementPoints.seule]).
  int devant = 0;

  /// Vrai tant que les lettres ont leurs points, au debut.
  bool entieres = true;

  /// Les lettres dont le nom se lit.
  final Set<int> nommees = <int>{};

  /// Le point que tient le doigt.
  int? tenu;

  /// Ou le doigt le lacherait.
  PosePoint? vise;

  /// Le souffle qui emporte les points : de 0 a 1, ou `null`.
  double? souffle;

  /// Le geste que montre la main ; `null` : elle n'est pas la.
  GesteMontre? geste;

  double _temps = 0;

  /// De combien la houle fait descendre une lettre, en cadratins.
  static const double _creux = 9 / 330;

  /// 1 : chacune sur sa vague. 0 : toutes sur la meme, quand elles sont l'une
  /// sur l'autre, pour qu'on voie un seul dessin.
  final Ressort _vagues = Ressort(1, 6, 1);

  /// Le temps qui a passe, en secondes : pour la mer. Sans animation, rien ne
  /// met l'horloge en marche : la mer et les nuages restent ou ils sont.
  double get temps => _temps;

  /// 1 : des nuages passent. 0 : le ciel est vide, pour qu'on ne regarde que
  /// la lettre a faire et celles qui attendent.
  double get nuages => _nuages.valeur.clamp(0, 1).toDouble();
  final Ressort _nuages = Ressort(1, 5, 1);

  /// Ou en est le soleil : 0, haut dans le ciel ; 1, couche. Il descend pendant
  /// la partie, lentement ; la nuit tombee, le phare s'allume.
  double get soleil => _soleil.valeur.clamp(0, 1).toDouble();
  final Ressort _soleil = Ressort(0, 1.6, 1);

  /// Le soleil va jusqu'a [k] ; sans animation, il y est tout de suite.
  set soleil(double k) {
    if (!calme) {
      _soleil.cible = k;
      return;
    }
    _soleil.poser(k);
    notifyListeners();
  }

  /// Le plan de l'ecran ; tout s'y rend.
  PlanPoints get plan => _plan;
  set plan(PlanPoints p) {
    if (identical(p, _plan)) return;
    _plan = p;
    _bouger();
  }

  /// Vrai quand rien ne bouge : l'horloge peut s'arreter.
  bool get repos =>
      (!berce || calme) &&
      gouttes.isEmpty &&
      souffle == null &&
      geste == null &&
      lettres.every((LettrePoints l) => l.repos) &&
      points.every((PointPoints p) => p.repos);

  // ───────── Ce que l'histoire demande ─────────

  /// Range les lettres comme [a].
  void ranger(ArrangementPoints a, {int? devant}) {
    arrangement = a;
    if (devant != null) this.devant = devant;
    for (final LettrePoints l in lettres) {
      l.x.vivacite = l.y.vivacite = switch (a) {
        ArrangementPoints.rangee => 6,
        ArrangementPoints.parties => 3,
        _ => 8,
      };
      l.x.retenue = l.y.retenue = 0.9;
    }
    _bouger();
  }

  /// Les points quittent leurs lettres et tombent dans la reserve ; une
  /// nouvelle partie commence. [vent] : ils s'envolent (l'eternuement).
  void envoler({required bool vent}) {
    partie = PartiePoints(partie.lettres);
    entieres = false;
    nommees.clear();
    if (vent && !calme) {
      souffle = 0;
      for (final PointPoints p in points) {
        final double u = _plan.em / 330;
        p.x
          ..vivacite = 7
          ..retenue = 0.42
          ..elan = _entre(-2600, 2600) * u;
        p.y
          ..vivacite = 7
          ..retenue = 0.42
          ..elan = _entre(-3200, -1900) * u;
      }
      for (final LettrePoints l in lettres) {
        l.x.elan -= 240 * _plan.em / 330;
        l.angle.elan += _entre(-160, 60);
      }
    } else {
      for (final PointPoints p in points) {
        p.x
          ..vivacite = 9
          ..retenue = 0.8;
        p.y
          ..vivacite = 9
          ..retenue = 0.8;
      }
    }
    _bouger();
  }

  /// Montre le nom d'une lettre, ou de toutes.
  void nommer({int? lettre, bool tout = false}) {
    if (lettre != null) nommees.add(lettre);
    if (tout) {
      nommees.addAll(<int>[for (int i = 0; i < lettres.length; i++) i]);
    }
    notifyListeners();
  }

  /// Un nouveau tirage des memes lettres, entieres : elles attendent dehors.
  void recommencer(List<String> ordre) {
    assert(
      setEquals(ordre.toSet(), partie.lettres.toSet()),
      'les memes lettres, dans un autre ordre',
    );
    partie = PartiePoints(ordre);
    entieres = true;
    nommees.clear();
    tenu = null;
    vise = null;
    geste = null;
    arrangement = ArrangementPoints.dehors;
    _soleil.poser(0);
    _installer();
  }

  /// Montre comment poser un point sur la lettre [lettre] ; [fois] : combien de
  /// fois la main le refait.
  void montrer(int lettre, {int fois = 2}) {
    final int? point = partie.aMontrer;
    if (point == null) return;
    final FormeLettre f = partie.formes[lettre];
    if (calme) {
      // Sans animation : la place s'eclaire, et reste eclairee.
      vise = (lettre: lettre, zone: f.zone);
      notifyListeners();
      return;
    }
    final int deja = partie.points(lettre, f.zone).length;
    final (double x, double y) = f.place(f.zone, deja + 1, deja);
    geste = GesteMontre(
      de: () => points[point].place,
      vers: () => lettres[lettre].point(x, y),
      // Au creux de la vague, sans la suivre : la main ne tremble pas.
      couche: () => _plan.coucher(
        _placeLettre(lettre).dy +
            (y + (berce ? _creux : 0)) * _tailleLettre(lettre),
      ),
      fois: fois,
    );
    notifyListeners();
  }

  /// La main s'en va.
  void cacherMain() {
    if (geste == null && (vise == null || tenu != null)) return;
    geste = null;
    if (tenu == null) vise = null;
    notifyListeners();
  }

  /// Des gouttes, autour de [p].
  void eclabousser(Offset p, {int nombre = 9, double force = 1}) {
    if (calme) return;
    final double u = _plan.em / 330;
    final bool nomACote =
        arrangement == ArrangementPoints.seule && !_plan.nomDessous;
    for (int i = 0; i < nombre; i++) {
      final double a = -math.pi * (0.1 + 0.8 * (i + 0.5) / nombre);
      final double v = _entre(420, 760) * force * u;
      gouttes.add(
        GouttePoints(
          p,
          Offset(math.cos(a), math.sin(a)) * v,
          _entre(5, 11) * u,
          _entre(0.5, 0.8),
          fond: p.dy + 0.36 * _plan.em,
          droite: nomACote
              ? p.dx + (partie.formes[devant].corps.$3 + 0.08) * _plan.emSeule
              : double.infinity,
        ),
      );
    }
    notifyListeners();
  }

  // ───────── Sous le doigt ─────────

  /// Le point sous le doigt : un point libre d'abord, puis un point pose sur
  /// une lettre pas finie.
  int? pointSous(Offset doigt) {
    if (entieres) return null;
    int? pres;
    double au = double.infinity;
    for (final PointPoints p in points) {
      final PosePoint? pose = partie.pose(p.rang);
      if (pose != null && partie.finie(pose.lettre)) continue;
      final double portee = pose == null
          ? math.max(30, p.taille.valeur * 1.6)
          : math.max(24, p.taille.valeur * 1.6);
      final double d = (p.place - doigt).distance;
      if (d < portee && d < au) {
        pres = p.rang;
        au = d;
      }
    }
    return pres;
  }

  /// Le doigt prend le point [point].
  void prendre(int point) {
    cacherMain();
    tenu = point;
    points[point]
      ..x.vivacite = 34
      ..x.retenue = 0.9
      ..y.vivacite = 34
      ..y.retenue = 0.9;
    // Pris, il grossit : on voit qu'on le tient.
    points[point].taille.cible = _plan.rayon * grossi;
    _bouger();
  }

  /// Ce que gagne un point qu'on tient.
  static const double grossi = 1.35;

  /// Le doigt bouge : le point suit, un peu au-dessus de lui.
  void suivre(Offset doigt, {required bool souris}) {
    final int? p = tenu;
    if (p == null) return;
    if (partie.pose(p) != null) partie.rendre(p);
    final Offset ou = _sousLeDoigt(doigt, souris: souris);
    points[p]
      ..x.cible = ou.dx
      ..y.cible = ou.dy;
    if (calme) {
      points[p]
        ..x.poser(ou.dx)
        ..y.poser(ou.dy);
    }
    vise = zoneSous(ou);
    _bouger();
  }

  /// Le doigt lache ; rend la place visee, ou `null`. C'est a l'histoire de
  /// poser le point, ou de le rendre ([rentrer]).
  PosePoint? lacher(Offset doigt, {required bool souris}) {
    vise = null;
    final PosePoint? point = zoneSous(_sousLeDoigt(doigt, souris: souris));
    if (point != null) return point;
    // Le doigt est sur la bonne place, et le point, au-dessus de lui, un peu
    // plus haut : il se pose. Une erreur, elle, se voit : le point y touche.
    final PosePoint? sous = zoneSous(doigt);
    return sous != null && partie.attend(sous) ? sous : null;
  }

  /// Le point que tenait le doigt n'est plus tenu.
  void liberer() {
    final int? p = tenu;
    if (p == null) return;
    tenu = null;
    points[p]
      ..x.vivacite = 13
      ..x.retenue = 0.66
      ..y.vivacite = 13
      ..y.retenue = 0.66;
    _bouger();
  }

  /// Un point au doigt se voit au-dessus du doigt ; sous une souris, dessous.
  /// Au bord de l'ecran, il reste entier.
  Offset _sousLeDoigt(Offset doigt, {required bool souris}) {
    final Offset ou = souris ? doigt : doigt - Offset(0, _plan.rayon + 14);
    final double r = _plan.rayon * grossi + 2;
    return Offset(
      ou.dx.clamp(r, _plan.taille.width - r).toDouble(),
      ou.dy.clamp(r, _plan.taille.height - r).toDouble(),
    );
  }

  /// La place des points d'une lettre, de ce cote : ce qui s'eclaire quand on
  /// en porte un.
  Rect placeDesPoints(int lettre, ZonePoints zone) {
    final LettrePoints l = lettres[lettre];
    final (double x, double y) = partie.formes[lettre].place(zone, 1, 0);
    final double em = l.taille.valeur;
    return Rect.fromCenter(
      center: l.point(x, y),
      width: em * 0.5,
      height: em * (zone == ZonePoints.dessus ? 0.34 : 0.26),
    );
  }

  /// La lettre pas finie, et le cote, que touche un point tenu en [p] : le corps
  /// de la lettre, ou la place de ses points. Plus loin, il ne repond a rien.
  PosePoint? zoneSous(Offset p) {
    if (entieres) return null;
    PosePoint? pres;
    double au = _plan.rayon * grossi, milieu = double.infinity;
    for (final LettrePoints l in lettres) {
      if (partie.finie(l.rang) ||
          (arrangement == ArrangementPoints.seule && l.rang != devant)) {
        continue;
      }
      final FormeLettre f = partie.formes[l.rang];
      final double k = l.taille.valeur;
      final Rect corps = Rect.fromLTRB(
        l.place.dx + f.corps.$1 * k,
        l.place.dy + f.corps.$2 * k,
        l.place.dx + f.corps.$3 * k,
        l.place.dy + f.corps.$4 * k,
      );
      final double d = <Rect>[
        corps,
        for (final ZonePoints z in ZonePoints.values) placeDesPoints(l.rang, z),
      ].map((Rect r) => _ecart(r, p)).reduce(math.min);
      final double m = (p.dx - l.place.dx).abs();
      if (d > au || d == au && m >= milieu) continue;
      (au, milieu) = (d, m);
      pres = (
        lettre: l.rang,
        zone: p.dy < l.place.dy + f.seuil * k
            ? ZonePoints.dessus
            : ZonePoints.dessous,
      );
    }
    return pres;
  }

  /// De combien [p] est hors de [r].
  static double _ecart(Rect r, Offset p) => Offset(
    math.max(0, math.max(r.left - p.dx, p.dx - r.right)),
    math.max(0, math.max(r.top - p.dy, p.dy - r.bottom)),
  ).distance;

  // ───────── L'horloge ─────────

  /// Quelque chose a change de place.
  void _bouger() {
    _viser();
    if (calme) {
      _installer();
      _nuages.poser(arrangement == ArrangementPoints.seule ? 0 : 1);
    }
    notifyListeners();
  }

  /// Pose tout a sa place, sans mouvement : les lettres, puis leurs points,
  /// qui se mesurent sur elles.
  void _installer() {
    for (final List<CorpsPoints> rang in <List<CorpsPoints>>[lettres, points]) {
      _viser();
      for (final CorpsPoints c in rang) {
        for (final Ressort r in c._ressorts) {
          r.poser(r.cible);
        }
      }
    }
  }

  /// La partie a change : chaque point va ou elle le dit.
  void suivrePartie() => _bouger();

  Offset _placeLettre(int i) {
    final int n = partie.lettres.length;
    return switch (arrangement) {
      ArrangementPoints.dehors => Offset(
        berce ? -_plan.em * (1.2 + i) : _plan.lettre(i, n).dx,
        _plan.lettre(i, n).dy + (berce ? 0 : _plan.em * 0.3),
      ),
      ArrangementPoints.rangee => _plan.lettre(i, n),
      ArrangementPoints.superposees => _plan.ensemble,
      ArrangementPoints.seule =>
        i == devant ? _plan.seule : _plan.auLarge(i, n, devant),
      ArrangementPoints.parties =>
        _plan.lettre(i, n) +
            (berce
                ? Offset(_plan.taille.width * 1.2, 0)
                : Offset(0, -_plan.em)),
    };
  }

  double _tailleLettre(int i) => switch (arrangement) {
    ArrangementPoints.superposees => _plan.em * 1.12,
    ArrangementPoints.seule => i == devant ? _plan.emSeule : _plan.emLoin,
    _ => _plan.em,
  };

  /// A qui est le point, au debut : aux lettres, dans l'ordre.
  PosePoint _chezLui(int point) {
    int reste = point;
    for (int i = 0; i < partie.formes.length; i++) {
      final FormeLettre f = partie.formes[i];
      if (reste < f.nombre) return (lettre: i, zone: f.zone);
      reste -= f.nombre;
    }
    throw RangeError.index(point, points);
  }

  int _rangChezLui(int point) {
    int reste = point;
    for (final FormeLettre f in partie.formes) {
      if (reste < f.nombre) return reste;
      reste -= f.nombre;
    }
    return 0;
  }

  /// Donne a chaque chose sa cible.
  void _viser() {
    for (final LettrePoints l in lettres) {
      final Offset p = _placeLettre(l.rang);
      l.x.cible = p.dx;
      l.y.cible = p.dy;
      l.taille.cible = _tailleLettre(l.rang);
      l.opacite.cible = switch (arrangement) {
        ArrangementPoints.dehors => 0,
        ArrangementPoints.parties => berce ? 1 : 0,
        _ => 1,
      };
    }
    _viserPoints();
  }

  void _viserPoints() {
    for (final PointPoints p in points) {
      if (p.rang == tenu) continue;
      final PosePoint? pose = entieres ? _chezLui(p.rang) : partie.pose(p.rang);
      if (pose == null) {
        final Offset m = _plan.maison(p.rang);
        p.x.cible = m.dx;
        p.y.cible = m.dy;
        p.taille.cible = _plan.rayon;
        p.opacite.cible = arrangement == ArrangementPoints.parties ? 0 : 1;
        continue;
      }
      final LettrePoints l = lettres[pose.lettre];
      final FormeLettre f = partie.formes[pose.lettre];
      final List<int> avec = entieres
          ? List<int>.generate(f.nombre, (int i) => i)
          : partie.points(pose.lettre, pose.zone);
      final int rang = entieres ? _rangChezLui(p.rang) : avec.indexOf(p.rang);
      final (double dx, double dy) = f.place(pose.zone, avec.length, rang);
      final Offset ou = l.point(dx, dy);
      p.x.cible = ou.dx;
      p.y.cible = ou.dy;
      p.taille.cible = FormeLettre.rayon * l.taille.valeur;
      p.opacite.cible = l.opacite.cible;
      // Un point pose tient a sa lettre : il la suit sans trainer.
      final bool tient = entieres || (ou - p.place).distance < l.taille.valeur;
      if (tient && p.x.vivacite < 24) {
        p.x
          ..vivacite = 24
          ..retenue = 0.7;
        p.y
          ..vivacite = 24
          ..retenue = 0.7;
      }
    }
  }

  /// Avance la scene de [dt] secondes.
  void avancer(double dt) {
    final double pas = dt.clamp(0.001, 0.05).toDouble();
    _temps += pas;
    _vagues
      ..cible = arrangement == ArrangementPoints.superposees ? 0 : 1
      ..avancer(pas);
    _nuages
      ..cible = arrangement == ArrangementPoints.seule ? 0 : 1
      ..avancer(pas);
    _soleil.avancer(pas);
    for (final LettrePoints l in lettres) {
      for (final Ressort r in l._ressorts) {
        r.avancer(pas);
      }
      if (berce && !calme) {
        final double phase = 1.7 * l.rang * _vagues.valeur;
        final double u = l.taille.valeur / 330;
        l
          .._houle = Offset(
            math.sin(_temps * 0.55 + phase) * 5 * u,
            math.sin(_temps * 1.35 + phase) * _creux * l.taille.valeur,
          )
          .._roulis = math.sin(_temps * 1.05 + phase * 1.7) * 2.6;
      }
    }
    _viserPoints();
    for (final PointPoints p in points) {
      final PosePoint? pose = entieres
          ? _chezLui(p.rang)
          : p.rang == tenu
          ? null
          : partie.pose(p.rang);
      for (final Ressort r in p._ressorts) {
        r.avancer(pas);
      }
      if (pose == null && p.rang != tenu) _rebondir(p);
      // Attache a une lettre entiere, il fait corps avec elle.
      if (pose != null &&
          (entieres || partie.finie(pose.lettre)) &&
          (Offset(p.x.cible, p.y.cible) - Offset(p.x.valeur, p.y.valeur))
                  .distance <
              lettres[pose.lettre].taille.valeur * 0.06) {
        p.x.poser(p.x.cible);
        p.y.poser(p.y.cible);
      }
    }
    final double gravite = 2100 * _plan.em / 330;
    for (final GouttePoints g in gouttes) {
      g
        ..age += pas
        ..elan += Offset(0, gravite * pas)
        ..place += g.elan * pas;
    }
    gouttes.removeWhere(
      (GouttePoints g) =>
          g.age >= g.duree || g.place.dy > g.fond || g.place.dx > g.droite,
    );
    if (souffle case final double s) {
      souffle = s + pas / 0.9 >= 1 ? null : s + pas / 0.9;
    }
    if (geste case final GesteMontre g) {
      if (!g.avancer(pas, _plan.em / 330)) geste = null;
    }
    notifyListeners();
  }

  /// Un point libre reste a l'ecran : il rebondit sur le sol et sur les cotes.
  void _rebondir(PointPoints p) {
    final double r = p.taille.valeur + 2;
    void entre(Ressort v, double min, double max) {
      if (v.valeur >= min && v.valeur <= max) return;
      v
        ..valeur = v.valeur.clamp(min, max).toDouble()
        ..elan *= -0.45;
    }

    entre(p.x, r, _plan.taille.width - r);
    entre(p.y, r, _plan.taille.height - r);
  }

  double _entre(double a, double b) => a + _hasard.nextDouble() * (b - a);
}

/// La main qui montre : elle vient, prend un point, le porte, s'en va ; une ou
/// deux fois.
class GesteMontre {
  /// Cree le geste, de [de] a [vers].
  GesteMontre({
    required this.de,
    required this.vers,
    required this.couche,
    this.fois = 2,
  });

  /// D'ou elle part.
  final ValueGetter<Offset> de;

  /// Ou elle va.
  final ValueGetter<Offset> vers;

  /// De combien elle se couche en y allant ([PlanPoints.coucher]).
  final ValueGetter<double> couche;

  /// Combien de fois.
  final int fois;

  int _tour = 0;
  double _t = 0;

  /// Le bout de l'index.
  Offset bout = Offset.zero;

  /// De combien elle est couchee, en radians.
  double angle = 0;

  /// Son opacite.
  double opacite = 0;

  /// De 0 a 1 : elle appuie.
  double appui = 0;

  static const double _vient = 0.45, _prend = 0.25, _pose = 0.35, _part = 0.35;

  /// Avance ; faux quand elle a fini.
  bool avancer(double dt, double unite) {
    _t += dt;
    final Offset a = de(), b = vers();
    final double porte = ((b - a).distance / (760 * unite))
        .clamp(0.6, 1.5)
        .toDouble();
    double t = _t;
    if (t < _vient) {
      final double k = _lisse(t / _vient);
      bout = a + const Offset(58, 88) * unite * (1 - k);
      angle = 0;
      opacite = k;
      appui = 0;
      return true;
    }
    t -= _vient;
    if (t < _prend) {
      bout = a;
      opacite = 1;
      appui = _lisse(t / _prend);
      return true;
    }
    t -= _prend;
    if (t < porte) {
      final double k = _lisse(t / porte);
      bout = Offset.lerp(a, b, k)!;
      angle = couche() * k;
      appui = 1;
      return true;
    }
    t -= porte;
    if (t < _pose) {
      bout = b;
      angle = couche();
      appui = 1 - _lisse(t / _pose);
      return true;
    }
    t -= _pose;
    if (t < _part) {
      bout = b;
      opacite = 1 - _lisse(t / _part);
      return true;
    }
    _t = 0;
    _tour++;
    return _tour < fois;
  }

  static double _lisse(double v) {
    final double t = v.clamp(0, 1).toDouble();
    return t * t * (3 - 2 * t);
  }
}
