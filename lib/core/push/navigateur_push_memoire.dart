import 'port_push.dart';

/// Hors web : le navigateur ne recoit pas de push.
class NavigateurPushSysteme implements NavigateurPush {
  /// Cree le navigateur.
  const NavigateurPushSysteme();

  @override
  Future<EtatAppareilPush> etat() async => EtatAppareilPush.nonPrisEnCharge;

  @override
  Future<String?> adresse() async => null;

  @override
  Future<AbonnementNavigateur> activer(
    String clePublique, {
    bool renouveler = false,
  }) async => throw const ActivationRefusee(RefusActivation.nonPrisEnCharge);

  @override
  Future<String?> desactiver() async => null;

  @override
  Future<bool> besoinGeste() async => false;

  @override
  String get appareil => 'Application';
}

/// Hors web : rien a installer (H14-B).
class InstallationSysteme implements InstallationApplication {
  /// Cree l'installation.
  const InstallationSysteme();

  @override
  Future<EtatInstallation> etat() async => EtatInstallation.sansObjet;

  @override
  Future<bool> installer() async => false;

  @override
  bool get mobile => false;
}
