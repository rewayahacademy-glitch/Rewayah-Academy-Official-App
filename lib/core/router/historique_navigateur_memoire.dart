/// Recule d'une entree dans l'historique du navigateur. Hors du web, il n'y en
/// a pas : `false`, l'appelant retire la page lui-meme.
bool reculerDansLeNavigateur() => false;

/// Hors du navigateur : aucune adresse n'arrive d'ailleurs par l'historique.
bool adresseVenueDAilleurs(Uri cible) => false;
