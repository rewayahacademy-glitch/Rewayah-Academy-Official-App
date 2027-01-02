// « A dire » : ce que l'enseignant dit ou montre en classe, et qui ne s'ecrit
// jamais sur la page. Pour lui seul (pilote, 23/12/2026, 22 h 21 : « la feuille
// de l'enseignant entre dans l'application pour les enseignants seulement »).
//
// La source est un document relu, `A-DIRE-PAR-L-ENSEIGNANT.md` ; l'application
// en lit un fichier, comme les pages des livres.

import 'package:flutter/foundation.dart';

import 'livre_classe.dart' show PartieLivre;

/// Des remarques pour un endroit d'un livre.
@immutable
class RemarqueEnseignant {
  /// Cree la remarque.
  const RemarqueEnseignant({
    required this.endroits,
    required this.titre,
    required this.notes,
  });

  /// L'endroit qui vaut pour tout le livre.
  static const String partout = '*';

  /// Les codes des seances (`L3`, `R2`), les numeros des sourates, un chapitre
  /// ou une partie (`C2`), la fin d'un livre dessine (`E`) ; [partout] : tout le
  /// livre.
  final List<String> endroits;

  /// Son titre (« Lecon 3 : les petites lettres »).
  final String titre;

  /// Ce qu'il y a a dire, une idee par ligne.
  final List<String> notes;

  /// Vrai quand elle vaut pour tout le livre.
  bool get estPartout => endroits.contains(partout);
}

/// La feuille de l'enseignant, pour tous les livres.
@immutable
class FeuilleEnseignant {
  const FeuilleEnseignant._(this._parties);

  /// Lit le fichier. Leve [FormatException] si le format n'est pas le sien.
  factory FeuilleEnseignant.depuisJson(Map<String, Object?> j) {
    if (j['format'] != 1) throw const FormatException('format inconnu');
    return FeuilleEnseignant._(<String, List<RemarqueEnseignant>>{
      for (final MapEntry<String, Object?> p
          in (j['parties']! as Map<String, Object?>).entries)
        p.key: <RemarqueEnseignant>[
          for (final Object? b in p.value! as List<Object?>)
            if (b case <String, Object?>{
              'ou': final List<Object?> ou,
              'titre': final String titre,
              'notes': final List<Object?> notes,
            })
              RemarqueEnseignant(
                endroits: ou.cast<String>(),
                titre: titre,
                notes: notes.cast<String>(),
              )
            else
              throw const FormatException('remarque illisible'),
        ],
    });
  }

  final Map<String, List<RemarqueEnseignant>> _parties;

  /// Toutes les remarques d'une partie, dans l'ordre du livre.
  List<RemarqueEnseignant> de(PartieLivre partie) =>
      _parties[partie.name] ?? const <RemarqueEnseignant>[];

  /// Celles de l'[endroit] ouvert (le code d'une seance, le numero d'une
  /// sourate).
  List<RemarqueEnseignant> ici(PartieLivre partie, String? endroit) =>
      <RemarqueEnseignant>[
        for (final RemarqueEnseignant r in de(partie))
          if (endroit != null && r.endroits.contains(endroit)) r,
      ];

  /// Celles qui valent pour tout le livre.
  List<RemarqueEnseignant> partout(PartieLivre partie) => <RemarqueEnseignant>[
    for (final RemarqueEnseignant r in de(partie))
      if (r.estPartout) r,
  ];
}
