/// Une page d'une liste du serveur, a curseur :
/// `{"lignes": [...], "total": 137, "suivant": "<curseur ou null>", "taille": 50}`.
///
/// `total` est le nombre de lignes de TOUTE la liste filtree, pas de la page ;
/// `suivant` est `null` sur la derniere page. Le curseur est opaque : l'ecran
/// le rend tel quel au serveur pour la page suivante.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show ProviderFamily, ProviderListenable, ProviderOrFamily;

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

/// La [lecture] de la premiere [page] d'une liste, qui reste en memoire une fois
/// lue : l'ecran rouvert la montre tout de suite, meme sans reseau, et la veille
/// ne la relit pas tant que personne ne la regarde.
Future<P> gardeeUneFoisLue<P>(
  Ref ref,
  FutureProvider<P> page,
  Future<P> lecture,
) async {
  final P lue = await lecture;
  if (ref.mounted) ref.read(pagesGardeesProvider(page.from))._garder(page);
  return lue;
}

/// Ce qui garde en memoire les premieres pages d'une liste ([gardeeUneFoisLue]).
///
/// Un geste qui change la liste l'invalide avec elle : si la relecture rate, la
/// page d'avant ne dit plus la verite, et s'oublie des qu'elle n'est plus montree.
/// La prochaine lecture reussie la garde de nouveau.
final ProviderFamily<PagesGardees, ProviderOrFamily?> pagesGardeesProvider =
    Provider.family<PagesGardees, ProviderOrFamily?>((
      Ref ref,
      ProviderOrFamily? _,
    ) {
      final PagesGardees pages = PagesGardees._(ref.container);
      ref.onDispose(pages._relacher);
      return pages;
    });

/// Les pages gardees d'une liste : un abonnement en pause chacune.
class PagesGardees {
  PagesGardees._(this._portee);

  final ProviderContainer _portee;
  final Map<ProviderListenable<Object?>, ProviderSubscription<Object?>>
  _tenues = <ProviderListenable<Object?>, ProviderSubscription<Object?>>{};

  void _garder(ProviderListenable<Object?> page) =>
      _tenues[page] ??= _portee.listen<Object?>(page, (Object? _, Object? _) {})
        ..pause();

  void _relacher() {
    for (final ProviderSubscription<Object?> tenue in _tenues.values) {
      tenue.close();
    }
    _tenues.clear();
  }
}

/// Ce qu'une liste montre des pages lues : elles, et ce que des gestes confirmes
/// y ont deja change.
///
/// La verite d'un geste s'ecrit sur la ligne tout de suite (contrat du
/// 13/12/2026) : la relecture peut tarder, ou rater. Elle y reste quand on tourne
/// la page et qu'on revient ; des que le serveur rend de nouveau cette page, elle
/// seule parle.
class PageApresGestes<P extends PageCurseur<Object?>> {
  /// Chaque page montree : comme le serveur l'a rendue, et comme les gestes l'ont
  /// laissee.
  final Map<Object, ({P lue, P vue})> _pages = <Object, ({P lue, P vue})>{};

  /// Ce qu'il faut montrer de [lue], que [source] a rendue.
  P vue(Object source, P lue) {
    if (_pages[source] case final ({P lue, P vue}) connue
        when identical(connue.lue, lue)) {
      return connue.vue;
    }
    _pages[source] = (lue: lue, vue: lue);
    return lue;
  }

  /// Un geste est confirme : [apres] rend une page telle qu'il la laisse, la meme
  /// si elle n'a pas sa ligne. Il vaut pour toutes les pages montrees : on a pu
  /// en changer pendant l'attente.
  void confirmer(P Function(P avant) apres) => _pages.updateAll(
    (Object _, ({P lue, P vue}) p) => (lue: p.lue, vue: apres(p.vue)),
  );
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

  /// La meme page, chaque ligne passee par [change]. Le nombre suit les lignes
  /// qui attendaient ([attend]) et n'attendent plus. Une page que le geste ne
  /// touche pas (une autre page, ou celle que le serveur a rendue depuis) garde
  /// le sien : il le compte deja.
  @override
  PageAvecAttente<T> changee(
    T Function(T ligne) change, {
    bool Function(T ligne)? attend,
  }) {
    final PageCurseur<T> apres = super.changee(change);
    int enAttente(PageCurseur<T> page) =>
        attend == null ? 0 : page.lignes.where(attend).length;
    return PageAvecAttente<T>(
      apres,
      attendent: attendent - enAttente(this) + enAttente(apres),
    );
  }
}
