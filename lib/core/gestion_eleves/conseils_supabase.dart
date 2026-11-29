import 'package:supabase_flutter/supabase_flutter.dart';

import 'page_curseur.dart';
import 'port_conseils.dart';

/// L'adaptateur des conseils (CONTRAT-V1 §3.4).
class ConseilsSupabase implements PortConseils {
  /// Cree l'adaptateur.
  const ConseilsSupabase(this._client);

  final SupabaseClient _client;

  Future<PageCurseur<Conseil>> _lire(
    String fonction,
    Map<String, Object?> params,
  ) async => PageCurseur<Conseil>.depuisJson(
    await _client.rpc<Object?>(fonction, params: params),
    Conseil.depuisJson,
  );

  @override
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
  }) => _lire('classes_conseillees', <String, Object?>{
    'p_eleve': eleve,
    'p_apprenant': apprenant,
    'p_curseur': curseur,
    'p_taille': taille,
  });

  @override
  Future<PageCurseur<Conseil>> enseignantsConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  }) => _lire('enseignants_conseilles', <String, Object?>{
    'p_groupe': classe,
    'p_curseur': curseur,
    'p_taille': taille,
  });

  @override
  Future<PageCurseur<Conseil>> profilsSemblables({
    String? eleve,
    String? apprenant,
    Map<String, Object?> filtre = const <String, Object?>{},
    String? curseur,
    int taille = 50,
  }) => _lire('profils_semblables', <String, Object?>{
    'p_eleve': eleve,
    'p_apprenant': apprenant,
    'p_filtre': filtre,
    'p_curseur': curseur,
    'p_taille': taille,
  });
}
