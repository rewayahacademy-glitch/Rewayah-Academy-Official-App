// FN-115c (pilote, 02/11/2026) : « Rembourser » depuis l'ecran Finance de la
// direction. Decision du directeur du 01/11/2026 (point 7) : le serveur
// propose le montant juste, la direction confirme, l'application rembourse
// par le prestataire.
//
// **Aucun calcul ici** : le montant propose et son detail sont arretes par le
// serveur (`remboursement_paiements_eleve`) ; la confirmation est plafonnee
// par le serveur ; l'envoi au prestataire relit la demande cote serveur.
//
// Depuis le 24/12/2026 (« Ce qui est paye est remboursable »), la direction
// decide aussi la demande d'une famille et rend d'elle-meme avec une raison :
// [PortRemboursementsDirection.decider] et [PortRemboursementsDirection.rendre].

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';
import 'port_demandes_remboursement.dart' show RaisonRemboursement;
import 'port_validations_finance.dart' show DemandeValidation;

/// La regle qui a donne le montant propose.
enum RegleRemboursement {
  /// Dans le delai : ce qui a ete paye, moins les seances suivies.
  delai,

  /// Une formule payee d'avance : les mois commences au prix mensuel normal.
  prepaiement,

  /// Un mois paye, apres le delai : rien a rendre.
  horsDelai,

  /// L'argent n'a pas encore servi : tout peut se rendre. Deux cas, que
  /// [PaiementRemboursable.pourUneDemande] distingue : le premier mois paye
  /// pour une demande de creneau (VT-PAIEMENT), ou un paiement qui n'a encore
  /// regle aucun mois.
  garantie,

  /// Rien a rembourser (paiement non abouti, deja rendu).
  aucune,
}

/// Un paiement d'un eleve, avec ce que le serveur propose de rendre.
class PaiementRemboursable {
  /// Cree le paiement.
  const PaiementRemboursable({
    required this.commandeId,
    required this.reference,
    required this.payeLe,
    required this.paye,
    required this.propose,
    required this.regle,
    this.paiementId,
    this.parCarte = true,
    this.reste,
    this.dejaRendu,
    this.seancesSuivies = 0,
    this.prixSeance,
    this.moisCommences = 0,
    this.prixMensuel,
    this.delaiJours,
    this.pourUneDemande,
    this.inutilise,
  });

  /// La commande payee ; `null` pour un paiement note a la main.
  final String? commandeId;

  /// Le paiement, pour [PortRemboursementsDirection.rendre] ; `null` sur une
  /// base d'avant, qui ne connait que [PortRemboursementsDirection.confirmer].
  final String? paiementId;

  /// Vrai pour un paiement par carte ; faux pour un paiement note a la main,
  /// que la direction rend elle-meme.
  final bool parCarte;

  /// Le plus qu'on puisse encore rendre ; `null` sur une base d'avant.
  final Montant? reste;

  /// La reference de la commande (lisible par la famille).
  final String reference;

  /// La date du paiement.
  final DateTime payeLe;

  /// La part payee pour cet eleve.
  final Montant paye;

  /// Le montant juste propose par le serveur (zero : rien a rendre).
  final Montant propose;

  /// La regle appliquee.
  final RegleRemboursement regle;

  /// Deja rendu (remboursement ou contestation) et deja decide.
  final Montant? dejaRendu;

  /// Les seances suivies depuis le paiement (regle « delai »).
  final int seancesSuivies;

  /// Le prix d'une seance suivie, tire de la politique.
  final Montant? prixSeance;

  /// Les mois commences d'une formule payee d'avance.
  final int moisCommences;

  /// Le prix mensuel normal, sans remise.
  final Montant? prixMensuel;

  /// Le delai de remboursement de la politique, en jours.
  final int? delaiJours;

  /// Regle « garantie » : vrai si ce paiement repondait a une demande de
  /// creneau, faux s'il n'a encore regle aucun mois ; nul tant que le serveur
  /// ne le dit pas, et l'ecran ne le devine pas.
  final bool? pourUneDemande;

  /// La part qui n'a encore paye aucun mois commence, quand le serveur la
  /// donne.
  final Montant? inutilise;

  /// Ce qui le distingue des autres paiements de la liste.
  String get cle => paiementId ?? commandeId ?? reference;

  /// Vrai s'il reste une somme a rendre ; sur une base d'avant, vrai si le
  /// serveur en propose une.
  bool get remboursable => (reste ?? propose).mineur > 0;
}

/// L'issue de l'envoi au prestataire.
enum IssueRemboursement {
  /// Parti chez le prestataire : il apparaitra quand celui-ci le confirme.
  envoye,

  /// Deja passe aux ecritures.
  rembourse,

  /// L'envoi est note comme refuse. Une base d'avant le note aussi quand la
  /// reponse du prestataire s'est perdue.
  refuse,
}

/// Les remboursements decides par la direction.
///
/// [confirmer], [decider] et [rendre] jettent `RefusRemboursement` quand le
/// serveur refuse (rien n'a change) ; toute autre erreur laisse l'issue
/// inconnue : la meme cle rend alors la meme demande.
abstract interface class PortRemboursementsDirection {
  /// Les eleves qui ont au moins un paiement remboursable : la capacite du
  /// serveur qui montre « Rembourser » sur leur ligne.
  Future<Set<String>> elevesRemboursables();

  /// Les paiements d'un eleve, le plus recent d'abord.
  Future<List<PaiementRemboursable>> paiements(String profilId);

  /// Confirme un remboursement de [montant] (au plus le montant propose) ;
  /// rend l'identifiant de la demande. Idempotent par [cle].
  Future<String> confirmer({
    required String commandeId,
    required String profilId,
    required Montant montant,
    required String cle,
  });

  /// Accepte ou refuse la demande [demandeId], et la rend telle qu'elle est
  /// ensuite. [montant] nul : la somme conseillee. [resteEnClasse] ne se dit
  /// que quand la raison laisse le choix. Un envoi que la banque a refuse se
  /// relance en acceptant de nouveau, avec une cle neuve et rien d'autre.
  Future<DemandeValidation> decider({
    required String demandeId,
    required bool accepter,
    required String cle,
    Montant? montant,
    bool? resteEnClasse,
    String? motif,
    String? reference,
  });

  /// Rend [montant] sur [paiementId] sans attendre de demande, et rend la
  /// demande acceptee.
  Future<DemandeValidation> rendre({
    required String paiementId,
    required RaisonRemboursement raison,
    required String cle,
    Montant? montant,
    String? mot,
    bool? resteEnClasse,
    String? reference,
  });

  /// Envoie la demande au prestataire (idempotent par la demande).
  Future<IssueRemboursement> envoyer(String demandeId);
}

/// Sans source : aucun eleve remboursable, rien ne s'ouvre.
class RemboursementsIndisponibles implements PortRemboursementsDirection {
  /// Cree la source vide.
  const RemboursementsIndisponibles();

  static const String _dependance = 'FN-115c';

  @override
  Future<Set<String>> elevesRemboursables() async => const <String>{};

  @override
  Future<List<PaiementRemboursable>> paiements(String profilId) =>
      Future<List<PaiementRemboursable>>.error(
        const CapaciteIndisponible(_dependance),
      );

  @override
  Future<String> confirmer({
    required String commandeId,
    required String profilId,
    required Montant montant,
    required String cle,
  }) => Future<String>.error(const CapaciteIndisponible(_dependance));

  @override
  Future<DemandeValidation> decider({
    required String demandeId,
    required bool accepter,
    required String cle,
    Montant? montant,
    bool? resteEnClasse,
    String? motif,
    String? reference,
  }) =>
      Future<DemandeValidation>.error(const CapaciteIndisponible(_dependance));

  @override
  Future<DemandeValidation> rendre({
    required String paiementId,
    required RaisonRemboursement raison,
    required String cle,
    Montant? montant,
    String? mot,
    bool? resteEnClasse,
    String? reference,
  }) =>
      Future<DemandeValidation>.error(const CapaciteIndisponible(_dependance));

  @override
  Future<IssueRemboursement> envoyer(String demandeId) =>
      Future<IssueRemboursement>.error(const CapaciteIndisponible(_dependance));
}

/// La source des remboursements de la direction.
final Provider<PortRemboursementsDirection>
portRemboursementsDirectionProvider = Provider<PortRemboursementsDirection>(
  (Ref ref) => const RemboursementsIndisponibles(),
);
