// Les versements aux enseignants, un par un, par n'importe quelle voie
// (migrations 20261226390500 à 20261226390610).
//
// **L'application n'envoie pas d'argent.** Une personne prepare l'ordre, une
// autre le valide (« A valider »), puis quelqu'un fait le virement sur le site
// du prestataire et le note ici. Le serveur garde seul les regles : montant
// (le reste du du mois), compte valide, plafonds, une seule voie par mois. Il
// refuse avec une cle stable ([RefusVersement]) : rien n'a change alors.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';
import 'port_coordonnees_versement.dart' show LienTitulaire;

/// Le prestataire chez qui le virement se fait ; [name] est le code du serveur.
enum VoieVersement {
  /// Wise.
  wise('Wise'),

  /// Stripe.
  stripe('Stripe'),

  /// Verto.
  verto('Verto'),

  /// Payoneer.
  payoneer('Payoneer'),

  /// PawaPay.
  pawapay('PawaPay');

  const VoieVersement(this.nom);

  /// Le nom de la marque : il ne se traduit pas.
  final String nom;
}

/// Ou en est un ordre.
enum EtatOrdreVersement {
  /// Prepare ; une autre personne doit le valider.
  aValider('a_valider'),

  /// Valide ; le virement reste a faire.
  valide('valide'),

  /// Quelqu'un fait le virement.
  aConfirmer('a_confirmer'),

  /// L'argent est parti, et note dans la paie.
  parti('parti'),

  /// L'argent est revenu ; le reste du est remonte.
  retourne('retourne'),

  /// La seconde personne a refuse.
  refuse('refuse'),

  /// Annule avant que l'argent parte.
  annule('annule'),

  /// Un etat que cette version ne connait pas : il se lit, rien ne s'y fait.
  inconnu('');

  const EtatOrdreVersement(this.code);

  /// Le code du serveur.
  final String code;

  /// L'etat du [code] rendu par le serveur.
  static EtatOrdreVersement depuisCode(String code) => values.firstWhere(
    (EtatOrdreVersement e) => e.code == code,
    orElse: () => inconnu,
  );
}

/// Qui a fait une etape, quand, et pourquoi si un motif a ete ecrit.
@immutable
class EtapeVersement {
  /// Cree l'etape.
  const EtapeVersement({required this.par, required this.le, this.motif});

  /// Le nom de la personne.
  final String par;

  /// Le moment.
  final DateTime le;

  /// Le motif ecrit.
  final String? motif;
}

/// Un premier virement du meme mois, revenu ou commence puis annule : la
/// seconde personne le lit avant de valider le nouveau.
@immutable
class PrecedentVersement {
  /// Cree le rappel.
  const PrecedentVersement({
    required this.revenu,
    required this.voie,
    required this.montant,
    required this.etape,
  });

  /// Vrai si l'argent est revenu ; faux si le virement, commence, a ete annule.
  final bool revenu;

  /// Sa voie ; nulle si cette version ne la connait pas.
  final VoieVersement? voie;

  /// Son montant.
  final Montant montant;

  /// Qui l'a dit, quand, pourquoi.
  final EtapeVersement etape;
}

/// Un ordre de versement, tel que le serveur le rend a la direction.
@immutable
class OrdreVersement {
  /// Cree l'ordre.
  const OrdreVersement({
    required this.id,
    required this.enseignantId,
    required this.nom,
    required this.mois,
    required this.voie,
    required this.montant,
    required this.etat,
    required this.enCours,
    required this.prepare,
    this.matricule,
    this.titulaire,
    this.lienTitulaire,
    this.numeroMasque,
    this.pays,
    this.motifAutreVoie,
    this.fichierWiseLe,
    this.decide,
    this.commence,
    this.commenceParMoi = false,
    this.annule,
    this.note,
    this.verseLe,
    this.reference,
    this.retour,
    this.precedent,
  });

  /// L'identifiant.
  final String id;

  /// L'enseignant.
  final String enseignantId;

  /// Son nom.
  final String nom;

  /// Son matricule.
  final String? matricule;

  /// Le mois de paie (premier jour).
  final DateTime mois;

  /// La voie ; nulle si cette version ne la connait pas.
  final VoieVersement? voie;

  /// Le montant, arrete par le serveur.
  final Montant montant;

  /// L'etat.
  final EtatOrdreVersement etat;

  /// Vrai tant que l'ordre retient ce mois.
  final bool enCours;

  /// Qui l'a prepare.
  final EtapeVersement prepare;

  /// Le titulaire du compte.
  final String? titulaire;

  /// Le lien avec le titulaire, si le compte est au nom d'un tiers.
  final LienTitulaire? lienTitulaire;

  /// Le numero de compte, masque.
  final String? numeroMasque;

  /// Le pays du compte.
  final String? pays;

  /// Pourquoi ce mois quitte le fichier Wise ou il figurait.
  final String? motifAutreVoie;

  /// Le dernier fichier Wise ou figure ce mois.
  final DateTime? fichierWiseLe;

  /// Qui l'a valide ou refuse.
  final EtapeVersement? decide;

  /// Qui fait le virement.
  final EtapeVersement? commence;

  /// Vrai si cette personne est celle qui lit.
  final bool commenceParMoi;

  /// Qui l'a annule.
  final EtapeVersement? annule;

  /// Qui a note l'envoi.
  final EtapeVersement? note;

  /// Le jour du virement.
  final DateTime? verseLe;

  /// La reference du prestataire.
  final String? reference;

  /// Qui a note le retour de l'argent.
  final EtapeVersement? retour;

  /// Le premier virement du meme mois, revenu ou annule en route.
  final PrecedentVersement? precedent;
}

/// Le compte a payer, lu par la seule personne qui fait le virement. Chaque
/// lecture est tracee par le serveur.
@immutable
class CompteAPayer {
  /// Cree le compte.
  const CompteAPayer({
    required this.libelle,
    this.titulaire,
    this.numeroCompte,
    this.iban,
    this.swift,
    this.pays,
    this.region,
    this.ville,
    this.adresse,
    this.codePostal,
    this.courriel,
    this.referenceCompte,
    this.quatreDerniers,
  });

  /// Le texte a ecrire sur le virement (« Rewayah paie 2026-11 »).
  final String libelle;

  /// Le titulaire.
  final String? titulaire;

  /// Le numero de compte.
  final String? numeroCompte;

  /// L'IBAN.
  final String? iban;

  /// Le code SWIFT ou BIC.
  final String? swift;

  /// Le pays (code ISO).
  final String? pays;

  /// La region ou l'Etat.
  final String? region;

  /// La ville.
  final String? ville;

  /// L'adresse.
  final String? adresse;

  /// Le code postal.
  final String? codePostal;

  /// Le courriel de l'enseignant.
  final String? courriel;

  /// La reference du compte chez le prestataire.
  final String? referenceCompte;

  /// Ses quatre derniers caracteres.
  final String? quatreDerniers;
}

/// Une personne a qui il reste a verser pour un mois.
@immutable
class PersonneAVerser {
  /// Cree la ligne.
  const PersonneAVerser({
    required this.enseignantId,
    required this.nom,
    required this.reste,
    required this.refus,
    this.matricule,
    this.fichierWiseLe,
  });

  /// L'enseignant.
  final String enseignantId;

  /// Son nom.
  final String nom;

  /// Son matricule.
  final String? matricule;

  /// Ce qui reste a lui verser.
  final Montant reste;

  /// Le dernier fichier Wise ou figure ce mois.
  final DateTime? fichierWiseLe;

  /// Pour chaque voie allumee, ce que « Preparer » repondrait : nul si c'est
  /// possible, sinon la cle du refus.
  final Map<VoieVersement, String?> refus;

  /// Vrai si un versement est deja en cours : il se suit, il ne se prepare pas.
  bool get enCours => refus.values.contains(RefusVersement.ordreEnCours);

  /// Les voies par lesquelles un versement peut se preparer.
  List<VoieVersement> get voiesPossibles => <VoieVersement>[
    for (final MapEntry<VoieVersement, String?> e in refus.entries)
      if (e.value == null || e.value == RefusVersement.dejaDansWise) e.key,
  ];

  /// Vrai si passer par [voie] demande d'ecrire pourquoi.
  bool demandeUnMotif(VoieVersement voie) =>
      refus[voie] == RefusVersement.dejaDansWise;
}

/// Ce que la direction lit : les voies, les ordres, les personnes a payer.
@immutable
class TableauVersements {
  /// Cree le tableau.
  const TableauVersements({
    required this.voies,
    required this.ordres,
    this.personnes = const <PersonneAVerser>[],
    this.refus,
  });

  /// Les voies allumees dans les reglages.
  final List<VoieVersement> voies;

  /// Les ordres : ceux du mois lu, ou ceux en cours si aucun mois n'est lu.
  final List<OrdreVersement> ordres;

  /// Les personnes a qui il reste a verser (avec un mois).
  final List<PersonneAVerser> personnes;

  /// Pourquoi rien ne se prepare du tout, ou nul.
  final String? refus;
}

/// Le serveur refuse un geste sur un versement : rien n'a change. [cle] est sa
/// cle stable ; `phraseRefusVersement` la met en mots.
class RefusVersement implements Exception {
  /// Cree le refus.
  const RefusVersement(this.cle);

  /// Une autre personne fait deja ce virement.
  static const String dejaPris = 'versement_deja_pris';

  /// Ce mois est deja dans un fichier Wise : un motif est attendu.
  static const String dejaDansWise = 'versement_deja_exporte_wise';

  /// Ce virement est deja note, par une autre personne ou une autre fenetre.
  static const String dejaParti = 'versement_deja_parti';

  /// Un versement est deja en cours pour ce mois.
  static const String ordreEnCours = 'versement_ordre_en_cours';

  /// La reference n'en est pas une, ou c'est le numero du compte.
  static const String referenceInvalide = 'versement_reference_invalide';

  /// Le motif est trop court ou trop long.
  static const String motifInvalide = 'versement_motif_invalide';

  /// La double verification manque a cette connexion.
  static const String doubleVerification = 'versement_double_verification';

  /// Ce compte n'a pas, ou plus, le droit de faire ce geste.
  static const String nonAutorise = 'versement_non_autorise';

  /// L'ordre ou l'enseignant n'existe pas.
  static const String introuvable = 'versement_introuvable';

  /// Un refus sans cle connue.
  static const String general = 'versement_refuse';

  /// La cle.
  final String cle;

  @override
  String toString() => 'RefusVersement($cle)';
}

/// Les versements, un par un.
abstract interface class PortVersementOrdres {
  /// Les voies et les ordres en cours ; avec un [mois], ses ordres et les
  /// personnes a payer.
  Future<TableauVersements> tableau({DateTime? mois});

  /// Prepare l'ordre du reste du ; [motif] quand ce mois est deja dans un
  /// fichier Wise. La meme [cle] rend le meme ordre.
  Future<OrdreVersement> preparer({
    required String enseignantId,
    required DateTime mois,
    required VoieVersement voie,
    required String cle,
    String? motif,
  });

  /// « Faire ce virement » : tout est revu, l'ordre porte le nom de la
  /// personne, et le compte se lit. [reprendre] : elle prend la suite d'une
  /// autre.
  Future<(OrdreVersement, CompteAPayer)> commencer(
    String ordreId, {
    bool reprendre = false,
  });

  /// « J'ai envoye l'argent » : le versement est note dans la paie, une seule
  /// fois. La meme [cle] rend la meme reponse.
  Future<OrdreVersement> noterEnvoi({
    required String ordreId,
    required DateTime verseLe,
    required String reference,
    required String cle,
  });

  /// « L'argent est revenu » : le versement note est annule, le reste du
  /// remonte.
  Future<OrdreVersement> noterRetour({
    required String ordreId,
    required String motif,
  });

  /// Annule un ordre dont l'argent n'est pas parti.
  Future<OrdreVersement> annuler({
    required String ordreId,
    required String motif,
  });
}

/// Aucune source : la migration n'est pas installee.
class VersementOrdresIndisponibles implements PortVersementOrdres {
  /// Cree l'implementation.
  const VersementOrdresIndisponibles();

  static Future<T> _manque<T>() =>
      Future<T>.error(const CapaciteIndisponible('VERSEMENTS-ORDRES'));

  @override
  Future<TableauVersements> tableau({DateTime? mois}) => _manque();

  @override
  Future<OrdreVersement> preparer({
    required String enseignantId,
    required DateTime mois,
    required VoieVersement voie,
    required String cle,
    String? motif,
  }) => _manque();

  @override
  Future<(OrdreVersement, CompteAPayer)> commencer(
    String ordreId, {
    bool reprendre = false,
  }) => _manque();

  @override
  Future<OrdreVersement> noterEnvoi({
    required String ordreId,
    required DateTime verseLe,
    required String reference,
    required String cle,
  }) => _manque();

  @override
  Future<OrdreVersement> noterRetour({
    required String ordreId,
    required String motif,
  }) => _manque();

  @override
  Future<OrdreVersement> annuler({
    required String ordreId,
    required String motif,
  }) => _manque();
}

/// Le port ; la production le surcharge dans `main.dart`.
final Provider<PortVersementOrdres> portVersementOrdresProvider =
    Provider<PortVersementOrdres>(
      (Ref _) => const VersementOrdresIndisponibles(),
    );
