// Pour un nouveau profil, le questionnaire passe avant l'adresse e-mail et la
// connexion.
//
// Le site public envoie « S'inscrire », « Commencer mon inscription » et « Se
// connecter » au meme `/connexion` nu (`site-public/build_site.py`,
// `APP_LINKS`) : l'application decide seule. Un visiteur dont l'appareil n'a
// jamais connu de compte arrive sur le questionnaire ; quelqu'un qui revient
// garde la connexion :
// - l'appareil a deja ouvert une session (repere [clefCompteConnu]) ;
// - « J'ai deja un compte » (`?mode=connexion`, [adresseConnexionDemandee]) ;
// - un lien de connexion recu par e-mail (code ou jeton dans l'adresse) ;
// - toute adresse qui porte un contexte (`retour=`, invitation, code).
//
// Aucun ecran nouveau : le questionnaire (`/commencer`) et la connexion
// existent ; seul l'ordre est retabli.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/enums.dart' show AppRole;
import '../../core/router/routes.dart';
import '../../core/session/session_state.dart';
import '../inscription/questionnaire/memoire_appareil.dart';

/// La clef du repere « un compte a deja ouvert une session sur cet appareil »
/// dans la memoire de l'appareil (`localStorage` sur le web).
const String clefCompteConnu = 'rewayah.entree.compte_connu';

/// La valeur du parametre `mode` qui dit « j'ai deja un compte » : la
/// connexion s'ouvre, meme sur un appareil neuf.
const String parametreModeConnexion = 'connexion';

/// L'adresse de la connexion demandee expressement (« J'ai deja un compte »).
String get adresseConnexionDemandee => Uri(
  path: Routes.connexion,
  queryParameters: <String, String>{'mode': parametreModeConnexion},
).toString();

/// La connexion de l'adulte qui suit lui-meme les cours, sur un autre de ses
/// appareils : la page de connexion (jamais le questionnaire d'inscription),
/// puis son espace d'eleve. Aucun secret, aucune adresse de courriel : cette
/// adresse se montre en QR code et se copie.
String get adresseConnexionPourMesCours => Uri(
  path: Routes.connexion,
  queryParameters: <String, String>{
    'mode': parametreModeConnexion,
    'retour': Routes.eleveAdulte,
  },
).toString();

/// La clef du repere « la derniere session ouverte ici est celle d'un eleve » :
/// l'application s'ouvre alors sur « Qui apprend aujourd'hui ? », pas sur la
/// connexion par e-mail, que l'enfant ne peut pas franchir.
const String clefAppareilEleve = 'rewayah.entree.appareil_eleve';

/// La clef du repere « cet appareil sert a mes cours » : l'adulte s'y connecte
/// avec [adresseConnexionPourMesCours] et arrive dans son espace d'eleve, meme
/// quand la connexion passe par Google ou par le lien du courriel, qui perdent
/// l'adresse demandee.
const String clefEspaceEleveIci = 'rewayah.entree.espace_eleve';

/// Vrai quand la derniere session ouverte sur cet appareil est celle d'un
/// eleve. Lu a chaque decision du routeur, jamais garde en memoire : le repere
/// change dans la meme vie de l'application.
bool appareilDEleveIci() => lireMemoireAppareil(clefAppareilEleve) != null;

/// Retient que le QR de reference [reference] a connecte [profilId] sur cet
/// appareil : filme encore, il mene chez l'eleve au lieu de se dire « utilise ».
void retenirQrIci(String reference, String profilId) =>
    ecrireMemoireAppareil('$_prefixeQrIci$reference', profilId);

/// L'eleve que le QR de reference [reference] a connecte ici, ou `null`.
String? eleveDuQrIci(String reference) =>
    lireMemoireAppareil('$_prefixeQrIci$reference');

const String _prefixeQrIci = 'rewayah.entree.qr.';

/// Pose [clefAppareilEleve] : un profil d'eleve vient d'etre connecte ici.
void retenirAppareilDEleve() => ecrireMemoireAppareil(clefAppareilEleve, '1');

/// Oublie [clefAppareilEleve] : plus aucun eleve n'est connu ici (tous retires
/// par le tuteur, memoire du navigateur effacee). L'appareil s'ouvre de nouveau
/// sur la connexion, jamais sur la saisie d'un code que personne n'attend.
void oublierAppareilDEleve() => effacerMemoireAppareil(clefAppareilEleve);

/// Vrai quand l'adulte a demande son espace d'eleve sur cet appareil.
bool espaceEleveDemandeIci() => lireMemoireAppareil(clefEspaceEleveIci) != null;

/// Retient la demande portee par [adresse] (requete ou fragment, l'application
/// route sur `/#/...`). Seule l'adresse exacte de [adresseConnexionPourMesCours]
/// compte : une session expiree qui repasse par la connexion n'en est pas une.
void retenirEspaceEleveDepuisAdresse(Uri adresse) {
  final Map<String, String> p = <String, String>{
    ...adresse.queryParameters,
    ...?Uri.tryParse(adresse.fragment)?.queryParameters,
  };
  if (p['mode'] == parametreModeConnexion &&
      p['retour'] == Routes.eleveAdulte) {
    ecrireMemoireAppareil(clefEspaceEleveIci, '1');
  }
}

/// La personne se deconnecte : cet appareil ne garde plus sa demande.
void oublierEspaceEleveIci() => effacerMemoireAppareil(clefEspaceEleveIci);

/// Les parametres qu'un lien de connexion recu par e-mail ou un retour de
/// Google pose dans l'adresse (flux PKCE : `code` ; lien a jeton :
/// `token_hash` ; echec : `error`). Dans le fragment (`#access_token=`) pour
/// le flux implicite.
const Set<String> _parametresLien = <String>{
  'code',
  'token_hash',
  'error',
  'error_code',
  'error_description',
};

/// Vrai quand [adresse] (l'adresse d'ouverture de l'application, `Uri.base`
/// sur le web) porte un lien de connexion : la connexion se garde, meme sur un
/// appareil qui n'a jamais connu de compte. Fonction pure.
bool lienDeConnexionDansAdresse(Uri adresse) {
  if (adresse.queryParameters.keys.any(_parametresLien.contains)) {
    return true;
  }
  final String fragment = adresse.fragment;
  return fragment.contains('access_token=') ||
      fragment.contains('error_description=');
}

/// Ou mene `/connexion` ouverte sans contexte : au questionnaire quand
/// l'appareil ne connait aucun compte et qu'aucun lien de connexion n'est en
/// cours ; sinon nulle part (la connexion reste). Fonction pure.
///
/// Une adresse qui porte un parametre (`mode=connexion`, `retour=`,
/// `invitation`, `code`...) garde toujours la connexion : elle vient d'un
/// geste precis, jamais d'un visiteur nouveau. `mode=creer` est decide avant,
/// par `redirectionCreationCompte`.
///
/// [appareilEleve] ([appareilDEleveIci]) : l'appareil d'un eleve s'ouvre sur le
/// choix du profil. « Je suis le tuteur » porte `mode=connexion` : la connexion
/// reste a un geste.
String? redirectionVisiteurNouveau(
  Uri adresse, {
  required bool compteConnu,
  required bool lienRecu,
  bool appareilEleve = false,
}) {
  if (lienRecu || adresse.queryParameters.isNotEmpty) {
    return null;
  }
  if (appareilEleve) {
    return Routes.connexionEleve;
  }
  return compteConnu ? null : Routes.commencer;
}

/// Le repere « compte connu » de cet appareil.
class CompteConnu extends Notifier<bool> {
  @override
  bool build() => lireMemoireAppareil(clefCompteConnu) != null;

  /// Une session vient de s'ouvrir sur cet appareil : la prochaine entree
  /// garde la connexion. Rien a faire si le repere est deja pose.
  void retenir() {
    if (state) {
      return;
    }
    ecrireMemoireAppareil(clefCompteConnu, '1');
    state = true;
  }
}

/// Vrai quand cet appareil a deja ouvert une session ([CompteConnu]).
final NotifierProvider<CompteConnu, bool> compteConnuProvider =
    NotifierProvider<CompteConnu, bool>(CompteConnu.new);

/// Vrai quand l'application s'est ouverte sur un lien de connexion
/// ([lienDeConnexionDansAdresse] sur `Uri.base`). Lu une fois : l'adresse
/// d'ouverture ne change pas pendant la vie de l'application.
final Provider<bool> lienRecuProvider = Provider<bool>(
  (Ref ref) => lienDeConnexionDansAdresse(Uri.base),
);

/// Les portes d'une session ouverte (un compte existe, quel que soit son
/// etat) : l'appareil connait desormais un compte.
const Set<PorteAcces> _portesAvecCompte = <PorteAcces>{
  PorteAcces.inscription,
  PorteAcces.attente,
  PorteAcces.suspendu,
  PorteAcces.actif,
};

/// Pose le repere « compte connu » quand [session] porte un compte. Appele a
/// chaque changement de session, par le routeur.
void retenirCompteSiSession(Ref ref, SessionState session) {
  if (_portesAvecCompte.contains(session.porte)) {
    ref.read(compteConnuProvider.notifier).retenir();
  }
  // Une session active dit a qui sert l'appareil : l'eleve, ou un adulte. Une
  // session en attente ou sans role ne change rien.
  if (session.porte == PorteAcces.actif && session.role != null) {
    if (session.role == AppRole.student) {
      retenirAppareilDEleve();
    } else {
      oublierAppareilDEleve();
    }
  }
}
