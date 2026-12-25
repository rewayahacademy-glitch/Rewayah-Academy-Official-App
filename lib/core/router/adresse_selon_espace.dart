import 'routes.dart';

/// L'adresse a ouvrir pour cette personne. Tous les avis de paiement (relance,
/// acces suspendu, paiement a verifier, paiement recu) portent l'adresse de la
/// famille ; l'eleve adulte inscrit « pour moi » ([eleveAdulte]) a la meme page
/// dans son espace.
///
/// Seule l'adresse nue, celle d'un avis, se traduit : une recharge partie d'un
/// ecran porte ses profils et garde l'espace d'ou elle part.
String adresseSelonEspace(String adresse, {required bool eleveAdulte}) =>
    eleveAdulte && adresse == Routes.tuteurFoyerRecharge
    ? Routes.eleveFinancesRecharge
    : adresse;
