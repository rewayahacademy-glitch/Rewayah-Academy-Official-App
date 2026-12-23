/// Les pages que la version des magasins ferme, et ou mene leur adresse.
///
/// Un lien d'un courriel, une notification ou une adresse gardee peuvent
/// encore y conduire : la porte se tient ici, pas dans l'ecran qui aurait
/// montre le lien. Pur, lu par `deciderRedirection`.
library;

import '../router/routes.dart';
import 'version_magasin.dart';

/// Les sous-pages d'argent de la fiche d'un eleve.
const Set<String> _finFicheEleve = <String>{'finances', 'mouvements'};

/// Ou mener [chemin] dans la version des magasins ; `null` : la page est
/// ouverte.
///
/// - la famille : recharge, « Nos prix », finances et mouvements d'un eleve,
///   historique des paiements ; elle revient a la page qui les portait ;
/// - l'eleve adulte : ses finances ; il revient a son accueil ;
/// - la direction et la comptabilite : la Finance et la tresorerie se tiennent
///   sur ordinateur ;
/// - l'installation par le navigateur : l'application est deja installee.
///
/// Les textes legaux restent tous ouverts, « Annulation et remboursement »
/// compris (pilote, 23/12/2026) : la famille a le droit de les lire. Ils ne
/// portent ni prix, ni lien, ni bouton de paiement.
String? redirectionMagasin(String chemin) {
  if (_sous(chemin, Routes.tuteurFoyerRecharge) ||
      _sous(chemin, Routes.tuteurFoyerPrix)) {
    return Routes.tuteurFoyer;
  }
  if (_sous(chemin, Routes.tuteurFoyer)) {
    final List<String> segments = Uri.parse(chemin).pathSegments;
    // /tuteur/foyer/:eleveId/finances
    if (segments.length > 3 && _finFicheEleve.contains(segments[3])) {
      return Routes.ficheElevePour(segments[2]);
    }
    return null;
  }
  if (_sous(chemin, Routes.compteTuteurSousPage('paiements'))) {
    return Routes.tuteurCompte;
  }
  if (_sous(chemin, Routes.eleveFinances)) return Routes.eleve;
  if (_sous(chemin, Routes.adminFinance)) return Routes.admin;
  // La racine reste : elle dit ou se tient la comptabilite.
  if (chemin != Routes.comptable && _sous(chemin, Routes.comptable)) {
    return Routes.comptable;
  }
  if (_sous(chemin, Routes.installer)) return Routes.racine;
  return null;
}

/// Le chemin d'un lien `https://app.rewayahacademy.com/#/chemin` recu par le
/// telephone ; `null` : l'adresse est deja un chemin.
///
/// Les liens des courriels portent le chemin dans le fragment, parce que
/// l'application web route ainsi. Dans un navigateur, cette adresse n'arrive
/// jamais ici ; dans l'application d'un magasin, sans cette lecture, chaque lien
/// ouvrirait l'accueil.
String? cheminDuLienMagasin(Uri adresse) {
  if (!VersionMagasin.active) return null;
  final String fragment = adresse.fragment;
  return fragment.startsWith('/') && !fragment.startsWith('//')
      ? fragment
      : null;
}

bool _sous(String chemin, String racine) =>
    chemin == racine || chemin.startsWith('$racine/');
