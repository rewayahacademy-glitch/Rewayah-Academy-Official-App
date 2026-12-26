/// Recule d'une entree dans l'historique du navigateur. Hors du web, il n'y en
/// a pas : `false`, l'appelant retire la page lui-meme.
bool reculerDansLeNavigateur() => false;

/// Avance d'une entree dans l'historique du navigateur (H19-G, S3-4). Hors du
/// web, il n'y en a pas : `false`.
bool avancerDansLeNavigateur() => false;

/// Hors du navigateur : aucune entree, aucun rang.
int? rangDansLeNavigateur() => null;

/// Hors du navigateur : aucune adresse n'arrive d'ailleurs par l'historique.
bool adresseVenueDAilleurs(Uri cible) => false;
