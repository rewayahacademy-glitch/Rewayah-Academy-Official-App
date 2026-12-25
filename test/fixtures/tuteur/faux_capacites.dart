// Doubles des autres ports de capacites du role Tuteur (contrat K6) :
// catalogue, progression, resume, acces, paiements, notifications, support,
// consentements, profil eleve du titulaire, preferences persistantes.
//
// Chaque faux rend ce qu'on lui donne, en memoire. Aucune ligne de production
// ne l'importe.

import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/port_acces_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_consentements.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_profil_eleve_titulaire.dart';
import 'package:rewayah_academy/core/capacites/port_progression_famille.dart';
import 'package:rewayah_academy/core/capacites/port_support.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/profil/service_acceptations.dart';

/// La progression, en memoire.
class FauxProgressionFamille implements PortProgressionFamille {
  /// Les progressions, par eleve.
  final Map<String, ProgressionEleve> parEleve = <String, ProgressionEleve>{};

  @override
  Future<ProgressionEleve> progression(String eleveId) async =>
      parEleve[eleveId] ?? ProgressionEleve(eleveId: eleveId);
}

/// L'acces du foyer, en memoire.
class FauxAccesFoyer implements PortAccesFoyer {
  /// Cree le faux.
  FauxAccesFoyer({this.lignes = const <AccesBeneficiaire>[]});

  /// Les acces rendus.
  List<AccesBeneficiaire> lignes;

  @override
  Future<List<AccesBeneficiaire>> acces() async => lignes;
}

/// Les paiements, en memoire.
class FauxPaiementsFoyer implements PortPaiementsFoyer {
  /// Cree le faux.
  FauxPaiementsFoyer({
    this.paiements = const <PaiementFoyer>[],
    this.lesSoldes = const SoldesFoyer(beneficiaires: <SoldeBeneficiaire>[]),
  });

  /// Les paiements rendus.
  List<PaiementFoyer> paiements;

  /// Les soldes rendus.
  SoldesFoyer lesSoldes;

  @override
  Future<PageCurseur<PaiementFoyer>> historique({String? curseur}) async =>
      PageCurseur<PaiementFoyer>.enMemoire(paiements, curseur: curseur);

  @override
  Future<SoldesFoyer> soldes() async => lesSoldes;

  @override
  Future<FinancesFoyer> finances() =>
      Future<FinancesFoyer>.error(const CapaciteIndisponible('FI-BR-03'));

  @override
  Future<PageCurseur<MouvementProfil>> mouvements(
    String profilId, {
    String? curseur,
  }) => Future<PageCurseur<MouvementProfil>>.error(
    const CapaciteIndisponible('FI-BR-05'),
  );

  @override
  Future<List<MouvementFoyer>> derniersMouvements({int limite = 3}) =>
      Future<List<MouvementFoyer>>.error(
        const CapaciteIndisponible('FI-BR-05'),
      );

  @override
  Future<PaiementFoyer?> detail(String id) async {
    for (final PaiementFoyer p in paiements) {
      if (p.id == id) {
        return p;
      }
    }
    return null;
  }
}

/// Les notifications, en memoire, avec la lecture du centre partage : chaque
/// lecture enregistree est notee dans [lues] et rend la notification lue a la
/// relecture ; [echecLecture] fait echouer l'enregistrement.
class FauxNotifications implements PortNotifications, PortLectureNotifications {
  /// Cree le faux.
  FauxNotifications({
    this.notifications = const <NotificationTuteur>[],
    this.echecLecture = false,
  });

  /// Les notifications rendues.
  List<NotificationTuteur> notifications;

  /// Vrai : `marquerLue` leve.
  bool echecLecture;

  /// Les identifiants dont la lecture a ete enregistree, dans l'ordre.
  final List<String> lues = <String>[];

  @override
  Future<void> marquerLue(String id) async {
    if (echecLecture) throw Exception('lecture refusee');
    lues.add(id);
    notifications = <NotificationTuteur>[
      for (final NotificationTuteur n in notifications)
        n.id == id ? n.marqueeLue() : n,
    ];
  }

  @override
  Future<List<NotificationTuteur>> liste() async => notifications;

  @override
  Future<NotificationTuteur?> detail(String id) async {
    for (final NotificationTuteur n in notifications) {
      if (n.id == id) {
        return n;
      }
    }
    return null;
  }
}

/// Le canal d'aide, en memoire.
class FauxSupport implements PortSupport {
  /// Cree le faux.
  FauxSupport({this.canalRendu});

  /// Le canal rendu. `null` : aucun canal publie.
  CanalSupport? canalRendu;

  @override
  Future<CanalSupport?> canal() async => canalRendu;
}

/// Les consentements, en memoire. Une version signee ne se reecrit jamais.
class FauxConsentements implements PortConsentements {
  /// Cree le faux.
  FauxConsentements({
    List<Acceptation>? signees,
    this.requis = const <ConsentementRequis>[],
  }) : _signees = signees ?? <Acceptation>[];

  final List<Acceptation> _signees;

  /// Ce que [aRenouveler] rend.
  List<ConsentementRequis> requis;

  /// L'instant d'acceptation enregistre par [accepter].
  DateTime instant = DateTime.utc(2026, 9, 21, 16);

  @override
  Future<List<Acceptation>> signees() async =>
      List<Acceptation>.unmodifiable(_signees);

  @override
  Future<List<ConsentementRequis>> aRenouveler() async => requis;

  @override
  Future<void> accepter({
    required SorteContrat sorte,
    required String version,
  }) async {
    final bool dejaSignee = _signees.any(
      (Acceptation a) => a.sorte == sorte && a.version == version,
    );
    if (!dejaSignee) {
      _signees.insert(
        0,
        Acceptation(sorte: sorte, version: version, accepteeLe: instant),
      );
    }
  }
}

/// Le profil eleve du titulaire, en memoire.
class FauxProfilEleveTitulaire implements PortProfilEleveTitulaire {
  /// Vrai quand le profil existe.
  bool present = false;

  /// Le nombre d'ouvertures de l'espace eleve demandees.
  int ouvertures = 0;

  @override
  Future<bool> existe() async => present;

  @override
  Future<void> creer() async {
    present = true;
  }

  @override
  Future<void> ouvrirEspaceEleve() async {
    ouvertures++;
  }
}
