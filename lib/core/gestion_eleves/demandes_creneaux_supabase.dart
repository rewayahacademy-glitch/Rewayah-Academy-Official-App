import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_demandes_creneaux.dart';
import 'reponse_geste.dart';

/// L'adaptateur des demandes de creneaux (CY-E1, serveur CY-S1). Aucun calcul
/// ici : le serveur lit, compte, regroupe et decide.
class DemandesCreneauxSupabase implements PortDemandesCreneaux {
  /// Cree l'adaptateur.
  const DemandesCreneauxSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ReponseGeste> contreProposer(
    String demande, {
    required List<int> jours,
    required int heure,
    required String? fuseau,
    required String motif,
    required String cle,
    int minute = 0,
  }) => appelerGeste(_client, 'contre_proposer', <String, Object?>{
    'p_demande': demande,
    'p_creneau': <String, Object?>{
      'jours': jours,
      'heure': heure,
      // CY-S2 : la minute (15, 30 ou 45 ; absente = 0). Un serveur d'avant
      // CY-S2 l'ignorerait : CY-S2 et CY-E2 s'installent ensemble.
      if (minute != 0) 'minute': minute,
      'fuseau': ?fuseau,
    },
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> fermer(
    String demande, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'fermer_demande', <String, Object?>{
    'p_demande': demande,
    'p_motif': motif,
    'p_cle': cle,
  });
}
