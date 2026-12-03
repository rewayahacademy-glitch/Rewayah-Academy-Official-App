/// Quelles adresses d'ouverture sont un vrai retour d'authentification
/// (L1-SESSION, audit A1, P0-A, 03/12/2026).
///
/// **Pourquoi.** Par defaut, `supabase_flutter` (2.17.2) prend pour un retour
/// d'authentification toute adresse qui porte `code`, `error`, `error_code`,
/// `error_description` ou `access_token`, dans la requete **ou dans le
/// fragment**. Or l'application route sur `/#/...` : le lien d'invitation d'un
/// enseignant (`/#/connexion?mode=creer&invitation=1&code=ABCD-EFGH`) porte son
/// code d'invitation dans le fragment. La bibliotheque tentait de l'echanger
/// comme un code PKCE (« invalid flow state », ou « Code verifier could not be
/// found »), et poussait l'erreur dans le flux de session.
///
/// **Ce qui est un vrai retour.**
/// - Flux PKCE (celui de l'application) : le serveur ajoute `code` a la
///   **requete** de l'adresse de retour (`https://app/?code=...`, ou
///   `https://app/?invitation=1&code_invitation=...&code=...`, voir
///   `adresse_retour.dart`). Jamais dans le fragment.
/// - Flux implicite (ancien) : `access_token` dans le fragment ou la requete.
///
/// **Ce qui ne l'est pas.** Un `code` dans le fragment (route de l'application,
/// donc invitation) ; un retour en echec (`error=...`) : la page de
/// recuperation le lit elle-meme dans l'adresse (`recuperation_page.dart`),
/// et l'echange ne ferait que lever une erreur de plus.
library;

/// Vrai quand [adresse] est un retour d'authentification a echanger contre
/// une session. Fonction pure, passee a
/// `FlutterAuthClientOptions.detectSessionInUriPredicate`.
bool estRetourAuthentification(Uri adresse) {
  final String? code = adresse.queryParameters['code'];
  if (code != null && code.trim().isNotEmpty) {
    return true;
  }
  if (adresse.queryParameters.containsKey('access_token')) {
    return true;
  }
  // Le fragment du flux implicite (`#access_token=...&...`) ; une route de
  // l'application (`#/connexion?...`) n'en est jamais un.
  final String fragment = adresse.fragment;
  if (fragment.isEmpty || fragment.startsWith('/')) {
    return false;
  }
  return Uri.splitQueryString(fragment).containsKey('access_token');
}
