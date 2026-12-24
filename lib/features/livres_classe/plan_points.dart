import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../core/livres_classe/partie_points.dart';
import '../../core/theme/app_gabarit.dart';

/// Les quatre facons de composer la scene du jeu « Les points ».
///
/// Directeur, 24/12/2026 : « pour chaque appareil, les elements doivent etre
/// dessines pour cet appareil, pas adaptes […] surtout pour les tablettes […]
/// rien ne doit deborder ». Aucune n'est l'autre etiree : ce qui change, c'est
/// ou se tiennent Bilal et Khadija, ou l'on lit, et ce que gagnent les lettres.
enum FormePoints {
  /// Telephone debout : la mer en haut ; dessous, ce qu'on lit, puis Bilal et
  /// Khadija cote a cote.
  telephone,

  /// Telephone couche : ce qu'on lit passe dans la barre du haut, les deux
  /// personnages dans les coins ; toute la hauteur va aux lettres.
  telephoneCouche,

  /// Tablette debout : la mer prend les deux tiers ; Khadija a gauche, Bilal a
  /// droite, et ce qu'on lit entre eux.
  tabletteDebout,

  /// Tablette couchee, ordinateur : la mer va d'un bord a l'autre ; Khadija et
  /// Bilal se tiennent chacun d'un cote, leur bulle au-dessus d'eux ; la
  /// consigne, en haut, ne quitte jamais l'ecran.
  large,
}

/// Ou va chaque chose, pour un ecran donne. Rien d'autre ne calcule une place.
class PlanPoints {
  PlanPoints._({
    required this.forme,
    required this.taille,
    required this.bas,
    required this.barre,
    required this.sol,
    required this.horizon,
    required this.zone,
    required this.em,
    required this.ligne,
    required this.emSeule,
    required this.seule,
    required this.emLoin,
    required this.loin,
    required this.rayon,
    required this.reserve,
    required this.khadija,
    required this.bilal,
    required this.texte,
    required this.bulleKhadija,
    required this.bulleBilal,
    required this.corpsTexte,
  });

  /// Compose la scene d'un ecran de [taille] (les marges du systeme deja
  /// retirees). [bas] : la marge du bas, ou les personnages se tiennent
  /// aussi ; rien d'autre n'y va.
  factory PlanPoints(Size taille, {double bas = 0}) {
    final double l = taille.width, h = taille.height;
    final FormePoints forme = l > h
        ? (h < AppGabarit.hauteurMinEpingle * 0.9
              ? FormePoints.telephoneCouche
              : FormePoints.large)
        : l < AppGabarit.seuilTablette
        ? FormePoints.telephone
        : FormePoints.tabletteDebout;
    return switch (forme) {
      FormePoints.telephone => _telephone(taille, bas),
      FormePoints.telephoneCouche => _couche(taille, bas),
      FormePoints.tabletteDebout => _debout(taille, bas),
      FormePoints.large => _large(taille, bas),
    };
  }

  /// L'arche d'un personnage, dans son dessin : 470 de large, et les 697
  /// premiers de ses 750 de haut ; le bas passe sous le bord de l'ecran.
  static const double rapportArche = 470 / 697;

  /// Ce que ses mains ouvertes prennent de plus que l'arche, de chaque cote ;
  /// et ce que son trait prend au-dessus d'elle.
  static const double _mains = 65 / 470, _trait = 35 / 470;

  /// Une lettre haute et son nom dessous tiennent dans cette part de
  /// cadratin : 0,72 au-dessus de la ligne (le point du ghayn), 0,86 dessous.
  static const double _haut = 0.72, _bas = 0.86;

  /// Trois lettres et l'air entre elles.
  static const double _trois = 2.72;

  static PlanPoints _telephone(Size t, double bas) {
    final double l = t.width, h = t.height;
    const double barre = 56;
    final double panneau = (h * 0.41).clamp(206, 350).toDouble();
    final double sol = h - panneau;
    final double texte = math.max(84, panneau * 0.31);
    // Les deux, mains ouvertes, tiennent cote a cote dans l'ecran.
    final double arche = math.min(panneau + bas - texte - 10, l * 0.58);
    Rect portrait(double x) => Rect.fromLTWH(
      x - arche * rapportArche / 2,
      h + bas - arche,
      arche * rapportArche,
      arche,
    );
    return _composer(
      forme: FormePoints.telephone,
      taille: t,
      bas: bas,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(8, barre, l - 8, sol),
      plafond: l * 0.36,
      khadija: portrait(l * 0.255),
      bilal: portrait(l * 0.745),
      texte: Rect.fromLTRB(12, sol + 6, l - 12, sol + texte),
      corpsTexte: l < 380 ? 17 : 19,
    );
  }

  static PlanPoints _couche(Size t, double bas) {
    final double l = t.width, h = t.height;
    const double barre = 56;
    final double arche = (h * 0.44).clamp(110, 200).toDouble();
    final double large = arche * rapportArche;
    final double bord = large * _mains + 2;
    final double sol = h - math.max(48, h * 0.13);
    return _composer(
      forme: FormePoints.telephoneCouche,
      taille: t,
      bas: bas,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(
        2 * bord + large + 8,
        barre,
        l - 2 * bord - large - 8,
        sol,
      ),
      plafond: h * 0.5,
      reserveAuSol: true,
      khadija: Rect.fromLTWH(bord, h + bas - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h + bas - arche, large, arche),
      texte: Rect.fromLTRB(72, 4, l - 72, barre),
      corpsTexte: 16,
    );
  }

  static PlanPoints _debout(Size t, double bas) {
    final double l = t.width, h = t.height;
    const double barre = 72;
    final double panneau = (h * 0.31).clamp(250, 400).toDouble();
    final double sol = h - panneau;
    final double arche = math.min(panneau * 0.94, l * 0.325);
    final double large = arche * rapportArche;
    final double bord = large * _mains + 4;
    return _composer(
      forme: FormePoints.tabletteDebout,
      taille: t,
      bas: bas,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(24, barre, l - 24, sol),
      plafond: l * 0.38,
      khadija: Rect.fromLTWH(bord, h + bas - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h + bas - arche, large, arche),
      texte: Rect.fromLTRB(
        2 * bord + large + 16,
        sol + 20,
        l - 2 * bord - large - 16,
        h - 24,
      ),
      corpsTexte: 26,
    );
  }

  static PlanPoints _large(Size t, double bas) {
    final double l = t.width, h = t.height;
    const double barre = 72;
    final double arche = math
        .min(h * 0.47, l * 0.27)
        .clamp(190, 460)
        .toDouble();
    final double large = arche * rapportArche;
    final double bord = math.max(24, large * _mains + 4);
    final double sol = h - (h * 0.13).clamp(84, 124).toDouble();
    final double consigne = h < 760 ? 56 : 72;
    // La bulle, au-dessus de lui, ne depasse pas la colonne qu'il tient.
    final double colonne = 2 * bord + large;
    final double tete = h + bas - arche - large * _trait - 18;
    return _composer(
      forme: FormePoints.large,
      taille: t,
      bas: bas,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(
        colonne + 12,
        barre + consigne,
        l - colonne - 12,
        sol,
      ),
      plafond: 380,
      reserveAuSol: true,
      khadija: Rect.fromLTWH(bord, h + bas - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h + bas - arche, large, arche),
      texte: Rect.fromLTRB(
        colonne + 12,
        barre - 8,
        l - colonne - 12,
        barre + consigne - 8,
      ),
      bulleKhadija: Rect.fromLTRB(12, barre + 4, colonne, tete),
      bulleBilal: Rect.fromLTRB(l - colonne, barre + 4, l - 12, tete),
      corpsTexte: l < 1200 ? 20 : 23,
    );
  }

  static PlanPoints _composer({
    required FormePoints forme,
    required Size taille,
    required double bas,
    required double barre,
    required double sol,
    required Rect zone,
    required double plafond,
    required Rect khadija,
    required Rect bilal,
    required Rect texte,
    required double corpsTexte,
    Rect? bulleKhadija,
    Rect? bulleBilal,
    bool reserveAuSol = false,
  }) {
    // Les points se prennent au doigt : jamais moins de dix pixels de rayon, et
    // plus gros quand l'ecran le permet.
    double em = math.min(plafond, zone.width / _trois);
    double rayon(double em) => (em * 0.086).clamp(10, 27).toDouble();
    double place() =>
        zone.height - (reserveAuSol ? 10 : 2 * rayon(em) + 30) - _haut * em;
    while (em > 40 && place() < _bas * em) {
      em -= 2;
    }
    final double r = rayon(em);
    final double reserveY = reserveAuSol
        ? (sol + taille.height) / 2
        : sol - r - 14;
    final double fin = reserveAuSol ? sol - 6 : reserveY - r - 10;
    // Les trois lettres, au milieu de ce qui reste.
    final double libre = fin - zone.top - (_haut + _bas) * em;
    final double ligne = zone.top + libre / 2 + _haut * em;
    // Une seule, en grand ; les autres attendent au large ([auLarge]).
    final double emLoin = em * 0.46;
    final bool couche = forme == FormePoints.telephoneCouche;
    final double hautSeule = zone.top + (couche ? 4 : emLoin * 1.12);
    double emSeule = math.min(em * (couche ? 2.4 : 1.7), zone.width * 0.56);
    while (emSeule > em && hautSeule + (_haut + 0.5) * emSeule > fin) {
      emSeule -= 2;
    }
    final double seule =
        hautSeule +
        (fin - hautSeule - (_haut + 0.5) * emSeule) / 2 +
        _haut * emSeule;
    return PlanPoints._(
      forme: forme,
      taille: taille,
      bas: bas,
      barre: barre,
      sol: sol,
      horizon: ligne + em * 0.11,
      zone: zone,
      em: em,
      ligne: ligne,
      emSeule: emSeule,
      seule: Offset(zone.center.dx, seule),
      emLoin: emLoin,
      loin: zone.top + emLoin * 0.78,
      rayon: r,
      reserve: Offset(zone.center.dx, reserveY),
      khadija: khadija,
      bilal: bilal,
      texte: texte,
      bulleKhadija: bulleKhadija,
      bulleBilal: bulleBilal,
      corpsTexte: corpsTexte,
    );
  }

  /// La composition.
  final FormePoints forme;

  /// L'ecran.
  final Size taille;

  /// La marge du bas, sous l'ecran.
  final double bas;

  /// La hauteur de la barre du haut.
  final double barre;

  /// Ou commence le sol, sous la scene.
  final double sol;

  /// La ligne de la mer.
  final double horizon;

  /// Ce qui revient aux lettres.
  final Rect zone;

  /// La taille des lettres, quand elles sont toutes la.
  final double em;

  /// Leur ligne d'ecriture.
  final double ligne;

  /// La taille de celle qu'on fait seule, et son milieu.
  final double emSeule;

  /// Son milieu, sur sa ligne.
  final Offset seule;

  /// La taille de celles qui attendent au large.
  final double emLoin;

  /// Leur ligne.
  final double loin;

  /// Le rayon d'un point de la reserve.
  final double rayon;

  /// Le milieu de la reserve.
  final Offset reserve;

  /// L'arche de Khadija, a gauche.
  final Rect khadija;

  /// L'arche de Bilal, a droite.
  final Rect bilal;

  /// Ou l'on lit la consigne ; et ce qu'ils disent, quand ils n'ont pas leur
  /// propre bulle.
  final Rect texte;

  /// La bulle de Khadija, au-dessus d'elle ; `null` : dans [texte].
  final Rect? bulleKhadija;

  /// La bulle de Bilal.
  final Rect? bulleBilal;

  /// La taille du texte a lire.
  final double corpsTexte;

  /// Vrai quand le phare de la fin se tient au milieu : l'ecran est large, les
  /// personnages sont de chaque cote.
  bool get phareAuCentre =>
      forme == FormePoints.large || forme == FormePoints.telephoneCouche;

  /// Le phare de la fin, au-dessus de la place des boutons.
  Rect get phare {
    final double bas = phareAuCentre ? sol - 6 : reserve.dy - 40;
    final double haut = zone.top + (phareAuCentre ? 0 : 10);
    return Rect.fromLTRB(
      zone.left + 8,
      math.max(haut, bas - 640),
      zone.right - 8,
      bas,
    );
  }

  /// Le milieu de la lettre de rang [i] sur [n], la premiere a droite.
  Offset lettre(int i, int n) => Offset(_colonne(i, n, em), ligne);

  /// La lettre de rang [i], au large pendant que celle de rang [devant] est
  /// seule. Telephone couche : de chaque cote d'elle, les faites a droite, les
  /// autres a gauche, pour lui laisser toute la hauteur. Ailleurs : au-dessus.
  Offset auLarge(int i, int n, int devant) {
    if (forme != FormePoints.telephoneCouche) {
      return Offset(_colonne(i, n, em * 0.92), loin);
    }
    final bool faite = i < devant;
    return Offset(
      faite ? zone.right - emLoin * 0.5 : zone.left + emLoin * 0.5,
      loin + (faite ? i : i - devant - 1) * emLoin * 1.4,
    );
  }

  double _colonne(int i, int n, double em) {
    final double pas = math.min(zone.width / n, em * _trois / 3 * 1.08);
    return zone.center.dx + ((n - 1) / 2 - i) * pas;
  }

  /// Le cadre du dessin d'un personnage dont l'arche est [arche] : ses mains
  /// de chaque cote, son trait au-dessus ; le bas passe sous l'ecran.
  static Rect cadreDe(Rect arche) => Rect.fromLTRB(
    arche.left - arche.width * _mains,
    arche.top - arche.width * _trait,
    arche.right + arche.width * _mains,
    arche.bottom,
  );

  /// La place du point de rang [i] sur [n] dans la reserve, de droite a
  /// gauche. Un doigt en prend un sans toucher l'autre.
  Offset maison(int i, int n) {
    final double pas = math.min(
      math.max(rayon * 3.1, 46),
      (zone.width - 2 * rayon) / math.max(1, n - 1),
    );
    return reserve + Offset(((n - 1) / 2 - i) * pas, 0);
  }

  /// La place ou se pose un point, au-dessus ou au-dessous d'une lettre dont
  /// le milieu est en [milieu] : pour le clavier.
  Rect zoneDe(FormeLettre f, Offset milieu, double em, ZonePoints zone) {
    final (double x, double y) = f.place(zone, 1, 0);
    return Rect.fromCenter(
      center: milieu + Offset(x, y) * em,
      width: math.max(48, em * 0.5),
      height: math.max(48, em * 0.34),
    );
  }

  /// Une lettre, ses points et son nom tiennent dans l'ecran : relu par les
  /// essais, pour toutes les lettres et tous les ecrans.
  Rect cadre(FormeLettre f, Offset milieu, double em) => Rect.fromLTRB(
    milieu.dx + f.corps.$1 * em,
    milieu.dy +
        math.min(f.corps.$2, f.dessus.$2 - (f.nombre == 3 ? 0.165 : 0.049)) *
            em,
    milieu.dx + f.corps.$3 * em,
    milieu.dy + math.max(f.corps.$4, f.dessous.$2 + 0.049) * em,
  );
}
