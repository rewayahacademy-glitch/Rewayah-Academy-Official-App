// Le jeu de donnees de « La semaine » (prenoms inventes), mercredi 6 janvier
// 2027 a 15 h UTC : 18 h a La Mecque, 16 h a Paris.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart'
    show GenreClasse;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/eleves_a_savoir.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/session/port_capacite_eleve.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart'
    show TitreEnseignant;
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_horloge/port_interlocuteurs.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart'
    show heureEnseignantProvider;
import 'package:rewayah_academy/features/semaine/semaine_donnees.dart';

final DateTime maintenantSemaine = DateTime.utc(2027, 1, 6, 15);

const FuseauVu paris = FuseauVu(
  fuseau: 'Europe/Paris',
  decalage: Duration(hours: 1),
);
const FuseauVu mecque = FuseauVu(
  fuseau: 'Asia/Riyadh',
  decalage: Duration(hours: 3),
);
const FuseauVu londres = FuseauVu(
  fuseau: 'Europe/London',
  decalage: Duration.zero,
);
const FuseauVu montreal = FuseauVu(
  fuseau: 'America/Montreal',
  decalage: Duration(hours: -5),
);

/// La session d'un eleve : adulte ou enfant selon la capacite du serveur.
const SessionState sessionEleve = SessionState(
  resolue: true,
  role: AppRole.student,
  profileId: 'moi',
  householdId: 'h1',
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

/// L'heure de la personne.
MonHorloge horloge(FuseauVu moi) => MonHorloge(
  maintenantServeur: maintenantSemaine,
  moi: moi,
  academie: mecque,
);

SeanceEnseignant cours(
  String id,
  String groupe,
  DateTime debut, {
  int minutes = 45,
  int eleves = 1,
  String? classe,
  StatutSeance statut = StatutSeance.planifiee,
  GenreClasse? genre,
  MotifAnnulation? motif,
  int? numero,
}) => SeanceEnseignant(
  id: id,
  debut: debut,
  fin: debut.add(Duration(minutes: minutes)),
  statut: statut,
  nbParticipants: eleves,
  cahierDepose: false,
  groupeId: groupe,
  groupeLibelle: classe ?? 'Classe $groupe',
  groupeGenre: genre,
  motifAnnulation: motif,
  numero: numero,
);

Seance seance(
  String id,
  String groupe,
  DateTime debut, {
  required String eleveId,
  required String prenom,
  String enseignant = 'Omar',
  StatutSeance statut = StatutSeance.planifiee,
  int minutes = 45,
  TitreEnseignant? titre,
  bool remplacee = false,
  MotifAnnulation? motif,
  bool absent = false,
}) => Seance(
  id: id,
  debut: debut,
  fin: debut.add(Duration(minutes: minutes)),
  statut: statut,
  eleveId: eleveId,
  elevePrenom: prenom,
  eleveIdentifiant: '',
  enseignantId: 'ens-$enseignant',
  enseignantPrenom: enseignant,
  enseignantIdentifiant: '',
  groupeId: groupe,
  enseignantTitre: titre,
  remplacee: remplacee,
  motifAnnulation: motif,
  absenceAnnoncee: absent,
);

DateTime _le(int jour, int heure, [int minute = 0]) =>
    DateTime.utc(2027, 1, jour, heure, minute);

/// La semaine d'une enseignante a La Mecque.
final List<SeanceEnseignant> coursEnseignante = <SeanceEnseignant>[
  cours('a1', 'adam', _le(6, 17)),
  cours('l1', 'lina', _le(6, 18), genre: GenreClasse.femmes),
  cours('y1', 'yacine', _le(6, 18, 45), minutes: 30),
  cours('a2', 'adam', _le(8, 17)),
  cours('l2', 'lina', _le(8, 18), genre: GenreClasse.femmes),
  cours('f1', 'fajr', _le(9, 22, 30), eleves: 4, classe: 'Al-Fajr'),
  cours(
    'a3',
    'adam',
    _le(13, 17),
    statut: StatutSeance.annulee,
    motif: const MotifAnnulation(texte: "L'académie est fermée ce jour-là."),
  ),
  cours('l3', 'lina', _le(15, 18), genre: GenreClasse.femmes),
  // Hors de la page.
  cours('a9', 'adam', _le(20, 17)),
  cours('a0', 'adam', _le(4, 17), statut: StatutSeance.terminee),
];

/// Les memes, une ligne par eleve.
final List<Seance> elevesEnseignante = <Seance>[
  for (final SeanceEnseignant c in coursEnseignante)
    for (final (String id, String prenom) in switch (c.groupeId) {
      'adam' => <(String, String)>[('e-adam', 'Adam')],
      'lina' => <(String, String)>[('e-lina', 'Lina')],
      'yacine' => <(String, String)>[('e-yacine', 'Yacine')],
      _ => <(String, String)>[
        ('e-1', 'Ilyes'),
        ('e-2', 'Sami'),
        ('e-3', 'Nour'),
        ('e-4', 'Zayd'),
      ],
    })
      seance(
        c.id,
        c.groupeId!,
        c.debut,
        eleveId: id,
        prenom: prenom,
        absent: c.id == 'l2',
      ),
];

/// La semaine d'un foyer a Paris.
final List<Seance> coursFoyer = <Seance>[
  seance('m1', 'g-m', _le(6, 17), eleveId: 'e-m', prenom: 'Mariam'),
  seance(
    'y1',
    'g-y',
    _le(6, 18, 45),
    eleveId: 'e-y',
    prenom: 'Yacine',
    enseignant: 'Salma',
  ),
  seance(
    'y2',
    'g-y',
    _le(8, 18, 45),
    eleveId: 'e-y',
    prenom: 'Yacine',
    enseignant: 'Hafsa',
    titre: TitreEnseignant.sayyida,
    remplacee: true,
  ),
  seance(
    'm2',
    'g-m',
    _le(9, 17),
    eleveId: 'e-m',
    prenom: 'Mariam',
    absent: true,
  ),
  seance(
    'y3',
    'g-y',
    _le(13, 18, 45),
    eleveId: 'e-y',
    prenom: 'Yacine',
    enseignant: 'Salma',
  ),
  seance(
    'm3',
    'g-m',
    _le(13, 17),
    eleveId: 'e-m',
    prenom: 'Mariam',
    statut: StatutSeance.annulee,
    motif: const MotifAnnulation(texte: "L'académie est fermée ce jour-là."),
  ),
];

class Interlocuteurs implements PortInterlocuteurs {
  const Interlocuteurs(this.lus);

  final Map<String, InterlocuteursClasse> lus;

  @override
  Future<InterlocuteursClasse?> lire(String groupeId) async => lus[groupeId];
}

/// L'heure de l'autre ne se lit pas.
class HeuresIllisibles implements PortInterlocuteurs {
  const HeuresIllisibles();

  @override
  Future<InterlocuteursClasse?> lire(String groupeId) async =>
      throw Exception('panne');
}

InterlocuteursClasse familles(List<FuseauVu> ou) => InterlocuteursClasse(
  maintenantServeur: maintenantSemaine,
  familles: <FamillesDuFuseau>[
    for (final FuseauVu f in ou) FamillesDuFuseau(fuseau: f, familles: 1),
  ],
);

InterlocuteursClasse chezEnseignant(
  String prenom,
  TitreInterlocuteur titre, [
  FuseauVu ou = mecque,
]) => InterlocuteursClasse(
  maintenantServeur: maintenantSemaine,
  familles: const <FamillesDuFuseau>[],
  enseignant: EnseignantInterlocuteur(
    remplacant: false,
    fuseauDeLaClasse: false,
    titre: titre,
    prenom: prenom,
    fuseau: ou,
  ),
);

class ASavoir implements LectureElevesASavoir {
  const ASavoir();

  @override
  Future<bool> jeSuisEnSalle(String seanceId) async => false;

  @override
  Future<ElevesASavoir> lire(String seanceId) async => switch (seanceId) {
    'a1' => const ElevesASavoir(
      eleves: <EleveASavoir>[EleveASavoir(id: 'e-adam', prenom: 'Adam')],
      reprise: RepriseClasse(page: 12, sourate: 'Al-Baqara'),
    ),
    'l1' => const ElevesASavoir(
      eleves: <EleveASavoir>[EleveASavoir(id: 'e-lina', prenom: 'Lina')],
      reprise: RepriseClasse(page: 1, sourate: 'Al-Fatiha'),
    ),
    'y1' => const ElevesASavoir(
      eleves: <EleveASavoir>[
        EleveASavoir(id: 'e-yacine', prenom: 'Yacine', fait: FaitEleve.nouveau),
      ],
    ),
    _ => const ElevesASavoir(eleves: <EleveASavoir>[]),
  };
}

/// Les heures libres declarees : mercredi et vendredi de 20 h a 23 h.
final List<Creneau> heuresDeclarees = <Creneau>[
  for (final int jour in <int>[3, 5])
    for (final int heure in <int>[20, 21, 22])
      Creneau(jour: jour, heure: heure, fuseau: 'Asia/Riyadh'),
];

final List<Override> _communs = <Override>[
  heureEnseignantProvider.overrideWithValue(() => maintenantSemaine),
];

List<Override> surchargesEnseignante({
  List<SeanceEnseignant>? seances,
  Exception? erreur,
  Future<List<Creneau>>? libres,
  Exception? elevesEnPanne,
}) => <Override>[
  ..._communs,
  monHorlogeProvider.overrideWith((_) async {
    final MonHorloge m = horloge(mecque);
    poserMonHorlogePourTest(m);
    return m;
  }),
  seancesEnseignantProvider.overrideWith((_) async {
    if (erreur != null) throw erreur;
    return seances ?? coursEnseignante;
  }),
  coursParEleveProvider.overrideWith((_) async {
    if (elevesEnPanne != null) throw elevesEnPanne;
    return elevesEnseignante;
  }),
  lectureElevesASavoirProvider.overrideWithValue(const ASavoir()),
  disponibilitesProvider.overrideWith(
    (_, String _) async => libres ?? heuresDeclarees,
  ),
  portInterlocuteursProvider.overrideWithValue(
    Interlocuteurs(<String, InterlocuteursClasse>{
      'adam': familles(<FuseauVu>[paris]),
      'lina': familles(<FuseauVu>[paris]),
      'yacine': familles(<FuseauVu>[montreal]),
      'fajr': familles(<FuseauVu>[mecque, paris, londres]),
    }),
  ),
];

List<Override> surchargesFoyer({
  List<Seance>? seances,
  Exception? erreur,
  Future<List<ReportFamille>?>? reports,
  PortInterlocuteurs? heures,
}) => <Override>[
  ..._communs,
  monHorlogeProvider.overrideWith((_) async {
    final MonHorloge m = horloge(paris);
    poserMonHorlogePourTest(m);
    return m;
  }),
  coursParEleveProvider.overrideWith((_) async {
    if (erreur != null) throw erreur;
    return seances ?? coursFoyer;
  }),
  seancesProvider.overrideWith((_) async => seances ?? coursFoyer),
  seancesReporteesFamilleProvider.overrideWith((_) async => reports),
  portInterlocuteursProvider.overrideWithValue(
    heures ??
        Interlocuteurs(<String, InterlocuteursClasse>{
          'g-m': chezEnseignant('Omar', TitreInterlocuteur.sayyid),
          'g-y': chezEnseignant('Salma', TitreInterlocuteur.sayyida),
        }),
  ),
];

/// [surchargesFoyer], lues par un eleve qui est adulte autonome.
List<Override> surchargesAdulte({required bool autonome}) => <Override>[
  ...surchargesFoyer(
    seances: <Seance>[
      for (final Seance s in coursFoyer)
        if (s.groupeId == 'g-y') s,
    ],
  ),
  portCapaciteEleveProvider.overrideWithValue(
    PortCapaciteEleveFactice(autonomes: <String>{if (autonome) 'moi'}),
  ),
];
