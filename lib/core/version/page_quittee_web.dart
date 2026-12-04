import 'dart:js_interop';

@JS('window.addEventListener')
external void _ecouter(String type, JSFunction rappel);

@JS('window.removeEventListener')
external void _oublier(String type, JSFunction rappel);

/// Appelle [rappel] quand la page part (`pagehide` : rechargement accepte,
/// onglet ferme). Rend de quoi oublier l'ecoute.
void Function() ecouterPageQuittee(void Function() rappel) {
  final JSFunction f = ((JSAny? _) => rappel()).toJS;
  _ecouter('pagehide', f);
  return () => _oublier('pagehide', f);
}
