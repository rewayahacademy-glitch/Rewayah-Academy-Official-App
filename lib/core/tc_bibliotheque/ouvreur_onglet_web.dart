import 'dart:js_interop';

import 'ouvreur_onglet.dart' show OngletEnAttente;

/// La fenetre rendue par `window.open`, reduite a ce qui sert : couper le
/// lien avec la page d'origine (`opener`), comme `rel="noopener"`.
extension type _Fenetre._(JSObject _) implements JSObject {
  external set opener(JSAny? valeur);
  external _Adresse get location;
  external void close();
}

/// L'adresse d'une fenetre, reduite au remplacement (aucune page vide dans
/// l'historique du nouvel onglet).
extension type _Adresse._(JSObject _) implements JSObject {
  external void replace(String adresse);
}

@JS('open')
external _Fenetre? _ouvrir(String adresse, String cible);

/// Ouvre [lien] dans un nouvel onglet ; faux quand le navigateur bloque
/// l'ouverture (fenetre intruse). Le lien n'est ni garde ni journalise.
bool _ouvrirDansUnOnglet(Uri lien) {
  final _Fenetre? fenetre = _ouvrir(lien.toString(), '_blank');
  if (fenetre == null) return false;
  fenetre.opener = null;
  return true;
}

/// Dans un navigateur : l'ouvreur d'onglet.
bool Function(Uri)? ouvreurOngletNatif() => _ouvrirDansUnOnglet;

class _OngletVide implements OngletEnAttente {
  _OngletVide(this._fenetre);

  final _Fenetre _fenetre;

  @override
  void mener(Uri lien) => _fenetre.location.replace(lien.toString());

  @override
  void fermer() => _fenetre.close();
}

/// Ouvre un onglet vide sous le doigt ; `null` quand le navigateur le bloque.
OngletEnAttente? ouvrirOngletEnAttente() {
  final _Fenetre? fenetre = _ouvrir('about:blank', '_blank');
  if (fenetre == null) return null;
  fenetre.opener = null;
  return _OngletVide(fenetre);
}
