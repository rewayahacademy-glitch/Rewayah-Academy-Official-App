/// Ce que l'application installee sur Android demande au telephone.
///
/// Directeur, 23/12/2026 : « l'app installee n'ouvre pas whatsapp, contrairement
/// a la PWA ». Sur le web, c'est le navigateur qui ouvre un lien, garde l'ecran
/// allume, partage une image et connait le fuseau horaire. Hors du web, rien ne
/// le faisait : un lien etait seulement copie.
///
/// Aucune dependance : quatre gestes ecrits dans
/// `android/app/src/main/kotlin/.../MainActivity.kt`. Importe seulement par les
/// versions « hors du web » (`dart:io` ne se compile pas pour le web). Sur
/// iPhone, rien n'est encore ecrit : les anciens replis restent.
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../observabilite/journal_dev.dart';

/// Les gestes du telephone.
abstract final class TelephoneAndroid {
  /// Le canal vers `MainActivity`.
  static const MethodChannel canal = MethodChannel(
    'com.rewayahacademy.app/telephone',
  );

  static bool? _pourEssai;

  /// Vrai dans l'application installee sur Android.
  static bool get ici => _pourEssai ?? Platform.isAndroid;

  /// Pose l'appareil pour un essai ; `null` rend le vrai.
  @visibleForTesting
  // ignore: avoid_setters_without_getters
  static set pourEssai(bool? valeur) => _pourEssai = valeur;

  /// Ouvre [lien] hors de l'application ; faux si rien ne l'ouvre. Le lien
  /// n'est jamais journalise.
  static Future<bool> ouvrir(Uri lien) async =>
      await _demander<bool>('ouvrir', lien.toString()) ?? false;

  /// Garde l'ecran allume, ou le rend au telephone.
  static Future<void> garderAllume({required bool allume}) =>
      _demander<void>('garderAllume', allume);

  /// Le fuseau IANA du telephone (`Africa/Conakry`), ou `null`.
  static Future<String?> fuseau() => _demander<String>('fuseau');

  /// Ouvre le menu de partage avec [png] et [texte] ; faux s'il ne s'ouvre pas.
  static Future<bool> partager({
    required Uint8List png,
    required String nom,
    required String texte,
  }) async =>
      await _demander<bool>('partager', <String, Object>{
        'png': png,
        'nom': nom,
        'texte': texte,
      }) ??
      false;

  static Future<T?> _demander<T>(String geste, [Object? donnees]) async {
    if (!ici) return null;
    try {
      return await canal.invokeMethod<T>(geste, donnees);
    } on Object catch (e) {
      journalDev('telephone : $geste impossible (${e.runtimeType})');
      return null;
    }
  }
}
