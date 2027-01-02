// Les absences annoncees des eleves, notees par la direction (directeur,
// 01/01/2027 ; migration 20261226402200). Lecture par eleve ou par seance
// (`absences_eleves_direction`), et quatre gestes : noter, modifier, annuler,
// et corriger une seance notee a tort « enseignant absent ». Les jours sont
// ceux de la famille ; le serveur les convertit, rien n'est calcule ici.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reponse_geste.dart';

/// Ou en est une absence.
enum EtatAbsenceEleve {
  /// Elle n'a pas commence.
  aVenir,

  /// Elle couvre maintenant.
  enCours,

  /// Elle est finie.
  passee,
}

/// Une absence annoncee, du premier au dernier jour compris.
@immutable
class AbsenceEleve {
  /// Cree l'absence.
  const AbsenceEleve({
    required this.id,
    required this.du,
    required this.au,
    required this.etat,
    this.motif,
    this.noteePar,
    this.seances = 0,
  });

  /// Lit une absence du serveur ; `null` si elle ne se lit pas.
  static AbsenceEleve? depuisJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final DateTime? du = DateTime.tryParse('${json['du']}');
    final DateTime? au = DateTime.tryParse('${json['au']}');
    if (du == null || au == null) return null;
    final Object? motif = json['motif'];
    return AbsenceEleve(
      id: json['id'] as String,
      du: du,
      au: au,
      etat: switch (json['etat']) {
        'a_venir' => EtatAbsenceEleve.aVenir,
        'en_cours' => EtatAbsenceEleve.enCours,
        _ => EtatAbsenceEleve.passee,
      },
      motif: motif is String && motif.trim().isNotEmpty ? motif.trim() : null,
      noteePar: json['noteePar'] as String?,
      seances: (json['seances'] as num?)?.toInt() ?? 0,
    );
  }

  /// L'identifiant.
  final String id;

  /// Le premier jour.
  final DateTime du;

  /// Le dernier jour, compris.
  final DateTime au;

  /// Ou elle en est.
  final EtatAbsenceEleve etat;

  /// Le motif, lu par la direction seulement.
  final String? motif;

  /// Qui l'a notee.
  final String? noteePar;

  /// Le nombre de seances qu'elle couvre.
  final int seances;
}

/// Un eleve et ses absences.
@immutable
class EleveEtAbsences {
  /// Cree la ligne.
  const EleveEtAbsences({
    required this.id,
    required this.nom,
    this.jour,
    this.absent = false,
    this.absences = const <AbsenceEleve>[],
  });

  /// L'eleve.
  final String id;

  /// Son nom.
  final String nom;

  /// Le jour de la seance (ou d'aujourd'hui) chez la famille.
  final DateTime? jour;

  /// Absent, prevenu, a cette seance (ou maintenant).
  final bool absent;

  /// Ses absences, la plus recente d'abord.
  final List<AbsenceEleve> absences;

  /// L'absence qui couvre [jour], ou `null`.
  AbsenceEleve? get duJour {
    final DateTime? j = jour;
    if (j == null) return null;
    for (final AbsenceEleve a in absences) {
      if (!j.isBefore(a.du) && !j.isAfter(a.au)) return a;
    }
    return null;
  }
}

/// Les absences d'un eleve ou des eleves d'une seance.
@immutable
class AbsencesLues {
  /// Cree la reponse.
  const AbsencesLues({
    required this.eleves,
    this.dureeMaxJours = 30,
    this.anticipationMaxJours = 180,
    this.reportAnnonce = false,
  });

  /// Lit les donnees du serveur.
  factory AbsencesLues.depuisJson(Map<String, dynamic> json) => AbsencesLues(
    dureeMaxJours: (json['dureeMaxJours'] as num?)?.toInt() ?? 30,
    anticipationMaxJours:
        (json['anticipationMaxJours'] as num?)?.toInt() ?? 180,
    reportAnnonce:
        json['seance'] is Map &&
        (json['seance'] as Map<dynamic, dynamic>)['reportAnnonce'] == true,
    eleves: <EleveEtAbsences>[
      if (json['eleves'] case final List<dynamic> l)
        for (final Object? e in l)
          if (e is Map && e['id'] is String)
            EleveEtAbsences(
              id: e['id'] as String,
              nom: '${e['nom'] ?? ''}'.trim(),
              jour: DateTime.tryParse('${e['jour']}'),
              absent: e['absent'] == true,
              absences: <AbsenceEleve>[
                if (e['absences'] case final List<dynamic> a)
                  for (final Object? x in a) ?AbsenceEleve.depuisJson(x),
              ],
            ),
    ],
  );

  /// Les eleves.
  final List<EleveEtAbsences> eleves;

  /// La duree permise (reglage de la direction).
  final int dureeMaxJours;

  /// Jusqu'ou une absence se note a l'avance (reglage de la direction).
  final int anticipationMaxJours;

  /// La famille a deja lu « seance reportee » pour cette seance.
  final bool reportAnnonce;

  /// Les eleves de la seance dont l'absence n'est pas notee.
  List<EleveEtAbsences> get sansAbsence => <EleveEtAbsences>[
    for (final EleveEtAbsences e in eleves)
      if (!e.absent) e,
  ];
}

/// Les cours passes qui restent « Pas de cours » apres un geste sur une
/// absence, dans la reponse du serveur.
List<DateTime> coursRestesSansCours(ReponseGeste r) => <DateTime>[
  if (r.donnees['sansCours'] case final List<dynamic> l)
    for (final Object? x in l)
      if (x is Map) ?DateTime.tryParse('${x['debut']}'),
];

/// Ce qu'on lit : les absences d'un eleve, ou des eleves d'une seance.
typedef CibleAbsences = ({String? eleveId, String? seanceId});

/// Les absences annoncees des eleves. Les gestes levent [GesteRefuse] ou
/// [CapaciteManquante].
abstract interface class PortAbsencesEleve {
  /// Les absences de [cible].
  Future<AbsencesLues> lire(CibleAbsences cible);

  /// Note une absence.
  Future<ReponseGeste> noter(
    String eleveId, {
    required DateTime du,
    required DateTime au,
    required String motif,
    required String cle,
  });

  /// Change les jours ou le motif.
  Future<ReponseGeste> modifier(
    String absenceId, {
    required DateTime du,
    required DateTime au,
    required String motif,
    required String cle,
  });

  /// Annule : l'eleve est attendu.
  Future<ReponseGeste> annuler(String absenceId, {required String cle});

  /// Corrige une seance notee a tort « enseignant absent ».
  Future<ReponseGeste> corrigerSeance(
    String seanceId, {
    required String motif,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class AbsencesEleveSupabase implements PortAbsencesEleve {
  /// Cree l'adaptateur.
  const AbsencesEleveSupabase(this._client);

  final SupabaseClient _client;

  static String _jour(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Future<AbsencesLues> lire(CibleAbsences cible) async {
    final ReponseGeste r = await appelerGeste(
      _client,
      'absences_eleves_direction',
      <String, Object?>{'p_eleve': ?cible.eleveId, 'p_seance': ?cible.seanceId},
      // Une lecture : aucune relecture des listes.
      signaler: false,
    );
    return AbsencesLues.depuisJson(r.donnees);
  }

  @override
  Future<ReponseGeste> noter(
    String eleveId, {
    required DateTime du,
    required DateTime au,
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'noter_absence_eleve', <String, Object?>{
    'p_eleve': eleveId,
    'p_du': _jour(du),
    'p_au': _jour(au),
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> modifier(
    String absenceId, {
    required DateTime du,
    required DateTime au,
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'modifier_absence_eleve', <String, Object?>{
    'p_absence': absenceId,
    'p_du': _jour(du),
    'p_au': _jour(au),
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> annuler(String absenceId, {required String cle}) =>
      appelerGeste(_client, 'annuler_absence_eleve', <String, Object?>{
        'p_absence': absenceId,
        'p_cle': cle,
      });

  @override
  Future<ReponseGeste> corrigerSeance(
    String seanceId, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'corriger_seance_eleve_absent', <String, Object?>{
    'p_seance': seanceId,
    'p_motif': motif,
    'p_cle': cle,
  });
}

/// Le port des absences annoncees.
final Provider<PortAbsencesEleve> portAbsencesEleveProvider =
    Provider<PortAbsencesEleve>(
      (Ref ref) => AbsencesEleveSupabase(Supabase.instance.client),
    );

/// Les absences d'un eleve ou des eleves d'une seance ; relues apres chaque
/// geste (`lecturesApresGeste`).
final FutureProviderFamily<AbsencesLues, CibleAbsences> absencesEleveProvider =
    FutureProvider.autoDispose.family<AbsencesLues, CibleAbsences>(
      (Ref ref, CibleAbsences cible) =>
          ref.watch(portAbsencesEleveProvider).lire(cible),
    );
