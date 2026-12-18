import 'dart:js_interop';

@JS('window.history')
external _Historique get _historique;

/// `window.history`, reduit au seul appel utile.
extension type _Historique._(JSObject _) implements JSObject {
  external void back();
}

/// Recule d'une entree dans l'historique du navigateur, comme son bouton de
/// retour : le routeur retire alors la page empilee. `false` si le navigateur
/// le refuse : l'appelant retire la page lui-meme.
bool reculerDansLeNavigateur() {
  try {
    _historique.back();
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
