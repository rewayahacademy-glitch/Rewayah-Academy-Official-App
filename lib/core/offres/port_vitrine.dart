/// VT-F : le port de la vitrine des classes pour la famille.
///
/// Une seule lecture (`vitrine_pour_eleve`) et une seule ecriture
/// (`choisir_carte_vitrine`). Le client ne trie rien et ne filtre rien : il
/// montre les cartes dans l'ordre du serveur.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import 'vitrine.dart';

/// La vitrine de la famille.
abstract interface class PortVitrine {
  /// Les cartes d'un eleve, rangees par le serveur. [voeu] est un voeu simule :
  /// rien n'est ecrit.
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  });

  /// Choisit une carte (ou, avec [carte] `personnalise`, demande un creneau
  /// personnalise : [voeu] porte alors les jours et l'heure). [cle] rend
  /// l'envoi idempotent. Ecrit une demande, jamais un placement.
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
    VoeuVitrine? voeu,
  });
}

/// Le jeton qui designe la demande de creneau personnalise.
const String carteCreneauPersonnalise = 'personnalise';

/// Le port employe par l'application. Sans port, l'ecran dit que le choix
/// n'est pas encore ouvert ; la production et la demonstration le surchargent.
final Provider<PortVitrine?> portVitrineProvider = Provider<PortVitrine?>(
  (Ref _) => null,
);

/// La cle d'une lecture : l'eleve, le fuseau, le voeu simule.
@immutable
class CleVitrine {
  /// Cree une cle.
  const CleVitrine({required this.eleveId, this.fuseau, this.voeu});

  /// L'eleve.
  final String eleveId;

  /// Le fuseau d'affichage confirme.
  final String? fuseau;

  /// Le voeu simule.
  final VoeuVitrine? voeu;

  String get _voeuTexte => voeu == null
      ? ''
      : '${voeu!.fuseau}|${voeu!.creneaux.map((CreneauVoeu c) => '${c.jour}:${c.heure}').join(',')}';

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
