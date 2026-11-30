import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';

/// Un faux port des capacites : toutes, aucune, ou une liste.
class FauxCapacites implements PortCapacitesDirection {
  /// Toutes les capacites (super administrateur).
  FauxCapacites.toutes()
    : _valeur = const CapacitesDirection(superAdministrateur: true);

  /// Aucune capacite.
  FauxCapacites.aucune() : _valeur = CapacitesDirection.aucune;

  /// Seulement [capacites].
  FauxCapacites.liste(Iterable<CapaciteDirection> capacites)
    : _valeur = CapacitesDirection(
        codes: <String>{for (final CapaciteDirection c in capacites) c.code},
      );

  /// Une valeur donnee telle quelle (EQUIPE-UNE-ENTREE : une mission sur les
  /// candidatures, avec ou sans capacite).
  FauxCapacites.valeur(CapacitesDirection valeur) : _valeur = valeur;

  final CapacitesDirection _valeur;

  /// Si non nul, un chargement qui dure jusqu'a ce que le `Completer` finisse.
  Future<void>? retenue;

  /// Si non nulle, la lecture echoue avec elle.
  Object? erreurLecture;

  /// Le nombre de lectures faites.
  int lectures = 0;

  @override
  Future<CapacitesDirection> lire() async {
    lectures++;
    await retenue;
    final Object? e = erreurLecture;
    if (e is Exception) {
      throw e;
    }
    if (e is Error) {
      throw e;
    }
    return _valeur;
  }
}
