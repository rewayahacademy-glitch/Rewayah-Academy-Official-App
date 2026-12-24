import 'package:flutter/foundation.dart';

import 'jeu_points_donnees.g.dart';

/// De quel cote d'une lettre se pose un point. « Dessous » vaut aussi pour le
/// ventre du jim : c'est la meme place, plus bas que sa barre.
enum ZonePoints {
  /// Au-dessus.
  dessus,

  /// Au-dessous.
  dessous,
}

/// La forme d'une lettre du jeu, en cadratins depuis le milieu de la lettre et
/// sa ligne. Les places viennent d'une mesure sur l'image
/// (`jeu_points_donnees.g.dart`), jamais de la police.
@immutable
class FormeLettre {
  /// Cree une forme.
  const FormeLettre({
    required this.nombre,
    required this.zone,
    required this.corps,
    required this.dessus,
    required this.dessous,
    required this.seuil,
    required this.trous,
  });

  /// Combien de points elle porte : de zero a trois.
  final int nombre;

  /// Ou ils sont.
  final ZonePoints zone;

  /// Le corps sans ses points : gauche, haut, droite, bas.
  final (double, double, double, double) corps;

  /// Le milieu des points du dessus.
  final (double, double) dessus;

  /// Le milieu des points du dessous.
  final (double, double) dessous;

  /// La hauteur qui separe les deux zones.
  final double seuil;

  /// Ce qu'on ne peint pas : les points de la police, remplaces par les notres,
  /// ronds.
  final List<(double, double, double, double)> trous;

  /// Le rayon d'un point.
  static const double rayon = 0.049;

  /// La largeur du corps.
  double get largeur => corps.$3 - corps.$1;

  /// Ou se pose le point de rang [rang] quand la zone en porte [nombre] : un
  /// seul au milieu, deux cote a cote, le troisieme plus loin du corps.
  (double, double) place(ZonePoints zone, int nombre, int rang) {
    final (double x, double y) = zone == ZonePoints.dessus ? dessus : dessous;
    if (nombre <= 1) return (x, y);
    final double loin = zone == ZonePoints.dessus ? -1 : 1;
    return switch (rang) {
      0 => (x + _ecart, y),
      1 => (x - _ecart, y),
      2 => (x, y + loin * _etage),
      // Un point de trop se voit : il se met a cote des autres.
      _ => (x + (rang.isOdd ? 3 : -3) * _ecart, y),
    };
  }

  static const double _ecart = 0.066;
  static const double _etage = 0.115;
}

/// Ce que vaut une lettre, une fois ses points poses.
enum VerdictLettre {
  /// Elle a ses points, et rien d'autre.
  juste,

  /// Il en manque, et ceux qui sont poses sont a leur place.
  manque,

  /// Il y en a trop, du bon cote.
  deTrop,

  /// Le bon nombre, du mauvais cote.
  place,

  /// Cette lettre n'a pas de point.
  sansPoint,

  /// Ni le nombre, ni la place.
  autre,
}

/// Un point pose : sur quelle lettre, et de quel cote.
typedef PosePoint = ({int lettre, ZonePoints zone});

/// Une partie du jeu « Les points » : les lettres d'une lecon, sans leurs
/// points, et tous leurs points a remettre.
///
/// Elle ne sait rien de l'ecran. Une lettre juste se ferme : ses points ne
/// bougent plus. Rien n'est note : on retient seulement les lettres a reprendre
/// (une erreur, ou la main qui a montre).
class PartiePoints {
  /// Cree la partie de ces [lettres], dans l'ordre de la lecture (la premiere
  /// est a droite).
  PartiePoints(this.lettres)
    : formes = <FormeLettre>[
        for (final String l in lettres) formesDesLettres[l]!,
      ] {
    _poses = List<PosePoint?>.filled(
      formes.fold<int>(0, (int n, FormeLettre f) => n + f.nombre),
      null,
    );
  }

  /// Les lettres.
  final List<String> lettres;

  /// Leurs formes.
  final List<FormeLettre> formes;

  late final List<PosePoint?> _poses;
  final Set<int> _finies = <int>{};
  final Set<int> _aReprendre = <int>{};

  /// Le nombre de points de la partie.
  int get total => _poses.length;

  /// Ou est le point [point] ; `null` : dans la reserve.
  PosePoint? pose(int point) => _poses[point];

  /// Les points d'une lettre, d'un cote, dans l'ordre ou ils sont arrives.
  List<int> points(int lettre, ZonePoints zone) => <int>[
    for (final int p in _ordre)
      if (_poses[p] case (lettre: final int l, zone: final ZonePoints z)
          when l == lettre && z == zone)
        p,
  ];

  /// L'ordre d'arrivee des points poses.
  final List<int> _ordre = <int>[];

  /// Le premier point libre, ou `null`.
  int? get libre {
    final int i = _poses.indexOf(null);
    return i < 0 ? null : i;
  }

  /// Vrai quand la lettre a retrouve ses points.
  bool finie(int lettre) => _finies.contains(lettre);

  /// Vrai quand toutes les lettres ont retrouve leurs points.
  bool get terminee => !_poses.contains(null) && !_reste;

  bool get _reste =>
      <int>[for (int i = 0; i < lettres.length; i++) i]
          .any((int i) => formes[i].nombre > 0 && !finie(i));

  /// La premiere lettre qui attend encore des points, ou `null`.
  int? get prochaine {
    for (int i = 0; i < lettres.length; i++) {
      if (formes[i].nombre > 0 && !finie(i)) return i;
    }
    return null;
  }

  /// Les lettres a reprendre, dans l'ordre de la partie.
  List<String> get aReprendre => <String>[
    for (int i = 0; i < lettres.length; i++)
      if (_aReprendre.contains(i)) lettres[i],
  ];

  /// Vrai quand la lettre a ete faite du premier coup, sans aide. Une lettre
  /// sans point est sue tant qu'on ne lui en a pas donne.
  bool sue(int lettre) =>
      (finie(lettre) || formes[lettre].nombre == 0) &&
      !_aReprendre.contains(lettre);

  /// Retient qu'il faudra revoir cette lettre.
  void reprendre(int lettre) => _aReprendre.add(lettre);

  /// Pose le point [point] ; dit ce que vaut la lettre. Une lettre juste se
  /// ferme.
  VerdictLettre poser(int point, int lettre, ZonePoints zone) {
    rendre(point);
    _poses[point] = (lettre: lettre, zone: zone);
    _ordre.add(point);
    final VerdictLettre v = verdict(lettre);
    if (v == VerdictLettre.juste) _finies.add(lettre);
    return v;
  }

  /// Rend le point a la reserve. Un point d'une lettre finie n'en bouge plus.
  void rendre(int point) {
    final PosePoint? p = _poses[point];
    if (p == null || finie(p.lettre)) return;
    _poses[point] = null;
    _ordre.remove(point);
  }

  /// Ce que vaut une lettre, telle qu'elle est.
  VerdictLettre verdict(int lettre) {
    final FormeLettre f = formes[lettre];
    final int bons = points(lettre, f.zone).length;
    final int autres = points(
      lettre,
      f.zone == ZonePoints.dessus ? ZonePoints.dessous : ZonePoints.dessus,
    ).length;
    if (f.nombre == 0) {
      return bons + autres == 0 ? VerdictLettre.juste : VerdictLettre.sansPoint;
    }
    if (autres > 0) {
      return bons == 0 && autres == f.nombre
          ? VerdictLettre.place
          : VerdictLettre.autre;
    }
    return bons == f.nombre
        ? VerdictLettre.juste
        : bons > f.nombre
        ? VerdictLettre.deTrop
        : VerdictLettre.manque;
  }
}

/// Les lettres du jeu de chaque lecon de « Les lettres », la premiere a droite.
///
/// Celles de la lecon, avec leurs soeurs deja vues (meme corps, ou celles qu'on
/// confond) ; une lecon sans point (kaf, lam) prend une lettre d'avant. Jamais
/// une lettre que le livre n'a pas encore montree : l'essai le relit sur la
/// table du livre.
const Map<String, String> lettresDuJeu = <String, String>{
  'A': 'بتث',
  'L1': 'اءب',
  'L2': 'بتث',
  'R1': 'ثبت',
  'L3': 'جحب',
  'L4': 'جحخ',
  'R2': 'خجت',
  'L5': 'دذخ',
  'L6': 'رزذ',
  'R3': 'ذزث',
  'L7': 'سشث',
  'L8': 'صضش',
  'R4': 'ضشخ',
  'L9': 'طظت',
  'L10': 'عغخ',
  'R5': 'ظغج',
  'L11': 'فقغ',
  'L12': 'كلق',
  'R6': 'قفش',
  'L13': 'منت',
  'L14': 'هوي',
  'R7': 'نيب',
  'L15': 'بني',
  'L16': 'خحج',
  'R8': 'قثي',
};

/// Les lettres d'un jeu, une par une ; celles de la premiere page pour un code
/// inconnu (une adresse tapee a la main).
List<String> lettresDeLaLecon(String? code) =>
    (lettresDuJeu[code] ?? lettresDuJeu['A']!).split('');

/// Vrai quand les lettres sont toutes le meme dessin sans leurs points : on
/// peut alors les poser l'une sur l'autre pour le montrer.
bool memeCorps(Iterable<String> lettres) => _corps.any(
  (String famille) => lettres.every((String l) => famille.contains(l)),
);

const List<String> _corps = <String>[
  'بتث',
  'جحخ',
  'دذ',
  'رز',
  'سش',
  'صض',
  'طظ',
  'عغ',
];
