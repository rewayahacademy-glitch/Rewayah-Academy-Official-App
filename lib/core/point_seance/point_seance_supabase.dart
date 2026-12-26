// L'adaptateur Supabase (migration 20261211294000). Le serveur porte les gardes
// et tous les calculs ; l'adaptateur appelle et traduit les refus.

import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_delais.dart';
import 'passage_cahier.dart';
import 'port_point_seance.dart';

/// Le point de fin de seance servi par Supabase.
class PointSeanceSupabase implements PortPointSeance {
  /// Cree l'adaptateur.
  const PointSeanceSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PointSeance?> lire(String seanceId) async {
    Future<Object?> lecture(String fonction) => _client
        .rpc<Object?>(
          fonction,
          params: <String, Object?>{'p_session_id': seanceId},
        )
        .timeout(AppDelais.envoiMax);
    try {
      try {
        return PointSeance.depuisLecture(await lecture('cahier_lire'));
      } on PostgrestException catch (e) {
        // Le serveur n'a pas encore les passages : le point seul se lit.
        if (e.code != 'PGRST202' && e.code != '42883') rethrow;
        return PointSeance.depuisLecture(await lecture('point_seance_lire'));
      }
    } on PostgrestException catch (e) {
      if (!passager(e.code)) rethrow;
      throw const EchecPointSeance(RefusPoint.reseau);
    } on Object {
      // Rien n'est arrive du serveur : une panne, jamais un refus.
      throw const EchecPointSeance(RefusPoint.reseau);
    }
  }

  @override
  Future<PointSeance?> envoyer(
    String seanceId,
    Map<String, ReponsePoint> reponses, {
    String? note,
    int? pageArret,
    String? envoiId,
    bool correction = false,
    Map<String, List<PassageCahier>> passages =
        const <String, List<PassageCahier>>{},
    Map<String, Set<RemarquePoint>> remarques =
        const <String, Set<RemarquePoint>>{},
  }) async {
    final Map<String, Object?> point = <String, Object?>{
      'p_session_id': seanceId,
      'p_reponses': <String, String>{
        for (final MapEntry<String, ReponsePoint> e in reponses.entries)
          e.key: e.value.code,
      },
      'p_note': note,
      'p_page_arret': pageArret,
    };
    try {
      if (envoiId != null) {
        return PointSeance.depuisLecture(
          await _client.rpc<Object?>(
            'cahier_envoyer',
            params: <String, Object?>{
              ...point,
              'p_envoi': envoiId,
              'p_correction': correction,
              'p_passages': passagesEnJson(passages),
              'p_remarques': remarquesEnJson(remarques),
            },
          ),
        );
      }
      return PointSeance.depuisLecture(
        await _client.rpc<Object?>('point_seance_envoyer', params: point),
      );
    } on PostgrestException catch (e) {
      throw EchecPointSeance(refusDepuis(e.code, e.message));
    } on SocketException {
      throw const EchecPointSeance(RefusPoint.reseau);
    } on TimeoutException {
      throw const EchecPointSeance(RefusPoint.reseau);
    } on AuthException {
      throw const EchecPointSeance(RefusPoint.reseau);
    }
  }

  @override
  Future<void> corrigerPresence(
    String seanceId, {
    required String eleveId,
    required String motif,
  }) async {
    try {
      await _client
          .rpc<void>(
            'point_presence_corriger',
            params: <String, Object?>{
              'p_session_id': seanceId,
              'p_eleve': eleveId,
              'p_motif': motif,
            },
          )
          .timeout(AppDelais.envoiMax);
    } on PostgrestException catch (e) {
      throw EchecPointSeance(refusDepuis(e.code, e.message));
    } on Object {
      throw const EchecPointSeance(RefusPoint.reseau);
    }
  }

  /// Le motif d'un refus du serveur.
  static RefusPoint refusDepuis(String? code, String message) {
    if (code == '42501') return RefusPoint.refuse;
    if (message.contains('point_seance_eleve_tire_sans_reponse')) {
      return RefusPoint.eleveTireSansReponse;
    }
    if (message.contains('point_seance_delai_depasse')) {
      return RefusPoint.delaiDepasse;
    }
    if (message.contains('point_seance_seance_non_tenue')) {
      return RefusPoint.seanceNonTenue;
    }
    if (message.contains('point_seance_aucun_present')) {
      return RefusPoint.aucunPresent;
    }
    if (message.contains('point_seance_deja_close')) {
      return RefusPoint.dejaClose;
    }
    if (message.contains('presence_deja_decidee')) {
      return RefusPoint.presenceDecidee;
    }
    if (message.contains('point_seance_page_hors_coran')) {
      return RefusPoint.pageHorsCoran;
    }
    if (message.contains('point_seance_eleve_absent') ||
        message.contains('point_seance_reponse_inconnue')) {
      return RefusPoint.presentsChanges;
    }
    if (message.contains('point_seance_deja_envoye')) {
      return RefusPoint.dejaEnvoye;
    }
    return passager(code) ? RefusPoint.reseau : RefusPoint.autre;
  }

  /// Une panne passagere (serveur occupe, connexion a sa base perdue, session
  /// a renouveler), a l'inverse d'un refus : l'envoi repartira seul.
  static bool passager(String? code) {
    if (code == null || code.isEmpty) return true;
    final int? http = int.tryParse(code);
    if (http != null && code.length == 3) {
      return http == 401 || http == 408 || http == 429 || http >= 500;
    }
    // PGRST202, 42883 : le serveur n'a pas (encore) la fonction. L'ancien
    // chemin recouvrirait sans le dire le cahier d'un autre appareil.
    return code == 'PGRST202' ||
        code == '42883' ||
        code.startsWith('PGRST00') ||
        code.startsWith('PGRST30') ||
        const <String>['08', '40', '53', '55', '57', '58'].any(code.startsWith);
  }

  @override
  Future<List<PointAFaire>> aFaire() async {
    final Object? lecture = await _client.rpc<Object?>('points_seance_a_faire');
    return <PointAFaire>[
      for (final Object? e in lecture as List<Object?>? ?? const <Object?>[])
        if (e is Map && DateTime.tryParse('${e['debut']}') != null)
          PointAFaire(
            seanceId: '${e['session_id']}',
            groupeId: e['groupe_id'] as String?,
            classe: e['classe'] as String? ?? '',
            debut: DateTime.parse('${e['debut']}').toLocal(),
          ),
    ];
  }

  @override
  Future<EtatsPoints> etats() async {
    try {
      return EtatsPoints.depuisLecture(
        await _client.rpc<Object?>('mes_etats_points_seance'),
      );
    } on PostgrestException catch (e) {
      // Fonction pas encore installee : la liste des points a faire suffit a
      // ouvrir le point plutot que le cahier.
      if (e.code != 'PGRST202' && e.code != '42883') rethrow;
      return EtatsPoints(
        seances: <String, EtatPoint>{
          for (final PointAFaire p in await aFaire())
            p.seanceId: EtatPoint.aEcrire,
        },
      );
    }
  }

  @override
  Future<HistoriqueSeances?> historique(String eleveId) async {
    try {
      final Object? lecture = await _client.rpc<Object?>(
        'historique_seances_eleve',
        params: <String, Object?>{'p_eleve_id': eleveId},
      );
      return HistoriqueSeances.depuisLecture(lecture);
    } on PostgrestException catch (e) {
      // Le serveur ne l'ouvre pas a cette personne (le compte d'un enfant de
      // 6 a 9 ans : son tuteur le lit) : rien a montrer, pas une panne.
      if (e.code == '42501') return null;
      rethrow;
    }
  }
}
