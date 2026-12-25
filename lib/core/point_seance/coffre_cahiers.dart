// Ce que l'appareil garde du cahier de fin de seance (directeur, 25/12/2026 :
// « Il ne faudrait pas que ca marche seulement un jour sur 2 ») : les gestes de
// l'enseignant, les envois qui attendent le reseau, la derniere lecture. Tout
// parle d'eleves : tout vit dans le coffre chiffre du systeme, jamais en clair,
// une cle par personne, et part a la deconnexion.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../observabilite/journal_dev.dart';

/// Les trois rayons du coffre.
enum RayonCahier {
  /// Les gestes pas encore envoyes.
  brouillons,

  /// Les cahiers confirmes, en route vers le serveur.
  envois,

  /// La derniere lecture de chaque cahier a faire.
  lectures,
}

/// Lit, ecrit et vide le coffre d'une personne.
abstract interface class CoffreCahiers {
  /// Le contenu d'un rayon, ou `null`.
  Future<String?> lire(String profilId, RayonCahier rayon);

  /// Remplace un rayon ; `null` le vide.
  Future<void> ecrire(String profilId, RayonCahier rayon, String? contenu);
}

/// Oublie tout ce que le coffre garde de [profilId].
Future<void> viderCoffreCahiers(CoffreCahiers coffre, String profilId) async {
  for (final RayonCahier r in RayonCahier.values) {
    await coffre.ecrire(profilId, r, null);
  }
}

/// Le coffre du systeme.
class CoffreCahiersSysteme implements CoffreCahiers {
  /// Cree le coffre.
  const CoffreCahiersSysteme([FlutterSecureStorage? coffre])
    : _coffre = coffre ?? const FlutterSecureStorage();

  final FlutterSecureStorage _coffre;

  static String _cle(String profilId, RayonCahier rayon) =>
      'cahier_${rayon.name}_$profilId';

  @override
  Future<String?> lire(String profilId, RayonCahier rayon) =>
      _coffre.read(key: _cle(profilId, rayon));

  @override
  Future<void> ecrire(String profilId, RayonCahier rayon, String? contenu) =>
      contenu == null
      ? _coffre.delete(key: _cle(profilId, rayon))
      : _coffre.write(key: _cle(profilId, rayon), value: contenu);
}

/// Un coffre en memoire (tests, galerie).
class CoffreCahiersMemoire implements CoffreCahiers {
  /// Cree le coffre, vide ou rempli.
  CoffreCahiersMemoire([Map<String, String>? contenu])
    : contenu = contenu ?? <String, String>{};

  /// Ce qu'il garde, par « personne/rayon ».
  final Map<String, String> contenu;

  @override
  Future<String?> lire(String profilId, RayonCahier rayon) async =>
      contenu['$profilId/${rayon.name}'];

  @override
  Future<void> ecrire(String profilId, RayonCahier rayon, String? texte) async {
    if (texte == null) {
      contenu.remove('$profilId/${rayon.name}');
    } else {
      contenu['$profilId/${rayon.name}'] = texte;
    }
  }
}

/// Le coffre de l'application, pose par `main.dart`.
final Provider<CoffreCahiers> coffreCahiersProvider = Provider<CoffreCahiers>(
  (Ref _) => CoffreCahiersMemoire(),
);

/// Un rayon tenu en memoire et recopie dans le coffre a chaque changement.
///
/// Les ecritures se suivent, la derniere gagne. Un coffre qui ne repond pas ne
/// bloque jamais l'ecran : la memoire de l'application suffit tant qu'elle
/// vit.
class RayonGarde {
  /// Cree le rayon de [profilId].
  RayonGarde(this._coffre, this._profilId, this._rayon);

  final CoffreCahiers _coffre;
  final String _profilId;
  final RayonCahier _rayon;
  Future<void> _suite = Future<void>.value();
  Map<String, Object?>? _aEcrire;

  /// Ce que le coffre garde, par seance ; vide s'il ne se lit pas.
  Future<Map<String, Object?>> lire() async {
    try {
      final String? brut = await _coffre.lire(_profilId, _rayon);
      if (brut == null) return <String, Object?>{};
      final Object? lu = jsonDecode(brut);
      return lu is Map<String, Object?> ? lu : <String, Object?>{};
    } on Object catch (erreur) {
      journalDev('coffre des cahiers illisible : ${erreur.runtimeType}');
      return <String, Object?>{};
    }
  }

  /// Remplace le contenu ; rend la main quand il est ecrit.
  Future<void> ecrire(Map<String, Object?> contenu) {
    _aEcrire = contenu;
    return _suite = _suite.then((_) async {
      final Map<String, Object?>? dernier = _aEcrire;
      // Un geste plus recent est deja parti avec l'ecriture d'avant.
      if (dernier == null) return;
      _aEcrire = null;
      try {
        await _coffre.ecrire(
          _profilId,
          _rayon,
          dernier.isEmpty ? null : jsonEncode(dernier),
        );
      } on Object catch (erreur) {
        journalDev('coffre des cahiers non ecrit : ${erreur.runtimeType}');
      }
    });
  }
}
