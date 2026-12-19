// Les reglages de la paie que la direction fixe elle-meme (lot REGLAGES-PAIE,
// 11/12/2026). Aujourd'hui un seul : le minimum de versement des gains de
// remplacement (P5 du guide de l'enseignant, migration 20261211261000). Les
// seances de remplacement d'un enseignant s'additionnent ; elles lui sont
// versees quand leur total atteint ce minimum, sinon elles attendent le mois
// suivant. Le serveur garde la lecture et le geste (direction, compte
// valide) ; rien n'est calcule ici.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';
import 'port_examens_paie.dart' show ExamenPaie;

/// Un minimum deja fixe pour un mois a venir.
@immutable
class MinimumAVenir {
  /// Cree la ligne.
  const MinimumAVenir({required this.moisEffet, required this.montant});

  /// Le premier jour du mois a partir duquel il vaut.
  final DateTime moisEffet;

  /// Le minimum.
  final Montant montant;
}

/// Les reglages de la paie, lus par la direction.
@immutable
class ReglagesPaie {
  /// Cree les reglages.
  const ReglagesPaie({
    required this.moisCourant,
    required this.devise,
    required this.minimumEnVigueur,
    this.minimumDepuis,
    this.minimumsAVenir = const <MinimumAVenir>[],
  });

  /// Le premier jour du mois comptable en cours.
  final DateTime moisCourant;

  /// La devise de la paie du mois en cours.
  final String devise;

  /// Le minimum de versement des remplacements en vigueur ce mois (0 sans
  /// reglage : tout est verse chaque mois).
  final Montant minimumEnVigueur;

  /// Le mois depuis lequel il vaut ; `null` quand il n'a jamais ete fixe.
  final DateTime? minimumDepuis;

  /// Les minimums deja fixes pour un mois a venir, du plus proche au plus
  /// lointain.
  final List<MinimumAVenir> minimumsAVenir;
}

/// Les reglages du point de fin de seance que la direction change
/// (POINT-DE-SEANCE, `point_seance.*` dans `app_config` ; REGLAGES-PAIE
/// point 2, migration 20261211297100).
@immutable
class ReglagesPointSeance {
  /// Cree les reglages.
  const ReglagesPointSeance({
    required this.modifiableHeures,
    required this.aSuiviParSemaine,
    required this.tientLieuDeCahier,
  });

  /// Le delai, en heures, pendant lequel l'enseignant corrige un point
  /// envoye (1 a 168).
  final int modifiableHeures;

  /// Combien de fois par semaine et par etape un « A suivi » laisse par
  /// defaut compte pour une observation « Acquis » (0 a 7).
  final int aSuiviParSemaine;

  /// Vrai : une seance qui a son point n'attend plus son cahier.
  final bool tientLieuDeCahier;

  /// Les bornes du serveur.
  static const int heuresMin = 1;

  /// Une semaine au plus.
  static const int heuresMax = 168;

  /// Sept fois par semaine au plus.
  static const int parSemaineMax = 7;
}

/// La raison d'un refus du serveur, pour une phrase vraie a l'ecran.
enum RefusReglagePaie {
  /// Un mois passe (paie deja calculee) ou un montant hors bornes.
  valeur,

  /// La personne connectee n'est pas la direction.
  droit,
}

/// Un refus du serveur, distinct d'une coupure.
class ReglagePaieRefuse implements Exception {
  /// Cree le refus.
  const ReglagePaieRefuse(this.raison);

  /// La raison.
  final RefusReglagePaie raison;

  @override
  String toString() => 'ReglagePaieRefuse($raison)';
}

/// H1-SUITE (18/12/2026) : pourquoi une seance terminee n'a pas de paie
/// ecrite, telle que le serveur la nomme (`paie_seances_a_regler`).
enum CauseSeancePaie {
  /// La politique du jour de la seance n'a aucun taux par eleve (octobre
  /// 2026, v1.0.0) : la direction fixe le montant.
  politiqueSansTaux,

  /// La seance s'est arretee sur un echec technique : sa duree n'est pas
  /// mesuree.
  echecTechnique,

  /// La presence de l'enseignant n'a pas ete mesuree.
  dureeNonMesuree,

  /// Un reglage de la paie manquait quand la seance s'est terminee.
  reglageDureeAbsent,

  /// Le taux de change de la devise manquait.
  tauxChangeAbsent,

  /// La paie de la seance est deja ecrite, mais une ligne de la file est
  /// restee ouverte : aucune decision ne s'y ecrit, la relire la ferme.
  dejaPayee,

  /// H16-CAISSE (directeur, 18/12/2026, Q11) : la paie est due, mais les
  /// fonds clients engages et la tresorerie libre ne la couvrent pas ; rien
  /// n'est verse, la seance attend que l'argent arrive (voir
  /// [SeancePaie.fonds]).
  fondsInsuffisants,

  /// Une autre cause : le calcul se reprend.
  autre,
}

/// Le geste que le serveur propose pour une seance de la file.
enum GesteSeancePaie {
  /// La direction saisit le montant et son motif.
  fixerMontant,

  /// La direction retient la duree de la classe proposee par le serveur.
  retenirDuree,

  /// La direction relance le calcul (la cause a ete corrigee ailleurs).
  reprendre,
}

/// Ou en est une seance de la file.
enum EtatSeancePaie {
  /// Elle attend une decision.
  enFile,

  /// Sa paie est ecrite.
  payee,

  /// Elle a ete abandonnee (aucune paie).
  abandonnee,

  /// Rien n'est du (aucun eleve compte, classe absente) : elle sort de la
  /// file avec son motif.
  rienDu,
}

/// Ce que donnerait la regle d'aujourd'hui pour une seance d'une ancienne
/// politique sans taux : une information calculee par le serveur, jamais
/// preremplie ni appliquee seule.
@immutable
class TarifAujourdhui {
  /// Cree l'information.
  const TarifAujourdhui({
    required this.politique,
    required this.montant,
    required this.taux,
    required this.presents,
    required this.minutes,
  });

  /// La politique en vigueur aujourd'hui.
  final String politique;

  /// Le montant qu'elle donnerait.
  final Montant montant;

  /// Son taux par eleve present et par heure, pour le public de la classe.
  final Montant taux;

  /// Les eleves qu'elle compterait.
  final int presents;

  /// Les minutes qu'elle paierait.
  final int minutes;
}

/// La decision de la direction ecrite sur la seance : qui, quoi, quand.
@immutable
class DecisionSeancePaie {
  /// Cree la decision.
  const DecisionSeancePaie({
    this.montant,
    this.minutes,
    this.motif,
    this.par,
    this.le,
  });

  /// Le montant fixe, ou `null`.
  final Montant? montant;

  /// La duree retenue en minutes, ou `null`.
  final int? minutes;

  /// Le motif saisi, ou `null`.
  final String? motif;

  /// Qui a decide (nom), ou `null`.
  final String? par;

  /// Quand.
  final DateTime? le;
}

/// H16-CAISSE (18/12/2026) : une paie due que l'argent ne couvre pas encore,
/// telle que le serveur l'a constatee au dernier essai.
@immutable
class FondsSeancePaie {
  /// Cree le constat.
  const FondsSeancePaie({
    required this.du,
    required this.manque,
    required this.depuis,
    this.constateLe,
  });

  /// Ce qui est du pour la seance (devise de la seance).
  final Montant du;

  /// Ce qui manquait aux fonds clients engages et a la tresorerie libre au
  /// dernier essai (USD, la devise des soldes).
  final Montant manque;

  /// Depuis quand la seance attend l'argent.
  final DateTime depuis;

  /// Le dernier essai arrete faute d'argent.
  final DateTime? constateLe;
}

/// Une seance terminee dont la paie n'est pas ecrite, ou qui vient d'etre
/// reglee (la reponse d'un geste).
@immutable
class SeancePaie {
  /// Cree la seance.
  const SeancePaie({
    required this.seanceId,
    required this.debut,
    required this.etat,
    required this.devise,
    this.classe,
    this.adulte = false,
    this.enseignant,
    this.cause,
    this.geste,
    this.enseignantMinutes = 0,
    this.elevesPresents = 0,
    this.elevesInscrits = 0,
    this.fenetreMinutes,
    this.montantDuree,
    this.tarifAujourdhui,
    this.decision,
    this.montant,
    this.traiteLe,
    this.traitePar,
    this.traiteSysteme = false,
    this.traiteMotif,
    this.montantMax,
    this.payeeLe,
    this.dejaPayee = false,
    this.examens = const <ExamenPaie>[],
    this.fonds,
  });

  /// L'identifiant de la seance.
  final String seanceId;

  /// Son debut.
  final DateTime debut;

  /// Ou elle en est.
  final EtatSeancePaie etat;

  /// La devise de la paie de son jour.
  final String devise;

  /// Le nom de sa classe, ou `null`.
  final String? classe;

  /// Vrai pour une classe d'adultes.
  final bool adulte;

  /// Le nom de l'enseignant qui l'a tenue, ou `null`.
  final String? enseignant;

  /// Pourquoi elle attend ; `null` une fois reglee.
  final CauseSeancePaie? cause;

  /// Le geste propose ; `null` une fois reglee.
  final GesteSeancePaie? geste;

  /// Les minutes de presence mesurees de l'enseignant.
  final int enseignantMinutes;

  /// Les eleves comptes presents.
  final int elevesPresents;

  /// Les eleves inscrits a la seance.
  final int elevesInscrits;

  /// La duree de la classe a son horaire, ou `null`.
  final int? fenetreMinutes;

  /// Le montant que donne cette duree, propose par le serveur.
  final Montant? montantDuree;

  /// Ce que donnerait la regle d'aujourd'hui (politique sans taux).
  final TarifAujourdhui? tarifAujourdhui;

  /// La decision de la direction, une fois prise.
  final DecisionSeancePaie? decision;

  /// La paie ecrite, une fois payee.
  final Montant? montant;

  /// Quand la seance est sortie de la file.
  final DateTime? traiteLe;

  /// Qui l'en a sortie (nom), ou `null`.
  final String? traitePar;

  /// Vrai quand le serveur l'a sortie seul (rien n'etait du).
  final bool traiteSysteme;

  /// Le motif de sa sortie, tel que le serveur l'a ecrit.
  final String? traiteMotif;

  /// Le plafond d'un montant fixe pour une seance, lu par le serveur dans
  /// le reglage de la direction (`paie.seance_montant_max_mineur`) ; `null`
  /// quand le reglage manque (le serveur refuse alors tout montant).
  final Montant? montantMax;

  /// Quand la paie de la seance a ete ecrite, une fois payee.
  final DateTime? payeeLe;

  /// Vrai quand le geste n'a rien decide parce que la seance etait deja
  /// payee : la ligne restee ouverte est fermee, la paie reste celle ecrite.
  final bool dejaPayee;

  /// H13 (18/12/2026) : les examens de la paie de ce cours (contestation
  /// d'un enseignant, signalement), ouverts ou decides ; vide sinon.
  final List<ExamenPaie> examens;

  /// H16-CAISSE : ce qui est du et ce qui manque quand la paie attend
  /// l'argent ([CauseSeancePaie.fondsInsuffisants]) ; `null` sinon.
  final FondsSeancePaie? fonds;

  /// Vrai quand un examen de ce cours attend la decision de la direction.
  bool get examenOuvert => examens.any((ExamenPaie e) => e.decision == null);
}

/// H16-TER (19/12/2026) : la somme qui manquait a la tresorerie libre pour
/// rembourser une famille. Le remboursement est parti (il n'est jamais
/// refuse) ; la direction remet la somme, puis le dit par son seul geste,
/// « J'ai remis la somme ». Tout est ecrit par le serveur
/// (`private.h16ter_manque_json`) ; rien n'est calcule ici.
@immutable
class SommeARemettre {
  /// Cree la ligne.
  const SommeARemettre({
    required this.id,
    required this.remboursement,
    required this.manque,
    required this.le,
    this.famille,
    this.remise = false,
    this.remisePar,
    this.remiseLe,
    this.deja = false,
    this.seancesPayees = 0,
  });

  /// Le numero de la ligne dans la file (la cle du geste).
  final int id;

  /// Le remboursement, dans la devise de la famille.
  final Montant remboursement;

  /// Ce qui manquait a la tresorerie libre : la somme a remettre.
  final Montant manque;

  /// Quand le remboursement a ete ecrit et le manque constate.
  final DateTime le;

  /// Le nom de la famille, ou `null` (l'ecran dit « une famille »).
  final String? famille;

  /// Vrai quand la direction a dit avoir remis la somme.
  final bool remise;

  /// Qui l'a dit (nom), ou `null`.
  final String? remisePar;

  /// Quand elle l'a dit.
  final DateTime? remiseLe;

  /// Reponse du geste « J'ai remis la somme » : vrai quand la somme etait
  /// deja remise avant cet appui (le meme geste rejoue, ou une autre personne
  /// de la direction arrivee la premiere) ; rien n'a ete ecrit de plus.
  /// Toujours faux dans la liste.
  final bool deja;

  /// Reponse du geste : le nombre de paies qui attendaient faute d'argent et
  /// que l'apport a permis d'ecrire. Toujours 0 dans la liste.
  final int seancesPayees;
}

/// Les seances en attente de decision, et la capacite d'en decider.
@immutable
class SeancesPaieADecider {
  /// Cree la lecture.
  const SeancesPaieADecider({
    required this.peutDecider,
    required this.seances,
    this.manques = const <SommeARemettre>[],
  });

  /// Vrai quand la personne connectee peut decider (la direction) ; faux
  /// pour la comptabilite, qui lit seulement.
  final bool peutDecider;

  /// Les seances, de la plus ancienne a la plus recente.
  final List<SeancePaie> seances;

  /// H16-TER : les sommes a remettre, de la plus ancienne a la plus recente ;
  /// vide quand rien ne manque (ou d'un serveur d'avant le lot).
  final List<SommeARemettre> manques;

  /// Vrai quand rien n'attend la direction.
  bool get vide => seances.isEmpty && manques.isEmpty;
}

/// La raison d'un refus d'un geste sur une seance de la file.
enum RefusSeancePaie {
  /// Un montant nul ou illisible.
  montant,

  /// Un montant au-dessus du plafond d'une seance (reglage de la direction).
  plafond,

  /// Le reglage du plafond d'une seance manque : aucun montant n'est ecrit.
  plafondAbsent,

  /// Un motif absent ou trop court.
  motif,

  /// La seance n'attend plus de decision (deja reglee).
  dejaReglee,

  /// La duree de la classe est inconnue : il faut fixer le montant.
  fenetre,
}

/// Un refus du serveur sur un geste de la file, distinct d'une coupure.
class SeancePaieRefusee implements Exception {
  /// Cree le refus.
  const SeancePaieRefusee(this.raison);

  /// La raison.
  final RefusSeancePaie raison;

  @override
  String toString() => 'SeancePaieRefusee($raison)';
}

/// Les reglages de la paie, cote direction.
abstract interface class PortReglagesPaie {
  /// Les reglages en vigueur et a venir.
  Future<ReglagesPaie> lire();

  /// Fixe le minimum de versement des remplacements a [montantMineur] (unite
  /// mineure) a partir de [mois] (premier jour ; le mois en cours ou un mois
  /// a venir). Rejouer le meme geste rend le meme etat.
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  });

  /// Les reglages du point de fin de seance.
  Future<ReglagesPointSeance> lirePointSeance();

  /// Change les reglages du point de fin de seance ; rend ceux que le
  /// serveur a ecrits.
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance reglages);

  /// H1-SUITE : les seances terminees dont la paie attend une decision.
  Future<SeancesPaieADecider> seancesADecider();

  /// Paie la seance [seanceId] au montant [montantMineur] fixe par la
  /// direction, avec son [motif] ; rend la seance telle qu'elle est ecrite.
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  });

  /// Retient la duree de la classe proposee par le serveur ; rend la seance
  /// telle qu'elle est ecrite.
  Future<SeancePaie> retenirDureeSeance(String seanceId);

  /// Relance le calcul de la seance ; rend la seance telle qu'elle est
  /// ecrite (toujours en file si la cause demeure).
  Future<SeancePaie> reprendreSeance(String seanceId);

  /// H16-TER : « J'ai remis la somme » sur la ligne [ligne], avec la [cle] du
  /// geste (la meme a chaque nouvel essai). Rend la ligne telle que le
  /// serveur l'a ecrite (qui, quand) ; une ligne deja fermee est rendue
  /// telle qu'elle est. Une ligne introuvable devient [SeancePaieRefusee]
  /// ([RefusSeancePaie.dejaReglee]) ; un refus de droit remonte tel quel.
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  });
}

/// **Aucune source serveur** (demonstration, tests) : le bloc n'est pas
/// montre.
class ReglagesPaieIndisponibles implements PortReglagesPaie {
  /// Cree l'implementation.
  const ReglagesPaieIndisponibles();

  static const CapaciteIndisponible _manque = CapaciteIndisponible(
    'REGLAGES-PAIE',
  );

  @override
  Future<ReglagesPaie> lire() => Future<ReglagesPaie>.error(_manque);

  @override
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  }) => Future<void>.error(_manque);

  @override
  Future<ReglagesPointSeance> lirePointSeance() =>
      Future<ReglagesPointSeance>.error(_manque);

  @override
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance reglages) =>
      Future<ReglagesPointSeance>.error(_manque);

  static const CapaciteIndisponible _manqueFile = CapaciteIndisponible(
    'H1-SUITE',
  );

  @override
  Future<SeancesPaieADecider> seancesADecider() =>
      Future<SeancesPaieADecider>.error(_manqueFile);

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) => Future<SeancePaie>.error(_manqueFile);

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) =>
      Future<SeancePaie>.error(_manqueFile);

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) =>
      Future<SeancePaie>.error(_manqueFile);

  @override
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) => Future<SommeARemettre>.error(_manqueFile);
}

/// Le port des reglages de la paie ; `main.dart` le branche sur Supabase.
final Provider<PortReglagesPaie> portReglagesPaieProvider =
    Provider<PortReglagesPaie>((Ref _) => const ReglagesPaieIndisponibles());

/// Les reglages lus, relus apres chaque geste.
final reglagesPaieProvider = FutureProvider.autoDispose<ReglagesPaie>(
  (Ref ref) => ref.watch(portReglagesPaieProvider).lire(),
);

/// Les reglages du point de fin de seance lus, relus apres chaque geste.
final reglagesPointSeanceProvider =
    FutureProvider.autoDispose<ReglagesPointSeance>(
      (Ref ref) => ref.watch(portReglagesPaieProvider).lirePointSeance(),
    );

/// H1-SUITE : les seances dont la paie attend la direction, relues apres
/// chaque geste.
///
/// Trois essais espaces au plus, puis « Reessayer » a la main ; aucun pour un
/// serveur d'avant le lot (le bloc n'est pas rendu).
final seancesPaieADeciderProvider =
    FutureProvider.autoDispose<SeancesPaieADecider>(
      (Ref ref) => ref.watch(portReglagesPaieProvider).seancesADecider(),
      retry: (int essai, Object erreur) =>
          erreur is CapaciteIndisponible || essai >= 2
          ? null
          : ProviderContainer.defaultRetry(essai, erreur),
    );
