// Les mouvements d'un profil eleve et le recu d'un paiement, tels qu'une source
// les rend.
//
// **Historique en ajout seul** : un mouvement ne se modifie ni ne se supprime ;
// une correction est un nouveau mouvement. Aucun calcul dans Flutter (FI6) :
// chaque montant arrive deja signe et arrete. Rendu au titulaire et a l'eleve
// adulte pour son seul profil, jamais a l'enfant ni au second adulte (lecon
// 15).

import 'package:flutter/foundation.dart';

import 'montant.dart';
import 'politique_commerciale.dart';
import 'suivi_paiement.dart';

/// La nature d'un mouvement, qui choisit son libelle.
enum NatureMouvement {
  /// Une recharge du solde du profil (credit).
  recharge,

  /// Le debit de la periode financee (mois civil, FI3).
  debitPeriode,

  /// Un avoir (credit).
  avoir,

  /// Une remise (rang familial, reduction calendrier) : credit.
  remise,

  /// La taxe applicable a la periode : debit, distinct de la mensualite.
  taxe,

  /// Le debit d'une seance (`debit` cote serveur) : distinct de la
  /// mensualite, jamais affiche « Mensualite ».
  debitSeance,

  /// Une correction negative du solde (`correction` cote serveur).
  correction,

  /// Un remboursement (`remboursement` cote serveur), montant signe tel que
  /// rendu.
  remboursement,
}

/// L'etat d'un mouvement. Un etat se dit par un texte, jamais par la couleur
/// seule (FI17).
enum StatutMouvement {
  /// Le mouvement est enregistre.
  enregistre,

  /// Le paiement attend la confirmation du prestataire (FI9) : rien n'est
  /// encore credite.
  enConfirmation,
}

/// Ou en est le remboursement d'un paiement, tel que le serveur le dit
/// (`private.h1s_remboursement_json`). Personne ne sait quand l'argent arrive
/// sur le compte de la famille (Stripe ne le dit pas) : aucun etat « recu par
/// votre banque ».
enum EtatRemboursement {
  /// La direction a lance le remboursement ; Stripe ne l'a pas encore pris.
  demande,

  /// Stripe l'a accepte et l'a envoye a la banque de la famille.
  envoye,

  /// Stripe l'a refuse : la direction en est prevenue.
  echec,
}

/// Le remboursement d'un paiement, sur la ligne de ce paiement (H1-SUITE R2).
/// Rien n'est calcule ici : le montant et les dates sont ceux du serveur.
@immutable
class RemboursementPaiement {
  /// Cree le remboursement.
  const RemboursementPaiement({
    required this.etat,
    required this.montant,
    this.demandeLe,
    this.envoyeLe,
    this.echecLe,
  });

  /// Ou il en est.
  final EtatRemboursement etat;

  /// Le montant rendu.
  final Montant montant;

  /// Quand la direction l'a lance ; `null` pour un remboursement fait hors de
  /// l'application (tableau de bord Stripe).
  final DateTime? demandeLe;

  /// Quand l'argent est parti : la date ou Stripe a confirme le
  /// remboursement (`charge.refunded`), stable ensuite ; `null` tant qu'elle
  /// n'est pas connue (aucune date stable du passage a « envoyee »).
  final DateTime? envoyeLe;

  /// Quand Stripe l'a refuse.
  final DateTime? echecLe;

  /// Le jour qui va avec l'etat : celui de la demande, de l'envoi ou du refus,
  /// jamais celui d'une autre marche (« envoye le » ne porte jamais la date
  /// de la demande).
  DateTime? get jour => switch (etat) {
    EtatRemboursement.demande => demandeLe,
    EtatRemboursement.envoye => envoyeLe,
    EtatRemboursement.echec => echecLe,
  };
}

/// Le recu d'un paiement : rien d'autre que ce que la source rend.
@immutable
class RecuPaiement {
  /// Cree le recu.
  const RecuPaiement({
    required this.reference,
    required this.date,
    required this.rail,
    required this.total,
    this.allocations = const <AllocationProfil>[],
  });

  /// La reference du paiement.
  final String reference;

  /// La date du paiement.
  final DateTime date;

  /// Le moyen de paiement (seul le paiement web au lancement, FI10).
  final RailPaiement rail;

  /// Le total paye, arrete par la source.
  final Montant total;

  /// La repartition par profil, dans l'ordre rendu ; vide quand la source ne
  /// la rend pas.
  final List<AllocationProfil> allocations;
}

/// Un mouvement du solde d'un profil.
@immutable
class MouvementProfil {
  /// Cree le mouvement.
  const MouvementProfil({
    required this.id,
    required this.date,
    required this.nature,
    required this.montant,
    this.statut = StatutMouvement.enregistre,
    this.periode,
    this.recu,
    this.remboursement,
    this.geste = false,
  });

  /// L'identifiant.
  final String id;

  /// La date du mouvement.
  final DateTime date;

  /// Ce que represente le mouvement.
  final NatureMouvement nature;

  /// Le montant, **signe** : positif pour un credit, negatif pour un debit.
  final Montant montant;

  /// L'etat rendu.
  final StatutMouvement statut;

  /// Le premier jour du mois debite, pour un debit de periode.
  final DateTime? periode;

  /// Le recu du paiement, quand il en existe un (une recharge). Un
  /// mouvement en confirmation ne le montre pas : il n'est pas encore
  /// credite.
  final RecuPaiement? recu;

  /// Le remboursement de ce paiement, quand il en existe un (H1-SUITE R2) ;
  /// `null` sinon : la ligne reste celle d'avant.
  final RemboursementPaiement? remboursement;

  /// Vrai quand l'academie offre cette somme : l'argent est rendu et le mois
  /// reste paye. Un avoir l'offre ; une correction l'annule, quand la banque a
  /// refuse le remboursement.
  final bool geste;
}

/// Un mouvement du foyer : le mouvement d'un profil, avec le profil qu'il
/// concerne. Rien n'est agrege ni trie dans Flutter : la source rend la liste
/// deja arretee, le plus recent d'abord.
@immutable
class MouvementFoyer {
  /// Cree le mouvement.
  const MouvementFoyer({
    required this.profilId,
    required this.prenom,
    required this.mouvement,
  });

  /// Le profil concerne.
  final String profilId;

  /// Son prenom.
  final String prenom;

  /// Le mouvement, tel que la source le rend.
  final MouvementProfil mouvement;
}
