/// VT-PAIEMENT (11/12/2026) : le premier mois paye des l'envoi d'une demande
/// de creneau, tenu en reserve pour elle (`VT-STOCK.md`, « Le paiement a
/// l'envoi (garantie) » ; migrations `20261211270000` et `20261211270100`).
///
/// Ce que le serveur porte, et que Flutter ne decide jamais :
///
/// - **l'etat** de chaque garantie ([EtatGarantie]) et son motif ;
/// - **le montant** : le mois que le serveur propose (`rch_options`, prix de la
///   politique en vigueur) ou le montant paye ; l'ecran le met en forme, il
///   n'additionne et ne calcule rien ;
/// - **la date limite** (delai de remboursement de la politique, compte depuis
///   le paiement), deja dans le fuseau du foyer ;
/// - **la capacite de payer** ([GarantieDemande.peutPayer]) : seul le
///   titulaire du foyer paie, l'ecran lit cette capacite, jamais un role.
///
/// Le paiement lui-meme passe par la recharge existante
/// (`Routes.rechargePour`) : un seul chemin de paiement dans l'application.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';

/// Ou en est le premier mois d'une demande de creneau.
enum EtatGarantie {
  /// Demande vivante sans classe : le premier mois peut se payer.
  aPayer,

  /// Paye, en attente de classe : l'argent est tenu pour la demande.
  enReserve,

  /// La demande est placee : le mois sert au premier mois de la Classe.
  affectee,

  /// A rendre en entier (retrait, fermeture, delai passe, double paiement).
  aRembourser,

  /// Rendu par le prestataire de paiement.
  remboursee,
}

/// Pourquoi un mois est a rendre.
enum MotifGarantie {
  /// La famille a retire sa demande.
  retraitFamille,

  /// La direction a ferme la demande.
  fermeeDirection,

  /// Aucune Classe n'a commence avant la date limite.
  delaiDepasse,

  /// Le mois a ete paye deux fois pour la meme demande.
  doublePaiement,
}

/// Le premier mois d'une demande de creneau, tel que le serveur le rend.
@immutable
class GarantieDemande {
  /// Cree la garantie.
  const GarantieDemande({
    required this.demandeId,
    required this.eleveId,
    required this.etat,
    required this.montant,
    this.motif,
    this.echeance,
    this.delaiJours,
    this.peutPayer = false,
  });

  /// Lit une ligne de `garanties_demande_foyer` ; `null` pour une ligne
  /// illisible (etat inconnu, montant absent) : rien n'est invente.
  static GarantieDemande? depuisJson(Object? brut) {
    if (brut is! Map) return null;
    final EtatGarantie? etat = switch (brut['etat']) {
      'a_payer' => EtatGarantie.aPayer,
      'en_reserve' => EtatGarantie.enReserve,
      'affectee' => EtatGarantie.affectee,
      'a_rembourser' => EtatGarantie.aRembourser,
      'remboursee' => EtatGarantie.remboursee,
      _ => null,
    };
    final Object? m = brut['montant'];
    final Object? demande = brut['demande_id'];
    final Object? eleve = brut['eleve_id'];
    if (etat == null || m is! Map || demande is! String || eleve is! String) {
      return null;
    }
    final Object? mineur = m['mineur'];
    final Object? devise = m['devise'];
    if (mineur is! num || devise is! String) return null;
    final Object? echeance = brut['echeance'];
    final Object? delai = brut['delai_jours'];
    return GarantieDemande(
      demandeId: demande,
      eleveId: eleve,
      etat: etat,
      montant: Montant(mineur.toInt(), devise),
      motif: switch (brut['motif']) {
        'retrait_famille' => MotifGarantie.retraitFamille,
        'fermee_direction' => MotifGarantie.fermeeDirection,
        'delai_depasse' => MotifGarantie.delaiDepasse,
        'double_paiement' => MotifGarantie.doublePaiement,
        _ => null,
      },
      echeance: echeance is String ? DateTime.tryParse(echeance) : null,
      delaiJours: delai is num ? delai.toInt() : null,
      peutPayer: brut['peut_payer'] == true,
    );
  }

  /// La demande concernee.
  final String demandeId;

  /// L'eleve concerne.
  final String eleveId;

  /// Ou en est le mois.
  final EtatGarantie etat;

  /// Le montant rendu par le serveur.
  final Montant montant;

  /// Pourquoi le mois est a rendre (etat [EtatGarantie.aRembourser]).
  final MotifGarantie? motif;

  /// La date limite (jour du foyer) avant laquelle une Classe doit commencer.
  final DateTime? echeance;

  /// Le delai de la politique, pour un mois encore a payer.
  final int? delaiJours;

  /// Capacite rendue par le serveur : la personne connectee peut payer.
  final bool peutPayer;
}

/// Le port de lecture des garanties du foyer connecte.
abstract interface class PortGarantieDemande {
  /// Les garanties des demandes des eleves du foyer.
  Future<List<GarantieDemande>> lire();
}

/// Le port : absent sans branchement serveur (demonstration, tests).
final Provider<PortGarantieDemande?> portGarantieDemandeProvider =
    Provider<PortGarantieDemande?>((Ref _) => null);

/// Les garanties du foyer. Sans port, aucune. Un echec se dit tout de suite,
/// avec « Reessayer » : aucune relance automatique en silence.
final FutureProvider<List<GarantieDemande>> garantiesDemandeProvider =
    FutureProvider.autoDispose<List<GarantieDemande>>((Ref ref) async {
      final PortGarantieDemande? port = ref.watch(portGarantieDemandeProvider);
      if (port == null) return const <GarantieDemande>[];
      return port.lire();
    }, retry: (int _, Object _) => null);
