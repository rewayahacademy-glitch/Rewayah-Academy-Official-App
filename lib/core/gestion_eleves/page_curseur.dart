/// Une page d'une liste du serveur, a curseur :
/// `{"lignes": [...], "total": 137, "suivant": "<curseur ou null>", "taille": 50}`.
///
/// `total` est le nombre de lignes de TOUTE la liste filtree, pas de la page ;
/// `suivant` est `null` sur la derniere page. Le curseur est opaque : l'ecran
/// le rend tel quel au serveur pour la page suivante.
library;

import 'package:flutter/foundation.dart';

/// Une page de [lignes].
@immutable
class PageCurseur<T> {
  /// Cree une page.
  const PageCurseur({
    required this.lignes,
    required this.total,
    required this.suivant,
    required this.taille,
  });

  /// Une liste vide.
  const PageCurseur.vide()
    : lignes = const <Never>[],
      total = 0,
      suivant = null,
      taille = 0;

  /// La page de [toutes] qui suit [curseur], comme le serveur la rend : la
  /// demonstration et les essais. Le curseur est le rang de la ligne suivante.
  factory PageCurseur.enMemoire(
    List<T> toutes, {
    String? curseur,
    int taille = 20,
  }) {
    final int debut = curseur == null ? 0 : int.parse(curseur);
    final int fin = debut + taille;
    return PageCurseur<T>(
      lignes: List<T>.unmodifiable(toutes.skip(debut).take(taille)),
      total: toutes.length,
      suivant: fin < toutes.length ? '$fin' : null,
      taille: taille,
    );
  }

  /// Lit la page JSON, chaque ligne par [ligne]. Une reponse qui n'est pas un
  /// objet est une erreur de format.
  factory PageCurseur.depuisJson(
    Object? json,
    T Function(Map<String, Object?> ligne) ligne,
  ) {
    if (json is! Map) {
      throw const FormatException('Page illisible');
    }
    final Object? brutes = json['lignes'];
    final List<T> lignes = <T>[
      if (brutes is List)
        for (final Object? l in brutes)
          if (l is Map)
            ligne(<String, Object?>{
              for (final MapEntry<Object?, Object?> e in l.entries)
                if (e.key is String) e.key! as String: e.value,
            }),
    ];
    final Object? total = json['total'];
    final Object? taille = json['taille'];
    final Object? suivant = json['suivant'];
    return PageCurseur<T>(
      lignes: List<T>.unmodifiable(lignes),
      total: total is num ? total.toInt() : lignes.length,
      suivant: suivant is String && suivant.isNotEmpty ? suivant : null,
      taille: taille is num ? taille.toInt() : lignes.length,
    );
  }

  /// Les lignes de cette page.
  final List<T> lignes;

  /// Le nombre de lignes de toute la liste filtree.
  final int total;

  /// Le curseur de la page suivante, ou `null` s'il n'y en a pas.
  final String? suivant;

  /// La taille de page demandee.
  final int taille;

  /// Vrai s'il reste une page apres celle-ci.
  bool get aSuite => suivant != null;

  /// La meme page, chaque ligne passee par [change].
  PageCurseur<T> changee(T Function(T ligne) change) => PageCurseur<T>(
    lignes: List<T>.unmodifiable(lignes.map(change)),
    total: total,
    suivant: suivant,
    taille: taille,
  );
}

/// Ce qu'une liste montre de la page lue : elle, et ce que des gestes confirmes
/// y ont deja change.
///
/// La verite d'un geste s'ecrit sur la ligne tout de suite (contrat du
/// 13/12/2026) : la relecture peut tarder, ou rater. Des que le serveur rend une
/// autre page, elle seule parle.
class PageApresGestes<P extends PageCurseur<Object?>> {
  P? _lue;
  P? _vue;

  /// Ce qu'il faut montrer de [lue].
  P vue(P lue) {
    if (!identical(lue, _lue)) _vue = _lue = lue;
    return _vue!;
  }

  /// Un geste est confirme : [apres] rend la page telle qu'il la laisse.
  void confirmer(P Function(P avant) apres) {
    if (_vue case final P avant) _vue = apres(avant);
  }
}

/// Une page d'une liste ou des lignes attendent un geste de la direction.
@immutable
class PageAvecAttente<T> extends PageCurseur<T> {
  /// Cree la page, sur une page deja lue.
  PageAvecAttente(PageCurseur<T> page, {required this.attendent})
    : super(
        lignes: page.lignes,
        total: page.total,
        suivant: page.suivant,
        taille: page.taille,
      );

  /// Le nombre de lignes qui attendent, sur toute la liste : le serveur les
  /// compte, celles des autres pages comprises.
  final int attendent;

  /// La meme page, chaque ligne passee par [change] ; [decidees] n'attendent
  /// plus.
  @override
  PageAvecAttente<T> changee(T Function(T ligne) change, {int decidees = 0}) =>
      PageAvecAttente<T>(
        super.changee(change),
        attendent: attendent - decidees,
      );
}
