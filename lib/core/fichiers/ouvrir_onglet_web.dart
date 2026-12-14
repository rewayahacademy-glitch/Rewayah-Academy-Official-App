// Sur le web : `window.open` dans un nouvel onglet, sans lien de retour
// (`noopener`).
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ouvre [lien] dans un nouvel onglet ; `true` si elle est ouverte.
typedef OuvreurOnglet = Future<bool> Function(Uri lien);

/// Ouvre [lien] dans un nouvel onglet.
Future<bool> ouvrirDansUnOnglet(Uri lien) async {
  try {
    globalContext.callMethod<JSAny?>(
      'open'.toJS,
      lien.toString().toJS,
      '_blank'.toJS,
      'noopener'.toJS,
    );
    return true;
  } on Object {
    return false;
  }
}

/// Ouvre [lien] dans la fenetre courante (`location.assign`), sans onglet :
/// pour une adresse qu'un autre programme prend en charge (une application
/// Android par une adresse `intent:`), la page de l'application reste la.
Future<bool> ouvrirDansLaFenetre(Uri lien) async {
  try {
    globalContext
        .getProperty<JSObject>('location'.toJS)
        .callMethod<JSAny?>('assign'.toJS, lien.toString().toJS);
    return true;
  } on Object {
    return false;
  }
}

/// L'ouvreur dans la fenetre courante (surchargeable en test).
final Provider<OuvreurOnglet> ouvreurFenetreProvider = Provider<OuvreurOnglet>(
  (Ref _) => ouvrirDansLaFenetre,
);

/// L'ouvreur d'onglet employe par les ecrans (surchargeable en test).
final Provider<OuvreurOnglet> ouvreurOngletProvider = Provider<OuvreurOnglet>(
  (Ref _) => ouvrirDansUnOnglet,
);
