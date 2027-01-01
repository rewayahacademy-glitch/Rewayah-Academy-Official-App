import '../router/routes.dart';

/// L'adresse que porte le QR du tuteur (directeur, 31/12/2026 : filmer le QR
/// avec l'appareil photo ouvre la page, il ne reste qu'a entrer le code).
///
/// Une vraie adresse de l'application, que n'importe quel appareil photo ouvre :
/// la page de saisie du code, avec la **reference** de la demande. La reference
/// dit au serveur de quelle demande il s'agit ; elle ne connecte rien. Le code
/// n'y est jamais : il reste ecrit sur l'ecran du tuteur.
abstract final class AdresseAppareil {
  /// Le parametre qui porte la reference.
  static const String parametre = 'appareil';

  static final RegExp _reference = RegExp(
    r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
  );

  /// Le chemin de l'application pour [reference] ; sans elle, la saisie simple.
  static String chemin(String? reference) => Uri(
    path: Routes.connexionEleveCode,
    queryParameters: reference == null
        ? null
        : <String, String>{parametre: reference},
  ).toString();

  /// L'adresse complete, a mettre dans le QR.
  static String lien(String origine, String? reference) =>
      '$origine/#${chemin(reference)}';

  /// La reference portee par [adresse] (une adresse du routeur), ou `null`.
  static String? reference(Uri? adresse) {
    if (adresse == null || adresse.path != Routes.connexionEleveCode) {
      return null;
    }
    final String? lue = adresse.queryParameters[parametre]?.toLowerCase();
    return lue != null && _reference.hasMatch(lue) ? lue : null;
  }

  /// Le chemin a ouvrir pour un QR lu par le scanner de l'application, ou `null`
  /// quand ce n'est pas celui d'un tuteur. Seuls le chemin et la reference sont
  /// repris : l'adresse lue n'est jamais ouverte telle quelle.
  static String? cheminDuQr(String brut) {
    final Uri? lue = Uri.tryParse(brut.trim());
    if (lue == null || !(lue.isScheme('https') || lue.isScheme('http'))) {
      return null;
    }
    final Uri? page = Uri.tryParse(lue.fragment);
    return page?.path == Routes.connexionEleveCode
        ? chemin(reference(page))
        : null;
  }
}
