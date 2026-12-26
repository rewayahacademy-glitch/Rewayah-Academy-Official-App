import 'package:flutter/foundation.dart';

/// Un endroit d'un support, ecrit partout de la meme facon : dans
/// l'application, au serveur et en base (accord du 25/12/2026).
///
/// | Support | [ou] | [rang] |
/// | :-- | :-- | :-- |
/// | le Coran, le juz 'Amma en grands mots | la sourate, « 1 » a « 114 » | le verset |
/// | « Apprendre a lire » | le code de la lecon, « L12 », « R3 » | la ligne |
/// | ablutions, priere, invocations | le code du geste, de la parole | 1 |
/// | un document | `null` | la page |
/// | un son, une video | `null` | la seconde, depuis 0 |
///
/// Jamais un numero de page pour nos livres : la page change avec la taille des
/// lettres, la ligne non.
@immutable
class Borne {
  /// Cree une borne.
  const Borne(this.rang, {this.ou});

  /// Relit une borne ; `null` si elle est illisible. Un [ou] absent, `null` ou
  /// vide veut dire la meme chose.
  static Borne? depuis(Object? brut) {
    if (brut is! Map<Object?, Object?>) return null;
    final Object? rang = brut['rang'], ou = brut['ou'];
    if (rang is! int || rang < 0 || ou is! String?) return null;
    return Borne(rang, ou: ou == null || ou.isEmpty ? null : ou);
  }

  /// La sourate, la lecon, le geste ou la parole ; `null` quand le support n'a
  /// que des pages ou des secondes.
  final String? ou;

  /// Le verset, la ligne, la page ou la seconde.
  final int rang;

  /// La forme ecrite.
  Map<String, Object?> enJson() => <String, Object?>{'ou': ou, 'rang': rang};

  @override
  bool operator ==(Object other) =>
      other is Borne && other.ou == ou && other.rang == rang;

  @override
  int get hashCode => Object.hash(ou, rang);

  @override
  String toString() => ou == null ? '$rang' : '$ou:$rang';
}

/// Un bout d'un passage.
enum Bout {
  /// Ou l'eleve a commence.
  debut,

  /// Ou il s'est arrete.
  fin,
}

/// Un passage : un support, un debut, une fin. L'enseignant le confirme une fois
/// pour chaque eleve, a la fin de la seance ; l'eleve et sa famille l'ouvrent,
/// deja colorie ; le prochain cahier commence juste apres (cahier par eleve,
/// valide par le directeur le 25/12/2026).
@immutable
class Passage {
  /// Cree un passage.
  const Passage({
    required this.support,
    required this.debut,
    this.fin,
    this.edition,
  });

  /// Relit un passage ; `null` s'il est illisible. Un champ vide manque
  /// parfois : c'est comme s'il etait `null`.
  static Passage? depuis(Object? brut) {
    if (brut is! Map<Object?, Object?>) return null;
    final Object? support = brut['support'], edition = brut['edition'];
    final Borne? debut = Borne.depuis(brut['debut']);
    final Object? fin = brut['fin'];
    if (support is! String || support.isEmpty || debut == null) return null;
    if (edition is! int?) return null;
    final Borne? derniere = Borne.depuis(fin);
    if (fin != null && derniere == null) return null;
    return Passage(
      support: support.toLowerCase(),
      edition: edition,
      debut: debut,
      fin: derniere,
    );
  }

  /// Le document de la Bibliotheque (`library_resource.id`).
  final String support;

  /// L'edition du livre dont parlent ses bornes ; `null` hors de nos livres. Un
  /// cahier deja envoye garde la sienne.
  final int? edition;

  /// Le premier verset, la premiere ligne…
  final Borne debut;

  /// Le dernier ; `null` : un passage propose, que l'enseignant n'a pas encore
  /// fini. Un passage enregistre a toujours les deux.
  final Borne? fin;

  /// Vrai quand il a ses deux bouts.
  bool get complet => fin != null;

  /// Le meme, avec d'autres bouts.
  Passage avec({Borne? debut, Borne? fin}) => Passage(
    support: support,
    edition: edition,
    debut: debut ?? this.debut,
    fin: fin ?? this.fin,
  );

  /// La forme ecrite, la seule.
  Map<String, Object?> enJson() => <String, Object?>{
    'support': support,
    'edition': edition,
    'debut': debut.enJson(),
    'fin': fin?.enJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is Passage &&
      other.support == support &&
      other.edition == edition &&
      other.debut == debut &&
      other.fin == fin;

  @override
  int get hashCode => Object.hash(support, edition, debut, fin);

  @override
  String toString() =>
      '$support${edition == null ? '' : ' ed. $edition'} : '
      '$debut a ${fin ?? '?'}';
}
