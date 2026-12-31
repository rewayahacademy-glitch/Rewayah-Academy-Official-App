// La derniere lecon envoyee d'un eleve (`lecon_du_jour`) : lui, a tout age, et
// sa famille l'ouvrent deja coloriee (cahier par eleve, valide par le directeur
// le 25/12/2026).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'passage_cahier.dart';
import 'port_point_seance.dart' show ReponsePoint;

/// Une lecon a relire, ou a rattraper.
@immutable
class LeconDuJour {
  /// Cree la lecon.
  const LeconDuJour({
    required this.seanceId,
    required this.debut,
    required this.passages,
    this.classe,
    this.reponse,
    this.remarques = const <RemarquePoint>{},
    this.aRattraper = false,
    this.reviseeLe,
  });

  /// Relit la reponse du serveur ; `null` sans lecon, ou quand aucun passage ne
  /// se lit dans cette version de l'application.
  static LeconDuJour? depuis(Object? brut) {
    if (brut is! Map) return null;
    final DateTime? debut = DateTime.tryParse('${brut['debut']}');
    final List<PassageCahier> passages = passagesComplets(
      PassageCahier.liste(brut['passages']),
    );
    if (brut['session_id'] is! String || debut == null || passages.isEmpty) {
      return null;
    }
    return LeconDuJour(
      seanceId: brut['session_id'] as String,
      debut: debut.toLocal(),
      classe: brut['classe'] as String?,
      reponse: ReponsePoint.depuis(brut['reponse']),
      remarques: RemarquePoint.liste(brut['remarques']),
      aRattraper: brut['a_rattraper'] == true,
      passages: passages,
      reviseeLe: DateTime.tryParse('${brut['revisee_le']}')?.toLocal(),
    );
  }

  /// La seance.
  final String seanceId;

  /// Son debut.
  final DateTime debut;

  /// Le nom de la classe.
  final String? classe;

  /// « A suivi » ou « A renforcer » ; nulle pour un cours manque, et pour le
  /// compte d'un enfant de 6 a 9 ans.
  final ReponsePoint? reponse;

  /// Ce qui est a renforcer.
  final Set<RemarquePoint> remarques;

  /// Vrai : l'eleve n'a pas suivi ce cours, ou pas en entier.
  final bool aRattraper;

  /// Ses passages, dans l'ordre : la lecon, une revision.
  final List<PassageCahier> passages;

  /// La derniere fois qu'il a dit l'avoir revisee, ou rattrapee.
  final DateTime? reviseeLe;
}

/// La lecture de la lecon, et « J'ai revise ».
abstract interface class PortLecon {
  /// La derniere lecon de [eleveId] ; `null` s'il n'y en a pas, ou si le serveur
  /// ne l'ouvre pas a cette personne.
  Future<LeconDuJour?> lire(String eleveId);

  /// L'eleve l'a revisee, ou le cours manque est rattrape ; [revisee] faux : il
  /// revient sur ce qu'il a dit. Rend la lecon relue.
  Future<LeconDuJour?> direRevisee(
    String seanceId,
    String eleveId, {
    bool revisee = true,
  });
}

/// Le port reel.
class LeconSupabase implements PortLecon {
  /// Cree le port.
  const LeconSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<LeconDuJour?> lire(String eleveId) async {
    try {
      return LeconDuJour.depuis(
        await _client.rpc<Object?>(
          'lecon_du_jour',
          params: <String, Object?>{'p_eleve_id': eleveId},
        ),
      );
    } on PostgrestException catch (e) {
      // Pas ouverte a cette personne, ou serveur d'avant : rien a montrer.
      if (const <String>{'42501', 'PGRST202', '42883'}.contains(e.code)) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<LeconDuJour?> direRevisee(
    String seanceId,
    String eleveId, {
    bool revisee = true,
  }) async => LeconDuJour.depuis(
    await _client.rpc<Object?>(
      'lecon_revisee',
      params: <String, Object?>{
        'p_session_id': seanceId,
        'p_eleve_id': eleveId,
        'p_revisee': revisee,
      },
    ),
  );
}

/// Le port : absent tant que `main.dart` ne le pose pas.
final Provider<PortLecon?> portLeconProvider = Provider<PortLecon?>(
  (Ref _) => null,
);

/// La derniere lecon d'un eleve ; `null` sans port.
final FutureProviderFamily<LeconDuJour?, String> leconDuJourProvider =
    FutureProvider.family<LeconDuJour?, String>(
      (Ref ref, String eleveId) async =>
          ref.watch(portLeconProvider)?.lire(eleveId),
      retry: (int _, Object _) => null,
    );
