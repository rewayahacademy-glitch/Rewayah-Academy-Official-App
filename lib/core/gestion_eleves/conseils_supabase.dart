import 'package:supabase_flutter/supabase_flutter.dart';

import 'page_curseur.dart';
import 'port_conseils.dart';

/// L'adaptateur des conseils (CONTRAT-V1 §3.4).
class ConseilsSupabase implements PortConseils {
  /// Cree l'adaptateur.
  const ConseilsSupabase(this._client);

  final SupabaseClient _client;

  /// `classes_conseillees` rend `lignes`, `meta.compte.total` et
  /// `page.curseur_suivant` (MOTEURS.md §7) : on les range dans une page.
  Future<PageCurseur<Conseil>> _lire(
    String fonction,
    Map<String, Object?> params,
  ) async {
    final Object? brut = await _client.rpc<Object?>(fonction, params: params);
    if (brut is! Map) throw const FormatException('Conseils illisibles');
    final Object? page = brut['page'];
    final Object? meta = brut['meta'];
    final Object? compte = meta is Map ? meta['compte'] : null;
    final PageCurseur<Conseil> lues = PageCurseur<Conseil>.depuisJson(
      brut,
      Conseil.depuisJson,
    );
    return PageCurseur<Conseil>(
      lignes: lues.lignes,
      total: compte is Map && compte['total'] is num
          ? (compte['total'] as num).toInt()
          : lues.lignes.length,
      suivant: page is Map && page['curseur_suivant'] is String
          ? page['curseur_suivant'] as String
          : null,
      taille: page is Map && page['taille'] is num
          ? (page['taille'] as num).toInt()
          : lues.lignes.length,
    );
  }

  @override
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
  }) => _lire('classes_conseillees', <String, Object?>{
    'p_eleve_id': eleve,
    'p_apprenant_id': apprenant,
    'p_mode': 'placement',
    'p_curseur': curseur,
    'p_taille': taille,
  });

  @override
  Future<PageCurseur<Conseil>> enseignantsConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  }) => _lire('enseignants_conseilles', <String, Object?>{
    'p_classe_id': classe,
    'p_curseur': curseur,
    'p_taille': taille,
  });

  @override
  Future<EnseignantsDuCreneau> enseignantsPourCreneau(
    Map<String, Object?> projet, {
    int taille = 20,
  }) async => EnseignantsDuCreneau.depuisJson(
    await _client.rpc<Object?>(
      'enseignants_conseilles',
      params: <String, Object?>{
        'p_projet': projet,
        'p_options': <String, Object?>{
          'bandes': <String>['conseille', 'possible'],
        },
        'p_taille': taille,
      },
    ),
  );

  @override
  Future<PageCurseur<Conseil>> profilsSemblables({
    String? eleve,
    String? apprenant,
    Map<String, Object?> filtre = const <String, Object?>{},
    String? curseur,
    int taille = 50,
  }) => _lire('profils_semblables', <String, Object?>{
    'p_eleve_id': eleve,
    'p_apprenant_id': apprenant,
    'p_options': filtre,
    'p_curseur': curseur,
    'p_taille': taille,
  });
}
