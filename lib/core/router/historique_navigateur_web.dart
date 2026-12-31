import 'dart:js_interop';

@JS('window.history')
external _Historique get _historique;

/// `window.history`, reduit aux seuls appels utiles.
extension type _Historique._(JSObject _) implements JSObject {
  external void back();
  external void forward();
  external JSAny? get state;
}

/// L'etat que Flutter pose sur chacune de ses entrees : `serialCount`, son
/// rang depuis la premiere entree de l'application dans cet onglet (0).
extension type _EtatEntree._(JSObject _) implements JSObject {
  external JSNumber? get serialCount;
}

/// H19-G (contrat de navigation §4 : « apres un lien direct, le retour mene
/// au parent logique, jamais dans le vide ») : vrai quand une entree de
/// l'application precede celle-ci dans l'onglet. La premiere entree (un lien
/// direct, une adresse tapee, une alerte qui ouvre l'application) a le rang
/// 0 : reculer quitterait l'application. Sans marque lisible : vrai, la
/// regle d'avant.
bool _entreePrecedenteDansLApplication() {
  final int? rang = rangDansLeNavigateur();
  return rang == null || rang > 0;
}

/// Le rang de l'entree courante ([_EtatEntree]), ou `null` sans marque lisible.
int? rangDansLeNavigateur() {
  try {
    final JSAny? etat = _historique.state;
    if (etat == null || !etat.isA<JSObject>()) return null;
    return (etat as _EtatEntree).serialCount?.toDartInt;
  } on Object {
    return null;
  }
}

/// Recule d'une entree dans l'historique du navigateur, comme son bouton de
/// retour : le routeur retire alors la page empilee. `false` si le navigateur
/// le refuse, ou si rien de l'application ne precede cette entree (H19-G) :
/// l'appelant retire la page lui-meme.
bool reculerDansLeNavigateur() {
  if (!_entreePrecedenteDansLApplication()) return false;
  try {
    _historique.back();
    return true;
  } on Object {
    return false;
  }
}

/// H19-G (S3-4) : avance d'une entree, la ou l'on etait avant un retour
/// refuse : l'historique garde sa profondeur et son etat. `false` si le
/// navigateur le refuse.
bool avancerDansLeNavigateur() {
  try {
    _historique.forward();
    return true;
  } on Object {
    return false;
  }
}

/// La sonde posee par `web/push_client.js` sur chaque `popstate`, avant
/// Flutter : `externe` (l'entree n'a pas la marque de Flutter) et `rang` (un
/// compteur, pour ne lire chaque arrivee qu'une fois).
@JS('rewayahNavigation')
external _Sonde? get _sonde;

extension type _Sonde._(JSObject _) implements JSObject {
  external JSBoolean? get externe;
  external JSNumber? get rang;
}

/// Le rang de la derniere arrivee deja lue.
int _rangLu = 0;

/// Vrai quand la derniere adresse arrivee du navigateur vient d'ailleurs, et
/// qu'elle n'a pas encore ete lue. Sans sonde (ancienne page en cache, script
/// bloque) : faux, l'application garde la regle d'avant (le retour).
bool adresseVenueDAilleurs(Uri cible) {
  try {
    final _Sonde? sonde = _sonde;
    if (sonde == null) return false;
    final int rang = sonde.rang?.toDartInt ?? 0;
    if (rang == _rangLu) return false;
    _rangLu = rang;
    return sonde.externe?.toDart ?? false;
  } on Object {
    return false;
  }
}
