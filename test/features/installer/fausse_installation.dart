// H14-B et H14-C : l'appareil simule pour l'installation de l'application.

import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/push/port_push.dart';
import 'package:rewayah_academy/core/push/reglages_push.dart';

/// Un appareil qui rend [lu] ; [mobile] : telephone ou tablette. [jamais] :
/// la lecture ne repond pas (chargement) ; [erreur] : elle echoue.
class FausseInstallation implements InstallationApplication {
  /// Cree l'appareil.
  const FausseInstallation(
    this.lu, {
    this.mobile = true,
    this.jamais = false,
    this.erreur = false,
  });

  /// Ce que lit l'appareil.
  final EtatInstallation lu;

  @override
  final bool mobile;

  /// Vrai : la lecture ne repond jamais.
  final bool jamais;

  /// Vrai : la lecture echoue.
  final bool erreur;

  @override
  Future<EtatInstallation> etat() {
    if (jamais) return Completer<EtatInstallation>().future;
    if (erreur) return Future<EtatInstallation>.error(StateError('lecture'));
    return Future<EtatInstallation>.value(lu);
  }

  @override
  Future<bool> installer() async => false;
}

/// La surcharge de l'appareil : un iPhone dans Safari par defaut.
Override appareil({
  EtatInstallation lu = EtatInstallation.iosSafari,
  bool mobile = true,
}) => installationProvider.overrideWithValue(
  FausseInstallation(lu, mobile: mobile),
);
