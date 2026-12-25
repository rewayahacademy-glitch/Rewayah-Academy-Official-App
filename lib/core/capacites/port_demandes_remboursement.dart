// Demander le remboursement d'un paiement : ce que le contrat prevoit, avant
// toute demande ; la demande ; ou elle en est. Directeur, 24/12/2026 : « Ce qui
// est paye est remboursable : demande avec une raison, validee par la
// direction, visible par l'eleve, la famille et la direction. »
//
// **Aucun calcul ici** : chaque somme, chaque date et ce qu'il advient de la
// classe sont arretes par le serveur, qui verifie aussi que la personne est
// celle qui paie (le titulaire du foyer, ou l'eleve adulte pour ce qu'il a paye
// lui-meme). Un enfant, un second parent et un enseignant sont refuses (42501).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, ProviderOrFamily;

import '../finance/montant.dart';
import '../session/session_controleur.dart';
import 'capacite_indisponible.dart';

/// Pourquoi un paiement est rendu.
enum RaisonRemboursement {
  /// L'inscription est annulee dans les jours qui suivent le premier paiement
  /// (contrat, art. 7).
  retractation('retractation'),

  /// Aucun cours n'a eu lieu, ou la demande de classe est retiree (art. 4).
  pasCommence('pas_commence'),

  /// Deux paiements pour la meme chose (art. 6).
  enDouble('double'),

  /// La somme debitee n'est pas le prix convenu (art. 5 et 16).
  mauvaiseSomme('mauvaise_somme'),

  /// La famille arrete les cours (art. 8).
  arret('arret'),

  /// Une autre raison, ecrite (art. 15).
  autre('autre'),

  /// L'academie arrete les cours (art. 8) : la direction seule.
  academieArrete('academie_arrete'),

  /// L'eleve est parti, ou son compte est supprime : ecrite par le serveur.
  depart('depart'),

  /// Rendu sans raison notee.
  nonPrecisee('non_precisee');

  const RaisonRemboursement(this.code);

  /// Le code du serveur, jamais affiche.
  final String code;

  /// La raison de [code] ; `null` pour un code inconnu.
  static RaisonRemboursement? deCode(Object? code) {
    for (final RaisonRemboursement r in values) {
      if (r.code == code) return r;
    }
    return null;
  }
}

/// Pourquoi une raison ne vaut pas pour ce paiement.
enum CauseImpossible {
  /// Un cours a deja eu lieu.
  coursCommences('cours_commences'),

  /// Aucun autre paiement pour cet eleve.
  unSeulPaiement('un_seul_paiement'),

  /// Ce paiement regle un mois : il n'est pas en trop.
  paieUnMois('paie_un_mois'),

  /// La somme debitee est le prix convenu.
  sommeConforme('somme_conforme'),

  /// Le delai pour changer d'avis est passe.
  delaiPasse('delai_passe'),

  /// Le mois paye a commence.
  moisCommence('mois_commence'),

  /// Tout est deja rendu.
  dejaRendu('deja_rendu'),

  /// Un remboursement est deja en route.
  enCours('remboursement_en_cours'),

  /// Il ne reste rien a rendre.
  rienARendre('rien_a_rendre'),

  /// Le paiement est conteste aupres de la banque : elle retient l'argent
  /// jusqu'a sa reponse.
  contestationOuverte('contestation_ouverte'),

  /// Un code que cette version ne connait pas : la raison reste sans bouton.
  inconnue('');

  const CauseImpossible(this.code);

  /// Le code du serveur, jamais affiche.
  final String code;

  /// La cause de [code] ; [inconnue] pour un code inconnu.
  static CauseImpossible deCode(Object? code) {
    for (final CauseImpossible c in values) {
      if (c.code == code) return c;
    }
    return inconnue;
  }
}

/// Ce qu'il advient de la classe quand le remboursement est accepte.
enum EffetClasse {
  /// L'eleve la quitte tout de suite.
  sort('sort'),

  /// L'eleve la garde jusqu'au dernier jour paye, puis part.
  finDuMois('fin_du_mois'),

  /// Rien ne change.
  reste('reste'),

  /// La direction choisit.
  choisir('choisir'),

  /// L'eleve est deja parti, ou rien n'est dit.
  inchangee('inchangee');

  const EffetClasse(this.code);

  /// Le code du serveur, jamais affiche.
  final String code;

  /// L'effet de [code] ; `null` pour un code inconnu.
  static EffetClasse? deCode(Object? code) {
    for (final EffetClasse e in values) {
      if (e.code == code) return e;
    }
    return null;
  }
}

/// Ou en est une demande, telle que le serveur le dit.
enum EtapeRemboursement {
  /// La direction ne l'a pas encore decidee.
  demandee('demandee'),

  /// Acceptee ; l'argent n'est pas encore parti.
  acceptee('acceptee'),

  /// L'argent est parti vers la banque.
  envoyee('envoyee'),

  /// L'argent est rendu.
  remboursee('remboursee'),

  /// Refusee, avec un motif.
  refusee('refusee'),

  /// La banque ou le prestataire a refuse l'envoi.
  echec('echec'),

  /// Remplacee par une autre demande.
  retiree('retiree');

  const EtapeRemboursement(this.code);

  /// Le code du serveur, jamais affiche.
  final String code;

  /// L'etape de [code] ; `null` pour un code inconnu.
  static EtapeRemboursement? deCode(Object? code) {
    for (final EtapeRemboursement e in values) {
      if (e.code == code) return e;
    }
    return null;
  }

  /// Vrai quand la direction a accepte, quoi qu'il arrive ensuite a l'argent.
  bool get estAcceptee => switch (this) {
    acceptee || envoyee || remboursee || echec => true,
    demandee || refusee || retiree => false,
  };
}

/// Qui est a l'origine d'une demande, telle que la direction la lit.
enum OrigineRemboursement {
  /// Celui qui paie l'a demandee.
  famille('famille'),

  /// La direction a rendu d'elle-meme.
  direction('direction'),

  /// L'eleve est parti, ou son compte est supprime : le serveur l'a ecrite,
  /// personne ne l'a demandee.
  depart('depart');

  const OrigineRemboursement(this.code);

  /// Le code du serveur, jamais affiche.
  final String code;

  /// L'origine de [code] ; `null` pour un code inconnu.
  static OrigineRemboursement? deCode(Object? code) {
    for (final OrigineRemboursement o in values) {
      if (o.code == code) return o;
    }
    return null;
  }
}

/// Une question frequente dont la reponse n'est pas un remboursement (contrat,
/// art. 10).
enum JamaisRembourse {
  /// Une seance que l'eleve a manquee.
  seanceManquee('seance_manquee'),

  /// Une seance annulee par l'academie.
  seanceAnnulee('seance_annulee');

  const JamaisRembourse(this.code);

  /// Le code du serveur, jamais affiche.
  final String code;

  /// La question de [code] ; `null` pour un code inconnu.
  static JamaisRembourse? deCode(Object? code) {
    for (final JamaisRembourse j in values) {
      if (j.code == code) return j;
    }
    return null;
  }
}

/// Ce que rendrait chaque issue quand la direction choisit : l'eleve quitte sa
/// classe, ou il reste. Lu par la direction seulement.
@immutable
class IssuesRemboursement {
  /// Cree les deux issues.
  const IssuesRemboursement({
    required this.sort,
    required this.reste,
    this.geste,
    this.aVenir,
  });

  /// La somme conseillee si l'eleve quitte sa classe.
  final Montant sort;

  /// La somme conseillee si l'eleve reste.
  final Montant reste;

  /// S'il reste : la part que l'academie offre (le mois commence reste paye).
  final Montant? geste;

  /// S'il reste : la part d'un mois a venir, qui redevient a payer.
  final Montant? aVenir;
}

/// Ou en est l'eleve quand aucune somme n'est conseillee (l'academie arrete les
/// cours) : la direction lit ces faits, puis ecrit la somme. Lu par la direction
/// seulement. Directeur, 25/12/2026 : « On ne rembourse pas l'argent comptant
/// mais on remplace la seance ulterieurement. »
@immutable
class FaitsRemboursement {
  /// Cree les faits.
  const FaitsRemboursement({
    required this.seancesSuivies,
    required this.seancesManquees,
    required this.seancesRestantes,
    required this.moisAVenir,
  });

  /// Les seances suivies ce mois-ci.
  final int seancesSuivies;

  /// Celles qui ont eu lieu sans lui.
  final int seancesManquees;

  /// Celles qui sont encore prevues ce mois-ci.
  final int seancesRestantes;

  /// Ce qui a deja paye un mois a venir.
  final Montant moisAVenir;
}

/// Une raison, avec ce que le contrat prevoit pour ce paiement.
@immutable
class CasRemboursement {
  /// Cree le cas.
  const CasRemboursement({
    required this.raison,
    required this.possible,
    required this.classe,
    this.cause,
    this.finLe,
    this.motRequis = false,
    this.seancesSuivies,
    this.montant,
    this.issues,
    this.aSaisir = false,
    this.faits,
    this.creditParrainage,
  });

  /// La raison.
  final RaisonRemboursement raison;

  /// Vrai si la demande peut partir avec cette raison.
  final bool possible;

  /// Pourquoi elle ne le peut pas.
  final CauseImpossible? cause;

  /// Ce qu'il advient de la classe.
  final EffetClasse classe;

  /// Pour un arret : le dernier jour des cours.
  final DateTime? finLe;

  /// Vrai si la personne doit ecrire quelques mots.
  final bool motRequis;

  /// Les seances suivies que la somme deduit.
  final int? seancesSuivies;

  /// La somme prevue ; `null` quand le serveur n'en annonce aucune.
  final Montant? montant;

  /// Les deux issues, quand la direction choisit.
  final IssuesRemboursement? issues;

  /// Vrai quand aucune somme n'est conseillee : la direction ecrit la sienne.
  final bool aSaisir;

  /// Ce que la direction lit avant de l'ecrire.
  final FaitsRemboursement? faits;

  /// Le credit de parrainage qui peut rester au compte, au plus : il ne se rend
  /// pas en argent. Lu par la direction seulement ; `null` sans credit.
  final Montant? creditParrainage;
}

/// Une demande de remboursement, telle que la lit celui qui paie.
@immutable
class DemandeRemboursement {
  /// Cree la demande.
  const DemandeRemboursement({
    required this.id,
    required this.paiementId,
    required this.eleveId,
    required this.prenom,
    required this.raison,
    required this.etape,
    required this.demandeLe,
    required this.parCarte,
    this.mot,
    this.decideLe,
    this.motif,
    this.montant,
    this.classe,
    this.finLe,
    this.sortiLe,
    this.envoyeLe,
    this.rembourseLe,
    this.echecLe,
  });

  /// L'identifiant de la demande.
  final String id;

  /// Le paiement concerne (`PaiementFoyer.id`, `MouvementProfil.id`).
  final String paiementId;

  /// L'eleve dont le mois est paye.
  final String eleveId;

  /// Son prenom.
  final String prenom;

  /// La raison ; `null` pour un code que cette version ne connait pas.
  final RaisonRemboursement? raison;

  /// Ou elle en est.
  final EtapeRemboursement etape;

  /// Quand elle a ete faite.
  final DateTime demandeLe;

  /// Vrai si l'argent revient sur la carte ; faux pour un paiement note a la
  /// main, que la direction rend elle-meme.
  final bool parCarte;

  /// Ce que la personne a ecrit.
  final String? mot;

  /// Quand la direction a decide.
  final DateTime? decideLe;

  /// Pourquoi la direction a refuse.
  final String? motif;

  /// La somme acceptee, ou la somme prevue tant que rien n'est decide ; `null`
  /// quand le serveur n'en annonce aucune.
  final Montant? montant;

  /// Ce qu'il advient de la classe ; `null` quand la famille n'a rien demande
  /// (la direction a rendu d'elle-meme, ou l'eleve est parti).
  final EffetClasse? classe;

  /// Pour un arret accepte : le dernier jour des cours.
  final DateTime? finLe;

  /// Quand l'eleve a quitte sa classe.
  final DateTime? sortiLe;

  /// Quand l'argent est parti ; `null` si la date n'est pas notee.
  final DateTime? envoyeLe;

  /// Quand il a ete rendu ; `null` si la date n'est pas notee.
  final DateTime? rembourseLe;

  /// Quand la banque a refuse ; `null` si la date n'est pas notee.
  final DateTime? echecLe;

  /// Vrai quand la famille a fait cette demande. Le serveur ne rend [classe]
  /// que dans ce cas.
  bool get parLaFamille => classe != null;
}

/// Une demande de remboursement, telle que la direction la lit et la decide
/// dans « A valider ».
@immutable
class RemboursementAValider {
  /// Cree la demande.
  const RemboursementAValider({
    required this.paiementId,
    required this.payeLe,
    required this.parCarte,
    required this.origine,
    required this.paye,
    required this.dejaRendu,
    required this.reste,
    required this.conseille,
    required this.plancher,
    required this.dansDelai,
    required this.refusPossible,
    required this.enClasse,
    required this.etape,
    this.raison,
    this.classe,
    this.paiementReference,
    this.mot,
    this.seancesSuivies = 0,
    this.finLe,
    this.geste,
    this.resteEnClasse,
    this.sortiLe,
    this.reference,
    this.envoiId,
    this.aEnvoyer = false,
    this.incertainLe,
    this.issues,
    this.aSaisir = false,
    this.creditParrainage,
    this.departAEnregistrer = false,
    this.peutAccepter = false,
    this.peutRefuser = false,
  });

  /// Le paiement concerne.
  final String paiementId;

  /// Sa reference, celle que lit la famille.
  final String? paiementReference;

  /// Sa date.
  final DateTime payeLe;

  /// Vrai pour un paiement par carte ; faux pour un paiement note a la main,
  /// que la direction rend elle-meme.
  final bool parCarte;

  /// Qui est a l'origine de la demande.
  final OrigineRemboursement origine;

  /// La raison ; `null` pour un code que cette version ne connait pas.
  final RaisonRemboursement? raison;

  /// Ce que la personne a ecrit.
  final String? mot;

  /// Ce qui a ete paye.
  final Montant paye;

  /// Ce qui a deja ete rendu.
  final Montant dejaRendu;

  /// Le plus qu'on puisse encore rendre.
  final Montant reste;

  /// La somme que le contrat prevoit ; zero quand il n'en prevoit aucune.
  final Montant conseille;

  /// Le minimum du ; zero quand la direction est libre.
  final Montant plancher;

  /// Les seances suivies que la somme deduit ; zero quand rien n'est compte.
  final int seancesSuivies;

  /// Vrai si la demande a ete faite pendant le delai pour changer d'avis.
  final bool dansDelai;

  /// Faux quand le contrat donne ce droit : la demande ne se refuse pas.
  final bool refusPossible;

  /// Ce qu'il advient de la classe ; `null` pour un code que cette version ne
  /// connait pas.
  final EffetClasse? classe;

  /// Pour un arret : le dernier jour des cours.
  final DateTime? finLe;

  /// Une fois acceptee, si l'eleve reste : la part que l'academie offre.
  final Montant? geste;

  /// Vrai si l'eleve est dans une classe aujourd'hui.
  final bool enClasse;

  /// Ou en est la demande.
  final EtapeRemboursement etape;

  /// Une fois acceptee : vrai s'il garde sa classe.
  final bool? resteEnClasse;

  /// Quand il a quitte sa classe.
  final DateTime? sortiLe;

  /// La reference du remboursement fait autrement.
  final String? reference;

  /// Ce que l'envoi au prestataire attend.
  final String? envoiId;

  /// Vrai tant que l'argent d'une demande acceptee n'est pas note parti.
  final bool aEnvoyer;

  /// Quand le prestataire n'a pas repondu a l'envoi : l'argent est peut-etre
  /// parti. Le meme envoi se relance sans risque ; `null` sinon.
  final DateTime? incertainLe;

  /// Ce que rend chaque issue ; `null` quand la direction n'a pas a choisir.
  final IssuesRemboursement? issues;

  /// Vrai quand aucune somme n'est conseillee : la direction ecrit la sienne.
  final bool aSaisir;

  /// Le credit de parrainage qui peut rester au compte, au plus : il ne se rend
  /// pas en argent ; `null` sans credit.
  final Montant? creditParrainage;

  /// Vrai quand un arret accepte finit trop loin pour que le depart de l'eleve
  /// s'enregistre des maintenant : la direction le fera, au [finLe].
  final bool departAEnregistrer;

  /// Vrai si la personne connectee peut accepter, d'apres le serveur.
  final bool peutAccepter;

  /// Vrai si elle peut refuser.
  final bool peutRefuser;

  /// Vrai quand la banque a refuse l'envoi et qu'il reste une somme a rendre :
  /// il se relance.
  bool get aRelancer =>
      etape == EtapeRemboursement.echec && parCarte && reste.mineur > 0;

  /// Vrai quand une demande acceptee attend encore un geste de la direction.
  bool get attendEnvoi => aEnvoyer || aRelancer;
}

/// Ce que le contrat prevoit pour un paiement, avant toute demande.
@immutable
class PrevisionRemboursement {
  /// Cree la prevision.
  const PrevisionRemboursement({
    required this.paiementId,
    required this.eleveId,
    required this.prenom,
    required this.payeLe,
    required this.paye,
    required this.dejaRendu,
    required this.reste,
    required this.parCarte,
    required this.enClasse,
    required this.dansDelai,
    required this.finDuMois,
    required this.cas,
    this.finDelai,
    this.demande,
    this.demandeOuverteId,
    this.jamais = const <JamaisRembourse>[],
  });

  /// Le paiement.
  final String paiementId;

  /// L'eleve dont le mois est paye.
  final String eleveId;

  /// Son prenom.
  final String prenom;

  /// La date du paiement.
  final DateTime payeLe;

  /// Ce qui a ete paye.
  final Montant paye;

  /// Ce qui a deja ete rendu.
  final Montant dejaRendu;

  /// Ce qui peut encore etre rendu.
  final Montant reste;

  /// Vrai pour un paiement par carte ; faux pour un paiement note a la main.
  final bool parCarte;

  /// Vrai si l'eleve est dans une classe.
  final bool enClasse;

  /// Vrai tant que la famille peut changer d'avis sans dire pourquoi.
  final bool dansDelai;

  /// L'instant ou ce delai s'arrete. **Exclu** : c'est le minuit qui suit le
  /// dernier jour, voir [dernierJourDuDelai].
  final DateTime? finDelai;

  /// Le dernier jour du mois en cours.
  final DateTime finDuMois;

  /// La demande de la famille encore ouverte, ou `null`.
  final DemandeRemboursement? demande;

  /// L'identifiant de la demande ouverte, quelle que soit la personne qui l'a
  /// faite (la direction n'en recoit pas la forme de la famille).
  final String? demandeOuverteId;

  /// Les raisons, dans l'ordre du serveur.
  final List<CasRemboursement> cas;

  /// Les questions dont la reponse n'est pas un remboursement.
  final List<JamaisRembourse> jamais;

  /// Vrai si une demande peut partir : il reste quelque chose a rendre, et la
  /// famille n'attend pas deja une reponse. Une demande ecrite par le serveur
  /// au depart de l'eleve n'empeche pas la sienne : elle la remplace.
  bool get peutDemander =>
      reste.mineur > 0 && !(demande?.parLaFamille ?? false);

  /// Les raisons qui valent pour ce paiement.
  List<CasRemboursement> get possibles => <CasRemboursement>[
    for (final CasRemboursement c in cas)
      if (c.possible) c,
  ];

  /// Vrai quand la banque retient l'argent d'un paiement conteste : [dejaRendu]
  /// compte alors une somme que personne n'a encore rendue.
  bool get contestee => cas.any(
    (CasRemboursement c) => c.cause == CauseImpossible.contestationOuverte,
  );

  /// Celles qui ne valent pas, chacune avec sa cause.
  List<CasRemboursement> get impossibles => <CasRemboursement>[
    for (final CasRemboursement c in cas)
      if (!c.possible) c,
  ];
}

/// Le dernier jour entier du delai qui s'arrete a l'instant [fin] (exclu), dans
/// le fuseau de [local] : jamais un jour que le serveur refuserait.
///
/// Le serveur rend le minuit qui suit le dernier jour. Afficher cette date
/// telle quelle annoncerait un jour de trop.
DateTime dernierJourDuDelai(
  DateTime fin,
  DateTime Function(DateTime instant) local,
) {
  final DateTime ici = local(fin);
  return DateTime(ici.year, ici.month, ici.day - 1);
}

/// Pourquoi le serveur a refuse un geste sur un remboursement.
enum MotifRefusRemboursement {
  /// Il faut choisir une raison (RB001).
  raisonRequise('RB001'),

  /// La raison ne vaut pas pour ce paiement (RB002), voir
  /// [RefusRemboursement.cause].
  raisonNonApplicable('RB002'),

  /// Il faut ecrire quelques mots (RB003).
  motRequis('RB003'),

  /// Un remboursement est deja en route (RB004).
  enCours('RB004'),

  /// Cette demande ne se refuse pas (RB005).
  refusInterdit('RB005'),

  /// La somme est sous le minimum du (RB006).
  sommeTropBasse('RB006'),

  /// La somme depasse ce qui reste (RB007).
  sommeTropHaute('RB007'),

  /// Il faut dire si l'eleve garde sa classe (RB008).
  choixClasseRequis('RB008'),

  /// Il faut la reference du remboursement fait autrement (RB009).
  referenceRequise('RB009'),

  /// Une demande attend deja (RB010).
  demandeEnAttente('RB010'),

  /// L'eleve n'a pas pu quitter sa classe (RB011).
  sortieImpossible('RB011'),

  /// Cette raison ne laisse pas choisir pour la classe (RB012).
  choixClasseContraire('RB012'),

  /// Un remboursement vient d'etre accorde sur ce paiement, avec une autre
  /// somme, une autre raison ou un autre choix pour la classe (RB013), voir
  /// [RefusRemboursement.demandeId].
  dejaRenduALInstant('RB013'),

  /// Aucune somme n'est conseillee : la direction doit ecrire la sienne
  /// (RB014).
  sommeRequise('RB014'),

  /// La personne qui a demande ne decide pas (RV001).
  demandeur('RV001'),

  /// Il faut un motif (RV002).
  motifRequis('RV002'),

  /// La demande est deja decidee (RV003).
  dejaDecidee('RV003'),

  /// La saisie est refusee : trop longue, ou incomplete (22023).
  saisie('22023'),

  /// Le paiement n'existe plus (P0002).
  introuvable('P0002'),

  /// La personne n'a pas ce droit (42501).
  acces('42501'),

  /// Un autre refus de la base : la aussi, rien n'est enregistre.
  autre('');

  const MotifRefusRemboursement(this.code);

  /// Le code du serveur, jamais affiche.
  final String code;

  /// Le refus de [code] ; `null` : ce n'est pas un refus connu.
  static MotifRefusRemboursement? deCode(String? code) {
    for (final MotifRefusRemboursement m in values) {
      if (m.code == code) return m;
    }
    return null;
  }
}

/// Le serveur a refuse : rien n'a change.
class RefusRemboursement implements Exception {
  /// Cree le refus.
  const RefusRemboursement(
    this.motif, {
    this.cause,
    this.mineur,
    this.demandeId,
  });

  /// Pourquoi.
  final MotifRefusRemboursement motif;

  /// Pourquoi la raison ne vaut pas ([MotifRefusRemboursement
  /// .raisonNonApplicable]).
  final CauseImpossible? cause;

  /// Le minimum ou le maximum permis, en unites mineures, quand le serveur le
  /// dit (RB006, RB007, RB014).
  final int? mineur;

  /// Le remboursement deja accorde qui a empeche celui-ci
  /// ([MotifRefusRemboursement.dejaRenduALInstant]).
  final String? demandeId;

  @override
  String toString() => 'RefusRemboursement(${motif.name})';
}

/// Demander un remboursement, et suivre ses demandes.
abstract interface class PortDemandesRemboursement {
  /// Ce que le contrat prevoit pour [paiementId]. N'ecrit rien.
  Future<PrevisionRemboursement> prevoir(String paiementId);

  /// Demande le remboursement de [paiementId]. Idempotent par [cle] : la meme
  /// cle rend la meme demande.
  Future<DemandeRemboursement> demander({
    required String paiementId,
    required RaisonRemboursement raison,
    required String cle,
    String? mot,
  });

  /// Les demandes de la personne connectee, la plus recente d'abord.
  Future<List<DemandeRemboursement>> mesDemandes();
}

/// Sans source : aucun bouton, aucune phrase, les ecrans restent comme avant.
class DemandesRemboursementIndisponibles implements PortDemandesRemboursement {
  /// Cree la source absente.
  const DemandesRemboursementIndisponibles();

  /// Ce qui manque au serveur.
  static const String dependance = 'PAIEMENT-S2B';

  @override
  Future<PrevisionRemboursement> prevoir(String paiementId) =>
      Future<PrevisionRemboursement>.error(
        const CapaciteIndisponible(dependance),
      );

  @override
  Future<DemandeRemboursement> demander({
    required String paiementId,
    required RaisonRemboursement raison,
    required String cle,
    String? mot,
  }) => Future<DemandeRemboursement>.error(
    const CapaciteIndisponible(dependance),
  );

  @override
  Future<List<DemandeRemboursement>> mesDemandes() =>
      Future<List<DemandeRemboursement>>.error(
        const CapaciteIndisponible(dependance),
      );
}

/// La source des demandes ; la production la surcharge.
final Provider<PortDemandesRemboursement> portDemandesRemboursementProvider =
    Provider<PortDemandesRemboursement>(
      (Ref _) => const DemandesRemboursementIndisponibles(),
    );

/// Mes demandes de remboursement, relues a chaque ouverture.
final FutureProvider<List<DemandeRemboursement>>
mesDemandesRemboursementProvider =
    FutureProvider.autoDispose<List<DemandeRemboursement>>(
      (Ref ref) async {
        // Apres la deconnexion, aucun appel.
        if (surveillerPersonneConnectee(ref) == null) {
          return const <DemandeRemboursement>[];
        }
        return ref.watch(portDemandesRemboursementProvider).mesDemandes();
      },
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portDemandesRemboursementProvider],
    );

/// Ce que le contrat prevoit pour un paiement, relu a chaque ouverture.
final FutureProviderFamily<PrevisionRemboursement, String>
previsionRemboursementProvider = FutureProvider.autoDispose
    .family<PrevisionRemboursement, String>(
      (Ref ref, String paiementId) async {
        // Apres la deconnexion, aucun appel.
        if (surveillerPersonneConnectee(ref) == null) {
          throw const CapaciteIndisponible(
            DemandesRemboursementIndisponibles.dependance,
          );
        }
        return ref.watch(portDemandesRemboursementProvider).prevoir(paiementId);
      },
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portDemandesRemboursementProvider],
    );
