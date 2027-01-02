import 'package:rewayah_academy/core/gestion_eleves/absences_eleve.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Un port d'absences pour les tests et les captures.
class FauxAbsencesEleve implements PortAbsencesEleve {
  /// Cree le port ; [refus] : le code que rend le prochain geste.
  FauxAbsencesEleve(this.lues, {this.refus});

  /// Ce que rend la lecture.
  AbsencesLues lues;

  /// Le refus a rendre.
  String? refus;

  /// Un cours passe qui reste sans cours apres le geste.
  DateTime? resteSansCours;

  /// Les gestes envoyes, en clair.
  final List<String> gestes = <String>[];

  /// Les cles envoyees.
  final List<String> cles = <String>[];

  Future<ReponseGeste> _geste(String g, String cle) async {
    gestes.add(g);
    cles.add(cle);
    final String? r = refus;
    if (r != null) throw GesteRefuse(r, const <String, Object?>{'jours': 30});
    return lireReponse(<String, dynamic>{
      'ok': true,
      'code': 'fait',
      'params': <String, dynamic>{},
      'donnees': <String, dynamic>{
        'sansCours': <Object>[
          if (resteSansCours case final DateTime d)
            <String, dynamic>{'id': 's', 'debut': d.toIso8601String()},
        ],
      },
    });
  }

  static String _j(DateTime d) => '${d.day}/${d.month}';

  @override
  Future<AbsencesLues> lire(CibleAbsences cible) async => lues;

  @override
  Future<ReponseGeste> noter(
    String eleveId, {
    required DateTime du,
    required DateTime au,
    required String motif,
    required String cle,
  }) => _geste('noter $eleveId ${_j(du)} ${_j(au)} "$motif"', cle);

  @override
  Future<ReponseGeste> modifier(
    String absenceId, {
    required DateTime du,
    required DateTime au,
    required String motif,
    required String cle,
  }) => _geste('modifier $absenceId ${_j(du)} ${_j(au)} "$motif"', cle);

  @override
  Future<ReponseGeste> annuler(String absenceId, {required String cle}) =>
      _geste('annuler $absenceId', cle);

  @override
  Future<ReponseGeste> corrigerSeance(
    String seanceId, {
    required String motif,
    required String cle,
  }) => _geste('corriger $seanceId "$motif"', cle);
}

/// Une direction qui voit les eleves et gere les seances.
class DirectionDesSeances implements PortCapacitesDirection {
  /// Cree le port.
  const DirectionDesSeances({this.gere = true});

  /// A-t-elle `seances.gerer` ?
  final bool gere;

  @override
  Future<CapacitesDirection> lire() async => CapacitesDirection(
    codes: <String>{
      CapaciteDirection.elevesVoir.code,
      if (gere) CapaciteDirection.seancesGerer.code,
    },
  );
}
