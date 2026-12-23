// Hors du web : dans l'application installee sur Android, le telephone ouvre
// l'adresse (navigateur, WhatsApp, lecteur de PDF). S'il ne peut pas, ou
// ailleurs, elle est copiee et le retour dit qu'elle n'est pas ouverte.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../telephone/telephone_android.dart';

/// Ouvre [lien] dans un nouvel onglet ; `true` si elle est ouverte.
typedef OuvreurOnglet = Future<bool> Function(Uri lien);

/// Ouvre [lien] par le telephone ; a defaut, le copie et rend `false`.
Future<bool> ouvrirDansUnOnglet(Uri lien) async {
  if (await TelephoneAndroid.ouvrir(lien)) return true;
  await Clipboard.setData(ClipboardData(text: lien.toString()));
  return false;
}

/// Hors du web, comme [ouvrirDansUnOnglet].
Future<bool> ouvrirDansLaFenetre(Uri lien) => ouvrirDansUnOnglet(lien);

/// L'ouvreur dans la fenetre courante (surchargeable en test).
final Provider<OuvreurOnglet> ouvreurFenetreProvider = Provider<OuvreurOnglet>(
  (Ref _) => ouvrirDansLaFenetre,
);

/// L'ouvreur d'onglet employe par les ecrans (surchargeable en test).
final Provider<OuvreurOnglet> ouvreurOngletProvider = Provider<OuvreurOnglet>(
  (Ref _) => ouvrirDansUnOnglet,
);
