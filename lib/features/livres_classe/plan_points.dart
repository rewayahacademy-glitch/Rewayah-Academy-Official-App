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
  /// retirees).
  factory PlanPoints(Size taille) {
    final double l = taille.width, h = taille.height;
    final FormePoints forme = l > h
        ? (h < AppGabarit.hauteurMinEpingle * 0.9
              ? FormePoints.telephoneCouche
              : FormePoints.large)
        : l < AppGabarit.seuilTablette
        ? FormePoints.telephone
        : FormePoints.tabletteDebout;
    return switch (forme) {
      FormePoints.telephone => _telephone(taille),
      FormePoints.telephoneCouche => _couche(taille),
      FormePoints.tabletteDebout => _debout(taille),
      FormePoints.large => _large(taille),
    };
  }

  /// L'arche d'un personnage fait 470 de large pour 750 de haut dans son
  /// dessin.
  static const double rapportArche = 470 / 750;

  /// Une lettre haute et son nom dessous tiennent dans cette part de
  /// cadratin : 0,72 au-dessus de la ligne (le point du ghayn), 0,86 dessous.
  static const double _haut = 0.72, _bas = 0.86;

  /// Trois lettres et l'air entre elles.
  static const double _trois = 2.72;

  static PlanPoints _telephone(Size t) {
    final double l = t.width, h = t.height;
    const double barre = 56;
    final double panneau = (h * 0.41).clamp(206, 350).toDouble();
    final double sol = h - panneau;
    final double texte = math.max(84, panneau * 0.31);
    // L'arche de celui qui parle ; l'autre est un peu plus petite.
    final double arche = math.min(panneau - texte - 6, l * 0.6);
    final double ecart = math.min(l * 0.25, arche * rapportArche * 0.72);
    Rect portrait(double x) => Rect.fromCenter(
      center: Offset(x, h - arche / 2),
      width: arche * rapportArche,
      height: arche,
    );
    return _composer(
      forme: FormePoints.telephone,
      taille: t,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(8, barre, l - 8, sol),
      plafond: l * 0.36,
      khadija: portrait(l / 2 - ecart),
      bilal: portrait(l / 2 + ecart),
      texte: Rect.fromLTRB(12, sol + 6, l - 12, sol + texte),
      corpsTexte: l < 380 ? 17 : 19,
    );
  }

  static PlanPoints _couche(Size t) {
    final double l = t.width, h = t.height;
    const double barre = 56;
    final double arche = (h * 0.44).clamp(110, 200).toDouble();
    final double large = arche * rapportArche;
    final double sol = h - math.max(44, h * 0.13);
    return _composer(
      forme: FormePoints.telephoneCouche,
      taille: t,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(large + 28, barre, l - large - 28, sol),
      plafond: h * 0.5,
      reserveAuSol: true,
      khadija: Rect.fromLTWH(12, h - arche, large, arche),
      bilal: Rect.fromLTWH(l - 12 - large, h - arche, large, arche),
      texte: Rect.fromLTRB(72, 4, l - 72, barre),
      corpsTexte: 16,
    );
  }

  static PlanPoints _debout(Size t) {
    final double l = t.width, h = t.height;
    const double barre = 72;
    final double panneau = (h * 0.31).clamp(250, 400).toDouble();
    final double sol = h - panneau;
    final double arche = math.min(panneau * 0.98, l * 0.4);
    final double large = arche * rapportArche;
    const double bord = 28;
    return _composer(
      forme: FormePoints.tabletteDebout,
      taille: t,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(24, barre, l - 24, sol),
      plafond: l * 0.38,
      khadija: Rect.fromLTWH(bord, h - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h - arche, large, arche),
      texte: Rect.fromLTRB(
        bord + large + 20,
        sol + 20,
        l - bord - large - 20,
        h - 28,
      ),
      corpsTexte: 24,
    );
  }

  static PlanPoints _large(Size t) {
    final double l = t.width, h = t.height;
    const double barre = 72;
    final double arche = math
        .min(h * 0.47, l * 0.29)
        .clamp(200, 460)
        .toDouble();
    final double large = arche * rapportArche;
    final double sol = h - (h * 0.13).clamp(84, 124).toDouble();
    const double bord = 28;
    final double consigne = h < 760 ? 60 : 76;
    final double colonne = math.min(large + 56, l * 0.27);
    return _composer(
      forme: FormePoints.large,
      taille: t,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(
        bord + large + 24,
        barre + consigne,
        l - bord - large - 24,
        sol,
      ),
      plafond: 380,
      reserveAuSol: true,
      khadija: Rect.fromLTWH(bord, h - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h - arche, large, arche),
      texte: Rect.fromLTRB(
        colonne + 24,
        barre - 4,
        l - colonne - 24,
        barre + consigne - 4,
      ),
      bulleKhadija: Rect.fromLTRB(
        12,
        barre + 4,
        12 + colonne,
        h - arche - 26,
      ),
      bulleBilal: Rect.fromLTRB(
        l - 12 - colonne,
        barre + 4,
        l - 12,
        h - arche - 26,
      ),
      corpsTexte: l < 1200 ? 21 : 23,
    );
  }

  static PlanPoints _composer({
    required FormePoints forme,
    required Size taille,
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
    // Une seule, en grand ; les autres attendent au large, tout en haut.
    final double emLoin = em * 0.46;
    final double hautSeule = zone.top + emLoin * 1.12;
    double emSeule = math.min(em * 1.7, zone.width * 0.56);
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

  /// Le milieu de la lettre de rang [i] sur [n], la premiere a droite.
  Offset lettre(int i, int n) => Offset(_colonne(i, n, em), ligne);

  /// La meme, au large.
  Offset auLarge(int i, int n) => Offset(_colonne(i, n, em * 0.92), loin);

  double _colonne(int i, int n, double em) {
    final double pas = math.min(zone.width / n, em * _trois / 3 * 1.08);
    return zone.center.dx + ((n - 1) / 2 - i) * pas;
  }

  /// La place du point de rang [i] sur [n] dans la reserve, de droite a
  /// gauche. Un doigt en prend un sans toucher l'autre.
  Offset maison(int i, int n) {
    final double pas = math.min(
      math.max(rayon * 3.1, 46),
      (zone.width - 2 * rayon) / math.max(1, n - 1),
    );
    return reserve + Offset(((n - 1) / 2 - i) * pas, 0);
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
