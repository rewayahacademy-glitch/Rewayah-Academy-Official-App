// Ce que l'appareil garde du cahier de fin de seance (directeur, 25/12/2026 :
// « Il ne faudrait pas que ca marche seulement un jour sur 2 ») : les gestes de
// l'enseignant, les envois qui attendent le reseau, la derniere lecture.
//
// Tout parle d'eleves : tout vit dans le coffre du systeme, une cle par
// personne et par seance, et part a la deconnexion. Sur telephone, le systeme
// chiffre et garde la cle. Dans un navigateur, la cle est rangee a cote des
// donnees : cela protege d'un regard, pas de quelqu'un qui fouille l'appareil.
//
// Une cle par seance : deux onglets ouverts sur deux seances n'effacent pas le
// travail l'un de l'autre.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../observabilite/journal_dev.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../theme/app_delais.dart';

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
  /// Le contenu d'un rayon, par seance.
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon);

  /// Remplace ce que le rayon garde de [seanceId] ; `null` l'efface.
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? contenu,
  );
}

/// Oublie tout ce que le coffre garde de [profilId].
Future<void> viderCoffreCahiers(CoffreCahiers coffre, String profilId) async {
  for (final RayonCahier r in RayonCahier.values) {
    for (final String seance in (await coffre.lire(profilId, r)).keys) {
      await coffre.ecrire(profilId, r, seance, null);
    }
  }
}

/// Le coffre du systeme.
class CoffreCahiersSysteme implements CoffreCahiers {
  /// Cree le coffre.
  const CoffreCahiersSysteme([FlutterSecureStorage? coffre])
    : _coffre = coffre ?? const FlutterSecureStorage();

  final FlutterSecureStorage _coffre;

  static String _debut(String profilId, RayonCahier rayon) =>
      'cahier_${rayon.name}_${profilId}_';

  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) async {
    final String debut = _debut(profilId, rayon);
    return <String, String>{
      for (final MapEntry<String, String> e
          in (await _coffre.readAll()).entries)
        if (e.key.startsWith(debut)) e.key.substring(debut.length): e.value,
    };
  }

  @override
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? contenu,
  ) {
    final String cle = '${_debut(profilId, rayon)}$seanceId';
    return contenu == null
        ? _coffre.delete(key: cle)
        : _coffre.write(key: cle, value: contenu);
  }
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
  /// c'est ecrit, faux quand l'appareil refuse ou ne repond pas a temps.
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
