// ABSENCE-PERIODE (11/12/2026) : les adaptateurs Supabase de l'absence
// annoncee sur une periode, sur les RPC `mes_absences_periode`,
// `declarer_absence_periode`, `ecourter_absence_periode`,
// `annuler_absence_periode` et `absences_enseignants_direction` (migration
// 20261211294700). Le serveur decide de tout ; l'adaptateur traduit ses
// reponses et ses refus, il ne calcule rien.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../calendrier/port_calendrier.dart' show jourVersSql;
import 'port_absences_periode.dart';

/// Appelle [rpc] et traduit un refus du serveur en [AbsenceRefusee].
Future<Object?> _appeler(
  SupabaseClient client,
  String rpc,
  Map<String, dynamic> params,
) async {
  try {
    return await client.rpc<Object?>(rpc, params: params);
  } on PostgrestException catch (e) {
    throw AbsenceRefusee(motifAbsenceRefusee(e.message, code: e.code));
  }
}

/// Les absences de l'enseignant servies par Supabase.
class AbsencesPeriodeSupabase implements PortAbsencesPeriode {
  /// Cree l'adaptateur sur le client de l'application.
  const AbsencesPeriodeSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<MesAbsencesPeriode> lire() async {
    final Object? brut = await _client.rpc<Object?>('mes_absences_periode');
    final MesAbsencesPeriode? lecture = mesAbsencesPeriodeDepuisJson(brut);
    if (lecture == null) {
      throw const FormatException('mes_absences_periode illisible');
    }
    return lecture;
  }

  @override
  Future<void> declarer({
    required DateTime depart,
    required DateTime retour,
    required String cle,
  }) => _appeler(_client, 'declarer_absence_periode', <String, dynamic>{
    'p_depart': jourVersSql(depart),
    'p_retour': jourVersSql(retour),
    'p_cle_idempotence': cle,
  });

  @override
  Future<void> ecourter({required String id, required DateTime retour}) =>
      _appeler(_client, 'ecourter_absence_periode', <String, dynamic>{
        'p_absence_id': id,
        'p_retour': jourVersSql(retour),
      });

  @override
  Future<void> annuler(String id) => _appeler(
    _client,
    'annuler_absence_periode',
    <String, dynamic>{'p_absence_id': id},
  );
}

/// La lecture de la direction servie par Supabase.
class AbsencesDirectionSupabase implements PortAbsencesDirection {
  /// Cree l'adaptateur sur le client de l'application.
  const AbsencesDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<List<AbsencePeriode>> lister() async {
    final Object? brut = await _client.rpc<Object?>(
      'absences_enseignants_direction',
    );
    return absencesPeriodeDepuisJson(brut is Map ? brut['absences'] : null);
  }
}
