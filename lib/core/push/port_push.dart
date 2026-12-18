// PUSH-1 (07/11/2026, DECISION-PUSH-2026-11-01 amendee le 07/11) : les
// notifications sur l'appareil. Le serveur decide tout (qui peut s'abonner,
// ce qui part en push, jamais un compte enfant) ; l'application ne fait que
// demander l'autorisation apres un geste, transmettre l'abonnement et
// afficher les reglages que le serveur rend.

import 'package:flutter/foundation.dart';

/// Les cinq categories que la personne coupe ou garde (meme liste que la
/// contrainte de `public.push_preferences`).
enum CategoriePush {
  /// Classes et seances.
  classes,

  /// Remplacements.
  remplacements,

  /// Paiements.
  paiements,

  /// Demandes et dossiers.
  admissions,

  /// Suivi des eleves.
  suivi;

  /// La categorie d'un code du serveur ; nulle s'il est inconnu.
  static CategoriePush? depuisCode(String code) {
    for (final CategoriePush c in values) {
      if (c.name == code) return c;
    }
    return null;
  }
}

/// H14 (18/12/2026, pilote : « redemander au bon moment, avec la phrase qui
/// dit pourquoi ») : les moments ou l'application redemande de recevoir les
/// notifications, une fois par moment et par appareil. Le serveur dit
/// lesquels valent pour la personne (`push_mes_reglages`, `moments`) ; la
/// premiere connexion vaut pour tous (NOTIF-DEFAUT).
enum MomentPush {
  /// La premiere connexion sur cet appareil.
  premiereConnexion(null),

  /// L'enseignant entre dans l'equipe : il recoit les demandes de
  /// remplacement.
  equipe('equipe'),

  /// L'enseignant a sa premiere classe.
  premiereClasse('premiere_classe'),

  /// Un enfant de la famille est dans une classe.
  classeEnfant('classe_enfant'),

  /// L'eleve adulte est dans une classe.
  classe('classe'),

  /// Le candidat enseignant : les nouvelles de sa candidature.
  candidature('candidature');

  const MomentPush(this.code);

  /// Le code du serveur ; nul pour la premiere connexion.
  final String? code;

  /// Le moment d'un code du serveur ; nul s'il est inconnu (serveur plus
  /// recent).
  static MomentPush? depuisCode(String code) {
    for (final MomentPush m in values) {
      if (m.code == code) return m;
    }
    return null;
  }
}

/// Ce que le navigateur de cet appareil permet.
enum EtatAppareilPush {
  /// Le navigateur ne recoit pas de push.
  nonPrisEnCharge,

  /// iPhone ou iPad : l'application doit etre ajoutee a l'ecran d'accueil.
  iosEcranAccueil,

  /// La personne a bloque les notifications dans le navigateur.
  refuse,

  /// Rien n'est encore demande, ou l'abonnement est retire.
  inactif,

  /// L'appareil est abonne.
  actif,
}

/// Un abonnement Web Push, tel que le navigateur le rend.
@immutable
class AbonnementNavigateur {
  /// Cree un abonnement.
  const AbonnementNavigateur({
    required this.endpoint,
    required this.p256dh,
    required this.auth,
  });

  /// L'adresse du service de push.
  final String endpoint;

  /// La cle publique de l'appareil (base64url).
  final String p256dh;

  /// Le secret d'authentification de l'appareil (base64url).
  final String auth;
}

/// Pourquoi l'appareil n'a pas pu etre abonne.
enum RefusActivation {
  /// La personne a refuse l'autorisation (le navigateur la bloque).
  refuse,

  /// La personne a ferme la demande sans choisir.
  ignore,

  /// Le navigateur ne recoit pas de push.
  nonPrisEnCharge,

  /// Le navigateur n'a pas pu creer l'abonnement.
  echec,
}

/// Le refus d'une activation.
class ActivationRefusee implements Exception {
  /// Cree le refus.
  const ActivationRefusee(this.raison);

  /// La raison.
  final RefusActivation raison;

  @override
  String toString() => 'ActivationRefusee($raison)';
}

/// Le Web Push du navigateur (web : `web/push_client.js` ; ailleurs : rien).
abstract interface class NavigateurPush {
  /// Ce que le navigateur permet, et si cet appareil est abonne.
  Future<EtatAppareilPush> etat();

  /// L'adresse de l'abonnement de cet appareil, nulle s'il n'y en a pas.
  Future<String?> adresse();

  /// Demande l'autorisation et abonne l'appareil. A appeler depuis le geste
  /// de la personne, sans attente avant : la demande doit suivre le geste.
  /// [renouveler] : l'abonnement de l'appareil est remplace par un neuf, meme
  /// s'il porte la bonne cle (le service de push l'a refuse et le serveur l'a
  /// retire ; H3, 17/12/2026). Leve [ActivationRefusee].
  Future<AbonnementNavigateur> activer(
    String clePublique, {
    bool renouveler = false,
  });

  /// Retire l'abonnement de cet appareil ; rend son adresse, ou nulle.
  Future<String?> desactiver();

  /// Ce navigateur n'ouvre la demande d'autorisation qu'apres un geste de la
  /// personne (Safari, iOS, Firefox) : la demande se fait alors par un bouton.
  Future<bool> besoinGeste();

  /// Un nom court de l'appareil (« Android », « iPhone »...).
  String get appareil;
}

/// Les reglages rendus par `push_mes_reglages`.
@immutable
class ReglagesPushServeur {
  /// Cree les reglages.
  const ReglagesPushServeur({
    required this.autorise,
    required this.cetAppareil,
    required this.appareils,
    required this.categories,
    this.candidat = false,
    this.moments = const <MomentPush>{},
  });

  /// H14 : un candidat enseignant, qui ne recoit que les nouvelles de sa
  /// candidature (une seule categorie, rendue par le serveur).
  final bool candidat;

  /// H14 : les moments qui valent pour la personne, sans la premiere
  /// connexion, qui vaut pour tous. Vide sur un serveur d'avant H14.
  final Set<MomentPush> moments;

  /// Le compte peut recevoir des notifications sur l'appareil (jamais un
  /// compte enfant).
  final bool autorise;

  /// Cet appareil est inscrit sur le serveur.
  final bool cetAppareil;

  /// Le nombre d'appareils inscrits pour ce compte.
  final int appareils;

  /// Chaque categorie et son etat, dans l'ordre du serveur.
  final Map<CategoriePush, bool> categories;
}

/// Le serveur des notifications sur l'appareil.
abstract interface class PortPush {
  /// Les reglages de la personne ; [adresse] dit si cet appareil est inscrit.
  Future<ReglagesPushServeur> reglages({String? adresse});

  /// La cle publique VAPID (servie par le serveur, jamais ecrite ici).
  Future<String> clePublique();

  /// Inscrit cet appareil.
  Future<void> inscrire(AbonnementNavigateur abonnement, {String? appareil});

  /// Retire cet appareil.
  Future<void> desinscrire(String adresse);

  /// Coupe ou garde une categorie, pour tous les appareils de la personne.
  Future<void> reglerCategorie(CategoriePush categorie, {required bool actif});

  /// H14 (18/12/2026) : une notification d'essai sur les appareils abonnes de
  /// la personne (`push_essai`). Vrai : elle part, dans la minute ; faux :
  /// aucun appareil abonne.
  Future<bool> essai();
}

/// Tout ce que la feuille des reglages affiche.
@immutable
class EtatReglagesPush {
  /// Cree l'etat.
  const EtatReglagesPush({
    required this.appareil,
    required this.serveur,
    required this.clePublique,
  });

  /// Ce que permet le navigateur de cet appareil.
  final EtatAppareilPush appareil;

  /// Ce que dit le serveur.
  final ReglagesPushServeur serveur;

  /// La cle publique, lue d'avance : l'activation part du geste sans attente.
  final String? clePublique;

  /// L'appareil recoit les notifications : abonne dans le navigateur ET
  /// inscrit sur le serveur.
  bool get actif => appareil == EtatAppareilPush.actif && serveur.cetAppareil;
}

/// H14-B (18/12/2026) : l'application est-elle installee sur cet appareil, et
/// comment l'installer. Il n'y a pas d'application de magasin (decision du
/// 30/10) : « installer » veut dire l'ajouter a l'ecran d'accueil.
enum EtatInstallation {
  /// Ouverte depuis l'ecran d'accueil (mode application).
  ouverte,

  /// Installee pendant cette visite ; la page est encore dans le navigateur.
  installee,

  /// Le navigateur propose l'installation en un geste (Chrome, Edge :
  /// Android et ordinateur).
  proposable,

  /// iPhone ou iPad, dans Safari : les etapes du menu Partager.
  iosSafari,

  /// iPhone ou iPad, dans un autre navigateur ou dans une application
  /// (Chrome, Gmail, WhatsApp, Instagram...) : ouvrir le lien dans Safari.
  iosAutre,

  /// Un autre navigateur : son menu.
  autre,

  /// Hors du web (tests, application native) : rien a installer.
  sansObjet,
}

/// L'installation de l'application web (web : `web/push_client.js`, objet
/// `rewayahInstall` ; ailleurs : rien).
abstract interface class InstallationApplication {
  /// Ce que permet cet appareil.
  Future<EtatInstallation> etat();

  /// Ouvre la demande d'installation du navigateur (seulement quand l'etat
  /// est [EtatInstallation.proposable]). Vrai : la personne a accepte.
  Future<bool> installer();

  /// Un telephone ou une tablette (iPhone, iPad, Android) : les liens vers la
  /// page d'installation ne se montrent que la.
  bool get mobile;
}
