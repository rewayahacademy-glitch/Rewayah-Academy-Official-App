// Ce que l'appareil garde du cahier de fin de seance (directeur, 25/12/2026 :
// « Il ne faudrait pas que ca marche seulement un jour sur 2 ») : les gestes de
// l'enseignant, les envois qui attendent le reseau, la derniere lecture.
//
// Tout parle d'eleves : tout part a la deconnexion. Sur telephone, le coffre
// chiffre du systeme. Dans un navigateur, une entree simple : un chiffrement y
// rangerait sa cle a cote des donnees, ne protegerait presque rien, et deux
// onglets neufs se la cassaient (pilote, 25/12/2026).
//
// Une entree par seance : deux onglets ouverts sur deux seances n'effacent pas
// le travail l'un de l'autre.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../observabilite/journal_dev.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../theme/app_delais.dart';
import 'stockage_navigateur.dart';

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
  /// Le contenu d'un rayon, par seance ; ce qui est illisible n'y est pas.
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon);

  /// Remplace ce que le rayon garde de [seanceId] ; `null` l'efface. Ne rend la
  /// main que si ce qui est ecrit se relit ; leve sinon.
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? contenu,
  );

  /// Efface tout ce qui est garde de [profilId], sans avoir a le lire.
  Future<void> vider(String profilId);
}

/// Ce que l'appareil a dit ecrire ne se relit pas.
class CoffreIllisible implements Exception {
  /// Cree l'echec.
  const CoffreIllisible();
}

/// Le coffre de cet appareil.
CoffreCahiers coffreDeLAppareil() => switch (stockageDuNavigateur()) {
  final StockageNavigateur navigateur => CoffreCahiersNavigateur(navigateur),
  null => CoffreCahiersTelephone(),
};

/// Le stockage d'un navigateur : des textes, par cle.
abstract interface class StockageNavigateur {
  /// Toutes les cles, celles des autres usages comprises.
  List<String> get cles;

  /// Lit [cle].
  String? lire(String cle);

  /// Ecrit [valeur] ; leve quand le stockage est plein ou refuse.
  void ecrire(String cle, String valeur);

  /// Efface [cle].
  void effacer(String cle);
}

/// Dans un navigateur : une entree par personne, rayon et seance.
class CoffreCahiersNavigateur implements CoffreCahiers {
  /// Cree le coffre.
  const CoffreCahiersNavigateur(this._stockage);

  final StockageNavigateur _stockage;

  static String _debut(String profilId, RayonCahier rayon) =>
      'rewayah_cahier/$profilId/${rayon.name}/';

  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) async {
    final String debut = _debut(profilId, rayon);
    return <String, String>{
      for (final String cle in _stockage.cles)
        if (cle.startsWith(debut))
          cle.substring(debut.length): ?_stockage.lire(cle),
    };
  }

  @override
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? contenu,
  ) async {
    final String cle = '${_debut(profilId, rayon)}$seanceId';
    if (contenu == null) {
      _stockage.effacer(cle);
      return;
    }
    _stockage.ecrire(cle, contenu);
    if (_stockage.lire(cle) != contenu) throw const CoffreIllisible();
  }

  @override
  Future<void> vider(String profilId) async {
    for (final String cle in _stockage.cles) {
      if (cle.startsWith('rewayah_cahier/$profilId/')) _stockage.effacer(cle);
    }
  }
}

/// Sur telephone : le coffre chiffre du systeme, une entree a nom fixe par rayon.
/// Une seule application l'ouvre a la fois, ses ecritures se suivent ici.
class CoffreCahiersTelephone implements CoffreCahiers {
  /// Cree le coffre.
  CoffreCahiersTelephone([FlutterSecureStorage? coffre])
    : _coffre = coffre ?? const FlutterSecureStorage();

  final FlutterSecureStorage _coffre;
  final Map<String, Future<void>> _suites = <String, Future<void>>{};

  static String _cle(String profilId, RayonCahier rayon) =>
      'cahier_${rayon.name}_$profilId';

  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) async {
    try {
      final Object? lu = jsonDecode(
        await _coffre.read(key: _cle(profilId, rayon)) ?? '{}',
      );
      return <String, String>{
        if (lu is Map)
          for (final MapEntry<Object?, Object?> e in lu.entries)
            if (e.value case final String texte) '${e.key}': texte,
      };
    } on Object catch (erreur) {
      // Illisible : la prochaine ecriture le remplace.
      journalDev('coffre des cahiers abime : ${erreur.runtimeType}');
      return <String, String>{};
    }
  }

  @override
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? contenu,
  ) {
    final String cle = _cle(profilId, rayon);
    final Future<void> suite = (_suites[cle] ?? Future<void>.value()).then((
      _,
    ) async {
      final Map<String, String> tout = await lire(profilId, rayon);
      if (contenu == null && !tout.containsKey(seanceId)) return;
      if (contenu == null) {
        tout.remove(seanceId);
      } else {
        tout[seanceId] = contenu;
      }
      if (tout.isEmpty) {
        await _coffre.delete(key: cle);
        return;
      }
      await _coffre.write(key: cle, value: jsonEncode(tout));
      if (contenu != null &&
          (await lire(profilId, rayon))[seanceId] != contenu) {
        throw const CoffreIllisible();
      }
    });
    // Un echec se dit a qui ecrivait, et n'arrete pas l'ecriture d'apres.
    _suites[cle] = suite.catchError((Object _) {});
    return suite;
  }

  @override
  Future<void> vider(String profilId) => Future.wait<void>(<Future<void>>[
    for (final RayonCahier r in RayonCahier.values)
      _coffre.delete(key: _cle(profilId, r)),
  ]);
}

/// Un coffre en memoire (tests, galerie).
class CoffreCahiersMemoire implements CoffreCahiers {
  /// Ce qu'il garde, par « personne/rayon/seance ».
  final Map<String, String> contenu = <String, String>{};

  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) async {
    final String debut = '$profilId/${rayon.name}/';
    return <String, String>{
      for (final MapEntry<String, String> e in contenu.entries)
        if (e.key.startsWith(debut)) e.key.substring(debut.length): e.value,
    };
  }

  @override
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? texte,
  ) async {
    final String cle = '$profilId/${rayon.name}/$seanceId';
    if (texte == null) {
      contenu.remove(cle);
    } else {
      contenu[cle] = texte;
    }
  }

  @override
  Future<void> vider(String profilId) async =>
      contenu.removeWhere((String k, _) => k.startsWith('$profilId/'));
}

/// Le coffre de l'application, pose par `main.dart`.
final Provider<CoffreCahiers> coffreCahiersProvider = Provider<CoffreCahiers>(
  (Ref _) => CoffreCahiersMemoire(),
);

/// Une seance dans un rayon.
typedef PlaceCoffre = (RayonCahier, String);

/// Ce que l'appareil n'a pas pu garder (stockage plein ou refuse, coffre
/// muet) : la page de la seance le dit, elle ne promet plus rien.
class PasGardes extends Notifier<Set<PlaceCoffre>> {
  @override
  Set<PlaceCoffre> build() {
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    return const <PlaceCoffre>{};
  }

  /// La derniere ecriture de [place] a reussi, ou non.
  void noter(PlaceCoffre place, {required bool ecrit}) {
    if (!ref.mounted || state.contains(place) != ecrit) return;
    state = ecrit
        ? (<PlaceCoffre>{...state}..remove(place))
        : <PlaceCoffre>{...state, place};
  }
}

/// Voir [PasGardes].
final NotifierProvider<PasGardes, Set<PlaceCoffre>> pasGardesProvider =
    NotifierProvider<PasGardes, Set<PlaceCoffre>>(PasGardes.new);

/// Un rayon du coffre d'une personne. Un coffre qui ne repond pas ne bloque
/// jamais l'ecran : chaque ecriture a un delai, et dit si elle a reussi.
class RayonGarde {
  /// Cree le rayon de [profilId]. [surEcriture] apprend le sort de chaque
  /// ecriture.
  RayonGarde(this._coffre, this._profilId, this._rayon, {this.surEcriture});

  final CoffreCahiers _coffre;
  final String _profilId;
  final RayonCahier _rayon;

  /// Voir [PasGardes.noter].
  final void Function(PlaceCoffre place, {required bool ecrit})? surEcriture;

  /// Les ecritures d'une seance se suivent ; seule la derniere demandee compte.
  final Map<String, Future<bool>> _suites = <String, Future<bool>>{};
  final Map<String, Object?> _aEcrire = <String, Object?>{};
  bool _clos = false;

  /// La personne se deconnecte : plus rien ne s'ecrit, meme au retour d'un
  /// envoi en vol. Rend la main quand l'ecriture en cours est finie.
  Future<void> fermer() async {
    _clos = true;
    await Future.wait<bool>(_suites.values.toList())
        .timeout(AppDelais.coffreAppareil, onTimeout: () => const <bool>[]);
  }

  /// Ce que le coffre garde, par seance ; vide s'il ne se lit pas. Une entree
  /// abimee n'empeche pas de lire les autres.
  Future<Map<String, Object?>> lire() async {
    final Map<String, Object?> lu = <String, Object?>{};
    try {
      final Map<String, String> brut = await _coffre.lire(_profilId, _rayon);
      for (final MapEntry<String, String> e in brut.entries) {
        try {
          lu[e.key] = jsonDecode(e.value);
        } on FormatException {
          journalDev('coffre des cahiers : une entree abimee');
        }
      }
    } on Object catch (erreur) {
      journalDev('coffre des cahiers illisible : ${erreur.runtimeType}');
    }
    return lu;
  }

  /// Remplace ce qui est garde de [seanceId] ; `null` l'efface. Rend vrai quand
  /// c'est ecrit et relu, faux quand l'appareil refuse ou ne repond pas a temps.
  Future<bool> ecrire(String seanceId, Object? contenu) {
    if (_clos) return Future<bool>.value(false);
    _aEcrire[seanceId] = contenu;
    final Future<bool> suite = _suites[seanceId] =
        (_suites[seanceId] ?? Future<bool>.value(true)).then((bool avant) {
          // Un geste plus ancien a deja ecrit celui-ci.
          if (!_aEcrire.containsKey(seanceId)) return avant;
          return _ecrireLeDernier(seanceId);
        });
    return suite.timeout(
      AppDelais.coffreAppareil,
      onTimeout: () {
        if (contenu != null) {
          surEcriture?.call((_rayon, seanceId), ecrit: false);
        }
        return false;
      },
    );
  }

  /// Efface ce qui est garde de [seanceId] quand c'est bien [celui] qu'on
  /// voulait effacer ; un autre onglet a pu y poser une version plus recente.
  /// Rend vrai quand il l'etait.
  Future<bool> effacerSi(
    String seanceId,
    bool Function(Object? garde) celui,
  ) async {
    await _suites[seanceId];
    final Object? garde = (await lire())[seanceId];
    if (garde != null && !celui(garde)) return false;
    await ecrire(seanceId, null);
    return true;
  }

  Future<bool> _ecrireLeDernier(String seanceId) async {
    final Object? contenu = _aEcrire.remove(seanceId);
    if (_clos) return false;
    try {
      await _coffre.ecrire(
        _profilId,
        _rayon,
        seanceId,
        contenu == null ? null : jsonEncode(contenu),
      );
      // Deconnexion pendant une ecriture lente : elle ne laisse rien.
      if (_clos && contenu != null) {
        await _coffre.ecrire(_profilId, _rayon, seanceId, null);
        return false;
      }
      surEcriture?.call((_rayon, seanceId), ecrit: true);
      return true;
    } on Object catch (erreur) {
      journalDev('coffre des cahiers non ecrit : ${erreur.runtimeType}');
      // Un effacement rate ne perd rien : un envoi rejoue se reconnait.
      if (contenu != null) surEcriture?.call((_rayon, seanceId), ecrit: false);
      return false;
    }
  }
}
