// Le port « Cours en direct » fictif et ses situations, pour les tests et les
// captures. Aucune personne reelle.

import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/tc_observation/guardian_session_visit.dart';
import 'package:rewayah_academy/core/tc_observation/port_politique_observation.dart';
import 'package:rewayah_academy/core/tc_observation/port_visite_observation.dart';

/// Dix-huit heures, a La Mecque comme partout dans ces tests.
final DateTime debutFictif = DateTime.utc(2027, 1, 4, 15);

/// Un cours, tenu par son enseignant sauf mention contraire.
CoursDirect coursFictif({
  String seance = 's-1',
  String classe = 'Perles du Coran',
  int minute = 12,
  PersonneDuCours tenuPar = const (id: 'e-a', nom: 'Idris A.'),
  RoleDuCours role = RoleDuCours.titulaire,
  bool present = true,
  bool parMoi = false,
  int? personneDepuisMinute,
  List<EleveDuCours>? eleves,
  bool directionPresente = false,
  bool recherche = false,
  bool designe = false,
  bool proposerAutre = false,
  bool peutDonner = false,
  bool peutReporter = false,
  bool regarderPermis = true,
}) => CoursDirect(
  seanceId: seance,
  classeId: 'g-$seance',
  classe: classe,
  debut: debutFictif,
  fin: debutFictif.add(const Duration(hours: 1)),
  maintenant: debutFictif.add(Duration(minutes: minute)),
  commence: minute >= 0,
  tenuPar: tenuPar,
  role: role,
  present: present,
  parMoi: parMoi,
  depuis: present ? debutFictif : null,
  titulaire: const (id: 'e-a', nom: 'Idris A.'),
  personneDepuis: personneDepuisMinute == null
      ? null
      : debutFictif.add(Duration(minutes: personneDepuisMinute)),
  eleves:
      eleves ??
      const <EleveDuCours>[
        EleveDuCours(
          id: 'l-1',
          nom: 'Salim B.',
          etat: EtatEleveDuCours.present,
        ),
        EleveDuCours(id: 'l-2', nom: 'Nour C.', etat: EtatEleveDuCours.present),
      ],
  directionPresente: directionPresente,
  recherche: recherche,
  designe: designe,
  proposerAutre: proposerAutre,
  peutRemplacer: true,
  peutDonner: peutDonner,
  peutReporter: peutReporter,
  regarderPermis: regarderPermis,
);

/// Le port : il rend [cours] et note chaque geste.
class FauxCoursDirect implements PortCoursDirect {
  /// Cree le port.
  FauxCoursDirect({
    this.cours = const <CoursDirect>[],
    this.present = false,
    this.commence = true,
    this.motif = MotifRemplacement.absent,
  });

  /// Les cours rendus.
  List<CoursDirect> cours;

  /// L'enseignant est dans la salle.
  bool present;

  /// Le cours a commence.
  final bool commence;

  /// Le motif propose.
  final MotifRemplacement motif;

  /// Le refus du prochain geste.
  RefusCours? refus;

  /// L'echec des prochaines lectures.
  Exception? echec;

  /// Les lectures faites : la seance relue, ou `null` pour toutes.
  final List<String?> lectures = <String?>[];

  /// Les gestes recus.
  final List<Map<String, Object?>> gestes = <Map<String, Object?>>[];

  /// Le nombre de lectures de la feuille.
  int lecturesChoix = 0;

  void _noter(Map<String, Object?> geste) {
    gestes.add(geste);
    if (refus case final RefusCours r) throw CoursRefuse(r);
  }

  @override
  Future<List<CoursDirect>> lire({String? classeId, String? seanceId}) async {
    lectures.add(seanceId);
    if (echec case final Exception e) throw e;
    return <CoursDirect>[
      for (final CoursDirect c in cours)
        if ((classeId == null || c.classeId == classeId) &&
            (seanceId == null || c.seanceId == seanceId))
          c,
    ];
  }

  @override
  Future<ChoixPourCours> enseignants(String seanceId) async {
    lecturesChoix++;
    return ChoixPourCours(
      classeId: 'g-s-1',
      commence: commence,
      titulaire: const (id: 'e-a', nom: 'Idris A.'),
      tenuPar: const (id: 'e-a', nom: 'Idris A.'),
      present: present,
      motif: motif,
      enseignants: const <EnseignantPourCours>[
        EnseignantPourCours(
          id: 'e-a',
          nom: 'Idris A.',
          identifiant: 'RA-26-4001',
          genreCompatible: true,
          libre: true,
          titulaire: true,
          tient: true,
        ),
        EnseignantPourCours(
          id: 'e-b',
          nom: 'Bilal D.',
          identifiant: 'RA-26-4002',
          genreCompatible: true,
          libre: true,
        ),
        EnseignantPourCours(
          id: 'e-c',
          nom: 'Khadija S.',
          identifiant: 'RA-26-4003',
          genreCompatible: false,
          libre: true,
        ),
        EnseignantPourCours(
          id: 'e-d',
          nom: 'Yusuf M.',
          identifiant: 'RA-26-4004',
          genreCompatible: true,
          libre: false,
        ),
      ],
    );
  }

  @override
  Future<void> confier({
    required String seanceId,
    required String enseignantId,
    required String cle,
    required MotifRemplacement motif,
    required bool horsGenre,
    required bool confirme,
    String? precision,
  }) async => _noter(<String, Object?>{
    'geste': 'confier',
    'seance': seanceId,
    'enseignant': enseignantId,
    'cle': cle,
    'motif': motif,
    'horsGenre': horsGenre,
    'confirme': confirme,
    'precision': precision,
  });

  @override
  Future<void> donner({required String seanceId, required String cle}) async =>
      _noter(<String, Object?>{'geste': 'donner', 'seance': seanceId});

  @override
  Future<void> reporter(String seanceId) async =>
      _noter(<String, Object?>{'geste': 'reporter', 'seance': seanceId});
}

/// Les enseignants qui peuvent reprendre la classe : Bilal seulement.
class FauxReprise implements PortRemplacementsDirection {
  @override
  Future<BilanRemplacements> periode(DateTime debut, DateTime fin) async =>
      const BilanRemplacements(
        parTitulaire: <RemplacementsTitulaire>[],
        seances: <String, RemplacementSeanceDirection>{},
      );

  @override
  Future<List<RemplacantPossible>> possiblesReaffectation(
    String groupeId,
  ) async => const <RemplacantPossible>[
    RemplacantPossible(
      id: 'e-b',
      nom: 'Bilal D.',
      identifiant: 'RA-26-4002',
      genreCompatible: true,
    ),
  ];
}

/// L'entree : accordee, ou refusee pour [refus].
class FausseVisite implements PortVisiteObservation {
  /// Cree le port.
  FausseVisite({this.refus});

  /// Le refus rendu.
  final MotifRefusObservation? refus;

  /// Les roles demandes.
  final List<RoleObservateur> roles = <RoleObservateur>[];

  @override
  Future<ResultatEntreeObservation> entrer({
    required String sessionId,
    required RoleObservateur role,
  }) async {
    roles.add(role);
    return ResultatEntreeObservation(
      autorise: refus == null,
      motifRefus: refus,
    );
  }

  @override
  Future<void> sortir({required String sessionId}) async {}

  @override
  Future<List<GuardianSessionVisit>> visites({
    required String sessionId,
  }) async => const <GuardianSessionVisit>[];
}
