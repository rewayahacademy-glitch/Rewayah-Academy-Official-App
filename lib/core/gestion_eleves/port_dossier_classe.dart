// GESTION-CLASSES, CL-E3 : le port de lecture du dossier d'une classe
// (`dossier_classe`) et des eleves conseilles pour elle
// (`eleves_conseilles_classe`), contrat CL-S2. Les ecrans codent contre cette
// interface ; le provider rend l'adaptateur Supabase ; les tests le
// remplacent par un faux.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'modeles_dossier_classe.dart';

/// La lecture du dossier d'une classe. Rien n'est calcule cote client.
abstract interface class PortDossierClasse {
  /// Le dossier de [classe], ou `null` quand elle n'existe pas.
  Future<DossierClasse?> lire(String classe);

  /// Les eleves sans classe conseilles pour [classe] (moteur inverse).
  Future<PageElevesConseilles> elevesConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  });
}

/// Le dossier servi par Supabase.
class DossierClasseSupabase implements PortDossierClasse {
  /// Cree l'adaptateur.
  const DossierClasseSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<DossierClasse?> lire(String classe) async => DossierClasse.depuisJson(
    await _client.rpc<Object?>(
      'dossier_classe',
      params: <String, dynamic>{'p_classe': classe},
    ),
  );

  @override
  Future<PageElevesConseilles> elevesConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  }) async => PageElevesConseilles.depuisJson(
    await _client.rpc<Object?>(
      'eleves_conseilles_classe',
      params: <String, dynamic>{
        'p_classe': classe,
        'p_curseur': curseur,
        'p_taille': taille,
      },
    ),
  );
}

/// Le port employe par l'application.
final Provider<PortDossierClasse> portDossierClasseProvider =
    Provider<PortDossierClasse>(
      (Ref ref) => DossierClasseSupabase(Supabase.instance.client),
    );

/// Le dossier d'une classe (une seule lecture, pas de relance en boucle).
final FutureProviderFamily<DossierClasse?, String> dossierClasseProvider =
    FutureProvider.autoDispose.family<DossierClasse?, String>(
      (Ref ref, String classe) =>
          ref.watch(portDossierClasseProvider).lire(classe),
      retry: (int _, Object _) => null,
    );

/// Ce que demande la liste des eleves conseilles : la classe, et le curseur
/// de la page.
typedef RequeteConseillesClasse = ({String classe, String? curseur});

/// Une page des eleves conseilles pour une classe.
final FutureProviderFamily<PageElevesConseilles, RequeteConseillesClasse>
elevesConseillesClasseProvider = FutureProvider.autoDispose
    .family<PageElevesConseilles, RequeteConseillesClasse>(
      (Ref ref, RequeteConseillesClasse r) => ref
          .watch(portDossierClasseProvider)
          .elevesConseilles(r.classe, curseur: r.curseur),
      retry: (int _, Object _) => null,
    );
