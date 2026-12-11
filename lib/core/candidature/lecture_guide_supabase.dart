// C4 CANDIDATS (03/12/2026) : l'adaptateur Supabase de l'état de lecture du
// guide de l'enseignant (`PortLectureGuide`), sur les RPC
// `public.guide_lecture_etat()` et `public.marquer_guide_lu()` de
// `20261210213000_c4_guide_lectures.sql`.
//
// Une fonction que le serveur ne connaît pas encore (migration non installée)
// est une capacité indisponible : la carte du guide reste, sans pastille.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/candidature/lettre/port_lecture_guide.dart';
import '../capacites/capacite_indisponible.dart';

/// La RPC de lecture de l'état.
const String fonctionEtatGuide = 'guide_lecture_etat';

/// La RPC qui compte une ouverture.
const String fonctionMarquerGuide = 'marquer_guide_lu';

/// Un appel RPC injectable (tests) ; en production, `client.rpc`.
typedef AppelLectureGuide = Future<Object?> Function(String fonction);

/// L'état de lecture servi par Supabase.
class LectureGuideSupabase implements PortLectureGuide {
  /// Crée l'adaptateur sur le client de l'application.
  LectureGuideSupabase(SupabaseClient client)
    : _rpc = ((String fonction) => client.rpc<Object?>(fonction));

  /// Crée l'adaptateur sur un appel injecté (tests).
  LectureGuideSupabase.avecAppel(this._rpc);

  final AppelLectureGuide _rpc;

  Future<EtatLectureGuide> _appel(String fonction) async {
    final Object? brut;
    try {
      brut = await _rpc(fonction);
    } on PostgrestException catch (e) {
      // PGRST202 : fonction absente du cache de schéma ; 42883 : fonction
      // inconnue de la base. La migration n'est pas encore installée.
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const CapaciteIndisponible(dependanceLectureGuide);
      }
      rethrow;
    }
    if (brut is! Map) {
      throw const FormatException('guide : objet attendu');
    }
    return EtatLectureGuide.depuisJson(Map<String, dynamic>.from(brut));
  }

  @override
  Future<EtatLectureGuide> etat() => _appel(fonctionEtatGuide);

  @override
  Future<EtatLectureGuide> marquerLu() => _appel(fonctionMarquerGuide);
}
