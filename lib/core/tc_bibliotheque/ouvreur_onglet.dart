import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ouvreur_onglet_memoire.dart'
    if (dart.library.js_interop) 'ouvreur_onglet_web.dart';

/// Ouvre un lien dans un nouvel onglet du navigateur : vrai quand il s'est
/// ouvert, faux quand le navigateur l'a bloque. Le lien n'est ni garde ni
/// journalise.
typedef OuvreurOnglet = bool Function(Uri lien);

/// L'ouvreur d'onglet de l'application, ou `null` quand rien n'ouvre un lien
/// (hors navigateur et hors application Android) : sans lui,
/// aucun bouton « Ouvrir » n'est rendu. Surcharge par les tests.
final Provider<OuvreurOnglet?> ouvreurOngletProvider = Provider<OuvreurOnglet?>(
  (Ref _) => ouvreurOngletNatif(),
);

/// Un onglet ouvert au toucher, avant que son lien soit connu : un navigateur
/// bloque l'onglet ouvert apres une attente, pas celui ouvert sous le doigt.
abstract interface class OngletEnAttente {
  /// Mene l'onglet a [lien] ; le lien n'est ni garde ni journalise.
  void mener(Uri lien);

  /// Ferme l'onglet : le lien n'est pas venu.
  void fermer();
}

/// Ouvre un [OngletEnAttente], ou rend `null` quand le navigateur le refuse ou
/// quand il n'y a pas de navigateur (l'application Android ouvre le lien une
/// fois connu). Surcharge par les tests.
final Provider<OngletEnAttente? Function()> ongletEnAttenteProvider =
    Provider<OngletEnAttente? Function()>((Ref _) => ouvrirOngletEnAttente);
