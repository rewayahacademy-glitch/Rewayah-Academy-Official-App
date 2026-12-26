import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../../core/livres_classe/partie_points.dart';
import '../../core/theme/app_gabarit.dart';

/// Les quatre facons de composer la scene du jeu « Les points ».
///
/// Directeur, 24/12/2026 : « pour chaque appareil, les elements doivent etre
/// dessines pour cet appareil, pas adaptes […] surtout pour les tablettes […]
/// rien ne doit deborder ». Aucune n'est l'autre etiree : ce qui change, c'est
/// ou se tiennent Bilal et Khadija, ou l'on lit, et ce que gagnent les lettres.
///
/// Partout, les lettres et leurs points passent d'abord (pilote, 24/12/2026) :
/// les points attendent en bas, entre Khadija et Bilal, a portee du doigt.
enum FormePoints {
  /// Telephone debout, et petite tablette : Khadija et Bilal, petits, dans les
  /// coins du bas, les points entre eux ; ce qu'on lit juste au-dessus, d'un
  /// bord a l'autre ; tout le reste, plus des deux tiers de l'ecran, va aux
  /// lettres.
  telephone,

  /// Telephone couche : ce qu'on lit passe dans la barre du haut, les deux
  /// personnages dans les coins ; toute la hauteur va aux lettres.
  telephoneCouche,

  /// Tablette debout : une seule bande en bas, Khadija a gauche, Bilal a
  /// droite ; entre eux, ce qu'on lit et, juste dessous, les points. Les
  /// lettres prennent les trois quarts de l'ecran.
  tabletteDebout,

  /// Tablette couchee, ordinateur : la mer va d'un bord a l'autre ; Khadija et
  /// Bilal se tiennent chacun d'un cote. En haut, en grand, la consigne ; ou,
  /// quand elle n'y est pas, ce qu'ils racontent. Un mot, une reponse courte,
  /// dans une bulle au-dessus d'eux.
  large,
}

/// La reserve : les points a poser, par rangs, du premier (a droite) au
/// dernier. Un doigt en prend un sans toucher l'autre.
@immutable
class ReservePoints {
  /// Range [nombre] points de rayon [rayon] dans [largeur].
  factory ReservePoints(
    int nombre, {
    required double largeur,
    required double rayon,
  }) {
    final double serre = math.max(cible, 2 * rayon + 8);
    final double permis = math.max(0, largeur - 2 * rayon);
    final int parRang = permis ~/ serre + 1;
    final int rangs = math.max(1, (nombre / parRang).ceil());
    final int long = (nombre / rangs).ceil();
    return ReservePoints._(
      nombre: nombre,
      rangs: rangs,
      rayon: rayon,
      pas: long < 2 ? serre : math.min(serre * 1.3, permis / (long - 1)),
      pasRangs: serre,
    );
  }

  const ReservePoints._({
    required this.nombre,
    required this.rangs,
    required this.rayon,
    required this.pas,
    required this.pasRangs,
  });

  /// La place que demande un doigt, d'un point a l'autre.
  static const double cible = 48;

  /// Combien de points.
  final int nombre;

  /// Sur combien de rangs.
  final int rangs;

  /// Le rayon d'un point.
  final double rayon;

  /// D'un point a son voisin.
  final double pas;

  /// D'un rang a l'autre.
  final double pasRangs;

  /// Du haut au bas de tous.
  double get hauteur => (rangs - 1) * pasRangs + 2 * rayon;

  int _long(int rang) => nombre ~/ rangs + (rang < nombre % rangs ? 1 : 0);

  /// La place du point de rang [i], depuis le milieu de la reserve.
  Offset place(int i) {
    int rang = 0, reste = i;
    while (reste >= _long(rang)) {
      reste -= _long(rang);
      rang++;
    }
    return Offset(
      ((_long(rang) - 1) / 2 - reste) * pas,
      (rang - (rangs - 1) / 2) * pasRangs,
    );
  }
}

/// Un nuage du fond : son point de depart, sa taille, et la duree d'un aller et
/// retour.
typedef NuagePoints = ({Offset place, double echelle, double periode});

/// Ou s'ecrit le nom d'une lettre.
@immutable
class PlaceNom {
  /// Cree la place.
  const PlaceNom(
    this.ancre, {
    required this.hauteur,
    required this.permis,
    required this.centre,
  });

  /// Le milieu du haut du nom ([centre]), ou son bord gauche et son milieu.
  final Offset ancre;

  /// La hauteur du mot.
  final double hauteur;

  /// Sa plus grande largeur : au-dela, il se resserre.
  final double permis;

  /// Vrai : sous la lettre, centre. Faux : a sa droite.
  final bool centre;
}

/// Ou va chaque chose, pour un ecran donne. Rien d'autre ne calcule une place.
class PlanPoints {
  PlanPoints._({
    required this.forme,
    required this.taille,
    required this.bas,
    required this.lettres,
    required this.barre,
    required this.sol,
    required this.horizon,
    required this.zone,
    required this.em,
    required this.rangs,
    required this.ligne,
    required this.emSeule,
    required this.seule,
    required this.nomDessous,
    required this.emLoin,
    required this.points,
    required this.reserve,
    required this.khadija,
    required this.bilal,
    required this.texte,
    required this.bulleKhadija,
    required this.bulleBilal,
    required this.corpsTexte,
    required this.corpsBulle,
    required this.boutons,
    required this.titre,
  });

  /// Compose la scene d'un ecran de [taille] (les marges du systeme deja
  /// retirees) pour les lettres [formes] : trois alifs et trois sads ne
  /// demandent pas la meme place. L'ordre des lettres n'y change rien.
  ///
  /// [bas] : la marge du bas, ou les personnages se tiennent aussi ; rien
  /// d'autre n'y va.
  ///
  /// [texte] : ce que la personne a demande de plus gros pour lire. Une tablette
  /// donne alors plus de place a ce qu'on lit, jusqu'a 1,4 fois : sans cela, une
  /// phrase longue n'y grandissait pas. Un telephone n'en a pas a donner : les
  /// lettres passent d'abord.
  factory PlanPoints(
    Size taille, {
    required List<FormeLettre> formes,
    double bas = 0,
    double texte = 1,
  }) {
    final EtenduePoints lettres = EtenduePoints(formes);
    final double agrandi = texte.clamp(1, 1.4).toDouble();
    final double l = taille.width, h = taille.height;
    final FormePoints forme = l > h
        ? (h < AppGabarit.hauteurMinEpingle * 0.9
              ? FormePoints.telephoneCouche
              : FormePoints.large)
        : l < _pleineTablette
        ? FormePoints.telephone
        : FormePoints.tabletteDebout;
    return switch (forme) {
      FormePoints.telephone => _telephone(taille, bas, agrandi, lettres),
      FormePoints.telephoneCouche => _couche(taille, bas, lettres),
      FormePoints.tabletteDebout => _debout(taille, bas, agrandi, lettres),
      FormePoints.large => _large(taille, bas, agrandi, lettres),
    };
  }

  /// L'arche d'un personnage, dans son dessin : 470 de large, et les 697
  /// premiers de ses 750 de haut ; le bas passe sous le bord de l'ecran.
  static const double rapportArche = 470 / 697;

  /// Ce que ses mains ouvertes prennent de plus que l'arche, de chaque cote ;
  /// et ce que son trait prend au-dessus d'elle.
  static const double _mains = 65 / 470, _trait = 35 / 470;

  /// En dessous, entre Khadija et Bilal, on lirait en colonne : une petite
  /// tablette se tient comme un telephone, avec des choses plus grandes.
  static const double _pleineTablette = 700;

  static PlanPoints _telephone(
    Size t,
    double bas,
    double agrandi,
    EtenduePoints lettres,
  ) {
    final double l = t.width, h = t.height;
    final bool tablette = l >= AppGabarit.seuilTablette;
    final double arche = (h * 0.165)
        .clamp(100, tablette ? 176 : 140)
        .toDouble();
    final double large = arche * rapportArche;
    final double bord = large * _mains + 4;
    final double cote = bord + large + 8;
    // Sur deux rangs au plus : au-dela, des points un peu moins gros.
    final ReservePoints gros = ReservePoints(
      lettres.points,
      largeur: l - 2 * cote,
      rayon: tablette ? 26 : 20,
    );
    final ReservePoints points = gros.rangs < 3
        ? gros
        : ReservePoints(lettres.points, largeur: l - 2 * cote, rayon: 17);
    // Le pied : Khadija et Bilal dans les coins ; entre eux, les points, ou les
    // deux boutons de la fin.
    final double pied = math.max(
      arche - bas + large * _trait + 10,
      math.max(points.hauteur + 16, 120),
    );
    final double lire =
        (h * 0.125).clamp(84, tablette ? 132 : 104) * (tablette ? agrandi : 1);
    final double sol = h - pied - lire;
    final double barre = tablette ? 72 : 56, marge = tablette ? 20 : 8;
    return _composer(
      forme: FormePoints.telephone,
      taille: t,
      bas: bas,
      lettres: lettres,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(marge, barre, l - marge, sol - 10),
      points: points,
      reserve: Offset(l / 2, h - pied / 2 - 2),
      khadija: Rect.fromLTWH(bord, h + bas - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h + bas - arche, large, arche),
      texte: Rect.fromLTRB(12, sol + 6, l - 12, sol + lire),
      corpsTexte: tablette
          ? 26
          : l < 380
          ? 17
          : 19,
      boutons: Rect.fromLTRB(cote - 4, h - pied, l - cote + 4, h - 4),
    );
  }

  static PlanPoints _couche(Size t, double bas, EtenduePoints lettres) {
    final double l = t.width, h = t.height;
    const double barre = 56;
    final double arche = (h * 0.44).clamp(110, 200).toDouble();
    final double large = arche * rapportArche;
    final double bord = large * _mains + 2;
    final double colonne = 2 * bord + large;
    final double sol = h - math.max(56, h * 0.14);
    return _composer(
      forme: FormePoints.telephoneCouche,
      taille: t,
      bas: bas,
      lettres: lettres,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(colonne + 8, barre + 6, l - colonne - 8, sol - 6),
      // Sur une ligne : le sol n'a pas la hauteur de deux.
      points: ReservePoints(
        lettres.points,
        largeur: l - 2 * (bord + large + 4),
        rayon: 16,
      ),
      reserve: Offset(l / 2, (sol + h) / 2),
      khadija: Rect.fromLTWH(bord, h + bas - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h + bas - arche, large, arche),
      texte: Rect.fromLTRB(72, 4, l - 72, barre),
      corpsTexte: 18,
      boutons: Rect.fromLTRB(colonne, h - 58, l - colonne, h - 2),
    );
  }

  static PlanPoints _debout(
    Size t,
    double bas,
    double agrandi,
    EtenduePoints lettres,
  ) {
    final double l = t.width, h = t.height;
    const double barre = 80;
    final double arche = (h * 0.2).clamp(170, 290).toDouble();
    final double large = arche * rapportArche;
    final double bord = large * _mains + 6;
    final double cote = bord + large + 14;
    final ReservePoints points = ReservePoints(
      lettres.points,
      largeur: l - 2 * cote,
      rayon: l < 740
          ? 24
          : l < 760
          ? 26
          : l < 1000
          ? 28
          : 34,
    );
    final double lire = (h * 0.1).clamp(92, 136) * agrandi;
    final double pied = math.max(
      arche - bas + large * _trait + 16,
      lire + math.max(points.hauteur, 60) + 44,
    );
    final double sol = h - pied;
    final double dessous = sol + 14 + lire;
    return _composer(
      forme: FormePoints.tabletteDebout,
      taille: t,
      bas: bas,
      lettres: lettres,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(24, barre, l - 24, sol - 14),
      points: points,
      reserve: Offset(l / 2, (dessous + h) / 2 - 4),
      khadija: Rect.fromLTWH(bord, h + bas - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h + bas - arche, large, arche),
      texte: Rect.fromLTRB(cote, sol + 14, l - cote, dessous),
      corpsTexte: l < 740
          ? 24
          : l < 1000
          ? 30
          : 36,
      corpsBulle: l < 740
          ? 22
          : l < 1000
          ? 26
          : 32,
      boutons: Rect.fromLTRB(cote, dessous + 4, l - cote, h - 8),
    );
  }

  static PlanPoints _large(
    Size t,
    double bas,
    double agrandi,
    EtenduePoints lettres,
  ) {
    final double l = t.width, h = t.height;
    final double arche = math
        .min(h * 0.38, l * 0.22)
        .clamp(180, 420)
        .toDouble();
    final double large = arche * rapportArche;
    final double bord = math.max(24, large * _mains + 4);
    // La bulle, au-dessus de lui, ne depasse pas la colonne qu'il tient.
    final double colonne = 2 * bord + large;
    // Presque carre, un ecran n'a pas la largeur d'une phrase agrandie : elle
    // y prend deux lignes, et la barre leur hauteur.
    final double barre =
        (h < 700 ? 72 : 84) * (l - 2 * colonne < 660 ? agrandi : 1);
    final double sol = h - (h * 0.13).clamp(88, 132).toDouble();
    final double tete = h + bas - arche - large * _trait - 18;
    return _composer(
      forme: FormePoints.large,
      taille: t,
      bas: bas,
      lettres: lettres,
      barre: barre,
      sol: sol,
      zone: Rect.fromLTRB(colonne + 12, barre + 10, l - colonne - 12, sol - 8),
      points: ReservePoints(
        lettres.points,
        largeur: l - 2 * colonne - 24,
        rayon: l < 1200
            ? 25
            : l < 1800
            ? 28
            : 36,
      ),
      reserve: Offset(l / 2, (sol + h) / 2),
      khadija: Rect.fromLTWH(bord, h + bas - arche, large, arche),
      bilal: Rect.fromLTWH(l - bord - large, h + bas - arche, large, arche),
      texte: Rect.fromLTRB(colonne + 12, 6, l - colonne - 12, barre + 6),
      bulleKhadija: Rect.fromLTRB(12, barre + 4, colonne, tete),
      bulleBilal: Rect.fromLTRB(l - colonne, barre + 4, l - 12, tete),
      corpsTexte: l < 1200
          ? 27
          : l < 1600
          ? 32
          : 38,
      // Selon sa colonne, pas selon l'ecran : une fenetre large et basse a des
      // colonnes etroites.
      corpsBulle: colonne < 240
          ? 21
          : colonne < 300
          ? 25
          : 30,
      boutons: Rect.fromCenter(
        center: Offset(l / 2, (sol + h) / 2),
        width: l - 2 * colonne - 24,
        height: math.min(72, h - sol - 8),
      ),
      titre: colonne - 8,
    );
  }

  /// Vrai quand les lettres qui attendent se rangent en colonne.
  static bool _enColonne(FormePoints forme) =>
      forme == FormePoints.large || forme == FormePoints.telephoneCouche;

  /// Un nom, a cote de sa lettre : sa hauteur, l'air entre eux, et la place
  /// qu'on lui garde.
  static const double nomSeule = 0.34, _airACote = 0.14, _placeDuNom = 0.5;

  /// Un point pose sur une lettre seule, a cote de ceux qui attendent.
  static const double _pose = 1.15;

  /// L'air entre une lettre seule et celles qui attendent, a la taille de
  /// celles-ci : en colonne a sa gauche, ou en rang au-dessus d'elle.
  static const double _airACoteDuLarge = 0.28, _airSousLeLarge = 0.16;

  static PlanPoints _composer({
    required FormePoints forme,
    required Size taille,
    required double bas,
    required EtenduePoints lettres,
    required double barre,
    required double sol,
    required Rect zone,
    required ReservePoints points,
    required Offset reserve,
    required Rect khadija,
    required Rect bilal,
    required Rect texte,
    required double corpsTexte,
    required Rect boutons,
    double? corpsBulle,
    double? titre,
    Rect? bulleKhadija,
    Rect? bulleBilal,
  }) {
    // Les trois lettres et leurs noms, aussi grands que la place le permet :
    // cote a cote ; ou, quand elles y gagnent vraiment (des lettres larges, un
    // telephone haut), la troisieme sous les deux premieres.
    double emSur(int rangs) => <double>[
      600,
      zone.width / lettres.largeurSur(rangs),
      (zone.height - _airDe(rangs)) / lettres.hauteurSur(rangs),
    ].reduce(math.min);
    final int rangs = emSur(2) > emSur(1) * 1.1 ? 2 : 1;
    final double em = emSur(rangs);
    // Debout, un peu plus bas que le milieu : pres des points, sous le ciel.
    final bool colonne = _enColonne(forme);
    final double reste =
        zone.height - _airDe(rangs) - lettres.hauteurSur(rangs) * em;
    final double ligne =
        zone.top +
        _airDe(rangs) +
        reste * (colonne ? 0.5 : 0.58) +
        lettres.haut * em;
    // Une seule, en grand ; les autres attendent au large ([auLarge]) : en
    // colonne a gauche sur un ecran couche, pour lui laisser la hauteur ; en
    // rang au-dessus d'elle sur un ecran debout. Son nom s'ecrit a sa droite,
    // ou dessous quand elle y gagne. Ses points sont a peine plus gros que
    // ceux qui attendent : pris, un point grossit plus encore, et il se pose
    // sans qu'on voie sa taille changer.
    final double emLoin = colonne
        ? em * 0.44
        : <double>[
            em * 0.36,
            zone.width / (3 * (2 * lettres.cote + 0.3)),
            // Une fenetre carree n'a pas de hauteur a leur donner.
            zone.height * 0.16,
          ].reduce(math.min);
    // Debout, de l'air de chaque cote : elle ne se colle pas au bord.
    final double air = colonne ? 0 : zone.width * 0.05;
    // Et loin de celles qui attendent : cote a cote, deux lettres arabes trop
    // proches se lisent comme une seule.
    final double loinDelle =
        math.max(12, emLoin * (colonne ? _airACoteDuLarge : _airSousLeLarge)) +
        2;
    final Rect libre = colonne
        ? Rect.fromLTRB(
            zone.left + 2 * lettres.cote * emLoin + loinDelle,
            zone.top + 2,
            zone.right,
            zone.bottom,
          )
        : Rect.fromLTRB(
            zone.left + air,
            zone.top + lettres.corpsJuste * emLoin + loinDelle,
            zone.right - air,
            zone.bottom,
          );
    final double long = 2 * lettres.cote + _airACote + _placeDuNom;
    final double pile = lettres.corps + _airDuNom + EtenduePoints.hauteurNom;
    final double aCote = math.min(
      libre.width / long,
      libre.height / lettres.corps,
    );
    final double sousElle = math.min(
      libre.width / (2 * lettres.cote + 0.06),
      libre.height / pile,
    );
    final double pleine = points.rayon * _pose / FormeLettre.rayon;
    // A taille presque egale, elle reste au milieu de l'ecran.
    final bool nomDessous =
        math.min(sousElle, pleine) > math.min(aCote, pleine) * 0.95;
    final double emSeule = math.min(pleine, nomDessous ? sousElle : aCote);
    final Offset seule = Offset(
      nomDessous
          ? libre.center.dx
          : libre.left +
                (libre.width - long * emSeule) / 2 +
                lettres.cote * emSeule,
      libre.top +
          (libre.height - (nomDessous ? pile : lettres.corps) * emSeule) / 2 +
          lettres.haut * emSeule,
    );
    return PlanPoints._(
      forme: forme,
      taille: taille,
      bas: bas,
      lettres: lettres,
      barre: barre,
      sol: sol,
      horizon: ligne + em * 0.11,
      zone: zone,
      em: em,
      rangs: rangs,
      ligne: ligne,
      emSeule: emSeule,
      seule: seule,
      nomDessous: nomDessous,
      emLoin: emLoin,
      points: points,
      reserve: reserve,
      khadija: khadija,
      bilal: bilal,
      texte: texte,
      bulleKhadija: bulleKhadija,
      bulleBilal: bulleBilal,
      corpsTexte: corpsTexte,
      corpsBulle: corpsBulle ?? corpsTexte,
      boutons: boutons,
      titre: titre ?? taille.width,
    );
  }

  /// Sur deux rangs, les lettres vont jusqu'en haut : de l'air sous la barre.
  static double _airDe(int rangs) => rangs == 2 ? 10 : 0;

  /// L'air entre une lettre seule et son nom, dessous.
  static const double _airDuNom = 0.05;

  /// La composition.
  final FormePoints forme;

  /// L'ecran.
  final Size taille;

  /// La marge du bas, sous l'ecran.
  final double bas;

  /// La place que demandent les lettres.
  final EtenduePoints lettres;

  /// La hauteur de la barre du haut.
  final double barre;

  /// Ce que le titre peut prendre de la barre, retour compris.
  final double titre;

  /// Ou commence le sol, sous la scene.
  final double sol;

  /// La ligne de la mer.
  final double horizon;

  /// Ce qui revient aux lettres.
  final Rect zone;

  /// La taille des lettres, quand elles sont toutes la.
  final double em;

  /// Sur combien de rangs elles se tiennent : un seul ; ou deux, la troisieme
  /// sous les deux premieres.
  final int rangs;

  /// Leur ligne d'ecriture, celle du premier rang.
  final double ligne;

  /// La taille de celle qu'on fait seule, et son milieu.
  final double emSeule;

  /// Son milieu, sur sa ligne.
  final Offset seule;

  /// Vrai : son nom s'ecrit dessous ; faux : a sa droite.
  final bool nomDessous;

  /// La taille de celles qui attendent au large.
  final double emLoin;

  /// Les points a poser, par rangs.
  final ReservePoints points;

  /// Le rayon d'un point de la reserve.
  double get rayon => points.rayon;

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

  /// En haut d'un grand ecran, a la place de la consigne : ce qu'ils racontent.
  /// [seule] : une lettre est devant, en grand, et monte jusque sous la barre ;
  /// sinon la phrase peut descendre jusqu'aux lettres.
  Rect paroleEnHaut({required bool seule}) => Rect.fromLTRB(
    texte.left,
    texte.top,
    texte.right,
    seule ? texte.bottom : math.max(texte.bottom, _cime - 10),
  );

  /// La [bulle] de celui qui parle a la fin : le phare lui laisse plus de place
  /// que les lettres.
  Rect jusquAuPhare(Rect bulle) {
    final Rect p = phare;
    return bulle.center.dx > taille.width / 2
        ? Rect.fromLTRB(
            math.min(bulle.left, p.left + p.width * _phareBord + 14),
            bulle.top,
            bulle.right,
            bulle.bottom,
          )
        : Rect.fromLTRB(
            bulle.left,
            bulle.top,
            math.max(bulle.right, p.left - 14),
            bulle.bottom,
          );
  }

  /// Vrai : la main d'un telephone. Une petite tablette se tient comme lui, mais
  /// se lit de plus loin.
  bool get surTelephone =>
      forme == FormePoints.telephoneCouche ||
      taille.width < AppGabarit.seuilTablette;

  /// La taille de la consigne.
  final double corpsTexte;

  /// La taille de ce qu'ils disent.
  final double corpsBulle;

  /// La place des boutons : celle de la reserve, vide a ce moment-la.
  final Rect boutons;

  /// Vrai quand ils se posent l'un sur l'autre : entre Khadija et Bilal, un
  /// telephone n'a pas la largeur de deux.
  bool get boutonsEnColonne => forme == FormePoints.telephone;

  /// Ce que prend le phare dans son dessin : les noms de ses etages, puis la
  /// tour ; et son milieu, depuis la gauche.
  static const double phareLarge = 414, phareHaut = 400, _phareMilieu = 246;

  /// Ou finit sa tour, a droite : au-dela, il n'y a que la nuit.
  static const double _phareBord = 380 / phareLarge;

  /// Le phare de la fin, aussi grand que la place le permet : sur le sol, sous
  /// la barre d'un telephone, ou il y a le titre ou une bulle ; ailleurs,
  /// jusqu'en haut de l'ecran.
  Rect get phare {
    final bool telephone =
        forme == FormePoints.telephone || forme == FormePoints.telephoneCouche;
    final double haut = telephone ? barre + 4 : 12;
    final double bas = math.min(sol - 4, boutons.top - 4);
    final double u = math.min(
      zone.width / phareLarge,
      (bas - haut) / phareHaut,
    );
    return Rect.fromLTWH(
      zone.center.dx - phareLarge * u / 2,
      bas - phareHaut * u,
      phareLarge * u,
      phareHaut * u,
    );
  }

  /// Le milieu de la tour du phare.
  double get tour => phare.left + phare.width * _phareMilieu / phareLarge;

  /// Le haut des lettres, points mal poses compris.
  double get _cime => ligne - lettres.haut * em;

  /// Le rayon du soleil : celui de la maquette ; debout, ce que le ciel lui
  /// laisse au-dessus des lettres. Zero : il n'y a pas de ciel.
  double get rayonSoleil {
    final double r = 150 * em / 330;
    if (_enColonne(forme)) return r;
    final double place = (_cime - 2 * _airDuSoleil) / 2;
    return place < 30 ? 0 : math.min(r, place);
  }

  static const double _airDuSoleil = 8;

  /// Le milieu du soleil quand il a fait la part [k] de sa course. Il ne passe
  /// jamais derriere une lettre, ni derriere le titre ([titreADroite], en
  /// arabe) : sur un ecran couche, il se couche derriere la mer, a droite
  /// d'elles ; debout, il descend jusqu'au-dessus d'elles.
  Offset soleil(double k, {required bool titreADroite}) {
    final double r = rayonSoleil;
    if (!_enColonne(forme)) {
      final double haut = _airDuSoleil + r, bas = _cime - _airDuSoleil - r;
      return Offset(
        taille.width * (titreADroite ? 0.24 : 0.76),
        haut + (bas - haut) * k,
      );
    }
    final double u = em / 330;
    // Sous la barre du haut : on y lit le titre, ou la consigne.
    final double debut = math.min(
      horizon,
      math.max(horizon - 230 * u, barre + _airDuSoleil + r),
    );
    return Offset(
      math.max(
        (zone.right + taille.width) / 2,
        zone.center.dx + lettres.largeur * em / 2 + r + _airDuSoleil,
      ),
      debut + (horizon + 100 * u - debut) * k,
    );
  }

  /// Un nuage dans son dessin ; et ce qu'il derive, de chaque cote.
  static const Rect cadreNuage = Rect.fromLTRB(-1, -83, 228, 31);
  static const double deriveNuage = 40;

  /// Les nuages, sur un fond de [large] points qui commence a [gauche]. Ils
  /// passent a cote des lettres ou au-dessus, jamais derriere : une pointe de
  /// lettre ou un point blanc s'y perdrait.
  List<NuagePoints> nuages({required double gauche, required double large}) {
    final double u = em / 330;
    final double haut = barre + 44 * u;
    final double bord = lettres.largeurSur(rangs) * em / 2 + 12;
    NuagePoints nuage(double x, double y, double k, double periode) =>
        (place: Offset(x, y), echelle: k * u, periode: periode);
    if (!_enColonne(forme)) {
      // Des lettres qui montent jusqu'a la barre ont tout le ciel.
      if (_cime < haut + 74 * u) return const <NuagePoints>[];
      return <NuagePoints>[
        nuage(gauche + large * 0.05, haut + 40 * u, 1, 46),
        nuage(gauche + large * 0.52, haut, 0.7, 60),
      ];
    }
    final bool telephone = forme == FormePoints.telephoneCouche;
    final double grand = telephone ? 0.8 : 0.9;
    final double debut = gauche + large * (telephone ? 0.015 : 0.03);
    final double place = zone.center.dx - bord - debut - deriveNuage * u;
    return <NuagePoints>[
      nuage(
        debut,
        haut + 40 * u,
        math.min(grand, math.max(0, place) / (cadreNuage.right * u)),
        46,
      ),
      nuage(
        math.max(
          gauche + large * 0.86,
          zone.center.dx + bord + (deriveNuage + 1) * u,
        ),
        haut + (telephone ? 20 : 60) * u,
        grand,
        58,
      ),
    ];
  }

  /// L'echelle de la main qui montre ; couchee, elle tient encore entre la place
  /// d'un point, sous une lettre seule, et la consigne.
  double get main {
    final double voulue = (em / 330).clamp(0.36, 0.72).toDouble();
    final double place =
        texte.center.dy -
        0.65 * corpsTexte -
        seule.dy -
        (lettres.bas - FormeLettre.rayon) * emSeule;
    return place <= 0
        ? voulue
        : math.max(0.36, math.min(voulue, place / profondeurMain(math.pi / 4)));
  }

  /// De combien la main se couche, en radians, quand son doigt se pose a la
  /// hauteur [bout] : droite, elle couvrirait la consigne, juste dessous.
  double coucher(double bout) {
    final double place = (texte.top - bout) / main;
    if (place < 0) return 0;
    double angle = 0;
    while (angle < math.pi / 4 && profondeurMain(angle) > place) {
      angle += 0.02;
    }
    return angle;
  }

  /// Ce que la main descend sous le bout de son doigt, couchee de [angle], dans
  /// son dessin : les deux coins de sa manche, l'un puis l'autre.
  static double profondeurMain(double angle) => math.max(
    241 * math.cos(angle) - 85 * math.sin(angle),
    165 * math.cos(angle) + 8 * math.sin(angle),
  );

  /// Le milieu de la lettre de rang [i] sur [n], la premiere a droite ; sur
  /// deux rangs, la derniere est dessous, au milieu.
  Offset lettre(int i, int n) {
    final bool dessous = rangs == 2 && i == n - 1;
    final int avec = rangs == 1
        ? n
        : dessous
        ? 1
        : n - 1;
    return Offset(
      zone.center.dx + ((avec - 1) / 2 - (dessous ? 0 : i)) * lettres.pas * em,
      ligne + (dessous ? lettres.pasRangs * em : 0),
    );
  }

  /// Le milieu de toutes, l'une sur l'autre.
  Offset get ensemble => Offset(
    zone.center.dx,
    ligne + (rangs == 1 ? 0 : lettres.pasRangs * em * 0.5),
  );

  /// La lettre de rang [i], au large pendant que celle de rang [devant] est
  /// seule : en colonne a gauche, ou en rang au-dessus.
  Offset auLarge(int i, int n, int devant) {
    final double haut = zone.top + lettres.hautJuste * emLoin + 2;
    if (!_enColonne(forme)) {
      return Offset(zone.center.dx + ((n - 1) / 2 - i) * zone.width / n, haut);
    }
    final int k = i < devant ? i : i - 1;
    return Offset(
      zone.left + lettres.cote * emLoin + 2,
      haut + k * (lettres.corpsJuste + 0.16) * emLoin,
    );
  }

  /// Vrai quand un mot sous un nom (« A renforcer », a la fin) n'a pas sa place
  /// en plus : les noms lui laissent la leur.
  bool get nomsSerres =>
      rangs == 2 ||
      ligne +
              (lettres.nom +
                      EtenduePoints.hauteurNom +
                      EtenduePoints.hauteurMention) *
                  em >
          zone.bottom + 0.5;

  /// Ou s'ecrit le nom de la lettre [forme], son milieu en [milieu], sa taille
  /// [em] ; [seule] : elle est devant, les autres au large.
  PlaceNom nom(
    FormeLettre forme,
    Offset milieu,
    double em, {
    required bool seule,
  }) {
    if (seule && !nomDessous) {
      // Pres d'elle : un alif est bien plus etroit qu'un ba.
      final double gauche = milieu.dx + (forme.corps.$3 + _airACote) * em;
      return PlaceNom(
        Offset(gauche, milieu.dy),
        hauteur: nomSeule * em,
        permis: zone.right - 4 - gauche,
        centre: false,
      );
    }
    if (seule) {
      return PlaceNom(
        milieu + Offset(0, (lettres.bas + _airDuNom) * em),
        hauteur: EtenduePoints.hauteurNom * em,
        permis: zone.width - 8,
        centre: true,
      );
    }
    // Entre ses voisines, et loin du bord de l'ecran.
    return PlaceNom(
      milieu + Offset(0, lettres.nom * em),
      hauteur: EtenduePoints.hauteurNom * em,
      permis: math.min(lettres.pas * this.em - 8, lettres.bord * this.em),
      centre: true,
    );
  }

  /// Le cadre du dessin d'un personnage dont l'arche est [arche] : ses mains
  /// de chaque cote, son trait au-dessus ; le bas passe sous l'ecran.
  static Rect cadreDe(Rect arche) => Rect.fromLTRB(
    arche.left - arche.width * _mains,
    arche.top - arche.width * _trait,
    arche.right + arche.width * _mains,
    arche.bottom,
  );

  /// La place du point de rang [i] dans la reserve.
  Offset maison(int i) => reserve + points.place(i);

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

  /// Ce que prend une lettre a l'ecran, points mal poses compris ; [juste] :
  /// avec ses vrais points seulement. Relu par les essais, pour toutes les
  /// lecons et tous les ecrans.
  Rect cadre(FormeLettre f, Offset milieu, double em, {bool juste = false}) {
    final EtenduePoints e = EtenduePoints(<FormeLettre>[f]);
    return Rect.fromLTRB(
      milieu.dx + f.corps.$1 * em,
      milieu.dy - (juste ? e.hautJuste : e.haut) * em,
      milieu.dx + f.corps.$3 * em,
      milieu.dy + (juste ? e.corpsJuste - e.hautJuste : e.bas) * em,
    );
  }
}

/// La place que demandent les lettres d'une lecon, en cadratins : assez pour
/// chacune, points mal poses compris, dans n'importe quel ordre.
@immutable
class EtenduePoints {
  /// Mesure [formes].
  factory EtenduePoints(List<FormeLettre> formes) {
    double plus(double Function(FormeLettre f) de) =>
        formes.map(de).reduce(math.max);
    final double cote = plus(
      (FormeLettre f) => math.max(-f.corps.$1, f.corps.$3),
    );
    final double haut = plus(
      (FormeLettre f) => math.max(
        -f.corps.$2,
        -f.dessus.$2 + (f.nombre == 3 ? 0.115 : 0) + FormeLettre.rayon,
      ),
    );
    final double bas = plus(
      (FormeLettre f) => math.max(f.corps.$4, f.dessous.$2 + FormeLettre.rayon),
    );
    final double hautJuste = plus(
      (FormeLettre f) => f.nombre == 0 || f.zone == ZonePoints.dessous
          ? -f.corps.$2
          : math.max(
              -f.corps.$2,
              -f.dessus.$2 + (f.nombre == 3 ? 0.115 : 0) + FormeLettre.rayon,
            ),
    );
    final double basJuste = plus(
      (FormeLettre f) => f.nombre == 0 || f.zone == ZonePoints.dessus
          ? f.corps.$4
          : math.max(f.corps.$4, f.dessous.$2 + FormeLettre.rayon),
    );
    return EtenduePoints._(
      cote: cote,
      haut: haut,
      bas: bas,
      hautJuste: hautJuste,
      corpsJuste: hautJuste + basJuste,
      nom: math.max(0.4, bas + 0.06),
      pas: math.max(0.8, 2 * cote + 0.12),
      nombre: formes.length,
      points: formes.fold(0, (int n, FormeLettre f) => n + f.nombre),
    );
  }

  const EtenduePoints._({
    required this.cote,
    required this.haut,
    required this.bas,
    required this.hautJuste,
    required this.corpsJuste,
    required this.nom,
    required this.pas,
    required this.nombre,
    required this.points,
  });

  /// Du milieu au bord le plus loin de la plus large.
  final double cote;

  /// Au-dessus de la ligne.
  final double haut;

  /// Au-dessous.
  final double bas;

  /// Au-dessus de la ligne, sans point mal pose : une lettre qui attend, ou
  /// qui est faite, n'en a pas.
  final double hautJuste;

  /// De haut en bas, de meme.
  final double corpsJuste;

  /// Ou commence le nom, sous la ligne.
  final double nom;

  /// D'un milieu a l'autre, quand elles sont cote a cote.
  final double pas;

  /// Combien elles sont.
  final int nombre;

  /// Combien de points elles portent, a elles toutes.
  final int points;

  /// La hauteur d'un nom.
  static const double hauteurNom = 0.36;

  /// Celle du mot qui s'ecrit dessous, a la fin (« A renforcer »).
  static const double hauteurMention = 0.16;

  /// La hauteur d'une lettre, sans son nom.
  double get corps => haut + bas;

  /// Celle d'une lettre et de ce qui s'ecrit dessous.
  double get hauteur => haut + nom + hauteurNom;

  /// D'un rang a l'autre : un nom ne touche pas les points d'en dessous.
  double get pasRangs => hauteur + 0.06;

  /// La hauteur de toutes, sur [rangs] rangs.
  double hauteurSur(int rangs) => (rangs - 1) * pasRangs + hauteur;

  /// La largeur de toutes, cote a cote, avec un peu d'air.
  double get largeur => largeurSur(1);

  /// Leur largeur sur [rangs] rangs : sur deux, la derniere passe dessous.
  double largeurSur(int rangs) => (nombre - rangs) * pas + bord;

  /// Ce qu'une lettre du bout a pour elle et pour ce qui s'ecrit dessous.
  double get bord => 2 * cote + 0.06;
}
