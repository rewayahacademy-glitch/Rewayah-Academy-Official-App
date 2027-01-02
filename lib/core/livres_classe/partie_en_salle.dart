// Un jeu joue par l'enseignant devant sa classe (directeur, 02/01/2027 :
// « L'enseignant aussi doit avoir acces aux jeux pour montrer aux eleves comment
// faire »).
//
// L'ecran n'est pas filme : chaque appareil joue la meme partie, avec ses mots,
// sa taille et sa voix. Ce qui voyage est court : la lecon, le tirage, et les
// gestes de l'enseignant depuis le debut. Tout part a chaque fois ; qui arrive en
// retard, ou perd un paquet, retrouve la partie entiere.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'lettres_du_jeu.dart' show etapesDuJeu;
import 'livre_classe.dart';

/// Ce qu'a fait l'enseignant.
enum NomDuGeste {
  /// Le bouton qui fait avancer : « J'ai bien regarde », « J'ai lu », « Je suis
  /// pret ».
  avancer,

  /// Un toucher qui passe une phrase.
  suite,

  /// Un point pose sur une lettre, ou rendu a la reserve.
  poser,

  /// Une reponse touchee.
  toucher,

  /// « Reecouter ».
  reecouter,
}

/// Un geste, et le [pas] du recit ou il a ete fait : deux appareils ne vont pas a
/// la meme vitesse, le geste attend son moment.
@immutable
class GesteDeJeu {
  /// Cree un geste.
  const GesteDeJeu(this.nom, {this.pas = 0, this.valeurs = const <int>[]});

  /// Relit un geste ; `null` s'il ne se lit pas.
  static GesteDeJeu? depuis(Object? json) => switch (json) {
    <Object?>[final int nom, final int pas, ...final List<Object?> v]
        when nom >= 0 &&
            nom < NomDuGeste.values.length &&
            v.every((Object? x) => x is int) =>
      GesteDeJeu(NomDuGeste.values[nom], pas: pas, valeurs: v.cast<int>()),
    _ => null,
  };

  /// Ce qui a ete fait.
  final NomDuGeste nom;

  /// A quel pas du recit.
  final int pas;

  /// Le point, la lettre et le cote ; ou la reponse.
  final List<int> valeurs;

  /// Tel qu'il voyage.
  List<int> get json => <int>[nom.index, pas, ...valeurs];
}

/// La partie que l'enseignant montre : ou elle est ouverte, et tout ce qu'il y a
/// fait.
@immutable
class PartieEnSalle {
  /// Cree une partie.
  const PartieEnSalle({
    required this.support,
    required this.page,
    required this.lecon,
    required this.age,
    required this.graine,
    this.manche = 0,
    this.etape = 0,
    this.gestes = const <GesteDeJeu>[],
  });

  /// Relit une partie recue ; `null` : rien d'ouvert, ou rien de lisible.
  static PartieEnSalle? depuisJson(Map<String, Object?> json) {
    final AgeLivre? age = AgeLivre.depuis('${json['age']}');
    if (json
        case {
          'support': final String support,
          'page': final int page,
          'lecon': final String lecon,
          'graine': final int graine,
          'manche': final int manche,
          'gestes': final List<Object?> gestes,
        }
        when age != null) {
      final List<GesteDeJeu?> lus = gestes.map(GesteDeJeu.depuis).toList();
      // Un geste inconnu fausserait tous ceux d'apres.
      if (lus.contains(null)) return null;
      return PartieEnSalle(
        support: support,
        page: page,
        lecon: lecon,
        age: age,
        graine: graine,
        manche: manche,
        etape: json['etape'] is int ? json['etape']! as int : 0,
        gestes: lus.cast<GesteDeJeu>(),
      );
    }
    return null;
  }

  /// Le livre, et sa page : le jeu est pose dessus. Une autre page le ferme.
  final String support;

  /// Voir [support].
  final int page;

  /// Le code de la lecon.
  final String lecon;

  /// La taille choisie pour la classe.
  final AgeLivre age;

  /// Ce qui fait le tirage ([HasardPartage]).
  final int graine;

  /// Combien de fois l'enseignant a rejoue.
  final int manche;

  /// L'etape du jeu, depuis zero ([etapesDuJeu]).
  final int etape;

  /// Ses gestes, dans l'ordre.
  final List<GesteDeJeu> gestes;

  /// Vrai sur la page ou le jeu a ete ouvert.
  bool estSur(String? support, int? page) =>
      support == this.support && page == this.page;

  /// La meme, un geste plus loin.
  PartieEnSalle avec(GesteDeJeu geste) => PartieEnSalle(
    support: support,
    page: page,
    lecon: lecon,
    age: age,
    graine: graine,
    manche: manche,
    etape: etape,
    gestes: <GesteDeJeu>[...gestes, geste],
  );

  /// Une autre partie de la meme lecon ; [etape] : a une autre etape.
  PartieEnSalle rejouee(int graine, {int? etape}) => PartieEnSalle(
    support: support,
    page: page,
    lecon: lecon,
    age: age,
    graine: graine,
    manche: manche + 1,
    etape: etape ?? this.etape,
  );

  /// Ce qui distingue une partie d'une autre : un nouveau tirage repart de zero.
  String get cle => '$support-$page-$lecon-${age.name}-$manche-$etape-$graine';

  /// Telle qu'elle voyage.
  Map<String, dynamic> get json => <String, dynamic>{
    'support': support,
    'page': page,
    'lecon': lecon,
    'age': age.name,
    'graine': graine,
    'manche': manche,
    'etape': etape,
    'gestes': <List<int>>[for (final GesteDeJeu g in gestes) g.json],
  };
}

/// La partie en cours dans la salle, et le droit de la mener.
@immutable
class JeuDeLaSalle {
  /// Cree le lien.
  const JeuDeLaSalle({
    required this.partie,
    this.mener,
    this.professeurParle,
    this.micOuvert,
  });

  /// La partie ouverte ; `null` : aucune.
  final ValueListenable<PartieEnSalle?> partie;

  /// Dit a la classe ou en est la partie, ou la ferme avec `null` ; absent chez
  /// qui regarde.
  final ValueChanged<PartieEnSalle?>? mener;

  /// Vrai pendant que l'enseignant parle : les personnages se taisent.
  final ValueListenable<bool>? professeurParle;

  /// Chez l'enseignant, vrai quand son micro est ouvert : son appareil joue les
  /// voix sans les faire entendre, sinon la classe les entendrait deux fois.
  final ValueListenable<bool>? micOuvert;
}

/// Un tirage que tous les appareils font pareil : celui de Dart peut changer
/// d'une plateforme a l'autre. (Park et Miller, « minimal standard ».)
class HasardPartage implements math.Random {
  /// Cree le tirage de [graine].
  HasardPartage(int graine) : _etat = graine.abs() % (_m - 1) + 1;

  static const int _m = 2147483647;
  int _etat;

  @override
  // Le produit tient sous 2^53 : exact aussi dans un navigateur.
  int nextInt(int max) => (_etat = _etat * 48271 % _m) % max;

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => nextInt(1 << 30) / (1 << 30);
}
