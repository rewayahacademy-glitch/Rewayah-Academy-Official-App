// Le formulaire de paiement integre (FI-BR-06, decision du directeur du
// 01/11/2026 : « le paiement doit se faire sur l'app, pas de sortir
// ailleurs »).
//
// Le serveur (`recharge-payer`) rend, pour une commande, le secret client de
// la session Stripe et la cle publiable du compte : de quoi monter le
// formulaire de Stripe dans la page de resultat, sans quitter l'application.
// Ni l'un ni l'autre n'est un secret du compte : la cle publiable est faite
// pour le navigateur, et le secret client ne sert qu'a payer CETTE session.
// Rien n'est conclu ici : seul le webhook signe credite (FI9).
//
// PAY-UX (constats du directeur du 02/11/2026) : la page du formulaire a
// toujours le meme fond clair, quel que soit le theme, et le serveur donne ce
// meme fond au formulaire de Stripe (`branding_settings.background_color`) :
// plus de cadre d'une autre couleur autour du formulaire (le CSS de la page
// ne traverse pas l'iframe de Stripe).

import 'package:flutter/material.dart';

import '../domain/enums.dart';
import '../theme/app_theme.dart';

/// Le fond de la page du formulaire de paiement : la surface du theme clair,
/// dans tous les modes (l'apparence de l'element de paiement de Stripe se
/// regle dans la page, pas a la creation de la session).
ColorScheme couleursFormulairePaiement() =>
    AppTheme.pour(InterfaceMode.standard, Brightness.light).colorScheme;

/// Le serveur n'a pas pu fermer le formulaire ouvert avant ce nouveau depart
/// (session deja payee a l'instant, ou prestataire injoignable) : aucune
/// nouvelle session n'est ouverte, rien n'est paye deux fois.
class PaiementPrecedentOuvert implements Exception {
  /// Cree l'erreur.
  const PaiementPrecedentOuvert();
}

/// La dette ou les mois ont change entre la verification et le paiement
/// (une facture est tombee, le mois a change) : le serveur refuse AVANT le
/// prestataire. Rien n'est paye ; la famille verifie de nouveau.
class MontantChange implements Exception {
  /// Cree l'erreur.
  const MontantChange();
}

/// Pourquoi le serveur refuse d'ouvrir un paiement.
enum CausePaiementRefuse {
  /// La session a pris fin : il faut se reconnecter.
  session,

  /// Le compte n'est pas celui du titulaire du foyer.
  titulaire,

  /// Le recapitulatif n'est plus valable : il faut verifier de nouveau.
  recapitulatif,
}

/// Le serveur a repondu et refuse d'ouvrir le paiement : ce n'est pas une
/// coupure. Ce mois vient peut-etre d'etre paye ailleurs : rien ne dit ici le
/// contraire.
class PaiementRefuse implements Exception {
  /// Cree l'erreur.
  const PaiementRefuse(this.cause);

  /// La raison rendue par le serveur.
  final CausePaiementRefuse cause;
}

/// Ce qu'il faut pour monter le formulaire de Stripe d'une commande.
class FormulairePaiement {
  /// Cree le formulaire.
  const FormulairePaiement({
    required this.clePublique,
    required this.secretClient,
    this.email,
  });

  /// La cle publiable du compte Stripe (`pk_...`).
  final String clePublique;

  /// Le secret client de la session Checkout de la commande.
  final String secretClient;

  /// L'adresse du compte, exigee par Stripe a la confirmation ; passee
  /// seulement au moment de payer.
  final String? email;
}

/// Une ligne du resume, au-dessus de la carte : pour qui, quel mois, combien.
typedef LigneResume = ({String qui, String? mois, String montant});

/// Ce que la personne paie, relu au-dessus de la carte (directeur, 31/12/2026 :
/// « trop complique, trop nul comme UI »). Les montants sont ceux du
/// recapitulatif du serveur, deja rediges.
@immutable
class ResumePaiement {
  /// Cree le resume.
  const ResumePaiement({required this.total, required this.lignes});

  /// Le total, deja redige.
  final String total;

  /// Une ligne par profil.
  final List<LigneResume> lignes;
}

/// GAINS (pilote et garde-cap, 06/11/2026) : une source qui sait reveiller
/// la fonction de paiement a l'ouverture de la recharge (le demarrage a froid
/// et le pre-vol coutaient 2,6 s au toucher de « Payer », le 06/11 a 13:28).
/// L'appel ne cree rien et son echec est ignore.
abstract interface class ChauffePaiement {
  /// Reveille la fonction de paiement, sans attendre ni rien dire.
  void chaufferPaiement();
}

/// Une source de paiement qui garde, pour la page de resultat, le formulaire
/// integre de chaque commande qu'elle vient d'ouvrir.
abstract interface class SourceFormulairePaiement {
  /// Le formulaire a monter pour [commandeId], ou `null` : aucun (page
  /// hebergee, commande deja decidee, ou application rechargee).
  FormulairePaiement? formulairePour(String commandeId);

  /// Le formulaire de [commandeId] ne se montre plus (paiement termine dans
  /// le formulaire, ou abandon).
  void oublierFormulaire(String commandeId);

  /// Vrai quand la source sait redemander un formulaire pour [commandeId] (la
  /// demande de paiement de cette commande est connue).
  bool peutRouvrir(String commandeId);

  /// Redemande au serveur un formulaire NEUF pour [commandeId]. Le serveur
  /// ferme d'abord l'ancien (jamais un formulaire deja paye) ; `null` quand il
  /// n'y a plus rien a payer. Leve [PaiementPrecedentOuvert] quand l'ancien n'a
  /// pas pu etre ferme.
  Future<FormulairePaiement?> rouvrirFormulaire(String commandeId);

  /// Une erreur du formulaire de [commandeId] (session illisible, confirmation
  /// levee par Stripe.js) est signalee au serveur, qui la journalise. Sans
  /// attente ni message : un signalement manque ne change rien pour la
  /// personne.
  void signalerFormulaire(String commandeId, String etape, String message);
}

/// Ce qu'on sait d'un paiement presse dans le formulaire de Stripe.
enum IssueConfirmation {
  /// Stripe a accepte le paiement.
  paye,

  /// Stripe a repondu par une erreur : le formulaire reste ouvert et la dit.
  refuse,

  /// Rien n'est parti chez Stripe : rien n'est paye.
  nonEnvoye,

  /// La demande est partie, sa reponse manque : le paiement est peut-etre fait.
  incertain,
}

/// Ou en est la demande de paiement, pour la page qui porte le formulaire.
enum EtatEnvoi {
  /// Elle part : la page peut se fermer sans qu'on sache si le paiement passe.
  enRoute,

  /// La carte est refusee, ou rien n'est parti : aucun paiement en doute.
  sansPaiement,

  /// Stripe a rendu une erreur qui ne prouve pas un refus : le formulaire reste
  /// ouvert, et le doute aussi.
  enDoute,
}

/// La reponse de Stripe a une confirmation : `success` ou `error`, avec le code et
/// la phrase de l'erreur.
typedef ReponseConfirmation = ({String? type, String? code, String? message});

/// Le seul code d'erreur qui prouve un refus de la carte ou de la banque. Stripe
/// ne documente pas les autres : ils peuvent venir d'une saisie incomplete comme
/// d'une coupure.
const String codeRefusCertain = 'paymentFailed';

/// Presse « Payer » : [preparer], puis [confirmer] chez Stripe. Une erreur
/// avant le depart ne coute rien ; une erreur apres ne prouve rien, et ne se dit
/// jamais « rien n'a ete paye ».
///
/// [envoi] dit chaque [EtatEnvoi] : `enRoute` juste avant le depart, puis
/// `sansPaiement` sur un refus sur ([codeRefusCertain]) ou si rien n'est parti,
/// `enDoute` sur toute autre erreur.
Future<({IssueConfirmation issue, String? message, Object? erreur})>
confirmerPaiement({
  required Future<void> Function() preparer,
  required Future<ReponseConfirmation> Function() confirmer,
  required void Function(EtatEnvoi) envoi,
}) async {
  final Future<ReponseConfirmation> reponse;
  bool parti = false;
  try {
    await preparer();
    parti = true;
    envoi(EtatEnvoi.enRoute);
    // Une erreur levee ici, avant toute attente, n'a rien envoye.
    reponse = confirmer();
  } on Object catch (e) {
    if (parti) envoi(EtatEnvoi.sansPaiement);
    return (issue: IssueConfirmation.nonEnvoye, message: null, erreur: e);
  }
  try {
    final ReponseConfirmation r = await reponse;
    if (r.type == 'error') {
      envoi(
        r.code == codeRefusCertain ? EtatEnvoi.sansPaiement : EtatEnvoi.enDoute,
      );
    }
    return switch (r.type) {
      'success' => (issue: IssueConfirmation.paye, message: null, erreur: null),
      'error' => (
        issue: IssueConfirmation.refuse,
        message: r.message,
        erreur: null,
      ),
      _ => (
        issue: IssueConfirmation.incertain,
        message: null,
        erreur: 'reponse inconnue : ${r.type}',
      ),
    };
  } on Object catch (e) {
    return (issue: IssueConfirmation.incertain, message: null, erreur: e);
  }
}
