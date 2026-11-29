// SOCLE TEMPORAIRE (V1-E-ELEVES-FAMILLES-B, 29/11/2026) : la branche
// `...-dart-socle` n'existait pas. Ce fichier suit CONTRAT-V1 §4.2 ; a la
// fusion du socle, garder SA version.

/// Une page de resultats a curseur opaque.
class PageCurseur<T> {
  /// Cree une page.
  const PageCurseur({
    required this.lignes,
    required this.total,
    this.suivant,
    this.taille = 50,
  });

  /// Les lignes.
  final List<T> lignes;

  /// Le nombre de lignes de la vue.
  final int total;

  /// Le curseur de la page suivante, nul a la fin.
  final String? suivant;

  /// La taille demandee.
  final int taille;
}
