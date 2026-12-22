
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
