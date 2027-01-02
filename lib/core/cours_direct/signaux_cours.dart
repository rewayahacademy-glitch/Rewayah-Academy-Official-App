/// « Ce cours a change » : le signal que le serveur envoie, sans aucune
/// personne. L'ecran relit alors ce seul cours.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ce que dit le canal des signaux.
sealed class SignalCours {
  /// Cree le signal.
  const SignalCours();
}

/// Un cours a change.
class CoursAChange extends SignalCours {
  /// Cree le signal.
  const CoursAChange(this.seanceId);

  /// Sa seance.
  final String seanceId;
}

/// Le canal est (re)joint : ce qui a change entre-temps n'a pas ete dit.
class SignauxVivants extends SignalCours {
  /// Cree le signal.
  const SignauxVivants();
}

/// Le canal est coupe.
class SignauxCoupes extends SignalCours {
  /// Cree le signal.
  const SignauxCoupes();
}

/// Par ou arrivent les signaux.
abstract interface class PortSignauxCours {
  /// Un abonnement, rendu avec l'ecoute.
  Stream<SignalCours> ecouter();
}

/// Le port ; `null` : aucun signal, l'ecran relit plus souvent.
final Provider<PortSignauxCours?> portSignauxCoursProvider =
    Provider<PortSignauxCours?>((Ref _) => null);

/// Vrai : les changements arrivent tout de suite. Faux : l'ecran le dit.
class TempsReelCours extends Notifier<bool> {
  @override
  bool build() => true;

  /// Note l'etat du canal.
  void dire({required bool vivant}) {
    if (state != vivant) state = vivant;
  }
}

/// L'etat du canal des signaux.
final NotifierProvider<TempsReelCours, bool> tempsReelCoursProvider =
    NotifierProvider<TempsReelCours, bool>(TempsReelCours.new);
