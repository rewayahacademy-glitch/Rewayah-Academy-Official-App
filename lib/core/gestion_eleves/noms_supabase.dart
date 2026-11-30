import 'package:supabase_flutter/supabase_flutter.dart';

import 'page_curseur.dart';
import 'port_noms.dart';
import 'reponse_geste.dart';

/// L'adaptateur des noms a verifier : `noms_a_verifier` et `corriger_nom`.
class NomsAVerifierSupabase implements PortNomsAVerifier {
  /// Cree l'adaptateur.
  const NomsAVerifierSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<LigneNomAVerifier>> lister({
    String? curseur,
    int taille = 50,
  }) async {
    final Object? r = await _client.rpc<Object?>(
      'noms_a_verifier',
      params: <String, dynamic>{'p_curseur': curseur, 'p_taille': taille},
    );
    return PageCurseur<LigneNomAVerifier>.depuisJson(
      r,
      LigneNomAVerifier.depuisJson,
    );
  }

  @override
  Future<ReponseGeste> corriger({
    required String profil,
    required String prenom,
    required String nom,
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'corriger_nom', <String, Object?>{
    'p_profil': profil,
    'p_prenom': prenom,
    'p_nom': nom,
    'p_motif': motif,
    'p_cle': cle,
  });
}
