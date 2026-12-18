// H19-E (18/12/2026) : les mots d'un changement d'espace, une seule fois pour
// tous les ecrans. Un espace est un contexte de l'application
// ([racinesDesContextes]) : le bureau de la direction, l'espace enseignant,
// comptable, de controle, l'espace de la famille et l'espace eleve.
//
// La regle (compte rendu `docs/current/HARMONISATION-2026-12-17/H19E-ESPACES.md`
// §1) : le retour ne change jamais d'espace ; un geste volontaire qui ouvre
// une page d'un autre espace l'ouvre en remplacant, et le routeur l'annonce
// en haut (« Vous etes dans ... », « Revenir a ... ») ; une ligne qui mene
// ailleurs le dit sur son libelle (« Ouvrir dans ... »).

import '../i18n/strings.g.dart';
import '../router/routes.dart';
import 'retour_ferme_feuille.dart';

/// « Vous etes dans ... » pour l'espace de racine [racine], ou `null` pour
/// une racine inconnue.
String? vousEtesDans(String racine) => switch (racine) {
  Routes.admin => t.nav.espaces.dans.bureau,
  '/enseignant' => t.nav.espaces.dans.enseignant,
  Routes.comptable => t.nav.espaces.dans.comptable,
  Routes.controleur => t.nav.espaces.dans.controle,
  Routes.tuteurAccueil => t.nav.espaces.dans.famille,
  Routes.eleve => t.nav.espaces.dans.eleve,
  _ => null,
};

/// « Revenir a ... » pour l'espace de racine [racine], ou `null`.
String? revenirA(String racine) => switch (racine) {
  Routes.admin => t.nav.espaces.revenir.bureau,
  '/enseignant' => t.nav.espaces.revenir.enseignant,
  Routes.comptable => t.nav.espaces.revenir.comptable,
  Routes.controleur => t.nav.espaces.revenir.controle,
  Routes.tuteurAccueil => t.nav.espaces.revenir.famille,
  Routes.eleve => t.nav.espaces.revenir.eleve,
  _ => null,
};

/// « Ouvrir dans ... » pour l'espace de racine [racine], ou `null`.
String? ouvrirDans(String racine) => switch (racine) {
  Routes.admin => t.nav.espaces.ouvrir.bureau,
  '/enseignant' => t.nav.espaces.ouvrir.enseignant,
  Routes.comptable => t.nav.espaces.ouvrir.comptable,
  Routes.controleur => t.nav.espaces.ouvrir.controle,
  Routes.tuteurAccueil => t.nav.espaces.ouvrir.famille,
  Routes.eleve => t.nav.espaces.ouvrir.eleve,
  _ => null,
};

/// La racine de l'espace ou [chemin] mene, quand ce n'est pas celui ou l'on
/// est ; `null` quand [chemin] reste dans l'espace courant ou mene a une
/// page commune (le Compte, la salle, la recherche), ou quand l'espace
/// courant n'est pas connu (aucun routeur : un test d'ecran seul).
String? espaceAilleurs(String chemin) {
  final String? cible = contexteDe(chemin);
  final String? ici = RetourFermeFeuille.contexteIci;
  if (cible == null || ici == null || cible == ici) return null;
  return ouvrirDans(cible) == null ? null : cible;
}
