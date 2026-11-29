import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';

/// Un faux des capacites : toutes, aucune, ou une liste.
class FauxCapacites implements PortCapacitesDirection {
  /// Toutes les capacites (super administrateur).
  FauxCapacites.toutes() : _capacites = const CapacitesDirection.toutes();

  /// Aucune capacite.
  FauxCapacites.aucune() : _capacites = const CapacitesDirection.aucune();

  /// Seulement ces capacites (un collaborateur).
  FauxCapacites.liste(Iterable<CapaciteDirection> liste)
    : _capacites = CapacitesDirection(
        codes: <String>{for (final CapaciteDirection c in liste) c.code},
      );

  final CapacitesDirection _capacites;

  /// Une erreur a rendre a la lecture.
  Exception? erreurLecture;

  @override
  Future<CapacitesDirection> lire() async {
    if (erreurLecture != null) throw erreurLecture!;
    return _capacites;
  }
}
