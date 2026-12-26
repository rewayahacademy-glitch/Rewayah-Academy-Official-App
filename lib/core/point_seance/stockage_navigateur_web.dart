import 'dart:js_interop';

import 'coffre_cahiers.dart' show StockageNavigateur;

@JS('localStorage')
external _Stockage get _stockage;

/// `window.localStorage`, partage par les onglets.
extension type _Stockage._(JSObject _) implements JSObject {
  external int get length;
  external String? key(int rang);
  external String? getItem(String clef);
  external void setItem(String clef, String valeur);
  external void removeItem(String clef);
}

class _Navigateur implements StockageNavigateur {
  const _Navigateur();

  @override
  List<String> get cles => <String>[
    for (int i = 0; i < _stockage.length; i++) ?_stockage.key(i),
  ];

  @override
  String? lire(String cle) => _stockage.getItem(cle);

  @override
  void ecrire(String cle, String valeur) => _stockage.setItem(cle, valeur);

  @override
  void effacer(String cle) => _stockage.removeItem(cle);
}

/// Le stockage de ce navigateur ; refuse, chaque appel leve et se dit.
StockageNavigateur? stockageDuNavigateur() => const _Navigateur();
