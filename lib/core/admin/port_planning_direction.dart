/// Le planning de la direction, une semaine de seances toutes classes
/// confondues.
///
/// **Ce que le serveur porte, et que Flutter ne decide jamais** : quelles
/// seances existent, leur statut et leur enseignant. L'ecran regroupe par jour
/// ce qu'on lui rend, il ne calcule aucune recurrence. **Le contrat attendu**
/// (ligne Contrats a demander) : une lecture des seances dont le debut tombe
/// entre un lundi 00 h et le lundi suivant, dans le fuseau de la direction,
/// avec le nom de la classe (code court compris, R16), le nom de l'enseignant
/// s'il y en a un, le debut, la duree et le statut.
///
/// Sans port ([portPlanningDirectionProvider] vaut `null`), l'ecran dit «
/// disponible au branchement serveur » : aucune seance n'est inventee. La
/// demonstration surcharge le port.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../capacites/capacite_indisponible.dart';
import '../domain/enums.dart' show StatutSeance;
import '../tc_horloge/mon_horloge.dart';

/// Une seance du planning.
@immutable
class SeancePlanning {
  /// Cree la seance.
  const SeancePlanning({
    required this.id,
    required this.classe,
    required this.debut,
    required this.dureeMinutes,
    required this.statut,
    this.enseignant,
  });

  /// L'identifiant de la seance.
  final String id;

  /// Le nom de la classe, distinct parmi les classes paralleles (R16).
  final String classe;

  /// Le debut, en heure locale.
  final DateTime debut;

  /// La duree prevue, en minutes.
  final int dureeMinutes;

  /// Le statut rendu par le serveur.
  final StatutSeance statut;

  /// Le nom de l'enseignant, ou `null` tant que la classe n'en a pas.
  final String? enseignant;

  /// La fin prevue.
  DateTime get fin => debut.add(Duration(minutes: dureeMinutes));

  /// La seance se tient a [maintenant] : salle ouverte ou seance commencee
  /// (statut), ou seance prevue dont l'heure est entre son debut et sa fin.
  /// Sert a « Regarder la salle » (O1) et, depuis H28, a la designation d'un
  /// remplacant pendant la seance. Le serveur rejuge toujours la fenetre.
  bool enCoursA(DateTime maintenant) =>
      statut == StatutSeance.enCours ||
      statut == StatutSeance.preflight ||
      (statut == StatutSeance.planifiee &&
          !maintenant.isBefore(debut) &&
          maintenant.isBefore(fin));
}

/// Ou en est le point de fin de seance d'un cours termine.
enum PointCoursTermine {
  /// L'enseignant l'a envoye.
  envoye,

  /// Il est attendu, et pas encore envoye.
  aEcrire,
}

/// Ce que le serveur dit d'un cours termine : qui etait la, et le point.
@immutable
class CoursTermine {
  /// Cree le bilan.
  const CoursTermine({
    required this.presents,
    required this.inscrits,
    this.point,
  });

  /// Les eleves presents, en entier ou en partie.
  final int presents;

  /// Les eleves attendus.
  final int inscrits;

  /// Le point de fin de seance ; nul quand aucun n'est attendu.
  final PointCoursTermine? point;
}

/// Le lundi de la semaine qui contient [jour], **au fuseau du profil**, sous la
/// forme d'une date civile : un `DateTime` local a minuit, cle de la semaine et
/// source du libelle. Sans fuseau de profil servi, le lundi de l'appareil,
/// comme avant.
DateTime lundiDe(DateTime jour) {
  final DateTime j = jourChezMoi(jour);
  return DateTime(j.year, j.month, j.day - (j.weekday - DateTime.monday));
}

/// Les bornes d'une semaine qui commence le [lundi] (date civile, voir
/// [lundiDe]) : l'instant du lundi 00 h et celui du lundi suivant 00 h, au
/// fuseau du profil, en UTC. Une semaine qui contient un changement d'heure
/// dure 167 ou 169 heures, pas 168.
({DateTime debut, DateTime fin}) bornesSemaineChezMoi(DateTime lundi) => (
  debut: instantChezMoi(lundi.year, lundi.month, lundi.day).toUtc(),
  fin: instantChezMoi(lundi.year, lundi.month, lundi.day + 7).toUtc(),
);

/// Le port du planning de la direction.
abstract interface class PortPlanningDirection {
  /// Les seances de la semaine qui commence le [lundi], triees par debut.
  Future<List<SeancePlanning>> semaine(DateTime lundi);
}

/// La lecture des cours termines, que porte aussi l'adaptateur du planning.
abstract interface class PortCoursTermines {
  /// Le bilan des cours termines de la semaine du [lundi], par seance.
  Future<Map<String, CoursTermine>> coursTermines(DateTime lundi);
}

/// L'identifiant de la dependance serveur, pour la trace et les tests
/// (jamais affiche).
const String dependancePlanningDirection = 'DB-DASH-ADM-PLANNING';

/// Le port : absent avant le contrat serveur.
final Provider<PortPlanningDirection?> portPlanningDirectionProvider =
    Provider<PortPlanningDirection?>((Ref _) => null);

/// La semaine demandee. Sans port : [CapaciteIndisponible], que l'ecran dit
/// en clair. Aucune retentative automatique : un echec se relit par
/// « Reessayer ».
final FutureProviderFamily<List<SeancePlanning>, DateTime>
planningSemaineProvider = FutureProvider.family<List<SeancePlanning>, DateTime>(
  (Ref ref, DateTime lundi) {
    final PortPlanningDirection? port = ref.watch(
      portPlanningDirectionProvider,
    );
    if (port == null) {
      return Future<List<SeancePlanning>>.error(
        const CapaciteIndisponible(dependancePlanningDirection),
      );
    }
    return port.semaine(lundi);
  },
  retry: (int _, Object _) => null,
);

/// Les cours termines de la semaine, par seance ; aucun sans serveur. Un echec
/// ne cache jamais le planning : la ligne reste « Terminée », sans bilan.
final FutureProviderFamily<Map<String, CoursTermine>, DateTime>
coursTerminesProvider = FutureProvider.autoDispose
    .family<Map<String, CoursTermine>, DateTime>((Ref ref, DateTime lundi) {
      final PortPlanningDirection? port = ref.watch(
        portPlanningDirectionProvider,
      );
      return port is PortCoursTermines
          ? (port as PortCoursTermines).coursTermines(lundi)
          : Future<Map<String, CoursTermine>>.value(
              const <String, CoursTermine>{},
            );
    }, retry: (int _, Object _) => null);
