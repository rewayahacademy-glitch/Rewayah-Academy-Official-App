/// La version des magasins (Play Store, App Store) : une application qui ne
/// vend rien.
///
/// Directeur, 23/12/2026 : l'application est dans les magasins « sans payer les
/// 15 a 30 % ». Google et Apple l'acceptent quand elle ne montre ni prix, ni
/// bouton de paiement, ni lien ou phrase qui y mene. Le site et l'application
/// web, eux, ne changent pas.
///
/// **Le seul endroit qui le decide.** Deux raisons d'etre dans cette version,
/// une seule suffit :
///
/// - le reglage de construction `--dart-define=MAGASIN=true` ;
/// - l'appareil : une application installee sur Android ou sur iPhone vient
///   toujours d'un magasin. Un reglage oublie ne peut donc pas laisser passer
///   un prix.
///
/// Un ecran lit cette capacite, jamais la plateforme. Les pages fermees sont
/// dans `portes_magasin.dart`. Le controle :
/// `test/magasin/version_magasin_test.dart`.
library;

import 'package:flutter/foundation.dart';

import 'appareil_magasin_natif.dart'
    if (dart.library.js_interop) 'appareil_magasin_web.dart';

/// Ce que la version des magasins ferme.
abstract final class VersionMagasin {
  /// L'adresse servie de l'application web : celle des liens des courriels, et
  /// de la page du controle de connexion (`controle-connexion.html`). Hors du
  /// web, `Uri.base` n'est pas une adresse.
  static const String origine = 'https://app.rewayahacademy.com';

  /// Le reglage de construction.
  static const bool demandee = bool.fromEnvironment('MAGASIN');

  static bool? _active;
  static bool? _iphone;

  /// Vrai : ni prix, ni paiement, ni phrase qui y mene.
  static bool get active => _active ?? (demandee || surAppareilDesMagasins());

  /// Vrai : « Continuer avec Google » est propose.
  ///
  /// Sur iPhone, ce bouton oblige a proposer aussi celui d'Apple (regle 4.8) :
  /// il n'y est pas, le lien et le code recus par courriel restent.
  static bool get connexionGoogle => !(_iphone ?? surIphone());

  /// Vrai : les reglages des notifications de l'appareil sont montres.
  ///
  /// Elles passent aujourd'hui par le navigateur. L'application d'un magasin
  /// les recevra par Firebase et Apple, pas encore branches
  /// (`docs/current/MAGASINS/NOTIFICATIONS.md`) : d'ici la, aucun reglage qui
  /// parle d'un navigateur. La cloche et les courriels restent.
  static bool get notificationsAppareil => !active;

  /// Pose la version pour un essai ; `null` rend la vraie valeur.
  @visibleForTesting
  static void poserPourEssai({bool? active, bool? iphone}) {
    _active = active;
    _iphone = iphone;
  }
}
