import 'dart:js_interop';

@JS('location')
external _Adresse get _adresse;

/// `window.location`, reduit au seul appel utile.
extension type _Adresse._(JSObject _) implements JSObject {
  external void reload();
}

/// Recharge la page a la meme adresse : le jeton reste dans l'URL, et
/// `main()` relance l'ouverture de la session d'agent.
void rechargerAdresse() => _adresse.reload();

@JS('rewayahRechargerSansLien')
external JSFunction? get _sansLien;

/// Recharge la page comme « Recharger » de l'ouverture HTML
/// (`web/index.html`, `rechargerSansLien`) : un lien de connexion deja
/// consomme est retire de l'adresse avant le rechargement. Sans la page
/// d'ouverture (tests, page servie autrement) : un simple rechargement.
void rechargerSansLienConnexion() {
  final JSFunction? f = _sansLien;
  if (f == null) {
    _adresse.reload();
  } else {
    f.callAsFunction();
  }
}
