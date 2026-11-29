// GESTION-ELEVES, socle Dart (CONTRAT-V1 §3.2) : une page d'une liste a
// curseur : `{"lignes": [...], "total": 137, "suivant": "...", "taille": 50}`.

/// Une page d'une liste paginee par cle (jamais par decalage).
class PageCurseur<T> {
  /// Cree la page.
  const PageCurseur({
    required this.lignes,
    required this.total,
    required this.taille,
    this.suivant,
  });

  /// Lit la reponse d'une liste, ligne par ligne.
  factory PageCurseur.depuisJson(
    Object? json,
    T Function(Map<String, Object?> ligne) ligne,
  ) {
    final Map<dynamic, dynamic> j = json is Map
        ? json
        : const <String, Object?>{};
    final List<dynamic> brut = j['lignes'] is List
        ? j['lignes'] as List<dynamic>
        : const <dynamic>[];
    return PageCurseur<T>(
      lignes: <T>[
        for (final Object? l in brut)
          if (l is Map)
            ligne(<String, Object?>{
              for (final MapEntry<dynamic, dynamic> e in l.entries)
                e.key.toString(): e.value,
            }),
      ],
      total: (j['total'] as num?)?.toInt() ?? brut.length,
      suivant: j['suivant'] as String?,
      taille: (j['taille'] as num?)?.toInt() ?? 50,
    );
  }

  /// Les lignes de la page.
  final List<T> lignes;

  /// Le nombre de lignes de la vue (recherche et filtres compris).
  final int total;

  /// Le curseur de la page suivante, ou `null` a la derniere.
  final String? suivant;

  /// La taille de page appliquee.
  final int taille;
}
