// Les gestes et les visages de Praxis (competence praxis-rewayah, §4).

/// Les gestes de Praxis.
enum Geste {
  aucun, salut, joie, montre, etire, balaie, range, souffle, presque, suivre, cherche, pied, pause, reflexion, porte, cle,
  desole, hoche, surPlace, allume, pointe, gene, un, envoie, coeur, applaudit, baille, genoux, chapeau, non, compte, respire,
  /// PRAXIS-PANCARTE (directeur, 11/12/2026, proposition B) : une main tient le manche de la
  /// pancarte, levee a cote de lui ; l'autre reste au repos. Le cote est `Corps.cotePancarte`.
  pancarte,
}

/// Les visages de Praxis.
enum Expr { neutre, sourire, joie, etonne, reflexion, desole, attente, paisible, gene, concentre, baille }
