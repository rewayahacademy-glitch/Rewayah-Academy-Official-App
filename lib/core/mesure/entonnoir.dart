/// INSCRIPTION-MESURE (P2-F de l'audit A1, 11/12/2026) : noter, sans donnee
/// personnelle, a quelle etape les personnes s'arretent dans l'inscription.
///
/// Releve R50 : 73 comptes sans profil et aucune trace de ce qui s'est passe
/// avant le compte. Chaque passage d'etape part vers `inscription_etape_noter`
/// (migration `20261211250000`) avec :
///
/// - le NOM de l'etape, pris dans [EtapesEntonnoir] (liste blanche, la meme
///   que celle du serveur) ;
/// - un identifiant de visite tire au hasard, garde sur l'appareil (jamais une
///   empreinte, jamais un cookie tiers) ;
/// - « navigateur integre » oui/non, et la langue de l'ecran.
///
/// **Jamais** un nom, une adresse, un telephone, une adresse IP ni un texte
/// saisi : la signature de l'envoi n'a aucune place pour en porter.
///
/// L'envoi ne bloque jamais l'ecran et ne montre jamais d'erreur : il part en
/// arriere-plan, une panne est silencieuse, et une etape deja notee dans cette
/// session n'est pas renvoyee. Une personne qui efface la memoire de son
/// navigateur devient simplement une autre visite.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Les etapes du parcours, telles que le serveur les connait
/// (`private.inscription_etapes()`). Un test compare cette liste a la
/// migration : l'une ne change pas sans l'autre.
abstract final class EtapesEntonnoir {
  /// La page d'entree (connexion / creation de compte) est vue.
  static const String accueilVue = 'accueil_vue';

  /// Le mode « courriel » est choisi.
  static const String modeCourriel = 'mode_courriel';

  /// Le mode « Google » est choisi.
  static const String modeGoogle = 'mode_google';

  /// Le courriel de connexion est parti.
  static const String courrielEnvoye = 'courriel_envoye';

  /// Le code recu est saisi (envoye au serveur).
  static const String codeSaisi = 'code_saisi';

  /// Le serveur a refuse le code.
  static const String codeRefuse = 'code_refuse';

  /// La session est ouverte.
  static const String connexionReussie = 'connexion_reussie';

  /// Le profil existe cote serveur.
  static const String profilCree = 'profil_cree';

  /// Une place (un creneau) est choisie dans la vitrine.
  static const String creneauChoisi = 'creneau_choisi';

  /// L'etape `i_*` : un ecran de l'inscription apres le compte
  /// (`usage`, `identite`, `genre`, `telephone`, `recapitulatif`).
  static String inscription(String ecran) => 'i_$ecran';

  /// L'etape `q_*` : un ecran du questionnaire d'avant le compte. [sorte] est
  /// le nom de la sorte d'ecran (`pourQui`, `langueSecours`...), mis en
  /// minuscules separees par des soulignes.
  static String questionnaire(String sorte) =>
      'q_${sorte.replaceAllMapped(RegExp('[A-Z]'), (Match m) => '_${m[0]!.toLowerCase()}')}';

  /// Toute la liste blanche, dans l'ordre du serveur.
  static const List<String> toutes = <String>[
    'accueil_vue',
    'mode_courriel',
    'mode_google',
    'courriel_envoye',
    'code_saisi',
    'code_refuse',
    'connexion_reussie',
    'q_accueil',
    'q_garde',
    'q_enseigner',
    'q_pour_qui',
    'q_prenom',
    'q_age',
    'q_genre',
    'q_famille',
    'q_niveau',
    'q_lecture',
    'q_memorise',
    'q_detail',
    'q_objectif',
    'q_depart',
    'q_langue',
    'q_langue_secours',
    'q_chemin',
    'q_recap',
    'i_usage',
    'i_identite',
    'i_genre',
    'i_telephone',
    'i_recapitulatif',
    'profil_cree',
    'creneau_choisi',
  ];
}

/// Ce que l'application note : un passage d'etape. Ne leve jamais.
abstract interface class PortEntonnoir {
  /// Note le passage de [etape] (un nom de [EtapesEntonnoir]). Rend la main
  /// tout de suite.
  void noter(String etape);
}

/// Le port par defaut : ne note rien (tests, demonstration, hors application).
class EntonnoirMuet implements PortEntonnoir {
  /// Cree le port muet.
  const EntonnoirMuet();

  @override
  void noter(String etape) {}
}

/// Le port de l'application ; `main.dart` pose celui de Supabase.
final Provider<PortEntonnoir> portEntonnoirProvider = Provider<PortEntonnoir>(
  (Ref _) => const EntonnoirMuet(),
);

/// Un appel RPC injectable ; en production, `client.rpc`.
typedef AppelEntonnoir = Future<Object?> Function(
  String fonction,
  Map<String, dynamic> params,
);

/// La cle de la memoire de l'appareil ou vit l'identifiant de visite.
const String cleVisiteEntonnoir = 'rewayah.visite.v1';

/// Les etapes notees, vers le serveur.
class EntonnoirServeur implements PortEntonnoir {
  /// Cree le port. [lire] et [ecrire] sont la memoire de l'appareil (le
  /// `localStorage` sur le web) ; [integre] dit si la page tourne dans le
  /// navigateur d'une application ; [langue] rend le code de la langue de
  /// l'ecran.
  EntonnoirServeur({
    required this.appel,
    required this.lire,
    required this.ecrire,
    required this.integre,
    required this.langue,
    this.delai = const Duration(seconds: 10),
  });

  /// L'appel RPC.
  final AppelEntonnoir appel;

  /// Lit la memoire de l'appareil.
  final String? Function(String cle) lire;

  /// Ecrit dans la memoire de l'appareil.
  final void Function(String cle, String valeur) ecrire;

  /// Vrai dans le navigateur d'une application.
  final bool Function() integre;

  /// Le code de la langue de l'ecran.
  final String Function() langue;

  /// Au-dela, l'envoi est tenu pour perdu.
  final Duration delai;

  final Set<String> _notees = <String>{};
  String? _visite;

  /// L'identifiant de visite : lu sur l'appareil, sinon tire au hasard et
  /// garde. Un identifiant illisible ou mal forme est remplace.
  String visite() {
    final String? connue = _visite;
    if (connue != null) return connue;
    String? lue;
    try {
      lue = lire(cleVisiteEntonnoir);
    } on Object {
      lue = null;
    }
    if (lue == null || !Uuid.isValidUUID(fromString: lue)) {
      lue = const Uuid().v4();
      try {
        ecrire(cleVisiteEntonnoir, lue);
      } on Object {
        // Une memoire refusee fait une visite par lancement : sans gravite.
      }
    }
    return _visite = lue;
  }

  @override
  void noter(String etape) {
    if (!EtapesEntonnoir.toutes.contains(etape)) return;
    if (!_notees.add(etape)) return;
    unawaited(_envoyer(etape));
  }

  Future<void> _envoyer(String etape) async {
    try {
      await appel('inscription_etape_noter', <String, dynamic>{
        'p_etape': etape,
        'p_visite': visite(),
        'p_integre': integre(),
        'p_langue': langue(),
      }).timeout(delai);
    } on Object {
      // La mesure ne gene jamais l'ecran et ne dit jamais d'erreur.
    }
  }
}
