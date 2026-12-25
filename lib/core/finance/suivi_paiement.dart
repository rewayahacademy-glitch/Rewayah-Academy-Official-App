// Le suivi d'une commande de recharge multi-profils.
//
// Un paiement externe unique, une allocation nominative par profil. **Jamais «
// confirme » au retour d'un ecran externe** (FI9) : seul l'etat rendu par la
// source fait foi, et une meme confirmation recue deux fois ne credite qu'une
// fois (la source est idempotente, l'ecran ne credite rien).

import 'package:flutter/foundation.dart';

import 'montant.dart';
import 'politique_commerciale.dart';
import 'situation_paiement.dart';

/// Les etats d'un paiement.
enum EtatPaiement {
  /// La commande se prepare (`preparing`).
  preparation,

  /// Le prestataire n'a pas encore confirme (`awaiting_confirmation`).
  attenteConfirmation,

  /// Le prestataire a confirme, l'allocation n'a pas commence (`confirmed`).
  confirme,

  /// Les soldes sont en cours de mise a jour (`allocation_in_progress`).
  allocationEnCours,

  /// Les soldes sont credites (`completed`) : le seul etat de reussite.
  termine,

  /// Le paiement a echoue (`failed`) : la selection est gardee.
  echec,

  /// L'argent est arrive, mais pas le montant demande (`failed`,
  /// `montant_incoherent`) : la direction verifie, et rien ne se repaie.
  aVerifier,

  /// La direction a fini de verifier ce paiement ([SuiviPaiement.verification]).
  verifie,

  /// Le paiement a ete annule (`cancelled`).
  annule,

  /// La commande est perimee (`stale`).
  perime,
}

/// La part d'un profil dans une commande.
@immutable
class AllocationProfil {
  /// Cree la part.
  const AllocationProfil({
    required this.profilId,
    required this.prenom,
    required this.montant,
    this.nouveauSolde,
  });

  /// Le profil credite.
  final String profilId;

  /// Son prenom.
  final String prenom;

  /// Le montant attribue a ce profil.
  final Montant montant;

  /// Son nouveau solde, rendu seulement quand l'etat est `termine`.
  final Montant? nouveauSolde;
}

/// Ce qu'une verification a donne, ou la contestation qui la suspend.
@immutable
class VerificationPaiement {
  /// Cree la verification.
  const VerificationPaiement({required this.issue, required this.situation});

  /// `compte`, `rendu`, `motif`, `contestation_perdue`, ou `contestation` : la
  /// banque n'a pas encore tranche, rien n'est termine.
  final String issue;

  /// Ce qui reste a payer.
  final SituationPaiement situation;
}

/// L'etat d'une commande tel que la source le rend.
@immutable
class SuiviPaiement {
  /// Cree le suivi.
  const SuiviPaiement({
    required this.commandeId,
    required this.etat,
    required this.total,
    required this.allocations,
    this.reference,
    this.date,
    this.moyen,
    this.motif,
    this.verification,
  });

  /// L'identifiant de la commande (cle d'idempotence cote source).
  final String commandeId;

  /// L'etat rendu.
  final EtatPaiement etat;

  /// Le total externe, arrete par la source avant le paiement.
  final Montant total;

  /// La repartition par profil, dans l'ordre rendu.
  final List<AllocationProfil> allocations;

  /// La reference du paiement, rendue quand elle existe.
  final String? reference;

  /// La date du paiement, rendue quand elle existe.
  final DateTime? date;

  /// Le moyen de paiement employe, rendu quand il existe : l'ecran ne le deduit
  /// jamais du moyen choisi avant le paiement.
  final RailPaiement? moyen;

  /// Le motif d'un echec, deja redige pour l'utilisateur par la source, ou
  /// `null`.
  final String? motif;

  /// Ce que la verification a donne, quand l'etat est `verifie`.
  final VerificationPaiement? verification;
}

/// L'etat d'un paiement n'a pas pu etre etabli : il est peut-etre fait. Une
/// lecture manquee comme une autre, qui se refait ; jamais « rien n'est paye »,
/// ni « le paiement n'est pas disponible ».
class SuiviIncertain implements Exception {
  /// Cree l'erreur.
  const SuiviIncertain();
}
