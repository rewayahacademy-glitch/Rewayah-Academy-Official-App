// SOCLE TEMPORAIRE (V1-E-ELEVES-FAMILLES-B, 29/11/2026) : suit CONTRAT-V1
// §3.3 et §4.3, limite aux deux gestes que le dossier de l'eleve appelle
// (placer, retirer d'une classe). A la fusion du socle de
// `V1-E-BARRE-INSCRIPTIONS`, garder SA version (interface complete).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reponse_geste.dart';

/// Le placement d'un eleve dans une classe.
abstract interface class PortPlacement {
  /// `placer_eleve`.
  Future<ReponseGeste> placer(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  });

  /// `retirer_de_classe`.
  Future<ReponseGeste> retirerDeClasse(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class PlacementSupabase implements PortPlacement {
  /// Cree l'adaptateur.
  const PlacementSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ReponseGeste> placer(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'placer_eleve', <String, Object?>{
    'p_eleve': eleve,
    'p_classe': classe,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retirerDeClasse(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'retirer_de_classe', <String, Object?>{
    'p_eleve': eleve,
    'p_classe': classe,
    'p_motif': motif,
    'p_cle': cle,
  });
}

/// Le port du placement.
final Provider<PortPlacement> portPlacementProvider = Provider<PortPlacement>(
  (Ref ref) => PlacementSupabase(Supabase.instance.client),
);
