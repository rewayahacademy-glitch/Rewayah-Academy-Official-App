// Les adresses de la gestion des eleves (CONTRAT-V1 §4.4). Constantes et
// fabriques ; `routes.dart` n'est pas alourdi. Les noms et adresses sont ceux
// du contrat : le lot BARRE-INSCRIPTIONS cree le meme fichier, avec les memes
// noms.

/// Les adresses de la gestion des eleves.
abstract final class RoutesGestionEleves {
  /// La page Inscriptions.
  static const String inscriptions = '/admin/inscriptions';

  /// Une demande, en page.
  static const String inscription = '/admin/inscriptions/:reference';

  /// La page Eleves.
  static const String eleves = '/admin/eleves';

  /// Le dossier d'un eleve.
  static const String eleve = '/admin/eleves/:eleveId';

  /// La page Familles.
  static const String familles = '/admin/familles';

  /// La page d'une famille (l'arbre).
  static const String famille = '/admin/familles/:foyerId';

  /// La page Equipe de la direction.
  static const String equipe = '/admin/equipe';

  /// Un collaborateur et ses capacites.
  static const String collaborateur = '/admin/equipe/collaborateurs/:profilId';

  /// Les contacts masques.
  static const String contactsMasques = '/admin/equipe/signalements-contact';

  /// L'adresse de la demande [reference].
  static String inscriptionPour(String reference) =>
      '$inscriptions/${Uri.encodeComponent(reference)}';

  /// L'adresse de la liste des eleves, sur la vue [vue] (valeur serveur).
  static String elevesVue(String vue) => '$eleves?vue=$vue';

  /// L'adresse du dossier de l'eleve [eleveId].
  static String elevePour(String eleveId) =>
      '$eleves/${Uri.encodeComponent(eleveId)}';

  /// L'adresse de la famille [foyerId].
  static String famillePour(String foyerId) =>
      '$familles/${Uri.encodeComponent(foyerId)}';

  /// L'adresse du collaborateur [profilId].
  static String collaborateurPour(String profilId) =>
      '$equipe/collaborateurs/${Uri.encodeComponent(profilId)}';
}
