/// Joue un petit son servi par l'application (`web/supports/voix/`), un seul a la
/// fois : la voix de Bilal et de Khadija, le nom d'une lettre. Rien n'est
/// telecharge avant de servir.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../magasin/version_magasin.dart';
import 'lecteur_du_jeu_appareil.dart'
    if (dart.library.js_interop) 'lecteur_du_jeu_web.dart';

/// Un lecteur de petits sons.
abstract interface class LecteurDuJeu {
  /// A appeler dans un toucher : un iPhone et un iPad n'ouvrent le son qu'apres
  /// un geste.
  void reveiller();

  /// Joue [son] jusqu'au bout ; ce qui se disait se tait d'abord. Faux : il ne
  /// s'est pas entendu (pas de reseau, son ferme), ou il a ete coupe.
  Future<bool> jouer(Uri son);

  /// Se tait.
  void taire();

  /// Rend ce qu'il tient.
  void fermer();
}

/// Le lecteur de l'appareil ; un essai en met un faux.
final Provider<LecteurDuJeu Function()> lecteurDuJeuProvider =
    Provider<LecteurDuJeu Function()>((Ref _) => lecteurDeLAppareil);

/// L'adresse d'un son des jeux : le site ou l'on est ; hors du web, l'adresse
/// servie de l'application.
Uri adresseDuSon(String fichier) =>
    Uri.parse(kIsWeb ? Uri.base.origin : VersionMagasin.origine)
        .replace(path: '/supports/voix/$fichier');
