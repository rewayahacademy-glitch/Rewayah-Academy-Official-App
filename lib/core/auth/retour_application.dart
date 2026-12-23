/// Revenir dans l'application installee apres une connexion ouverte dans le
/// navigateur (« Continuer avec Google », lien du courriel).
///
/// **Pourquoi.** Google ne se laisse ouvrir que dans le navigateur. Au retour,
/// la personne arrivait sur le site, qui ne pouvait pas la connecter (la cle de
/// verification est dans l'application), et rien ne la ramenait (directeur,
/// 23/12/2026 : « renvoi sur le Web et ne recouvre jamais l'app installee »).
///
/// **Le chemin.** Le service de connexion renvoie vers une page du site,
/// `web/retour-application.html`, deja dans ses adresses permises. Cette page
/// rouvre l'application par son adresse a elle, [schemeApplication], avec le
/// code a usage unique. Ce code ne vaut rien sans la cle gardee par
/// l'application (flux PKCE) : une autre application qui le lirait n'en ferait
/// rien.
///
/// Le web n'est pas concerne. Essais : `test/core/auth/retour_application_test.dart`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../magasin/version_magasin.dart';
import '../router/routes.dart';
import '../session/retour_auth.dart';
import '../theme/app_delais.dart';

/// L'adresse propre a l'application, declaree dans `AndroidManifest.xml` et
/// `Info.plist`. Pas le nom du paquet : il porte un tiret bas, interdit dans
/// une adresse.
const String schemeApplication = 'com.rewayahacademy.app';

/// La page du site qui rouvre l'application.
const String pageRetourApplication = '/retour-application.html';

/// L'adresse de retour demandee par l'application installee, dans la langue de
/// l'interface.
String adresseRetourApplication(String langue) =>
    '${VersionMagasin.origine}$pageRetourApplication?langue=$langue';

/// Ou en est le retour d'une connexion ouverte dans le navigateur.
enum EtatRetourConnexion {
  /// Aucun retour en cours.
  aucun,

  /// L'application est rouverte ; le code s'echange contre une session.
  enCours,

  /// L'echange n'a pas abouti : la page de connexion le dit.
  echec,
}

/// L'etat du retour, suivi par la page de connexion.
final ValueNotifier<EtatRetourConnexion> retourConnexion =
    ValueNotifier<EtatRetourConnexion>(EtatRetourConnexion.aucun);

Timer? _limite;

/// Dit au client d'authentification si [adresse] est un retour a echanger, et
/// fait patienter la page de connexion pendant l'echange.
///
/// Par [schemeApplication], qu'un site quelconque peut appeler, seul un code
/// est accepte : jamais une session deja faite (`access_token`), qui ouvrirait
/// le compte d'un autre.
bool detecterRetourConnexion(Uri adresse) {
  final bool retour = adresse.scheme == schemeApplication
      ? (adresse.queryParameters['code'] ?? '').trim().isNotEmpty
      : estRetourAuthentification(adresse);
  if (retour && VersionMagasin.active) {
    _limite?.cancel();
    _limite = Timer(
      AppDelais.requeteMax,
      () => terminerRetourConnexion(ouverte: false),
    );
    retourConnexion.value = EtatRetourConnexion.enCours;
  }
  return retour;
}

/// L'echange est fini : session [ouverte], ou non.
void terminerRetourConnexion({required bool ouverte}) {
  if (retourConnexion.value != EtatRetourConnexion.enCours) return;
  _limite?.cancel();
  _limite = null;
  retourConnexion.value = ouverte
      ? EtatRetourConnexion.aucun
      : EtatRetourConnexion.echec;
}

/// Ou mener la personne qui revient ; `null` : [adresse] n'est pas un retour.
///
/// - un code, ou une connexion annulee chez Google : la page de connexion, qui
///   patiente ; la session, une fois ouverte, mene au bon espace ;
/// - un refus du serveur (inscriptions fermees, lien expire, compte supprime) :
///   la page de connexion avec sa cause, qu'elle sait deja dire.
String? cheminDuRetourApplication(Uri adresse) {
  if (!VersionMagasin.active) return null;
  if (adresse.scheme != schemeApplication &&
      adresse.path != pageRetourApplication) {
    return null;
  }
  final Map<String, String> p = adresse.queryParameters;
  final Map<String, String> cause = <String, String>{
    for (final String nom in const <String>[
      'error',
      'error_code',
      'error_description',
    ])
      nom: ?p[nom],
  };
  if (cause.isEmpty ||
      (cause['error'] == 'access_denied' && cause['error_code'] == null)) {
    return _connexion;
  }
  return Uri(path: Routes.connexion, queryParameters: cause).toString();
}

/// La connexion, demandee par un geste : sans ce mode, un telephone qui ne
/// connait encore aucun compte irait au questionnaire (`ordre_entree.dart`).
const String _connexion = '${Routes.connexion}?mode=connexion';

/// Vrai quand [adresse], une page de connexion, porte la cause d'un refus
/// posee par [cheminDuRetourApplication].
bool porteCauseDeRetour(Uri adresse) =>
    VersionMagasin.active && adresse.queryParameters.containsKey('error');
