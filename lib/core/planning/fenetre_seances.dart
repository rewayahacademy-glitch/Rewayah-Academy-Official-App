// Ce qu'une liste de seances demande au serveur : le passe recent et tout le
// futur, jamais l'historique entier. Le serveur coupe une reponse a 1 000
// lignes (`max_rows`, `supabase/config.toml`) ; triee du plus ancien au plus
// recent, une liste sans borne perdait donc le cours du jour.

/// Le passe qu'une liste de seances garde : le cahier ou le point d'un cours
/// recent, la derniere seance d'une classe. Plus ancien : l'historique, lu par
/// pages du plus recent au plus ancien.
const Duration passeRecentSeances = Duration(days: 30);

/// Le debut de la fenetre d'une liste de seances, a l'instant [maintenant].
DateTime debutFenetreSeances(DateTime maintenant) =>
    maintenant.toUtc().subtract(passeRecentSeances);

/// La taille d'une lecture par pages : sous le plafond du serveur, une page
/// incomplete est donc toujours la derniere.
const int taillePageSeances = 500;

/// Une lecture bornee : les lignes de rang [de] a [a], bornes comprises.
typedef LectureParRang = Future<List<Map<String, dynamic>>> Function(
  int de,
  int a,
);

/// Lit toutes les lignes de [lire], page par page, jusqu'a une page
/// incomplete. [pagesMax] borne la lecture d'un historique.
Future<List<Map<String, dynamic>>> lireParPages(
  LectureParRang lire, {
  int taille = taillePageSeances,
  int? pagesMax,
}) async {
  final List<Map<String, dynamic>> lignes = <Map<String, dynamic>>[];
  for (int page = 0; pagesMax == null || page < pagesMax; page++) {
    final List<Map<String, dynamic>> lue = await lire(
      page * taille,
      (page + 1) * taille - 1,
    );
    lignes.addAll(lue);
    if (lue.length < taille) break;
  }
  return lignes;
}
