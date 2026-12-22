// Les obligations payables.
//
// Le montant est **calcule a la source** : jamais un champ de saisie. Un
// recalcul = une nouvelle version. « Signaler un ecart » cree un signalement
// lie a une ligne, sans montant saisi. Consolidation par beneficiaire ; la
// Classe reste un filtre.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../comptable/modeles_comptable.dart';
import '../comptable/statuts_comptable.dart';
import '../finance/montant.dart';
import 'capacite_indisponible.dart';

/// Une obligation payable, consolidee par beneficiaire.
@immutable
class ObligationPayable {
  /// Cree l'obligation.
  const ObligationPayable({
    required this.id,
    required this.version,
    required this.periode,
    required this.beneficiaire,
    required this.montant,
    required this.etat,
    required this.echeance,
    this.lignes = const <LigneCalcul>[],
    this.destination,
    this.preuve,
    this.prestatairePrevu,
    this.permissions = PermissionsFinance.lectureSeule,
    this.classes = const <String>[],
    this.remplacement,
    this.pointsManquants = 0,
  });

  /// L'identifiant.
  final String id;

  /// La version du calcul : un payout se soumet pour (id, version), et une
  /// version changee est refusee « recalculee ».
  final String version;

  /// La periode lisible (« Octobre 2026 »).
  final String periode;

  /// Le beneficiaire.
  final IdentiteBeneficiaire beneficiaire;

  /// Les lignes de calcul, chacune avec sa source.
  final List<LigneCalcul> lignes;

  /// Le montant final, dans sa devise. Jamais modifie ici.
  final Montant montant;

  /// L'etat.
  final EtatPaiementSortant etat;

  /// L'echeance.
  final DateTime echeance;

  /// La methode de payout prevue, masquee par la source.
  final DestinationMasquee? destination;

  /// La preuve ou la source du calcul, lisible.
  final String? preuve;

  /// Le prestataire prevu pour le payout, rendu (nom neutre).
  final String? prestatairePrevu;

  /// Ce que la source permet (`payer`, `demanderValidation`,
  /// `signalerEcart`...) et pourquoi le reste est bloque.
  final PermissionsFinance permissions;

  /// Les Classes concernees (filtre et detail analytique seulement).
  final List<String> classes;

  /// La part des remplacements du mois (P5 du guide), quand l'enseignant en
  /// a fait ou en a en report ; `null` sinon.
  final PartRemplacement? remplacement;

  /// Le nombre de seances du mois dont le point de fin de seance manque :
  /// au-dessus de 0, le versement attend.
  final int pointsManquants;
}

/// La part des remplacements d'un enseignant pour un mois : les gains de
/// remplacement s'additionnent et sont verses quand leur total atteint le
/// minimum fixe par la direction. Chaque montant vient du serveur.
@immutable
class PartRemplacement {
  /// Cree la part.
  const PartRemplacement({
    required this.gainsMois,
    required this.reportEntrant,
    required this.minimum,
    required this.verse,
    required this.retenu,
  });

  /// Les gains de remplacement du mois.
  final Montant gainsMois;

  /// Le report des mois precedents, retenu jusque-la.
  final Montant reportEntrant;

  /// Le minimum de versement du mois.
  final Montant minimum;

  /// Ce qui est verse ce mois (report et gains, minimum atteint).
  final Montant verse;

  /// Ce qui reste retenu et passe au mois suivant.
  final Montant retenu;
}

/// Le filtre de la liste W02, lu depuis l'adresse par la page.
@immutable
class FiltreObligations {
  /// Cree le filtre.
  const FiltreObligations({this.filtre, this.type, this.classe});

  /// Aucun filtre.
  static const FiltreObligations tout = FiltreObligations();

  /// Le filtre d'etat (`?filtre=`).
  final FiltrePaiements? filtre;

  /// Le type de beneficiaire (`?type=`).
  final TypeBeneficiaire? type;

  /// La Classe (`?classe=`).
  final String? classe;

  /// Vrai quand aucun filtre n'est pose.
  bool get estVide => filtre == null && type == null && classe == null;

  // L'egalite par valeur : le filtre sert de cle a la lecture de la liste
  // (`obligationsPayablesProvider`), deux filtres egaux lisent une fois.
  @override
  bool operator ==(Object other) =>
      other is FiltreObligations &&
      other.filtre == filtre &&
      other.type == type &&
      other.classe == classe;

  @override
  int get hashCode => Object.hash(filtre, type, classe);
}

/// Un signalement d'ecart depose.
@immutable
class SignalementEcart {
  /// Cree le signalement.
  const SignalementEcart({
    required this.id,
    required this.obligationId,
    required this.ligneId,
    required this.date,
  });

  /// L'identifiant du signalement.
  final String id;

  /// L'obligation.
  final String obligationId;

  /// La ligne de calcul visee.
  final String ligneId;

  /// La date de depot rendue par la source.
  final DateTime date;
}

/// Les obligations payables.
abstract interface class PortObligationsPayables {
  /// La liste, filtree.
  Future<List<ObligationPayable>> liste(FiltreObligations filtre);

  /// Le detail d'une obligation (W03).
  Future<ObligationPayable> detail(String obligationId);

  /// « Signaler un ecart » sur une ligne, avec un motif choisi et **aucun
  /// montant**. [cleIdempotence] est generee par l'app une fois par signalement
  /// et rejouee telle quelle : un double appui ou une reponse perdue ne cree
  /// qu'un signalement.
  Future<SignalementEcart> signalerEcart({
    required String obligationId,
    required String ligneId,
    required String motif,
    required String cleIdempotence,
  });

  /// Le journal d'une obligation.
  Future<List<EntreeJournal>> journal(String obligationId);
}

/// **Aucune source serveur a ce jour**.
class ObligationsPayablesIndisponibles implements PortObligationsPayables {
  /// Cree l'implementation.
  const ObligationsPayablesIndisponibles();

  static const CapaciteIndisponible _manque = CapaciteIndisponible('CPT-BR-01');

  @override
  Future<List<ObligationPayable>> liste(FiltreObligations filtre) =>
      Future<List<ObligationPayable>>.error(_manque);

  @override
  Future<ObligationPayable> detail(String obligationId) =>
      Future<ObligationPayable>.error(_manque);

  @override
  Future<SignalementEcart> signalerEcart({
    required String obligationId,
    required String ligneId,
    required String motif,
    required String cleIdempotence,
  }) => Future<SignalementEcart>.error(_manque);

  @override
  Future<List<EntreeJournal>> journal(String obligationId) =>
      Future<List<EntreeJournal>>.error(_manque);
}

/// Le port ; la demonstration le surcharge (`paiements_demo.dart`).
final Provider<PortObligationsPayables> portObligationsPayablesProvider =
    Provider<PortObligationsPayables>(
      (Ref _) => const ObligationsPayablesIndisponibles(),
    );
