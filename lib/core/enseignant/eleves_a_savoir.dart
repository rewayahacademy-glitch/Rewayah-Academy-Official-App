// Ce que l'enseignant a besoin de savoir de ses eleves avant d'entrer : un
// fait d'enseignement au plus par eleve, et la page ou la Classe reprend. Tout
// vient du serveur (`seance_eleves_a_savoir`, migration 20261226370500) ; rien
// n'est deduit ici. Un remplacant recoit les prenoms, sans aucun fait.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../presence/service_presence.dart' show presenceSeanceProvider;

/// La seule chose a savoir d'un eleve.
enum FaitEleve {
  /// Il n'a encore suivi aucune seance de la Classe.
  nouveau,

  /// Absent a la derniere seance tenue.
  absentDerniere,

  /// L'enseignant l'a note « a renforcer » a la derniere seance.
  aRenforcer,

  /// Son absence a cette seance est annoncee (migration 20261226402200) : la
  /// direction l'a notee. Dit aussi au remplacant.
  absentPrevenu;

  /// Lit le code du serveur ; `null` s'il est absent ou inconnu.
  static FaitEleve? depuisSql(Object? code) => switch (code) {
    'nouveau' => FaitEleve.nouveau,
    'absent_derniere' => FaitEleve.absentDerniere,
    'a_renforcer' => FaitEleve.aRenforcer,
    'absent_prevenu' => FaitEleve.absentPrevenu,
    _ => null,
  };
}

/// Un eleve attendu.
@immutable
class EleveASavoir {
  /// Cree l'eleve.
  const EleveASavoir({required this.id, required this.prenom, this.fait});

  /// Son identifiant de profil.
  final String id;

  /// Son prenom.
  final String prenom;

  /// La seule chose a savoir, ou `null` : son prenom suffit.
  final FaitEleve? fait;
}

/// La page ou la Classe reprend.
@immutable
class RepriseClasse {
  /// Cree la reprise.
  const RepriseClasse({
    required this.page,
    this.vueLe,
    this.sourate,
    this.sourateArabe,
  });

  /// La derniere page presentee.
  final int page;

  /// Quand elle l'a ete.
  final DateTime? vueLe;

  /// Le nom de sa sourate, en lettres latines.
  final String? sourate;

  /// Le nom de sa sourate, en arabe.
  final String? sourateArabe;
}

/// Les eleves d'une seance, dans l'ordre du serveur.
@immutable
class ElevesASavoir {
  /// Cree la reponse.
  const ElevesASavoir({
    required this.eleves,
    this.remplacement = false,
    this.pasDeCours = false,
    this.reprise,
  });

  /// Lit la reponse du serveur.
  factory ElevesASavoir.depuisJson(Map<String, dynamic> json) {
    final Object? r = json['reprise'];
    final Object? page = r is Map ? r['page'] : null;
    return ElevesASavoir(
      remplacement: json['remplacement'] == true,
      pasDeCours: json['pas_de_cours'] == true,
      eleves: <EleveASavoir>[
        for (final Object? e in json['eleves'] as List<Object?>)
          if (e is Map && e['eleve_id'] is String)
            EleveASavoir(
              id: e['eleve_id'] as String,
              prenom: (e['prenom'] as String? ?? '').trim(),
              fait: FaitEleve.depuisSql(e['fait']),
            ),
      ],
      reprise: r is Map && page is num
          ? RepriseClasse(
              page: page.toInt(),
              vueLe: DateTime.tryParse(r['vue_le'] as String? ?? ''),
              sourate: r['sourate'] as String?,
              sourateArabe: r['sourate_ar'] as String?,
            )
          : null,
    );
  }

  /// Ceux qui ont quelque chose a savoir d'abord.
  final List<EleveASavoir> eleves;

  /// Vrai pour un remplacant : aucun fait n'est donne.
  final bool remplacement;

  /// Tous les eleves ont prevenu de leur absence : pas de cours a donner.
  final bool pasDeCours;

  /// Ou la Classe reprend, ou `null`.
  final RepriseClasse? reprise;
}

/// La lecture des eleves d'une seance.
abstract interface class LectureElevesASavoir {
  /// Les eleves de [seanceId], pour l'enseignant qui l'assure.
  Future<ElevesASavoir> lire(String seanceId);

  /// Vrai quand la personne connectee est dans la salle de [seanceId], sur
  /// n'importe lequel de ses appareils.
  Future<bool> jeSuisEnSalle(String seanceId);
}

/// La lecture sur le serveur.
class LectureElevesASavoirSupabase implements LectureElevesASavoir {
  /// Cree l'adaptateur sur le client de l'application.
  const LectureElevesASavoirSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ElevesASavoir> lire(String seanceId) async => ElevesASavoir.depuisJson(
    await _client.rpc<Map<String, dynamic>>(
      'seance_eleves_a_savoir',
      params: <String, dynamic>{'p_session_id': seanceId},
    ),
  );

  @override
  Future<bool> jeSuisEnSalle(String seanceId) => _client.rpc<bool>(
    'seance_je_suis_en_salle',
    params: <String, dynamic>{'p_session_id': seanceId},
  );
}

/// Une absence annoncee d'un eleve de la Classe, sans son motif.
@immutable
class AbsenceDansLaClasse {
  /// Cree l'absence.
  const AbsenceDansLaClasse({
    required this.eleveId,
    required this.du,
    required this.au,
    this.enCours = false,
  });

  /// Lit une ligne du serveur ; `null` si elle ne se lit pas.
  static AbsenceDansLaClasse? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['eleve_id'];
    final DateTime? du = DateTime.tryParse('${json['du']}');
    final DateTime? au = DateTime.tryParse('${json['au']}');
    return id is String && du != null && au != null
        ? AbsenceDansLaClasse(
            eleveId: id,
            du: du,
            au: au,
            enCours: json['en_cours'] == true,
          )
        : null;
  }

  /// L'eleve.
  final String eleveId;

  /// Le premier jour, chez la famille.
  final DateTime du;

  /// Le dernier jour, compris.
  final DateTime au;

  /// Elle couvre maintenant.
  final bool enCours;
}

/// La lecture des absences annoncees d'une Classe (titulaire).
final Provider<Future<List<AbsenceDansLaClasse>> Function(String groupeId)?>
lectureAbsencesDeMaClasseProvider =
    Provider<Future<List<AbsenceDansLaClasse>> Function(String groupeId)?>(
      (Ref _) => null,
    );

/// Sur le serveur.
Future<List<AbsenceDansLaClasse>> absencesDeMaClasseSupabase(
  SupabaseClient client,
  String groupeId,
) async => <AbsenceDansLaClasse>[
  for (final Object? l in await client.rpc<List<dynamic>>(
    'absences_eleves_de_ma_classe',
    params: <String, dynamic>{'p_classe': groupeId},
  ))
    ?AbsenceDansLaClasse.depuisJson(l),
];

/// Les absences annoncees d'une Classe, la plus proche par eleve ; vide sans
/// port ou en erreur (la liste des eleves se lit alors comme avant).
final FutureProviderFamily<Map<String, AbsenceDansLaClasse>, String>
absencesDeMaClasseProvider = FutureProvider.autoDispose
    .family<Map<String, AbsenceDansLaClasse>, String>((
      Ref ref,
      String groupeId,
    ) async {
      final List<AbsenceDansLaClasse> l =
          await ref.watch(lectureAbsencesDeMaClasseProvider)?.call(groupeId) ??
          const <AbsenceDansLaClasse>[];
      return <String, AbsenceDansLaClasse>{
        for (final AbsenceDansLaClasse a in l.reversed) a.eleveId: a,
      };
    }, retry: (int _, Object _) => null);

/// Le port : absent hors production (demonstration, tests).
final Provider<LectureElevesASavoir?> lectureElevesASavoirProvider =
    Provider<LectureElevesASavoir?>((Ref _) => null);

/// Les eleves d'une seance ; `null` sans port. En erreur (reseau, refus,
/// fonction pas encore installee), la carte se contente des prenoms.
final FutureProviderFamily<ElevesASavoir?, String> elevesASavoirProvider =
    FutureProvider.family<ElevesASavoir?, String>(
      (Ref ref, String seanceId) async =>
          ref.watch(lectureElevesASavoirProvider)?.lire(seanceId),
      retry: (int _, Object _) => null,
    );

/// L'enseignant connecte est-il dans la salle ? Relu avec la presence des
/// eleves (toutes les 20 secondes). `null` : on ne sait pas, rien ne s'affirme.
final FutureProviderFamily<bool?, String> jeSuisEnSalleProvider = FutureProvider
    .autoDispose
    .family<bool?, String>((Ref ref, String seanceId) async {
      ref.watch(presenceSeanceProvider(seanceId));
      return ref.watch(lectureElevesASavoirProvider)?.jeSuisEnSalle(seanceId);
    }, retry: (int _, Object _) => null);
