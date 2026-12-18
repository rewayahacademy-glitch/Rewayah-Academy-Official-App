// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « Il faut
// eviter que le prof se plaigne qu'il a enseigne, mais qu'il n'a pas ete
// paye. Ou bien, il faut eviter aussi qu'il soit paye alors qu'il n'a pas bien
// enseigne ») : l'examen de la paie d'un cours par la direction
// (migration 20261218600100, `public.paie_examens`). Deux natures :
//
// - la contestation, deposee par l'enseignant sur un de ses cours, en une
//   phrase, jusqu'a `paie.contestation_jours` jours apres la fin du mois de
//   paie (DECISION-TARIFS, decision du 03/12/2026, point 7) : sa paie n'attend
//   pas ;
// - le signalement, pose par la direction quand une famille, un eleve ou
//   elle-meme signale le cours : la paie de ce cours seul attend sa decision.
//
// La direction decide : elle maintient le montant, ou le fixe ; une phrase
// toujours, que l'enseignant lit. La decision s'ecrit sur l'examen (qui,
// quoi, quand) et ne se reprend plus. Tout est calcule et garde par le
// serveur ; l'ecran ne fait que lire et transmettre.
//
// Docs : docs/current/HARMONISATION-2026-12-17/H13-PAIE-JUSTE.md, section 12.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';
import 'port_reglages_paie.dart' show SeancePaie;

/// Ce qu'est un examen.
enum NatureExamenPaie {
  /// L'enseignant conteste la paie d'un de ses cours.
  contestation,

  /// Le cours est signale : sa paie attend la direction.
  signalement,
}

/// Qui a ouvert l'examen.
enum OrigineExamenPaie {
  /// L'enseignant (une contestation).
  enseignant,

  /// Une famille a signale le cours.
  famille,

  /// Un eleve a signale le cours.
  eleve,

  /// La direction elle-meme.
  direction,
}

/// Ou en est un examen.
enum StatutExamenPaie {
  /// La direction n'a pas encore decide.
  ouvert,

  /// La direction a garde le montant (et leve la retenue d'un signalement).
  maintenu,

  /// La direction a fixe le montant du cours.
  montantFixe,
}

/// La decision de la direction, telle que le serveur l'a ecrite.
@immutable
class DecisionExamenPaie {
  /// Cree la decision.
  const DecisionExamenPaie({
    required this.statut,
    required this.phrase,
    required this.le,
    this.par,
    this.avant,
    this.montant,
  });

  /// Maintenu ou montant fixe.
  final StatutExamenPaie statut;

  /// La phrase de la direction, que l'enseignant lit.
  final String phrase;

  /// Quand.
  final DateTime le;

  /// Qui, ou `null` si le serveur n'a pas de nom.
  final String? par;

  /// Le montant du cours avant la decision, ou `null`.
  final Montant? avant;

  /// Le montant fixe, ou `null` (maintenu).
  final Montant? montant;
}

/// Ou en est l'examen d'un cours, cote enseignant et cote releve : jamais la
/// note interne de la direction.
@immutable
class SuiviExamenPaie {
  /// Cree le suivi.
  const SuiviExamenPaie({
    required this.statut,
    required this.ouvertLe,
    this.phrase,
    this.origine,
    this.ouvertPar,
    this.decision,
  });

  /// Ouvert, maintenu ou montant fixe.
  final StatutExamenPaie statut;

  /// Quand l'examen a ete ouvert.
  final DateTime ouvertLe;

  /// La phrase de l'enseignant (sa contestation) ; `null` pour un
  /// signalement.
  final String? phrase;

  /// Qui a signale le cours ; `null` pour une contestation.
  final OrigineExamenPaie? origine;

  /// Qui a pose la retenue (releve de la direction seulement).
  final String? ouvertPar;

  /// La decision, une fois prise.
  final DecisionExamenPaie? decision;
}

/// L'examen de la paie d'un cours, tel que l'enseignant le lit sous ce cours
/// dans « Mes revenus ».
@immutable
class ExamenSeanceEnseignant {
  /// Cree l'examen.
  const ExamenSeanceEnseignant({
    this.peutContester = false,
    this.contesterJusquAu,
    this.contestation,
    this.signalement,
  });

  /// Vrai si l'enseignant peut contester ce cours maintenant (capacite
  /// rendue par le serveur).
  final bool peutContester;

  /// Le dernier jour pour contester, ou `null` (reglage absent : aucune
  /// limite n'est inventee).
  final DateTime? contesterJusquAu;

  /// Sa contestation, s'il en a depose une.
  final SuiviExamenPaie? contestation;

  /// Le signalement du cours, s'il y en a un.
  final SuiviExamenPaie? signalement;
}

/// Pour une ligne du releve d'un enseignant (direction) : la direction
/// peut-elle retenir la paie de ce cours, et ou en sont ses examens.
@immutable
class ExamenLigneReleve {
  /// Cree l'etat.
  const ExamenLigneReleve({
    this.peutRetenir = false,
    this.signalement,
    this.contestation,
  });

  /// Vrai si la direction peut retenir la paie de ce cours (capacite rendue
  /// par le serveur : direction, aucun signalement, mois pas encore verse).
  final bool peutRetenir;

  /// Le signalement du cours.
  final SuiviExamenPaie? signalement;

  /// La contestation de l'enseignant.
  final SuiviExamenPaie? contestation;
}

/// Une entree ou une sortie de la salle mesuree par le serveur.
@immutable
class PassageSalle {
  /// Cree le passage.
  const PassageSalle({required this.entree, required this.le});

  /// Vrai pour une entree, faux pour une sortie.
  final bool entree;

  /// Quand.
  final DateTime le;
}

/// Un examen dans la file « Seances a decider » de la direction.
@immutable
class ExamenPaie {
  /// Cree l'examen.
  const ExamenPaie({
    required this.id,
    required this.nature,
    required this.origine,
    required this.enseignantId,
    required this.phrase,
    required this.ouvertLe,
    required this.statut,
    this.enseignant,
    this.ouvertPar,
    this.devise,
    this.montantActuel,
    this.minutesMesurees,
    this.presences = const <PassageSalle>[],
    this.decision,
  });

  /// L'identifiant de l'examen.
  final String id;

  /// Contestation ou signalement.
  final NatureExamenPaie nature;

  /// Qui l'a ouvert.
  final OrigineExamenPaie origine;

  /// L'enseignant dont la paie est examinee.
  final String enseignantId;

  /// Son nom, ou `null`.
  final String? enseignant;

  /// La phrase de l'enseignant (contestation) ou la note de la direction
  /// (signalement, lue par la direction seulement).
  final String phrase;

  /// Quand.
  final DateTime ouvertLe;

  /// Qui l'a ouvert, ou `null`.
  final String? ouvertPar;

  /// Ouvert, maintenu ou montant fixe.
  final StatutExamenPaie statut;

  /// La devise du cours, ou `null`.
  final String? devise;

  /// Le montant du cours pour cet enseignant aujourd'hui, tant que l'examen
  /// est ouvert ; `null` si aucune paie n'est ecrite.
  final Montant? montantActuel;

  /// Les minutes de presence mesurees de cet enseignant, ou `null`.
  final int? minutesMesurees;

  /// Ses entrees et sorties de la salle, mesurees par le serveur.
  final List<PassageSalle> presences;

  /// La decision, une fois prise.
  final DecisionExamenPaie? decision;
}

/// Pourquoi le serveur refuse un geste d'examen.
enum RefusExamenPaie {
  /// La phrase manque ou n'a pas la bonne longueur.
  phrase,

  /// Le cours n'est pas (ou plus) un cours de l'enseignant.
  coursIntrouvable,

  /// Ce cours est deja conteste.
  dejaContestee,

  /// La direction decide deja de la paie de ce cours (file).
  coursEnFile,

  /// Le delai pour contester est passe.
  contestationClose,

  /// Le mois de cet enseignant est deja verse.
  moisDejaVerse,

  /// Le cours est deja signale.
  dejaSignale,

  /// L'examen est deja decide.
  dejaDecide,

  /// Le montant n'est pas valide.
  montant,

  /// Le montant depasse le plafond de la direction.
  plafond,

  /// Le plafond n'est pas regle.
  plafondAbsent,

  /// Aucune politique, ou aucun taux de change, pour ecrire l'argent.
  calculImpossible,

  /// H16-CAISSE (directeur, 18/12/2026, Q11) : les fonds clients engages et
  /// la tresorerie libre ne couvrent pas l'ecart ; rien n'est ecrit, l'examen
  /// reste ouvert ([ExamenPaieRefuse.manque] dit ce qui manque).
  fondsInsuffisants,
}

/// Un refus du serveur, en mots que l'ecran peut dire.
class ExamenPaieRefuse implements Exception {
  /// Cree le refus.
  const ExamenPaieRefuse(this.raison, {this.manque});

  /// La raison.
  final RefusExamenPaie raison;

  /// H16-CAISSE : ce qui manque (USD), quand le serveur le dit ; `null`
  /// sinon.
  final Montant? manque;

  @override
  String toString() => 'ExamenPaieRefuse($raison)';
}

/// Les gestes de l'examen de la paie d'un cours.
abstract interface class PortExamensPaie {
  /// L'enseignant conteste la paie du cours [seanceId] en une [phrase] ; rend
  /// l'examen de ce cours tel que le serveur l'a ecrit.
  Future<ExamenSeanceEnseignant> contester({
    required String seanceId,
    required String phrase,
  });

  /// La direction retient la paie du cours [seanceId] pour l'enseignant
  /// [enseignantId] : une famille, un eleve ou elle-meme le signale
  /// ([origine]), avec sa [note] (lue par la direction seulement).
  Future<void> retenirCours({
    required String seanceId,
    required String enseignantId,
    required OrigineExamenPaie origine,
    required String note,
  });

  /// La direction decide de l'examen [examenId] : [montantMineur] `null`
  /// maintient le montant, sinon le fixe ; la [phrase] est lue par
  /// l'enseignant. Rend le cours tel que le serveur l'a ecrit.
  Future<SeancePaie> decider({
    required String examenId,
    required int? montantMineur,
    required String phrase,
  });
}

/// **Aucune source serveur** (demonstration, tests) : aucun geste.
class ExamensPaieIndisponibles implements PortExamensPaie {
  /// Cree l'implementation.
  const ExamensPaieIndisponibles();

  static const CapaciteIndisponible _manque = CapaciteIndisponible(
    'H13-EXAMEN',
  );

  @override
  Future<ExamenSeanceEnseignant> contester({
    required String seanceId,
    required String phrase,
  }) => Future<ExamenSeanceEnseignant>.error(_manque);

  @override
  Future<void> retenirCours({
    required String seanceId,
    required String enseignantId,
    required OrigineExamenPaie origine,
    required String note,
  }) => Future<void>.error(_manque);

  @override
  Future<SeancePaie> decider({
    required String examenId,
    required int? montantMineur,
    required String phrase,
  }) => Future<SeancePaie>.error(_manque);
}

/// Le port des examens ; surcharge par l'adaptateur Supabase dans
/// `lib/main.dart`.
final Provider<PortExamensPaie> portExamensPaieProvider =
    Provider<PortExamensPaie>((Ref _) => const ExamensPaieIndisponibles());
