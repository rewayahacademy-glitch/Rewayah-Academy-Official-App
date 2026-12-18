/// SNT (03/11/2026) : les seances reportees, et la nouvelle date que la
/// direction fixe (decision du directeur du 03/11 : une seance ou aucun
/// enseignant n'a rejoint la salle a T+30 est reportee, puis tenue avec
/// l'enseignant de la classe a une nouvelle date).
///
/// Le serveur decide de tout : il pose le report (passage de chaque minute),
/// cree la nouvelle seance avec le titulaire et la meme duree, refuse un
/// chevauchement de l'enseignant (le refus nomme de C1). L'ecran ne fait que
/// dire.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'creation_classe_refusee.dart' show ConflitHoraire;

/// Une seance reportee, sans nouvelle date.
///
/// H18 (18/12/2026, « un cours manque n'est jamais perdu ») : le serveur pose
/// aussi la date qu'il propose ([proposee], celle que l'application fixera a
/// l'[echeance] si personne ne le fait avant), l'echeance elle-meme (lue dans
/// le reglage de la direction), et [relanceLe] quand l'application n'a pas pu
/// fixer de date et a prevenu la direction. L'enseignant de la classe lit la
/// meme ligne (sans son propre nom) et le [preavisHeures] qui borne son choix.
@immutable
class SeanceReportee {
  /// Cree la ligne.
  const SeanceReportee({
    required this.id,
    required this.seanceId,
    required this.classe,
    required this.debut,
    required this.fin,
    required this.fuseau,
    required this.enseignant,
    this.proposee,
    this.echeance,
    this.relanceLe,
    this.preavisHeures,
  });

  /// L'identifiant du report (la ligne `seances_reportees`).
  final String id;

  /// La seance non tenue.
  final String seanceId;

  /// Le nom de la classe.
  final String classe;

  /// Le debut prevu de la seance non tenue (UTC).
  final DateTime debut;

  /// Sa fin prevue (UTC) : la nouvelle seance garde cette duree.
  final DateTime fin;

  /// Le fuseau IANA de la classe.
  final String fuseau;

  /// Le nom de l'enseignant de la classe ; vide si le serveur ne le dit pas
  /// (toujours vide pour l'enseignant lui-meme).
  final String enseignant;

  /// H18 : la date que le serveur propose (UTC), libre pour l'enseignant et
  /// les eleves ; nulle s'il n'en trouve aucune.
  final DateTime? proposee;

  /// H18 : le moment ou l'application fixe la date proposee si personne ne
  /// l'a fait (UTC) ; nul pour un report d'avant H18, que seule une personne
  /// fixe.
  final DateTime? echeance;

  /// H18 : le moment ou l'application a renonce et prevenu la direction (UTC).
  final DateTime? relanceLe;

  /// H18 : le preavis, en heures, que le choix de l'enseignant respecte
  /// (reglage de la direction) ; nul pour la direction.
  final int? preavisHeures;

  /// La duree de la seance, que la nouvelle garde.
  Duration get duree => fin.difference(debut);
}

/// Pourquoi le serveur a refuse la nouvelle date.
enum MotifNouvelleDateRefusee {
  /// L'enseignant a deja une seance a ce moment.
  chevauchement,

  /// La date n'est pas a venir.
  datePassee,

  /// La nouvelle date est deja fixee (un autre geste, un autre appareil).
  dejaFixee,

  /// La classe est close.
  classeClose,

  /// Le jour choisi est un jour de fermeture publiee pour la classe
  /// (CALENDRIER-ET-PAUSES).
  jourFerme,

  /// La personne connectee ne peut pas fixer de date.
  nonAutorisee,

  /// H18 : l'enseignant a choisi un moment plus proche que le preavis de la
  /// direction ([NouvelleDateRefusee.heures]).
  tropProche,

  /// Un refus que le client ne connait pas.
  inconnu,
}

/// Le refus du serveur, en motif ferme ; [conflit] nomme la seance en
/// conflit quand le serveur la donne.
class NouvelleDateRefusee implements Exception {
  /// Cree le refus.
  const NouvelleDateRefusee(this.motif, {this.conflit, this.heures});

  /// Le motif.
  final MotifNouvelleDateRefusee motif;

  /// H18 : le preavis en heures, lu dans le DETAIL d'un refus
  /// [MotifNouvelleDateRefusee.tropProche] ; nul sinon.
  final int? heures;

  /// La seance en conflit, lue dans le DETAIL (C1) ; nulle sinon.
  final ConflitHoraire? conflit;

  @override
  String toString() => 'NouvelleDateRefusee(${motif.name})';
}

/// H18 : qui a fixe la nouvelle date, ecrit sur le report par le serveur.
enum AuteurNouvelleDate {
  /// L'enseignant de la classe.
  enseignant,

  /// La direction.
  direction,

  /// L'application, a l'echeance, faute de geste d'une personne.
  application,
}

/// H18 : une seance reportee lue par la famille (le tuteur, ou l'eleve
/// adulte) : la seance non tenue, puis la nouvelle date, qui l'a fixee et
/// quand. Jamais le nom d'un enseignant ni celui d'un autre eleve.
@immutable
class ReportFamille {
  /// Cree la ligne.
  const ReportFamille({
    required this.id,
    required this.classe,
    required this.debut,
    required this.eleves,
    this.nouvelleDebut,
    this.fixeeLe,
    this.fixeePar,
  });

  /// L'identifiant du report.
  final String id;

  /// Le nom de la classe.
  final String classe;

  /// Le debut prevu de la seance non tenue (UTC).
  final DateTime debut;

  /// Les eleves de la personne connectee dans cette classe (identifiants).
  final List<String> eleves;

  /// Le debut de la nouvelle seance (UTC) ; nul tant qu'elle n'est pas fixee.
  final DateTime? nouvelleDebut;

  /// Quand la nouvelle date a ete fixee (UTC) ; nul tant qu'elle ne l'est pas.
  final DateTime? fixeeLe;

  /// Qui l'a fixee ; nul tant qu'elle ne l'est pas.
  final AuteurNouvelleDate? fixeePar;

  /// Vrai quand la nouvelle date est fixee.
  bool get fixee => nouvelleDebut != null && fixeeLe != null;
}

/// Le port.
abstract interface class PortSeancesReportees {
  /// Les seances reportees sans nouvelle date (100 au plus, les plus
  /// anciennes d'abord).
  Future<List<SeanceReportee>> lister();

  /// Fixe la nouvelle date de [reportId] a [debut] ; rend l'identifiant de
  /// la nouvelle seance. Leve [NouvelleDateRefusee] sur un refus du serveur.
  /// H18 : la direction, ou l'enseignant de la classe (au moins le preavis
  /// apres maintenant).
  Future<String> fixer({required String reportId, required DateTime debut});

  /// H18 : les seances reportees de l'enseignant connecte, sans nouvelle date
  /// (20 au plus), chacune avec la date proposee et l'echeance.
  Future<List<SeanceReportee>> mesReports();

  /// H18 : les seances reportees des eleves de la famille connectee (20 au
  /// plus), tant que la nouvelle seance n'est pas passee.
  Future<List<ReportFamille>> reportsFamille();
}

/// Le port : absent tant que `main.dart` ne le pose pas ; sans lui, la
/// section n'est pas montree.
final Provider<PortSeancesReportees?> portSeancesReporteesProvider =
    Provider<PortSeancesReportees?>((Ref _) => null);

/// Les seances reportees ; `null` sans port.
final FutureProvider<List<SeanceReportee>?> seancesReporteesProvider =
    FutureProvider<List<SeanceReportee>?>((Ref ref) {
      final PortSeancesReportees? port = ref.watch(
        portSeancesReporteesProvider,
      );
      if (port == null) return Future<List<SeanceReportee>?>.value();
      return port.lister();
    }, retry: (int _, Object _) => null);

/// H18 : les seances reportees de l'enseignant connecte ; `null` sans port.
final FutureProvider<List<SeanceReportee>?> mesSeancesReporteesProvider =
    FutureProvider<List<SeanceReportee>?>((Ref ref) {
      final PortSeancesReportees? port = ref.watch(
        portSeancesReporteesProvider,
      );
      if (port == null) return Future<List<SeanceReportee>?>.value();
      return port.mesReports();
    }, retry: (int _, Object _) => null);

/// H18 : les seances reportees de la famille connectee ; `null` sans port.
final FutureProvider<List<ReportFamille>?> seancesReporteesFamilleProvider =
    FutureProvider<List<ReportFamille>?>((Ref ref) {
      final PortSeancesReportees? port = ref.watch(
        portSeancesReporteesProvider,
      );
      if (port == null) return Future<List<ReportFamille>?>.value();
      return port.reportsFamille();
    }, retry: (int _, Object _) => null);
