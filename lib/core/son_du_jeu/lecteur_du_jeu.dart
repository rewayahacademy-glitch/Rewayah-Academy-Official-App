/// Joue un petit son servi par l'application (`web/supports/voix/`), un seul a la
/// fois : la voix de Bilal et de Khadija, le nom d'une lettre. Rien n'est
/// telecharge avant de servir.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../magasin/version_magasin.dart';
import 'lecteur_du_jeu_appareil.dart'
    if (dart.library.js_interop) 'lecteur_du_jeu_web.dart';

/// Comment un son s'est termine.
enum FinDuSon {
  /// On l'a entendu jusqu'au bout.
  entendu,

  /// Une autre voix, ou un geste, l'a fait taire : il n'a rien d'absent.
  coupe,

  /// Il ne s'entend pas : pas de reseau, ou le son de l'appareil est ferme.
  absent,
}

/// Un lecteur de petits sons.
abstract interface class LecteurDuJeu {
  /// A appeler dans un toucher : un iPhone et un iPad n'ouvrent le son qu'apres
  /// un geste.
  void reveiller();

  /// Joue [son] jusqu'au bout ; ce qui se disait se tait d'abord. Se termine
  /// toujours, meme si l'appareil ferme le son en plein milieu.
  Future<FinDuSon> jouer(Uri son);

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
