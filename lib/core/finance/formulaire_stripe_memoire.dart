import 'package:flutter/widgets.dart';

import 'formulaire_paiement.dart';

/// Hors web : rien a precharger.
void prechargerStripe() {}

/// Hors web : aucun formulaire ne se monte (aucun achat integre hors web au
/// lancement, guide Finance V4 §1.6).
class FormulaireStripe extends StatelessWidget {
  /// Cree le formulaire.
  const FormulaireStripe({
    required this.formulaire,
    required this.onTermine,
    required this.onIncertain,
    required this.onEnRoute,
    required this.onEchec,
    required this.onRevenir,
    required this.titre,
    required this.phrase,
    required this.libelleRetour,
    required this.rassurance,
    required this.libellePayer,
    required this.libelleOuCarte,
    required this.libelleEnCours,
    required this.libelleRefus,
    required this.libelleTotal,
    required this.libelleEnvoiImpossible,
    this.onSignaler,
    super.key,
  });

  /// La session a payer.
  final FormulairePaiement formulaire;

  /// Le paiement est passe dans le formulaire : la page relit l'etat.
  final VoidCallback onTermine;

  /// La demande de paiement est partie, sa reponse manque : la page relit
  /// l'etat, sans rien affirmer.
  final VoidCallback onIncertain;

  /// `true` : la demande de paiement part, sa reponse n'est pas encore la ;
  /// `false` : elle est refusee, ou n'est pas partie.
  final ValueChanged<bool> onEnRoute;

  /// Le formulaire n'a pas pu se monter.
  final VoidCallback onEchec;

  /// Revenir aux soldes sans payer.
  final VoidCallback onRevenir;

  /// Le titre, la phrase et la sortie, deja traduits.
  final String titre;
  final String phrase;
  final String libelleRetour;

  /// La ligne sous le formulaire, deja traduite.
  final String rassurance;

  /// Les libelles de l'element de paiement, deja traduits.
  final String libellePayer;
  final String libelleOuCarte;
  final String libelleEnCours;
  final String libelleRefus;

  /// Le libelle du total et la phrase d'un envoi impossible.
  final String libelleTotal;
  final String libelleEnvoiImpossible;

  /// Le signalement d'une erreur du formulaire au serveur.
  final void Function(String etape, String message)? onSignaler;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
