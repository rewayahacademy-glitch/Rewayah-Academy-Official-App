// GESTION-ELEVES (contrat §4.4) : les adresses des pages de la gestion des
// eleves. Cette branche (V1-E-EQUIPE) ne pose que les trois adresses de
// l'equipe ; les autres lots d'ecrans ajoutent les leurs dans la meme classe.
library;

/// Les adresses de la gestion des eleves.
abstract final class RoutesGestionEleves {
  /// L'equipe de la direction (capacite `equipe.voir`).
  static const String equipe = '/admin/equipe';

  /// Un collaborateur et ses capacites (capacite `equipe.voir`).
  static const String collaborateur = '/admin/equipe/collaborateurs/:profilId';

  /// Les contacts masques (capacite `messages.signalements_contact`).
  static const String contactsMasques = '/admin/equipe/signalements-contact';

  /// L'adresse d'un collaborateur.
  static String collaborateurDe(String profilId) =>
      '/admin/equipe/collaborateurs/$profilId';
}
