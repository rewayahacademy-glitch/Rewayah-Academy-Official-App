// La recharge du foyer (EA-10, planches 4.2 et 4.3) : les beneficiaires
// autorises et l'offre que le serveur rend pour chacun, la verification
// (recapitulatif separe par beneficiaire, F11), puis le paiement.
//
// **Aucun chiffre economique dans Flutter** (F12) : chaque montant, chaque
// quantite de solde, chaque remise, chaque statut et le total arrivent DEJA
// REDIGES par le serveur et s'affichent tels quels. Rien n'est additionne,
// reparti ni deduit ici. **Aucun succes local** (F13) : le paiement n'a
// aucune source a ce jour (le prestataire n'est pas choisi, doc section
// 20.8), il rend `CapaciteIndisponible`.
//
// Aucune source serveur (K-28) : les offres et la verification attendent
// FI-BR-06 (qui remplace EA-BR-24, 25 et 26) ; la demonstration surcharge
// le port.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
import '../finance/suivi_paiement.dart';
import '../session/session_controleur.dart';
import 'capacite_indisponible.dart';

/// Une offre de recharge, telle que le serveur la rend pour un beneficiaire.
@immutable
class OffreRecharge {
  /// Cree une offre.
  const OffreRecharge({required this.id, required this.libelle, this.detail});

  /// L'identifiant de l'offre.
  final String id;

  /// Ce que l'offre coute, deja redige par le serveur.
  final String libelle;

  /// Ce qu'elle attribue (la quantite de solde), deja redige, ou `null`.
  final String? detail;
}

/// Ou en est un profil avant de payer : dans une classe avec enseignant,
/// creneau choisi sans classe (un mois seulement), ou ni classe ni creneau
/// (aucune offre).
enum EtatRecharge {
  /// Inscrit dans une classe : la dette, puis un a douze mois d'avance.
  enClasse,

  /// Creneau choisi, classe pas encore ouverte : un mois seulement.
  avantPremierMois,

  /// Ni classe ni creneau choisi : aucune offre.
  aucunCreneau,
}

/// Les mois qu'une offre couvre, tels que le serveur les rend.
@immutable
class MoisCouverts {
  /// Cree les mois couverts.
  const MoisCouverts({
    required this.debut,
    required this.fin,
    required this.nbMois,
  });

  /// Le premier mois couvert (le 1er du mois).
  final DateTime debut;

  /// Le dernier mois couvert (le 1er du mois).
  final DateTime fin;

  /// Le nombre de mois.
  final int nbMois;
}

/// Une ligne du calcul d'une offre, telle que le serveur la rend : un code
/// (`prix`, `remise_famille`, `remise_prepaiement`, `plafond`, `arrondi`,
/// `bourse`, `prix_special`, `acces_offert`), son montant signe et ce qui
/// l'explique (taux, rang, nombre de mois). Rien n'est calcule ici.
@immutable
class LigneOption {
  /// Cree la ligne.
  const LigneOption({
    required this.code,
    this.montant,
    this.pourMille,
    this.rang,
    this.nbMois,
  });

  /// Le code de la ligne.
  final String code;

  /// Son montant signe (remise negative), ou `null`.
  final Montant? montant;

  /// Le taux applique, en pour mille, ou `null`.
  final int? pourMille;

  /// Le rang de famille, ou `null`.
  final int? rang;

  /// Le nombre de mois du prix, ou `null`.
  final int? nbMois;
}

/// Une remise que le serveur n'a PAS accordee, avec la raison (un code) :
/// `premier_inscrit`, `moins_de_trois_mois`, `plafond_atteint`, un prix
/// special, un acces offert ou une bourse non cumulables.
@immutable
class RemiseNonAppliquee {
  /// Cree la remise non appliquee.
  const RemiseNonAppliquee({
    required this.type,
    required this.code,
    this.montant,
    this.pourMille,
  });

  /// Ce qui n'est pas accorde : `remise_famille`, `remise_prepaiement`,
  /// `remise`.
  final String type;

  /// La raison.
  final String code;

  /// Le montant de remise non accorde (plafond), ou `null`.
  final Montant? montant;

  /// Le taux concerne (plafond), en pour mille, ou `null`.
  final int? pourMille;
}

/// Le prorata d'un premier mois : date d'entree, seances restantes et
/// seances du mois (horaire de la classe sur le mois entier).
@immutable
class ProrataExplique {
  /// Cree le prorata.
  const ProrataExplique({
    required this.entreeLe,
    required this.seancesRestantes,
    required this.seancesDuMois,
  });

  /// Le jour d'entree dans la classe.
  final DateTime entreeLe;

  /// Les seances de l'horaire a partir de l'entree.
  final int seancesRestantes;

  /// Les seances de l'horaire sur le mois entier.
  final int seancesDuMois;
}

/// Une ligne d'une facture due (prix, remise de rang, prorata...).
@immutable
class LigneDue {
  /// Cree la ligne.
  const LigneDue({
    required this.nature,
    required this.montant,
    this.rang,
    this.remise,
  });

  /// La nature : `tarif`, `remise_rang`, `bourse`, `prorata`,
  /// `remise_prepaiement`.
  final String nature;

  /// Son montant signe.
  final Montant montant;

  /// Le rang de famille, ou `null`.
  final int? rang;

  /// Pour une ligne `bourse` : `prix_special` ou `acces_offert` quand ce
  /// n'est pas une bourse, sinon `null`.
  final String? remise;
}

/// Un mois que le profil doit encore : une facture a financer, ou la
/// premiere facture pas encore emise ([apercu]).
@immutable
class MoisDu {
  /// Cree le mois du.
  const MoisDu({
    required this.mois,
    required this.montant,
    required this.apercu,
    this.lignes = const <LigneDue>[],
    this.prorata,
  });

  /// Le mois (le 1er).
  final DateTime mois;

  /// Ce que ce mois coute.
  final Montant montant;

  /// Vrai pour une premiere facture que le serveur n'a pas encore emise.
  final bool apercu;

  /// Les lignes de la facture, dans l'ordre rendu.
  final List<LigneDue> lignes;

  /// Le prorata, ou `null`.
  final ProrataExplique? prorata;
}

/// La dette d'un profil, mois par mois.
@immutable
class DetteRecharge {
  /// Cree la dette.
  const DetteRecharge({
    required this.total,
    required this.solde,
    required this.mois,
  });

  /// Ce qui reste a payer, solde deduit.
  final Montant total;

  /// Le solde du profil (positif : deja disponible ; negatif : frais).
  final Montant solde;

  /// Les mois dus.
  final List<MoisDu> mois;
}

/// Une offre de paiement : la dette, plus [nbMois] mois d'avance (0 : la dette
/// seule). Tous les montants et tous les mois sont ceux du serveur.
@immutable
class OptionPaiement {
  /// Cree l'offre.
  const OptionPaiement({
    required this.nbMois,
    required this.formule,
    required this.montant,
    required this.dette,
    required this.avance,
    this.moisCouverts,
    this.lignes = const <LigneOption>[],
    this.nonAppliquees = const <RemiseNonAppliquee>[],
  });

  /// Les mois d'avance (0 : la dette seule).
  final int nbMois;

  /// `libre`, `mois`, `avance`, `trimestriel` ou `annuel`.
  final String formule;

  /// Le total a payer (dette + avance).
  final Montant montant;

  /// La part qui paie la dette.
  final Montant dette;

  /// La part qui paie les mois d'avance.
  final Montant avance;

  /// Les mois couverts, ou `null` (dette seule, mois dont la date n'est pas
  /// connue).
  final MoisCouverts? moisCouverts;

  /// Le calcul des mois d'avance, ligne par ligne.
  final List<LigneOption> lignes;

  /// Les remises non accordees, avec leur raison.
  final List<RemiseNonAppliquee> nonAppliquees;
}

/// Un paiement recu d'une autre somme que celle demandee : la direction le
/// verifie, et il ne se paie pas une seconde fois. Tout vient du serveur.
@immutable
class PaiementAVerifier {
  /// Cree le paiement.
  const PaiementAVerifier({
    required this.reference,
    required this.depuis,
    required this.demande,
    this.recu,
  });

  /// La reference du paiement, celle que la direction lit aussi.
  final String reference;

  /// Depuis quand il est a verifier.
  final DateTime depuis;

  /// La somme demandee.
  final Montant demande;

  /// La somme recue, ou `null` quand la source ne la connait pas.
  final Montant? recu;
}

/// Un beneficiaire que le titulaire peut recharger (F10) : son prenom, sa
/// photo (jamais celle du second adulte, Q4), son solde tel que rendu et les
/// montants qu'il peut recevoir. Rien d'autre : ni Classe, ni niveau (F6).
@immutable
class BeneficiaireRecharge {
  /// Cree le beneficiaire.
  const BeneficiaireRecharge({
    required this.id,
    required this.prenom,
    this.soldeRendu,
    this.solde,
    this.offres = const <OffreRecharge>[],
    this.montantsProposes = const <Montant>[],
    this.montantSuggere,
    this.montantsRediges = const <Montant, String>{},
    this.cleAvatar,
    this.etat,
    this.options = const <OptionPaiement>[],
    this.dette,
    this.tarif,
    this.rang,
    this.limite,
    this.aVerifier,
  });

  /// L'identifiant du profil eleve.
  final String id;

  /// Le prenom.
  final String prenom;

  /// La cle de sa photo, ou `null` (initiales).
  final String? cleAvatar;

  /// Son solde, deja redige, affiche tel quel (E2), ou `null`.
  final String? soldeRendu;

  /// Son solde en unites mineures + ISO, ou `null` : il prime sur [soldeRendu]
  /// quand la source le rend.
  final Montant? solde;

  /// Les offres qui le concernent, dans l'ordre rendu.
  final List<OffreRecharge> offres;

  /// Les montants qu'il peut recevoir, croissants, tels que la source les rend
  /// : l'ecran passe de l'un a l'autre, il n'en calcule aucun (FI6). Choisi
  /// plutot que saisi (K-57).
  final List<Montant> montantsProposes;

  /// Le paiement de ce profil que la direction verifie, ou `null` (aucun, ou
  /// une base qui ne le dit pas encore). Tant qu'il est la, rien n'est a payer
  /// pour ce profil.
  final PaiementAVerifier? aVerifier;

  /// Vrai quand la source lui propose un paiement ; sinon (acces offert, mois
  /// deja payes, aucun creneau, paiement a verifier), il n'a rien a payer.
  bool get payable => aVerifier == null && montantsProposes.isNotEmpty;

  /// Le montant suggere (par exemple le manque du mois), l'un de
  /// [montantsProposes], ou `null` : rien n'est choisi d'avance.
  final Montant? montantSuggere;

  /// Le libelle que la source redige pour un montant propose, affiche tel
  /// quel a la place du montant formate (E2) : la demonstration EA marque
  /// ainsi ses prix « (demonstration) » (F12, revue EA-R m4). Un montant
  /// absent se formate (`formaterMontant`).
  final Map<Montant, String> montantsRediges;

  /// Ou en est le profil, ou `null` d'une source qui ne l'explique pas
  /// (demonstration d'avant).
  final EtatRecharge? etat;

  /// Les offres du serveur, de la moins chere a la plus chere, chacune avec
  /// son explication. Vide sans offre.
  final List<OptionPaiement> options;

  /// La dette du profil, mois par mois, ou `null`.
  final DetteRecharge? dette;

  /// Le prix du mois du profil, ou `null`.
  final Montant? tarif;

  /// Son rang dans la famille, ou `null` (profil sans rang).
  final int? rang;

  /// Pourquoi les mois d'avance s'arretent ou n'existent pas (bourse qui se
  /// termine, acces offert), tel que le serveur le rend, ou `null` : rien a
  /// dire.
  final LimiteRecharge? limite;

  /// L'offre qui porte [montant], ou `null`.
  OptionPaiement? optionPour(Montant montant) {
    for (final OptionPaiement o in options) {
      if (o.montant == montant) return o;
    }
    return null;
  }
}

/// Ce qui borne les mois d'avance d'un profil, lu du serveur.
enum NatureLimiteRecharge {
  /// La bourse se termine : pas de mois d'avance au-dela.
  bourseFin,

  /// L'acces est offert : rien a payer d'avance.
  accesOffert,
}

/// La limite d'un profil : sa nature, le dernier mois couvert, et le nombre
/// de mois d'avance proposes.
@immutable
class LimiteRecharge {
  /// Cree la limite.
  const LimiteRecharge({
    required this.nature,
    required this.jusquA,
    required this.maxMois,
  });

  /// La nature de la limite.
  final NatureLimiteRecharge nature;

  /// Le dernier mois couvert par la bourse ou l'acces offert.
  final DateTime jusquA;

  /// Le nombre de mois d'avance proposes (0 : aucun).
  final int maxMois;
}

/// Le choix du titulaire pour un beneficiaire : une offre, jamais un montant
/// saisi ni reparti (F11).
@immutable
class ChoixRecharge {
  /// Cree le choix.
  const ChoixRecharge({required this.beneficiaireId, required this.offreId});

  /// Le beneficiaire.
  final String beneficiaireId;

  /// L'offre choisie pour lui.
  final String offreId;
}

/// Le montant choisi par le titulaire pour un beneficiaire : il remplace
/// l'offre unique de F11. Le serveur arrete ensuite le total (FI8).
@immutable
class MontantRecharge {
  /// Cree le montant choisi.
  const MontantRecharge({
    required this.beneficiaireId,
    required this.montant,
    this.nbMois,
    this.detteFamille = false,
  });

  /// Vrai pour le choix « Regler les frais dus » : la dette de la famille
  /// seule, sans mois d'avance ; [beneficiaireId] est alors vide et [montant]
  /// celui que la famille lit.
  final bool detteFamille;

  /// Le beneficiaire.
  final String beneficiaireId;

  /// Les mois d'avance de l'offre choisie (0 : la dette seule), que le
  /// serveur recoupe avec le montant ; `null` pour une source sans offres.
  final int? nbMois;

  /// Le montant choisi pour lui, en unites mineures + ISO.
  final Montant montant;
}

/// Une remise, seulement quand le serveur la rend, avec SON libelle (F12).
@immutable
class RemiseRendue {
  /// Cree la remise.
  const RemiseRendue({required this.libelle, required this.valeur});

  /// Le libelle du serveur.
  final String libelle;

  /// Sa valeur, deja redigee.
  final String valeur;
}

/// Une ligne du recapitulatif, pour un beneficiaire (F11) : qui recoit, le
/// montant paye, l'eventuelle remise et les mois couverts.
@immutable
class LigneRecapitulatif {
  /// Cree la ligne.
  const LigneRecapitulatif({
    required this.beneficiaireId,
    required this.prenom,
    required this.montantPaye,
    this.cleAvatar,
    this.remise,
    this.moisCouverts,
    this.nbMois,
  });

  /// Les mois d'avance que cette ligne paie, ou `null` (dette seule).
  final MoisCouverts? moisCouverts;

  /// Le nombre de mois d'avance, ou `null`.
  final int? nbMois;

  /// Le beneficiaire.
  final String beneficiaireId;

  /// Son prenom.
  final String prenom;

  /// La cle de sa photo, ou `null`.
  final String? cleAvatar;

  /// Le montant paye pour lui, deja redige.
  final String montantPaye;

  /// La remise rendue, ou `null` : aucune ligne de remise.
  final RemiseRendue? remise;
}

/// Le recapitulatif que le serveur arrete avant le paiement.
@immutable
class RecapitulatifRecharge {
  /// Cree le recapitulatif.
  const RecapitulatifRecharge({
    required this.id,
    required this.lignes,
    required this.total,
    this.detteFamille,
  });

  /// La dette de la famille payee dans ce recapitulatif, deja redigee, ou
  /// `null` : rien n'est ajoute. Comprise dans [total], jamais additionnee dans
  /// Flutter.
  final String? detteFamille;

  /// L'identifiant du recapitulatif, que le paiement reprend.
  final String id;

  /// Une ligne par beneficiaire choisi, dans l'ordre rendu.
  final List<LigneRecapitulatif> lignes;

  /// Le total a payer, deja redige : jamais additionne dans Flutter.
  final String total;
}

/// La recharge du foyer, pour le titulaire seulement.
abstract interface class PortRechargeFoyer {
  /// Les beneficiaires autorises et leurs offres.
  Future<List<BeneficiaireRecharge>> beneficiaires();

  /// Le recapitulatif de ces choix, arrete par le serveur.
  Future<RecapitulatifRecharge> verifier(List<ChoixRecharge> choix);

  /// Paie le recapitulatif [recapitulatifId], idempotent par [cle] : une
  /// nouvelle tentative apres une coupure ne paie pas deux fois (FI-BR-06),
  /// et la meme cle rend la meme commande (FI-8 : double confirmation, un
  /// seul credit). Rend l'identifiant de la commande, dont l'etat se lit par
  /// [suivre] : l'ecran n'en deduit jamais une reussite (F13, FI9).
  Future<String> payer({required String recapitulatifId, required String cle});

  /// Le recapitulatif d'une recharge par montants choisis : un montant par
  /// profil, le total et la taxe arretes par le serveur avant le paiement.
  Future<RecapitulatifRecharge> verifierMontants(List<MontantRecharge> choix);

  /// L'etat de la commande [commandeId], tel que la source le rend : l'un des
  /// huit etats, jamais deduit par l'ecran (FI9).
  Future<SuiviPaiement> suivre(String commandeId);
}

/// **Aucune source serveur a ce jour**.
class RechargeFoyerIndisponible implements PortRechargeFoyer {
  /// Cree l'implementation.
  const RechargeFoyerIndisponible();

  @override
  Future<List<BeneficiaireRecharge>> beneficiaires() =>
      Future<List<BeneficiaireRecharge>>.error(
        const CapaciteIndisponible('FI-BR-06'),
      );

  @override
  Future<RecapitulatifRecharge> verifier(List<ChoixRecharge> choix) =>
      Future<RecapitulatifRecharge>.error(
        const CapaciteIndisponible('FI-BR-06'),
      );

  @override
  Future<String> payer({
    required String recapitulatifId,
    required String cle,
  }) => Future<String>.error(const CapaciteIndisponible('FI-BR-06'));

  @override
  Future<RecapitulatifRecharge> verifierMontants(List<MontantRecharge> choix) =>
      Future<RecapitulatifRecharge>.error(
        const CapaciteIndisponible('FI-BR-06'),
      );

  @override
  Future<SuiviPaiement> suivre(String commandeId) =>
      Future<SuiviPaiement>.error(const CapaciteIndisponible('FI-BR-06'));
}

/// Le port de la recharge ; la demonstration le surcharge.
final Provider<PortRechargeFoyer> portRechargeFoyerProvider =
    Provider<PortRechargeFoyer>((Ref _) => const RechargeFoyerIndisponible());

/// Les beneficiaires de la recharge et leurs offres.
final FutureProvider<List<BeneficiaireRecharge>> beneficiairesRechargeProvider =
    FutureProvider<List<BeneficiaireRecharge>>((Ref ref) {
      surveillerPersonneConnectee(ref);
      return ref.watch(portRechargeFoyerProvider).beneficiaires();
    });

/// Le paiement a verifier de [profilId] dans [lecture], ou `null`. Une relecture
/// manquee garde la derniere reponse connue : une panne ne rend pas un bouton
/// de paiement.
PaiementAVerifier? paiementAVerifier(
  AsyncValue<List<BeneficiaireRecharge>> lecture, {
  required String profilId,
}) {
  for (final BeneficiaireRecharge b
      in lecture.value ?? const <BeneficiaireRecharge>[]) {
    if (b.id == profilId) return b.aVerifier;
  }
  return null;
}

/// Ce que [lecture] propose de payer a [profilId], ou a toute la famille sans
/// lui : un paiement (vrai), rien (faux), `null` tant que la source n'a pas
/// repondu. Une lecture manquee ne prouve pas qu'il n'y a rien : vrai, la page
/// Paiement dira ce qui se paie.
bool? paiementPropose(
  AsyncValue<List<BeneficiaireRecharge>> lecture, {
  String? profilId,
}) => lecture.hasError
    ? true
    : lecture.value?.any(
        (BeneficiaireRecharge b) =>
            b.payable && (profilId == null || b.id == profilId),
      );
