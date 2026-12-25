// Ce qui reste a payer une fois un paiement verifie, tel que le serveur le dit
// (avis `paiement_verifie`, page de resultat, dossier de l'eleve). Aucune somme
// ne se calcule ici.

import 'package:flutter/foundation.dart';

import 'montant.dart';

/// La situation apres la verification d'un paiement.
@immutable
class SituationPaiement {
  /// Cree la situation.
  const SituationPaiement({this.aJour, this.reste, this.frais, this.avant});

  /// Lit la situation dans [j]. Une cle absente ou illisible reste inconnue :
  /// elle n'affirme rien.
  factory SituationPaiement.depuisJson(
    Map<String, dynamic> j, {
    String cleReste = 'reste_a_payer_mineur',
    String cleDevise = 'reste_a_payer_devise',
  }) {
    final Object? devise = j[cleDevise];
    Montant? du(String cle) => switch (j[cle]) {
      final int m when m > 0 && devise is String && devise.isNotEmpty =>
        Montant(m, devise),
      _ => null,
    };
    return SituationPaiement(
      aJour: switch (j['a_jour']) {
        final bool b => b,
        _ => null,
      },
      reste: du(cleReste),
      frais: du('frais_mineur'),
      avant: switch (j['date_limite']) {
        final String d => DateTime.tryParse(d),
        _ => null,
      },
    );
  }

  /// Vrai quand rien ne reste a payer ; `null` : la source ne le dit pas.
  final bool? aJour;

  /// Ce qui reste a payer, ou `null` : rien, ou inconnu.
  final Montant? reste;

  /// Les frais de la famille, sans date limite, ou `null`.
  final Montant? frais;

  /// Jusqu'a quel jour payer, ou `null`.
  final DateTime? avant;
}
