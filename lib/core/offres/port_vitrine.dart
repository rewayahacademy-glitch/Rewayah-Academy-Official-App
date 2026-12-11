/// VT-F : le port de la vitrine des classes pour la famille.
///
/// Une lecture (`vitrine_pour_eleve`), le choix (`choisir_carte_vitrine`) et,
/// VT-STOCK-E, le genre manquant demande sur place
/// (`renseigner_genre_eleve`). Le client ne trie rien et ne filtre rien : il
/// montre les cartes dans l'ordre du serveur.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import 'vitrine.dart';

/// La vitrine de la famille.
abstract interface class PortVitrine {
  /// Les cartes d'un eleve, rangees par le serveur. [voeu] porte les trois
  /// jours et l'heure du parcours : rien n'est ecrit.
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  });

  /// Choisit une carte par son jeton. [cle] rend l'envoi idempotent. Ecrit
  /// une demande, jamais un placement.
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
  });

  /// Pose le genre d'un eleve quand le serveur ne le connait pas
  /// (`GENRE_INCONNU`) : `female` ou `male`. Le serveur refuse s'il est deja
  /// connu ou si la personne n'est pas son tuteur ([GenreNonConfirme]).
  Future<void> renseignerGenre({
    required String eleveId,
    required String genre,
    required String cle,
  });
}

/// Le genre n'a pas ete confirme par le serveur (refus ou reponse illisible).
class GenreNonConfirme implements Exception {
  /// Cree l'erreur.
  const GenreNonConfirme([this.code]);

  /// Le code rendu par le serveur, s'il en rend un.
  final String? code;
}

/// Le port employe par l'application. Sans port, l'ecran dit que le choix
/// n'est pas encore ouvert ; la production et la demonstration le surchargent.
final Provider<PortVitrine?> portVitrineProvider = Provider<PortVitrine?>(
  (Ref _) => null,
);

/// La cle d'une lecture : l'eleve, le fuseau, le voeu de la recherche.
@immutable
class CleVitrine {
  /// Cree une cle.
  const CleVitrine({required this.eleveId, this.fuseau, this.voeu});

  /// L'eleve.
  final String eleveId;

  /// Le fuseau d'affichage confirme.
  final String? fuseau;

  /// Le voeu de la recherche.
  final VoeuVitrine? voeu;

  String get _voeuTexte => voeu == null
      ? ''
      : '${voeu!.fuseau}|${voeu!.creneaux.map((CreneauVoeu c) => '${c.jour}:${c.heure}:${c.minute}').join(',')}';

  @override
  bool operator ==(Object other) =>
      other is CleVitrine &&
      other.eleveId == eleveId &&
      other.fuseau == fuseau &&
      other._voeuTexte == _voeuTexte;

  @override
  int get hashCode => Object.hash(eleveId, fuseau, _voeuTexte);
}

/// Pas de port : la vitrine n'est pas branchee sur ce serveur.
class VitrineIndisponible implements Exception {
  /// Cree l'erreur.
  const VitrineIndisponible();
}

/// La premiere page de la vitrine d'un eleve.
final FutureProviderFamily<PageVitrine, CleVitrine> vitrineProvider =
    FutureProvider.family<PageVitrine, CleVitrine>((Ref ref, CleVitrine cle) {
      final PortVitrine? port = ref.watch(portVitrineProvider);
      if (port == null) throw const VitrineIndisponible();
      return port.lire(
        eleveId: cle.eleveId,
        fuseau: cle.fuseau,
        voeu: cle.voeu,
      );
    });

/// La cle d'une page suivante : la lecture et son curseur.
@immutable
class CleSuiteVitrine {
  /// Cree une cle.
  const CleSuiteVitrine({required this.lecture, required this.curseur});

  /// La lecture dont c'est la suite.
  final CleVitrine lecture;

  /// Le curseur rendu par le serveur.
  final String curseur;

  @override
  bool operator ==(Object other) =>
      other is CleSuiteVitrine &&
      other.lecture == lecture &&
      other.curseur == curseur;

  @override
  int get hashCode => Object.hash(lecture, curseur);
}

/// Une page suivante de la vitrine (« Voir d'autres places »).
final FutureProviderFamily<PageVitrine, CleSuiteVitrine> vitrineSuiteProvider =
    FutureProvider.family<PageVitrine, CleSuiteVitrine>((
      Ref ref,
      CleSuiteVitrine cle,
    ) {
      final PortVitrine? port = ref.watch(portVitrineProvider);
      if (port == null) throw const VitrineIndisponible();
      return port.lire(
        eleveId: cle.lecture.eleveId,
        fuseau: cle.lecture.fuseau,
        voeu: cle.lecture.voeu,
        curseur: cle.curseur,
      );
    });
