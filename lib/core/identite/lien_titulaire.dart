// V1-NOMS-DOUBLES (directeur, 29/11/2026) : « Assumer automatiquement que les
// enfants sont les fils du tuteur est une erreur : un tuteur peut inscrire des
// proches, des nieces, des cousins qui sont sous sa responsabilite mais pas
// forcement le meme nom de famille. » Le lien entre le titulaire et l'enfant se
// demande ; il part avec la demande (`lien_titulaire`, `lien_precision`) et
// les lectures de la direction le rendent (arbre de la famille, dossier).

/// Le lien du titulaire avec un enfant. Les valeurs de [valeurSql] sont celles
/// du CHECK de `candidature_apprenants.lien_titulaire`.
enum LienTitulaire {
  /// Son parent.
  parent('parent'),

  /// Son grand-parent.
  grandParent('grand_parent'),

  /// Son oncle ou sa tante.
  oncleTante('oncle_tante'),

  /// Son frere ou sa soeur.
  frereSoeur('frere_soeur'),

  /// Un autre proche dont le titulaire a la charge (alors precise).
  autre('autre');

  const LienTitulaire(this.valeurSql);

  /// La valeur du serveur.
  final String valeurSql;

  /// Le lien d'une valeur du serveur, ou `null`.
  static LienTitulaire? depuisSql(Object? valeur) {
    for (final LienTitulaire l in LienTitulaire.values) {
      if (l.valeurSql == valeur) return l;
    }
    return null;
  }
}

/// Le choix du nom de famille d'un enfant.
enum ChoixNomEnfant {
  /// Le nom du titulaire.
  meme,

  /// Un autre nom, ecrit par la famille.
  autre,
}
