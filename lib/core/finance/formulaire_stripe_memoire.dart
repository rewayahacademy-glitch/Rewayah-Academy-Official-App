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
    required this.onEnvoi,
    required this.onEchec,
    required this.onRevenir,
    required this.titre,
    required this.resume,
    required this.libelleRetour,
    required this.rassurance,
    required this.libellePayer,
    required this.libellePayerMontant,
    required this.libelleFermer,
    required this.libelleChargement,
    required this.libelleConfirmation,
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

  /// Ou en est la demande de paiement ([EtatEnvoi]).
  final ValueChanged<EtatEnvoi> onEnvoi;

  /// Le formulaire n'a pas pu se monter.
  final VoidCallback onEchec;

  /// Revenir aux soldes sans payer.
  final VoidCallback onRevenir;

  /// Le titre, deja traduit.
  final String titre;

  /// Ce qui est paye (combien, pour qui, quel mois), ou `null` apres un
  /// rechargement : le total de Stripe se montre alors seul.
  final ResumePaiement? resume;

  /// « Payer 55 $ », « Fermer » (la croix), l'attente du formulaire, et ce qui
  /// se lit pendant la confirmation, deja traduits.
  final String Function(String montant) libellePayerMontant;
  final String libelleFermer;
  final String libelleChargement;
  final String libelleConfirmation;

  /// La sortie, deja traduite.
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
