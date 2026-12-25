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

  /// Efface ce que le rayon garde de [seanceId] quand c'est bien [celui] qu'on
  /// voulait effacer, lu et efface d'un seul geste. Rend faux quand c'est autre
  /// chose, qui reste.
  Future<bool> effacerSi(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    bool Function(String contenu) celui,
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

/// Dans un navigateur : une entree par personne, rayon et seance, precedee du
/// jour ou elle est ecrite.
class CoffreCahiersNavigateur implements CoffreCahiers {
  /// Cree le coffre.
  const CoffreCahiersNavigateur(
    this._stockage, {
    this.maintenant = DateTime.now,
  });

  final StockageNavigateur _stockage;

  /// L'horloge.
  final DateTime Function() maintenant;

  static const String _racine = 'rewayah_cahier/';

  static String _debut(String profilId, RayonCahier rayon) =>
      '$_racine$profilId/${rayon.name}/';

  int get _aujourdhui =>
      maintenant().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

  /// Le jour et le contenu d'une entree ; `null` quand elle est abimee.
  static (int, String)? _lue(String? brut) {
    final int fin = brut?.indexOf('|') ?? -1;
    final int? jour = fin < 0 ? null : int.tryParse(brut!.substring(0, fin));
    return jour == null ? null : (jour, brut!.substring(fin + 1));
  }

  /// Une session expiree que personne ne rouvre ne laisse rien pour toujours :
  /// au-dela de [AppDelais.gardeNavigateurMax], tout s'efface, quel que soit le
  /// compte. Les gestes et les envois de [connecte] restent : l'heure de
  /// l'appareil peut etre fausse, et il est la pour les envoyer.
  void oublierLesVieux({String? connecte}) {
    final List<String> siens = <String>[
      if (connecte != null)
        for (final RayonCahier r in <RayonCahier>[
          RayonCahier.brouillons,
          RayonCahier.envois,
        ])
          _debut(connecte, r),
    ];
    for (final String cle in _stockage.cles) {
      if (!cle.startsWith(_racine) || siens.any(cle.startsWith)) continue;
      final int? jour = _lue(_stockage.lire(cle))?.$1;
      if (jour == null ||
          _aujourdhui - jour > AppDelais.gardeNavigateurMax.inDays) {
        _stockage.effacer(cle);
      }
    }
  }

  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) async {
    final String debut = _debut(profilId, rayon);
    return <String, String>{
      for (final String cle in _stockage.cles)
        if (cle.startsWith(debut))
          cle.substring(debut.length): ?_lue(_stockage.lire(cle))?.$2,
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
    final String entree = '$_aujourdhui|$contenu';
    _stockage.ecrire(cle, entree);
    if (_stockage.lire(cle) != entree) throw const CoffreIllisible();
  }

  // Rien n'attend entre la lecture et l'effacement : un autre onglet non plus
  // ne s'y glisse pas.
  @override
  Future<bool> effacerSi(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    bool Function(String contenu) celui,
  ) async {
    final String cle = '${_debut(profilId, rayon)}$seanceId';
    final String? garde = _lue(_stockage.lire(cle))?.$2;
    if (garde != null && !celui(garde)) return false;
    _stockage.effacer(cle);
    return true;
  }

  @override
  Future<void> vider(String profilId) async {
    for (final String cle in _stockage.cles) {
      if (cle.startsWith('$_racine$profilId/')) _stockage.effacer(cle);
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

  /// Leve quand le telephone ne repond pas ou refuse : une panne d'un instant
  /// n'est jamais prise pour un coffre vide. (Une entree que le systeme ne sait
  /// plus dechiffrer, il l'efface lui-meme.)
  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) async {
    final String? brut = await _coffre.read(key: _cle(profilId, rayon));
    try {
      final Object? lu = jsonDecode(brut ?? '{}');
      return <String, String>{
        if (lu is Map)
          for (final MapEntry<Object?, Object?> e in lu.entries)
            if (e.value case final String texte) '${e.key}': texte,
      };
    } on FormatException {
      // Lue, mais abimee : la prochaine ecriture la remplace.
      journalDev('coffre des cahiers abime');
      return <String, String>{};
    }
  }

  /// Un geste sur le rayon, apres ceux deja demandes : le rayon se lit, change
  /// et s'ecrit d'un seul tenant.
  Future<T> _aSonTour<T>(String cle, Future<T> Function() geste) {
    final Future<T> suite = (_suites[cle] ?? Future<void>.value()).then(
      (_) => geste(),
    );
    // Un echec se dit a qui le demandait, et n'arrete pas le geste d'apres.
    _suites[cle] = suite.then((_) {}, onError: (Object _) {});
    return suite;
  }

  Future<void> _remplacer(String cle, Map<String, String> tout) => tout.isEmpty
      ? _coffre.delete(key: cle)
      : _coffre.write(key: cle, value: jsonEncode(tout));

  @override
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? contenu,
  ) {
    final String cle = _cle(profilId, rayon);
    return _aSonTour(cle, () async {
      final Map<String, String> tout = await lire(profilId, rayon);
      if (contenu == null) {
        if (tout.remove(seanceId) != null) await _remplacer(cle, tout);
        return;
      }
      tout[seanceId] = contenu;
      await _remplacer(cle, tout);
      if ((await lire(profilId, rayon))[seanceId] != contenu) {
        throw const CoffreIllisible();
      }
    });
  }

  @override
  Future<bool> effacerSi(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    bool Function(String contenu) celui,
  ) {
    final String cle = _cle(profilId, rayon);
    return _aSonTour(cle, () async {
      final Map<String, String> tout = await lire(profilId, rayon);
      final String? garde = tout[seanceId];
      if (garde == null) return true;
      if (!celui(garde)) return false;
      await _remplacer(cle, tout..remove(seanceId));
      return true;
    });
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
  Future<bool> effacerSi(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    bool Function(String contenu) celui,
  ) async {
    final String cle = '$profilId/${rayon.name}/$seanceId';
    final String? garde = contenu[cle];
    if (garde != null && !celui(garde)) return false;
    contenu.remove(cle);
    return true;
  }

  @override
  Future<void> vider(String profilId) async =>
      contenu.removeWhere((String k, _) => k.startsWith('$profilId/'));
}

/// Le coffre de l'application, pose par `main.dart`.
final Provider<CoffreCahiers> coffreCahiersProvider = Provider<CoffreCahiers>(
  (Ref _) => CoffreCahiersMemoire(),
);

/// Le menage du navigateur, une fois qu'on sait qui est la (ou que personne ne
/// l'est) : voir [CoffreCahiersNavigateur.oublierLesVieux].
final Provider<void> menageCahiersProvider = Provider<void>((Ref ref) {
  final CoffreCahiers coffre = ref.watch(coffreCahiersProvider);
  if (coffre is! CoffreCahiersNavigateur) return;
  final (PorteAcces porte, String? personne) = ref.watch(
    sessionProvider.select((SessionState s) => (s.porte, s.profileId)),
  );
  if (personne == null && porte != PorteAcces.deconnecte) return;
  try {
    coffre.oublierLesVieux(connecte: personne);
  } on Object catch (erreur) {
    journalDev('stockage du navigateur refuse : ${erreur.runtimeType}');
  }
});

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
        if (_decode(e.value) case final Object contenu) lu[e.key] = contenu;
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
  /// Rend faux dans ce seul cas. L'effacement prend son tour parmi les
  /// ecritures de la seance ; quand une ecriture attend, il n'efface rien : c'est
  /// elle qui remplace.
  Future<bool> effacerSi(String seanceId, bool Function(Object? garde) celui) {
    final Completer<bool> fini = Completer<bool>();
    _suites[seanceId] = (_suites[seanceId] ?? Future<bool>.value(true)).then((
      bool avant,
    ) async {
      try {
        fini.complete(
          _clos ||
              _aEcrire.containsKey(seanceId) ||
              await _coffre.effacerSi(
                _profilId,
                _rayon,
                seanceId,
                (String brut) => celui(_decode(brut)),
              ),
        );
      } on Object catch (erreur) {
        // Un effacement rate ne perd rien : un envoi rejoue se reconnait.
        journalDev('coffre des cahiers non efface : ${erreur.runtimeType}');
        fini.complete(true);
      }
      return avant;
    });
    return fini.future;
  }

  static Object? _decode(String brut) {
    try {
      return jsonDecode(brut);
    } on FormatException {
      journalDev('coffre des cahiers : une entree abimee');
      return null;
    }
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
