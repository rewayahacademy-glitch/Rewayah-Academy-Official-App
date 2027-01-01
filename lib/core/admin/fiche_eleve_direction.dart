/// La fiche complete d'un eleve, lue par la direction d'un seul appel,
/// `fiche_eleve_direction` (migration 20261201010000).
///
/// Le serveur decide de tout : la garde (direction active), le masquage
/// d'identite, l'etape et le rythme de la progression, l'etat de presence.
/// **Rien n'est calcule ici, rien n'est invente** : une donnee absente cache sa
/// ligne, un eleve inconnu rend `null` (page « introuvable »).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../finance/montant.dart';
import '../finance/situation_paiement.dart';
import '../presence/service_presence.dart' show CorrigePar, PresenceTemps;

/// Le tuteur dont depend un eleve.
@immutable
class TuteurFiche {
  /// Cree un tuteur.
  const TuteurFiche({
    required this.id,
    this.matricule,
    this.prenom,
    this.nom,
    this.courriel,
    this.telephone,
  });

  /// Lit le tuteur ; nul si le serveur n'en rend pas.
  static TuteurFiche? depuisJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    return TuteurFiche(
      id: json['id'] as String,
      matricule: _texte(json['matricule']),
      prenom: _texte(json['prenom']),
      nom: _texte(json['nom']),
      courriel: _texte(json['courriel']),
      telephone: _texte(json['telephone']),
    );
  }

  /// Son identifiant de profil (la famille s'ouvre par lui).
  final String id;

  /// Son matricule (jamais masque) : la famille s'ouvre par lui.
  final String? matricule;

  /// Son prenom ; nul sous masquage d'identite.
  final String? prenom;

  /// Son nom ; nul sous masquage d'identite.
  final String? nom;

  /// Son courriel ; nul sous masquage ou sans adresse.
  final String? courriel;

  /// Son telephone, quand il en a un.
  final String? telephone;

  /// Prenom et nom, ou vide.
  String get libelle => <String?>[
    prenom,
    nom,
  ].whereType<String>().where((String s) => s.isNotEmpty).join(' ');
}

/// Un creneau hebdomadaire de la classe, a l'heure de la classe.
@immutable
class CreneauFiche {
  /// Cree un creneau.
  const CreneauFiche({
    required this.jour,
    required this.heure,
    this.minute = 0,
    this.dureeMinutes,
  });

  /// Le jour, de 1 (lundi) a 7.
  final int jour;

  /// L'heure pleine, dans le fuseau de la classe.
  final int heure;

  /// La minute de l'heure : 0, 15, 30 ou 45. 0 pour une heure pleine et pour
  /// une reponse qui ne la rend pas.
  final int minute;

  /// La duree, quand le serveur la dit.
  final int? dureeMinutes;
}

/// Une classe active de l'eleve.
@immutable
class ClasseFiche {
  /// Cree une classe.
  const ClasseFiche({
    required this.id,
    required this.libelle,
    required this.fuseau,
    required this.creneaux,
    this.enseignantId,
    this.enseignantPrenom,
    this.enseignantNom,
    this.depuis,
  });

  /// Son identifiant.
  final String id;

  /// Son nom.
  final String libelle;

  /// Le fuseau IANA de la classe.
  final String fuseau;

  /// Ses creneaux.
  final List<CreneauFiche> creneaux;

  /// L'enseignant attitre, quand il y en a un.
  final String? enseignantId;

  /// Son prenom ; nul sous masquage.
  final String? enseignantPrenom;

  /// Son nom ; nul sous masquage.
  final String? enseignantNom;

  /// L'entree de l'eleve dans la classe.
  final DateTime? depuis;

  /// Le nom de l'enseignant, ou vide.
  String get enseignant => <String?>[
    enseignantPrenom,
    enseignantNom,
  ].whereType<String>().where((String s) => s.isNotEmpty).join(' ');
}

/// Une seance passee et la presence de l'eleve.
@immutable
class SeanceFiche {
  /// Cree une seance.
  const SeanceFiche({
    required this.debut,
    required this.etat,
    this.statut = '',
    this.mesure,
    this.retardMinutes,
    this.minutesConnectees,
    this.corrigePar,
  });

  /// Le statut de la seance (`ended`, `teacher_absent`...).
  final String statut;

  /// La presence mesuree, celle que lit la famille ; nulle pour une seance non
  /// tenue, ou avec un serveur plus ancien ([etat] sert alors).
  final PresenceTemps? mesure;

  /// Les minutes de retard a l'entree ; nulles sans retard.
  final int? retardMinutes;

  /// Les minutes de connexion mesurees.
  final int? minutesConnectees;

  /// Qui a corrige la presence a la main ; nul quand elle est mesuree.
  final CorrigePar? corrigePar;

  /// La seance n'a pas eu lieu, sans que l'eleve y soit pour rien.
  bool get nonTenue => statut == 'teacher_absent' || statut == 'tech_failure';

  /// Son debut.
  final DateTime debut;

  /// L'etat de presence rendu par le serveur (`presente`, `absente`...).
  final String etat;
}

/// Les presences de l'eleve.
@immutable
class PresencesFiche {
  /// Cree les presences.
  const PresencesFiche({
    required this.total,
    required this.presents,
    required this.retards,
    required this.absents,
    required this.excuses,
    required this.dernieres,
    this.partiels,
  });

  /// Presente une partie de la seance ; nul avec un serveur plus ancien.
  final int? partiels;

  /// Les seances tenues ou manquees, jamais celles a venir.
  final int total;

  /// Presente.
  final int presents;

  /// En retard.
  final int retards;

  /// Absente.
  final int absents;

  /// Excusee.
  final int excuses;

  /// Les dernieres seances, la plus recente d'abord.
  final List<SeanceFiche> dernieres;
}

/// Ou en est l'eleve du programme.
@immutable
class ProgressionFiche {
  /// Cree la progression.
  const ProgressionFiche({
    required this.etape,
    this.ordre,
    this.cycle,
    this.depuis,
    this.dateLimite,
    this.rythme,
  });

  /// Le nom de l'etape en cours.
  final String etape;

  /// Son rang.
  final int? ordre;

  /// Son cycle.
  final String? cycle;

  /// L'entree dans l'etape ; nulle quand le serveur la retient.
  final DateTime? depuis;

  /// La date limite ; nulle quand le serveur la retient.
  final DateTime? dateLimite;

  /// Le rythme rendu par le serveur (`en_avance`, `dans_les_temps`...).
  final String? rythme;
}

/// Les reponses de l'admission.
@immutable
class AdmissionFiche {
  /// Cree les reponses.
  const AdmissionFiche({
    this.age,
    this.niveau,
    this.objectif,
    this.langue,
    this.langueSecours,
    this.langueAutre,
    this.moments = const <String>[],
    this.riwaya,
    this.riwayaAutre,
    this.memorise,
    this.juz = const <int>[],
    this.sourates = const <String>[],
    this.source,
  });

  /// L'age declare d'un enfant.
  final int? age;

  /// Le niveau declare (code).
  final String? niveau;

  /// L'objectif declare (code).
  final String? objectif;

  /// La langue de cours (code).
  final String? langue;

  /// La langue de secours.
  final String? langueSecours;

  /// Une autre langue, ecrite par la famille.
  final String? langueAutre;

  /// Les moments de la journee (`matin`, `apres_midi`, `soir`).
  final List<String> moments;

  /// La lecture du Coran (`hafs`, `warsh`, `autre`).
  final String? riwaya;

  /// La lecture ecrite par la famille pour `autre`.
  final String? riwayaAutre;

  /// La quantite deja memorisee (code).
  final String? memorise;

  /// Les juz indiques.
  final List<int> juz;

  /// Les sourates indiquees (codes).
  final List<String> sourates;

  /// Comment la famille a connu l'academie.
  final String? source;

  /// Vrai quand rien n'a ete repondu.
  bool get vide =>
      age == null &&
      niveau == null &&
      objectif == null &&
      langue == null &&
      langueSecours == null &&
      langueAutre == null &&
      moments.isEmpty &&
      riwaya == null &&
      memorise == null &&
      juz.isEmpty &&
      sourates.isEmpty &&
      source == null;
}

/// L'etat de paiement d'un eleve, tel que le serveur le deduit, jamais calcule
/// ici.
enum EtatPaiementEleve {
  /// Une facture attend, ou rien n'a encore ete paye.
  aPayer,

  /// Le mois est regle.
  paye,

  /// L'acces est ferme faute de paiement.
  enRetard,

  /// L'acces est offert (remise de 100 %).
  exonere,

  /// Un paiement de l'eleve est a verifier : il passe avant « À payer ».
  aVerifier;

  /// Lit le mot du serveur ; `aPayer` quand il est inconnu (jamais un faux
  /// « paye »).
  static EtatPaiementEleve depuis(Object? v) => switch (v) {
    'paye' => EtatPaiementEleve.paye,
    'en_retard' => EtatPaiementEleve.enRetard,
    'exonere' => EtatPaiementEleve.exonere,
    'a_verifier' => EtatPaiementEleve.aVerifier,
    _ => EtatPaiementEleve.aPayer,
  };
}

/// La derniere facture non annulee de l'eleve.
@immutable
class FactureFiche {
  /// Cree la facture.
  const FactureFiche({
    required this.mois,
    required this.totalMineur,
    required this.devise,
    required this.statut,
  });

  /// Le mois facture (premier jour).
  final DateTime mois;

  /// Le total, en unites mineures de [devise].
  final int totalMineur;

  /// La devise (ISO 4217).
  final String devise;

  /// `a_financer` ou `financee`, tel que le serveur le dit.
  final String statut;

  /// Vrai quand la facture attend son paiement.
  bool get attendPaiement => statut == 'a_financer' && totalMineur > 0;
}

/// La remise en cours : acces offert, prix special ou bourse.
@immutable
class RemiseFiche {
  /// Cree la remise.
  const RemiseFiche({
    required this.nature,
    required this.moisFin,
    this.pourMille,
    this.montantMineur,
    this.devise,
  });

  /// `acces_offert`, `prix_special` ou `bourse`.
  final String nature;

  /// Le dernier mois couvert (premier jour).
  final DateTime moisFin;

  /// La reduction en pour mille, quand elle se dit ainsi.
  final int? pourMille;

  /// Le prix du mois, quand c'est un montant.
  final int? montantMineur;

  /// La devise du montant.
  final String? devise;
}

/// Une contestation de la famille aupres de sa banque.
@immutable
class ContestationFiche {
  /// Cree la contestation.
  const ContestationFiche({
    required this.statut,
    required this.montant,
    required this.ouverteLe,
    this.closeLe,
  });

  /// Lit la contestation ; `null` sans elle, ou illisible.
  static ContestationFiche? depuisJson(Object? json) {
    if (json is! Map) return null;
    final String? statut = _texte(json['statut']);
    final Object? mineur = json['montant_mineur'];
    final String? devise = _texte(json['devise']);
    final DateTime? ouverte = _instant(json['ouvert_le']);
    if (statut == null || mineur is! num || devise == null || ouverte == null) {
      return null;
    }
    return ContestationFiche(
      statut: statut,
      montant: Montant(mineur.toInt(), devise),
      ouverteLe: ouverte,
      closeLe: _instant(json['clos_le']),
    );
  }

  /// `enquete`, `ouvert`, `gagne`, `perdu` ou `enquete_close`.
  final String statut;

  /// La somme contestee.
  final Montant montant;

  /// Depuis quand.
  final DateTime ouverteLe;

  /// Quand la banque a tranche, ou `null`.
  final DateTime? closeLe;
}

/// Un paiement recu d'une autre somme que celle demandee. Toutes les sommes
/// viennent du serveur ; aucune ne se recalcule ici.
@immutable
class PaiementAVerifierFiche {
  /// Cree le paiement.
  const PaiementAVerifierFiche({
    required this.commandeId,
    required this.reference,
    required this.depuis,
    required this.demande,
    this.essai = false,
    this.recu,
    this.rendu,
    this.compte,
    this.reste,
    this.doublePossible,
    this.rouvertLe,
    this.contestation,
    this.closLe,
    this.closComment,
    this.closPar,
    this.closMotif,
    this.peutEtreCompte = false,
    this.refusCompte,
    this.issue,
    this.situation = const SituationPaiement(),
    this.sansGarantie = false,
  });

  /// Lit un element de `paiement.a_verifier` ; `null` s'il est illisible.
  static PaiementAVerifierFiche? depuisJson(Object? json) {
    if (json is! Map) return null;
    final String? commande = _texte(json['commande_id']);
    final String? reference = _texte(json['reference']);
    final DateTime? depuis = _instant(json['depuis']);
    final Object? demande = json['demande_mineur'];
    final String? devise = _texte(json['devise']);
    if (commande == null ||
        reference == null ||
        depuis == null ||
        demande is! num ||
        devise == null) {
      return null;
    }
    // Ce qui est rendu et ce qui reste sont dans la devise recue.
    final String deviseRecue = _texte(json['recu_devise']) ?? devise;
    Montant? montant(String cle, String d) => switch (json[cle]) {
      final num v => Montant(v.toInt(), d),
      _ => null,
    };
    Montant? positif(String cle, String d) => switch (montant(cle, d)) {
      final Montant m when m.mineur > 0 => m,
      _ => null,
    };
    return PaiementAVerifierFiche(
      commandeId: commande,
      reference: reference,
      depuis: depuis,
      demande: Montant(demande.toInt(), devise),
      essai: json['essai'] == true,
      recu: _texte(json['recu_devise']) == null
          ? null
          : montant('recu_mineur', deviseRecue),
      rendu: montant('rendu_mineur', deviseRecue),
      compte: montant('compte_mineur', devise),
      reste: montant('reste_mineur', deviseRecue),
      doublePossible: positif('double_possible_mineur', deviseRecue),
      rouvertLe: _instant(json['rouvert_le']),
      contestation: ContestationFiche.depuisJson(json['contestation']),
      closLe: _instant(json['clos_le']),
      closComment: _texte(json['clos_comment']),
      closPar: _texte(json['clos_par']),
      closMotif: _texte(json['clos_motif']),
      peutEtreCompte: json['peut_etre_compte'] == true,
      refusCompte: _texte(json['refus_compte']),
      issue: _texte(json['issue']),
      situation: SituationPaiement.depuisJson(Map<String, dynamic>.from(json)),
      sansGarantie: json['sans_garantie'] == true,
    );
  }

  /// La commande, pour la clore.
  final String commandeId;

  /// La reference que la famille, la direction et Stripe lisent.
  final String reference;

  /// Depuis quand il est a verifier.
  final DateTime depuis;

  /// La somme demandee.
  final Montant demande;

  /// Vrai pour un paiement d'essai, sans argent reel.
  final bool essai;

  /// La somme recue, ou `null` quand elle est inconnue.
  final Montant? recu;

  /// Ce qui est deja rendu.
  final Montant? rendu;

  /// Ce qui est encore sur le solde pour ce paiement : une somme rendue en sort.
  final Montant? compte;

  /// Ce qui reste, dit par le serveur ; `null` : inconnu, jamais zero.
  final Montant? reste;

  /// Une somme saisie pour la famille sans la reference de ce paiement,
  /// peut-etre le meme argent, ou `null`.
  final Montant? doublePossible;

  /// Quand la banque a refuse le remboursement, ou `null`.
  final DateTime? rouvertLe;

  /// La contestation de la famille, ou `null`.
  final ContestationFiche? contestation;

  /// Quand il a ete clos, ou `null` : ouvert.
  final DateTime? closLe;

  /// `rendu`, `compte`, `motif` ou `conteste`.
  final String? closComment;

  /// Qui l'a clos ; `null` sous masquage d'identite.
  final String? closPar;

  /// Pourquoi il a ete clos.
  final String? closMotif;

  /// Vrai quand le serveur accepte de le compter sur le solde.
  final bool peutEtreCompte;

  /// Pourquoi le serveur refuse de le compter : `contestation`, `clos`,
  /// `essai`, `devise`, `somme_inconnue`, ou `null`.
  final String? refusCompte;

  /// Comment il a ete clos, ou `null` : ouvert, ou non dit ([issueLue]).
  final String? issue;

  /// Ce qui reste a payer pour l'eleve du dossier, une fois clos.
  final SituationPaiement situation;

  /// Vrai quand l'eleve n'a pas de classe : aucune alerte ne rappellera
  /// l'echeance de sa demande.
  final bool sansGarantie;

  /// Vrai tant que personne ne l'a clos.
  bool get ouvert => closLe == null;

  /// Vrai tant que l'eleve ne doit rien payer a cause de lui. Comme le serveur
  /// (`pav_ouvert`) : ni un essai, ni un argent que la banque retient ou a
  /// repris.
  bool get enVerification =>
      ouvert && !essai && !conteste && contestation?.statut != 'perdu';

  /// Ce qui peut encore etre compte sur le solde, ou `null` : le serveur ne le
  /// permet pas, ne le dit pas, ou l'argent est tenu par la banque.
  Montant? get aCompter => switch (reste) {
    final Montant r
        when ouvert &&
            peutEtreCompte &&
            !conteste &&
            contestation?.statut != 'perdu' &&
            recu != null &&
            r.devise == demande.devise &&
            r.mineur > 0 =>
      r,
    _ => null,
  };

  /// La famille conteste ce paiement, la banque n'a pas tranche : ni compter, ni
  /// clore.
  bool get conteste => contestation?.statut == 'ouvert';

  /// Comment il a ete clos : `compte`, `rendu`, `motif`, `contestation_perdue`,
  /// ou `null` quand il est ouvert. Une contestation, en cours ou perdue pour une
  /// partie, ne dit pas comment il a ete clos : sa phrase est a part
  /// ([contestation]).
  String? get issueLue => ouvert
      ? null
      : switch (issue) {
          null || 'contestation' || 'contestation_perdue' =>
            closComment == 'conteste' ? 'contestation_perdue' : closComment,
          final String i => i,
        };

  /// Vrai quand la direction a quelque chose a clore.
  bool get aClore => !conteste && (ouvert || doublePossible != null);
}

/// Pourquoi le serveur refuse de clore un paiement a verifier.
enum MotifRefusCloture {
  /// La personne n'est pas de la direction.
  droits,

  /// Le motif est trop court ou trop long.
  motif,

  /// Ce paiement n'est plus a verifier.
  introuvable,

  /// La famille le conteste : la banque tranche d'abord.
  contestation,
}

/// Le serveur a refuse de clore : rien n'a change.
class RefusCloture implements Exception {
  /// Cree le refus.
  const RefusCloture(this.motif);

  /// La raison.
  final MotifRefusCloture motif;

  @override
  String toString() => 'RefusCloture(${motif.name})';
}

/// Le paiement de l'eleve, lu avec la fiche.
@immutable
class PaiementFiche {
  /// Cree le paiement.
  const PaiementFiche({
    required this.etat,
    required this.dejaPaye,
    this.facture,
    this.remise,
    this.tropPercu,
    this.aVerifier = const <PaiementAVerifierFiche>[],
    this.eteint = false,
    this.resteAuDossier,
  });

  /// Lit le bloc `paiement` ; nul quand le serveur ne le rend pas (serveur
  /// d'avant le lot : la section n'existe pas).
  static PaiementFiche? depuisJson(Object? json) {
    if (json is! Map) return null;
    DateTime? mois(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final Object? f = json['facture'];
    final Object? r = json['remise'];
    FactureFiche? facture;
    if (f is Map && mois(f['mois']) != null && f['total_mineur'] is num) {
      facture = FactureFiche(
        mois: mois(f['mois'])!,
        totalMineur: (f['total_mineur'] as num).toInt(),
        devise: _texte(f['devise']) ?? 'USD',
        statut: _texte(f['statut']) ?? '',
      );
    }
    RemiseFiche? remise;
    if (r is Map &&
        mois(r['mois_fin']) != null &&
        _texte(r['nature']) != null) {
      remise = RemiseFiche(
        nature: _texte(r['nature'])!,
        moisFin: mois(r['mois_fin'])!,
        pourMille: r['pour_mille'] is num
            ? (r['pour_mille'] as num).toInt()
            : null,
        montantMineur: r['montant_mineur'] is num
            ? (r['montant_mineur'] as num).toInt()
            : null,
        devise: _texte(r['devise']),
      );
    }
    return PaiementFiche(
      etat: EtatPaiementEleve.depuis(json['etat']),
      dejaPaye: json['deja_paye'] == true,
      facture: facture,
      remise: remise,
      tropPercu: _somme(json['trop_percu']),
      eteint: json['paiement_eteint'] is Map,
      resteAuDossier: switch (json['paiement_eteint']) {
        {'reste': final Object? reste} => _somme(reste),
        _ => null,
      },
      aVerifier: <PaiementAVerifierFiche>[
        if (json['a_verifier'] case final List<Object?> liste)
          for (final Object? v in liste) ?PaiementAVerifierFiche.depuisJson(v),
      ],
    );
  }

  /// Une somme lue du serveur, ou `null` : rien, ou illisible.
  static Montant? _somme(Object? v) {
    if (v is! Map || v['mineur'] is! num) return null;
    final int mineur = (v['mineur'] as num).toInt();
    final String? devise = _texte(v['devise']);
    return mineur > 0 && devise != null ? Montant(mineur, devise) : null;
  }

  /// Les paiements recus d'une autre somme que celle demandee, ouverts d'abord ;
  /// vide quand il n'y en a pas, ou d'un serveur qui ne les rend pas encore.
  final List<PaiementAVerifierFiche> aVerifier;

  /// Ce que la famille a paye en trop et qu'il reste a lui rendre, ou `null`.
  final Montant? tropPercu;

  /// Le paiement est eteint pour la classe de l'eleve : rien n'est demande.
  final bool eteint;

  /// La dette d'avant, gardee au dossier tant que le paiement est eteint.
  final Montant? resteAuDossier;

  /// L'etat, deduit par le serveur.
  final EtatPaiementEleve etat;

  /// L'etat que tout ecran affiche : un paiement encore ouvert passe avant
  /// « À payer », qui le contredirait ; clos, il rend l'etat du serveur.
  EtatPaiementEleve get etatLu =>
      aVerifier.any((PaiementAVerifierFiche v) => v.enVerification)
      ? EtatPaiementEleve.aVerifier
      : etat;

  /// Vrai quand un paiement confirme a deja credite l'eleve (le delai de
  /// remboursement de 14 jours part de ce premier paiement).
  final bool dejaPaye;

  /// La derniere facture non annulee, s'il y en a une.
  final FactureFiche? facture;

  /// La remise en cours, s'il y en a une.
  final RemiseFiche? remise;
}

/// La fiche d'un eleve.
@immutable
class FicheEleveDirection {
  /// Cree la fiche.
  const FicheEleveDirection({
    required this.id,
    required this.matricule,
    required this.etatCompte,
    required this.classes,
    required this.presences,
    this.prenom,
    this.nom,
    this.genre,
    this.tranche,
    this.langueCours,
    this.langueCommunication,
    this.inscritLe,
    this.accesJusquAu,
    this.foyerId,
    this.titulaire = false,
    this.tuteur,
    this.admission,
    this.progression,
    this.paiement,
  });

  /// Lit la fiche rendue par `fiche_eleve_direction` ; nulle quand le serveur
  /// ne rend rien (aucun eleve de cet identifiant). Pure, pour les tests.
  static FicheEleveDirection? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? i = json['identite'];
    if (i is! Map || i['id'] is! String) return null;
    DateTime? date(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toLocal() : null;
    int entier(Object? v) => (v is num) ? v.toInt() : 0;

    final Object? a = json['admission'];
    final Object? p = json['presences'];
    final Object? g = json['progression'];
    return FicheEleveDirection(
      paiement: PaiementFiche.depuisJson(json['paiement']),
      id: i['id'] as String,
      matricule: _texte(i['matricule']) ?? '',
      etatCompte: _texte(i['etat_compte']) ?? '',
      prenom: _texte(i['prenom']),
      nom: _texte(i['nom']),
      genre: _texte(i['genre']),
      tranche: _texte(i['tranche']),
      langueCours: _texte(i['langue_cours']),
      langueCommunication: _texte(i['langue_communication']),
      inscritLe: date(i['inscrit_le']),
      accesJusquAu: date(i['acces_jusqu_au']),
      foyerId: _texte(i['foyer_id']),
      titulaire: i['est_titulaire'] == true,
      tuteur: TuteurFiche.depuisJson(json['tuteur']),
      admission: a is Map
          ? AdmissionFiche(
              age: (a['age'] as num?)?.toInt(),
              niveau: _texte(a['niveau']),
              objectif: _texte(a['objectif']),
              langue: _texte(a['langue']),
              langueSecours: _texte(a['langue_secours']),
              langueAutre: _texte(a['langue_autre']),
              moments: <String>[
                for (final Object? m
                    in a['moments'] is List
                        ? a['moments'] as List<Object?>
                        : const <Object?>[])
                  if (m is String) m,
              ],
              riwaya: _texte(a['riwaya']),
              riwayaAutre: _texte(a['riwaya_autre']),
              memorise: _texte(a['memorise']),
              juz: <int>[
                for (final Object? n
                    in a['juz'] is List
                        ? a['juz'] as List<Object?>
                        : const <Object?>[])
                  if (n is num) n.toInt(),
              ],
              sourates: <String>[
                for (final Object? n
                    in a['sourates'] is List
                        ? a['sourates'] as List<Object?>
                        : const <Object?>[])
                  if (n is String) n,
              ],
              source: _texte(a['source']),
            )
          : null,
      classes: <ClasseFiche>[
        for (final Object? c
            in json['classes'] is List
                ? json['classes'] as List<Object?>
                : const <Object?>[])
          if (c is Map && c['id'] is String)
            ClasseFiche(
              id: c['id'] as String,
              libelle: _texte(c['libelle']) ?? '',
              fuseau: _texte(c['fuseau']) ?? 'Asia/Riyadh',
              depuis: date(c['depuis']),
              enseignantId: c['enseignant'] is Map
                  ? _texte((c['enseignant'] as Map)['id'])
                  : null,
              enseignantPrenom: c['enseignant'] is Map
                  ? _texte((c['enseignant'] as Map)['prenom'])
                  : null,
              enseignantNom: c['enseignant'] is Map
                  ? _texte((c['enseignant'] as Map)['nom'])
                  : null,
              creneaux: <CreneauFiche>[
                for (final Object? k
                    in c['creneaux'] is List
                        ? c['creneaux'] as List<Object?>
                        : const <Object?>[])
                  if (k is Map && k['jour'] is num && k['heure'] is num)
                    CreneauFiche(
                      jour: (k['jour'] as num).toInt(),
                      heure: (k['heure'] as num).toInt(),
                      minute: (k['minute'] as num?)?.toInt() ?? 0,
                      dureeMinutes: (k['duree'] as num?)?.toInt(),
                    ),
              ],
            ),
      ],
      presences: PresencesFiche(
        total: p is Map ? entier(p['total']) : 0,
        presents: p is Map ? entier(p['presents']) : 0,
        retards: p is Map ? entier(p['retards']) : 0,
        absents: p is Map ? entier(p['absents']) : 0,
        excuses: p is Map ? entier(p['excuses']) : 0,
        partiels: p is Map ? (p['partiels'] as num?)?.toInt() : null,
        dernieres: <SeanceFiche>[
          for (final Object? s
              in p is Map && p['dernieres'] is List
                  ? p['dernieres'] as List<Object?>
                  : const <Object?>[])
            if (s is Map && date(s['debut']) != null)
              SeanceFiche(
                debut: date(s['debut'])!,
                etat: _texte(s['etat']) ?? '',
                statut: _texte(s['statut']) ?? '',
                mesure: s['mesure'] == null
                    ? null
                    : PresenceTemps.depuisSql(_texte(s['mesure'])),
                retardMinutes: (s['retard_minutes'] as num?)?.toInt(),
                minutesConnectees: (s['minutes_connectees'] as num?)?.toInt(),
                corrigePar: CorrigePar.depuis(s['corrige_par']),
              ),
        ],
      ),
      progression: g is Map && _texte(g['etape']) != null
          ? ProgressionFiche(
              etape: _texte(g['etape'])!,
              ordre: (g['ordre'] as num?)?.toInt(),
              cycle: _texte(g['cycle']),
              depuis: date(g['depuis']),
              dateLimite: date(g['date_limite']),
              rythme: _texte(g['rythme']),
            )
          : null,
    );
  }

  /// L'identifiant de profil de l'eleve.
  final String id;

  /// Le matricule.
  final String matricule;

  /// L'etat du compte, tel que la base le dit.
  final String etatCompte;

  /// Le prenom ; nul sous masquage d'identite.
  final String? prenom;

  /// Le nom ; nul sous masquage d'identite.
  final String? nom;

  /// Le genre (`female`, `male`).
  final String? genre;

  /// `enfant` ou `adulte`.
  final String? tranche;

  /// La langue de cours choisie.
  final String? langueCours;

  /// La langue de communication du compte.
  final String? langueCommunication;

  /// La date d'inscription.
  final DateTime? inscritLe;

  /// La fin d'acces d'un compte provisoire.
  final DateTime? accesJusquAu;

  /// Le foyer.
  final String? foyerId;

  /// Vrai pour un adulte titulaire qui apprend pour lui-meme.
  final bool titulaire;

  /// Le tuteur, s'il y en a un.
  final TuteurFiche? tuteur;

  /// Les reponses de l'admission.
  final AdmissionFiche? admission;

  /// Les classes actives.
  final List<ClasseFiche> classes;

  /// Les presences.
  final PresencesFiche presences;

  /// La progression, quand l'eleve a une etape.
  final ProgressionFiche? progression;

  /// Le paiement (etat, facture, remise) ; nul sur un serveur d'avant le lot.
  final PaiementFiche? paiement;

  /// Prenom et nom, ou vide.
  String get libelle => <String?>[
    prenom,
    nom,
  ].whereType<String>().where((String s) => s.isNotEmpty).join(' ');
}

DateTime? _instant(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

String? _texte(Object? v) {
  if (v is! String) return null;
  final String s = v.trim();
  return s.isEmpty ? null : s;
}

/// Ce que rend « Demander maintenant ».
enum ResultatDemandePaiement {
  /// La facture du mois est emise et la famille prevenue.
  demandee,

  /// Aucune facture ne reste a payer (deja payee, ou couverte par une remise).
  rienAPayer,
}

/// La lecture de la fiche, et le seul geste de paiement qui n'avait pas de
/// fonction : demander le paiement maintenant.
abstract interface class PortFicheEleveDirection {
  /// La fiche de l'eleve [eleveId] ; `null` quand le serveur n'en connait pas.
  Future<FicheEleveDirection?> lire(String eleveId);

  /// Emet la facture du mois de [eleveId] et previent sa famille
  /// (`demander_paiement_maintenant`). Leve si le serveur refuse ou ne
  /// repond pas : l'ecran dit alors « non confirmee », jamais « non envoyee ».
  Future<ResultatDemandePaiement> demanderPaiement(String eleveId);

  /// Clot un paiement a verifier avec [motif] (`paiement_a_verifier_clore`).
  /// Rend vrai si cet appel l'a clos, faux s'il l'etait deja. Leve
  /// [RefusCloture] quand le serveur refuse ; toute autre erreur laisse
  /// l'issue inconnue.
  Future<bool> clorePaiementAVerifier({
    required String commandeId,
    required String motif,
  });
}

/// La source de la fiche, posee par `main.dart` ; `null` hors production.
final Provider<PortFicheEleveDirection?> portFicheEleveDirectionProvider =
    Provider<PortFicheEleveDirection?>((Ref _) => null);

/// La fiche d'un eleve ; une source absente est une erreur, jamais une fiche
/// vide.
final FutureProviderFamily<FicheEleveDirection?, String>
ficheEleveDirectionProvider =
    FutureProvider.family<FicheEleveDirection?, String>((
      Ref ref,
      String eleveId,
    ) async {
      final PortFicheEleveDirection? port = ref.watch(
        portFicheEleveDirectionProvider,
      );
      if (port == null) {
        throw StateError('fiche eleve : aucune source');
      }
      return port.lire(eleveId);
    });
