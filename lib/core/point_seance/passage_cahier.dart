// Ce que le cahier dit d'un eleve en plus de sa reponse : ses passages (la
// lecon, une revision) et ce qui est a renforcer.

import 'package:flutter/foundation.dart';

import '../passage/passage.dart';

/// Un passage du cahier : la lecon, ou une revision.
@immutable
class PassageCahier {
  /// Cree le passage.
  const PassageCahier(this.passage, {this.revision = false});

  /// Relit un passage ; `null` s'il est illisible.
  static PassageCahier? depuis(Object? brut) {
    final Passage? passage = Passage.depuis(brut);
    return passage == null
        ? null
        : PassageCahier(
            passage,
            revision: brut is Map && brut['revision'] == true,
          );
  }

  /// Relit une liste ; un passage illisible n'y est pas.
  static List<PassageCahier> liste(Object? brut) => <PassageCahier>[
    if (brut is List)
      for (final Object? p in brut) ?depuis(p),
  ];

  /// Le support, le debut, la fin.
  final Passage passage;

  /// Une revision : elle ne dit jamais ou l'eleve s'est arrete.
  final bool revision;

  /// La forme ecrite.
  Map<String, Object?> enJson() => <String, Object?>{
    ...passage.enJson(),
    if (revision) 'revision': true,
  };

  @override
  bool operator ==(Object other) =>
      other is PassageCahier &&
      other.passage == passage &&
      other.revision == revision;

  @override
  int get hashCode => Object.hash(passage, revision);
}

/// Les passages qui partent : ceux qui ont une fin.
List<PassageCahier> passagesComplets(List<PassageCahier> passages) =>
    <PassageCahier>[
      for (final PassageCahier p in passages)
        if (p.passage.complet) p,
    ];

/// Ce qui est a renforcer, choisi par l'enseignant, lu par l'eleve et sa
/// famille.
enum RemarquePoint {
  /// La lecture.
  lecture,

  /// La prononciation.
  prononciation,

  /// La memorisation.
  memorisation;

  /// Relit les remarques [codes], dans l'ordre de l'ecran.
  static Set<RemarquePoint> liste(Object? codes) => <RemarquePoint>{
    if (codes is Iterable<Object?>)
      for (final RemarquePoint r in values)
        if (codes.contains(r.name)) r,
  };
}

/// Les passages et les remarques par eleve, tels que le coffre de l'appareil les
/// garde.
Map<String, List<PassageCahier>> passagesParEleve(Object? json) =>
    <String, List<PassageCahier>>{
      if (json is Map)
        for (final MapEntry<Object?, Object?> e in json.entries)
          '${e.key}': PassageCahier.liste(e.value),
    };

/// Voir [passagesParEleve].
Map<String, Set<RemarquePoint>> remarquesParEleve(Object? json) =>
    <String, Set<RemarquePoint>>{
      if (json is Map)
        for (final MapEntry<Object?, Object?> e in json.entries)
          '${e.key}': RemarquePoint.liste(e.value),
    };

/// La forme gardee de [passagesParEleve].
Map<String, Object?> passagesEnJson(Map<String, List<PassageCahier>> p) =>
    <String, Object?>{
      for (final MapEntry<String, List<PassageCahier>> e in p.entries)
        e.key: <Object?>[for (final PassageCahier x in e.value) x.enJson()],
    };

/// La forme gardee de [remarquesParEleve].
Map<String, Object?> remarquesEnJson(Map<String, Set<RemarquePoint>> r) =>
    <String, Object?>{
      for (final MapEntry<String, Set<RemarquePoint>> e in r.entries)
        e.key: <String>[for (final RemarquePoint x in e.value) x.name],
    };

/// Ce que le serveur propose pour un eleve : le support, et le debut (la fin
/// aussi) quand il les connait.
@immutable
class PropositionPassage {
  /// Cree la proposition.
  const PropositionPassage({required this.support, this.edition, this.passage});

  /// Relit la proposition, ou `null`.
  static PropositionPassage? depuis(Object? brut) {
    if (brut is! Map || brut['support'] is! String) return null;
    final Object? edition = brut['edition'];
    return PropositionPassage(
      support: (brut['support'] as String).toLowerCase(),
      edition: edition is int ? edition : null,
      passage: Passage.depuis(brut),
    );
  }

  /// Le document.
  final String support;

  /// Son edition, pour nos livres.
  final int? edition;

  /// Le passage propose ; `null` quand meme le debut est inconnu.
  final Passage? passage;
}
