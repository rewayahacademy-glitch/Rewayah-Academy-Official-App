import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';

/// Un faux des compteurs.
class FauxCompteurs implements PortCompteurs {
  /// Cree le faux.
  FauxCompteurs([this.compteurs = const CompteursGestion()]);

  /// Les compteurs servis.
  CompteursGestion compteurs;

  /// Une erreur a lever a la lecture.
  Exception? erreurLecture;

  @override
  Future<CompteursGestion> lire() async {
    if (erreurLecture != null) throw erreurLecture!;
    return compteurs;
  }
}
