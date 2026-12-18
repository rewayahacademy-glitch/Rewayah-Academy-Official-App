// H12 PROFILS ET REGLAGES (directeur, 18/12/2026 : « Il faut permettre aux
// gens de modifier leurs infos en toute securite ») : les deux gestes de
// securite du titulaire du compte que le service d'authentification sait deja
// faire, sans fonction nouvelle cote serveur.
//
// 1. Changer d'adresse electronique : la demande part au service
//    d'authentification, qui envoie un lien de confirmation a la NOUVELLE
//    adresse (et, si le projet l'exige, un second a l'adresse actuelle).
//    L'adresse du compte ne change qu'a la confirmation : rien ne s'ecrit
//    cote client. Le serveur trace la demande et le changement
//    (`20261218400000_h12_trace_compte.sql`).
// 2. Fermer les sessions des autres appareils : le service revoque toutes
//    les sessions du compte sauf celle-ci.
//
// Il n'y a pas de mot de passe a changer : en production, on entre par un code
// ou un lien recu par courriel, ou par Google (`service_auth.dart`).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'capacite_indisponible.dart';

/// Pourquoi une demande de changement d'adresse n'est pas partie.
enum RefusCourriel {
  /// L'adresse est deja celle d'un autre compte.
  dejaUtilisee,

  /// Trop de demandes en peu de temps : le service attend avant d'en envoyer
  /// une autre.
  tropDeDemandes,

  /// Le service ne reconnait pas cette adresse.
  invalide,

  /// Aucune reponse, ou une reponse inattendue.
  autre,
}

/// La demande de changement d'adresse a ete refusee.
@immutable
class ChangementCourrielRefuse implements Exception {
  /// Cree le refus.
  const ChangementCourrielRefuse(this.raison);

  /// La raison, dite en clair par l'ecran.
  final RefusCourriel raison;

  @override
  String toString() => 'ChangementCourrielRefuse(${raison.name})';
}

/// Ce que rend une demande acceptee : l'adresse en attente de confirmation et
/// l'heure de l'envoi du lien, telles que le service les a enregistrees.
@immutable
class DemandeCourriel {
  /// Cree la demande.
  const DemandeCourriel({required this.nouvelle, this.envoyeeLe});

  /// L'adresse demandee.
  final String nouvelle;

  /// L'heure de l'envoi du lien ; `null` si le service ne la rend pas.
  final DateTime? envoyeeLe;
}

/// Pourquoi une adresse saisie ne part pas. Pure.
enum DefautCourriel {
  /// Vide.
  vide,

  /// Pas la forme d'une adresse electronique.
  forme,

  /// La meme que l'adresse actuelle.
  identique,
}

/// Le defaut d'une adresse saisie [saisie] face a l'adresse [actuelle], ou
/// `null` si elle peut partir. La forme est seulement grossiere (un `@`, un
/// point dans le domaine, aucune espace) : le service reste juge. Pure.
DefautCourriel? defautCourriel(String? saisie, {String? actuelle}) {
  final String texte = saisie?.trim() ?? '';
  if (texte.isEmpty) return DefautCourriel.vide;
  if (!_formeCourriel.hasMatch(texte)) return DefautCourriel.forme;
  if (actuelle != null &&
      texte.toLowerCase() == actuelle.trim().toLowerCase()) {
    return DefautCourriel.identique;
  }
  return null;
}

final RegExp _formeCourriel = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// Les gestes de securite du titulaire du compte.
abstract interface class PortSecuriteCompte {
  /// Demande que l'adresse du compte devienne [nouvelle] (deja verifiee par
  /// [defautCourriel]). Leve [ChangementCourrielRefuse] sur un refus du
  /// service, une autre erreur si la reponse n'arrive pas.
  Future<DemandeCourriel> demanderChangementCourriel(String nouvelle);

  /// Ferme toutes les sessions du compte sauf celle de cet appareil.
  Future<void> fermerAutresSessions();
}

/// Tant que l'adaptateur n'est pas branche (tests, demonstration) : chaque
/// geste echoue, et l'ecran ne propose rien.
class SecuriteCompteIndisponible implements PortSecuriteCompte {
  /// Cree l'implementation.
  const SecuriteCompteIndisponible();

  @override
  Future<DemandeCourriel> demanderChangementCourriel(String nouvelle) =>
      Future<DemandeCourriel>.error(const CapaciteIndisponible('H12'));

  @override
  Future<void> fermerAutresSessions() =>
      Future<void>.error(const CapaciteIndisponible('H12'));
}

/// Le port employe par l'application (branche dans `main.dart`).
final Provider<PortSecuriteCompte> portSecuriteCompteProvider =
    Provider<PortSecuriteCompte>(
      (Ref ref) => const SecuriteCompteIndisponible(),
    );
