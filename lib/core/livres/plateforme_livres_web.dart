import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import '../observabilite/journal_dev.dart';
import 'ressource_livre.dart';

/// Dans le navigateur, les fichiers de l'application arrivent par le reseau :
/// le moteur les garde dans Cache Storage.
const bool fichiersAppSurLAppareil = false;

/// Le depot du navigateur, ou la memoire si Cache Storage est refuse
/// (contexte non securise, navigation privee de certains navigateurs).
DepotLivres depotLivresDeLaPlateforme() =>
    _caches == null ? DepotLivresMemoire() : _DepotCacheStorage();

/// Vrai quand le navigateur demande d'economiser les donnees
/// (`navigator.connection.saveData`), ou sur un reseau 2G. Faux quand le
/// navigateur ne le dit pas (Safari, Firefox).
bool economieDeDonnees() {
  try {
    final _Connexion? c = _connexion;
    if (c == null) return false;
    if (c.saveData ?? false) return true;
    final String? type = c.effectiveType;
    return type == 'slow-2g' || type == '2g';
  } on Object {
    return false;
  }
}

/// L'adresse d'un fichier statique du deploiement (`livres/...`), resolue
/// contre la base du document (`<base href>` de `index.html`) et non contre
/// l'adresse de l'ecran ouvert : depuis `/eleve/coran`, `livres/x.json` vise
/// bien `/livres/x.json`.
Uri? adresseFichierWeb(String chemin) {
  final String? base = _baseDocument;
  return (base == null ? Uri.base : Uri.parse(base)).resolve(chemin);
}

/// Le sha256 par `crypto.subtle` (natif, hors du fil de l'ecran), ou `null`
/// quand le navigateur ne l'offre pas.
Future<String>? empreinteNative(Uint8List octets) {
  final _Subtil? subtil = _subtil;
  if (subtil == null) return null;
  return subtil.digest('SHA-256', octets.toJS).toDart.then((JSArrayBuffer b) {
    final StringBuffer hex = StringBuffer();
    for (final int o in b.toDart.asUint8List()) {
      hex.write(o.toRadixString(16).padLeft(2, '0'));
    }
    return hex.toString();
  });
}

@JS('caches')
external _CacheStorage? get _caches;

@JS('localStorage')
external _Stockage? get _stockage;

@JS('navigator.connection')
external _Connexion? get _connexion;

@JS('crypto.subtle')
external _Subtil? get _subtil;

@JS('document.baseURI')
external String? get _baseDocument;

extension type _CacheStorage._(JSObject _) implements JSObject {
  external JSPromise<_Cache> open(String nom);
}

extension type _Cache._(JSObject _) implements JSObject {
  external JSPromise<_Reponse?> match(String requete);
  external JSPromise<JSAny?> put(String requete, _Reponse reponse);
  external JSPromise<JSAny?> delete(String requete);
  external JSPromise<JSArray<_Requete>> keys();
}

extension type _Requete._(JSObject _) implements JSObject {
  external String get url;
}

@JS('Response')
extension type _Reponse._(JSObject _) implements JSObject {
  external factory _Reponse(JSUint8Array corps);
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

extension type _Stockage._(JSObject _) implements JSObject {
  external String? getItem(String clef);
  external void setItem(String clef, String valeur);
}

extension type _Connexion._(JSObject _) implements JSObject {
  external bool? get saveData;
  external String? get effectiveType;
}

extension type _Subtil._(JSObject _) implements JSObject {
  external JSPromise<JSArrayBuffer> digest(String algo, JSUint8Array donnees);
}

/// Les octets dans Cache Storage (`rewayah-livres-v1`), l'inventaire (taille,
/// dernier usage) dans `localStorage` : relire l'usage ne recopie pas le
/// fichier. Les deux se reconcilient a la premiere lecture de l'inventaire :
/// un fichier sans ligne est retire, une ligne sans fichier aussi.
class _DepotCacheStorage implements DepotLivres {
  static const String _nom = 'rewayah-livres-v1';
  static const String _cleIndex = 'rewayah.livres.index';

  late final Future<_Cache> _cache = _caches!.open(_nom).toDart;
  Future<void>? _reconcilie;

  static String _requete(String cle) => 'livres/${Uri.encodeComponent(cle)}';

  Map<String, EntreeDepot> _lireIndex() {
    try {
      final String? brut = _stockage?.getItem(_cleIndex);
      if (brut == null) return <String, EntreeDepot>{};
      final Object? json = jsonDecode(brut);
      if (json is! Map<String, Object?>) return <String, EntreeDepot>{};
      return <String, EntreeDepot>{
        for (final MapEntry<String, Object?> e in json.entries)
          if (e.value case <String, Object?>{
            'i': final String id,
            't': final int taille,
            'u': final int usage,
            'g': final bool garder,
          })
            e.key: EntreeDepot(
              cle: e.key,
              id: id,
              taille: taille,
              dernierUsage: DateTime.fromMillisecondsSinceEpoch(usage),
              garder: garder,
            ),
      };
    } on Object {
      return <String, EntreeDepot>{};
    }
  }

  void _ecrireIndex(Map<String, EntreeDepot> index) {
    try {
      _stockage?.setItem(
        _cleIndex,
        jsonEncode(<String, Object?>{
          for (final EntreeDepot e in index.values)
            e.cle: <String, Object?>{
              'i': e.id,
              't': e.taille,
              'u': e.dernierUsage.millisecondsSinceEpoch,
              'g': e.garder,
            },
        }),
      );
    } on Object catch (erreur) {
      journalDev('Inventaire des livres non ecrit : $erreur');
    }
  }

  @override
  Future<Uint8List?> lire(String cle) async {
    final _Reponse? reponse = await (await _cache).match(_requete(cle)).toDart;
    if (reponse == null) return null;
    return (await reponse.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  Future<void> ecrire(EntreeDepot entree, Uint8List octets) async {
    await (await _cache)
        .put(_requete(entree.cle), _Reponse(octets.toJS))
        .toDart;
    _ecrireIndex(_lireIndex()..[entree.cle] = entree);
  }

  @override
  Future<void> marquerUsage(String cle, DateTime quand) async {
    final Map<String, EntreeDepot> index = _lireIndex();
    final EntreeDepot? e = index[cle];
    if (e == null) return;
    index[cle] = EntreeDepot(
      cle: cle,
      id: e.id,
      taille: e.taille,
      dernierUsage: quand,
      garder: e.garder,
    );
    _ecrireIndex(index);
  }

  @override
  Future<void> retirer(String cle) async {
    await (await _cache).delete(_requete(cle)).toDart;
    _ecrireIndex(_lireIndex()..remove(cle));
  }

  @override
  Future<List<EntreeDepot>> inventaire() async {
    await (_reconcilie ??= _reconcilier());
    return _lireIndex().values.toList();
  }

  Future<void> _reconcilier() async {
    final _Cache cache = await _cache;
    final Map<String, EntreeDepot> index = _lireIndex();
    final Set<String> presentes = <String>{};
    for (final _Requete r in (await cache.keys().toDart).toDart) {
      final String cle = Uri.decodeComponent(
        Uri.parse(r.url).pathSegments.last,
      );
      if (index.containsKey(cle)) {
        presentes.add(cle);
      } else {
        await cache.delete(r.url).toDart;
      }
    }
    index.removeWhere((String cle, EntreeDepot _) => !presentes.contains(cle));
    _ecrireIndex(index);
  }
}

/// CHARGEMENT-CODE-1 : dans le navigateur.
const bool estNavigateur = true;

/// CHARGEMENT-CODE-1 : le navigateur ne donne aucune erreur de socket ; une
/// `ClientException` ne prouve pas une coupure (voir `motifEchecDe`).
bool estCoupure(Object? erreur) => false;
