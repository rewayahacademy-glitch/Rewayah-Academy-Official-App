import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Une valeur de `app_config`, telle que les reglages de la direction la lisent.
///
/// **Le defaut de plateforme, jamais une exception de profil.** Certaines de
/// ces cles (`session_duration_minutes`, `max_students_per_teacher`...) ont
/// deja une surcharge par profil sous Operations > Regles individuelles
/// (`rule_overrides`, `core/regles/service_regles.dart`). Ce service n'y touche
/// pas : il edite uniquement la valeur qui s'applique quand aucune surcharge
/// n'existe -- deux natures differentes, deux routes canoniques, jamais le meme
/// reglage a deux endroits.
@immutable
class ValeurConfig {
  /// Cree une valeur lue.
  const ValeurConfig({required this.cle, required this.valeur});

  /// Lit une ligne de `app_config`.
  factory ValeurConfig.depuisJson(Map<String, dynamic> json) =>
      ValeurConfig(cle: json['key'] as String, valeur: json['value']);

  /// La cle, telle que la base la connait.
  final String cle;

  /// La valeur brute (`jsonb`) : un entier ou un booleen selon la cle.
  final Object? valeur;

  /// La valeur lue comme un entier. Se replie sur zero -- une cle jamais
  /// seedee ne doit pas faire planter l'ecran, seulement afficher un defaut
  /// visiblement suspect.
  int get versEntier => switch (valeur) {
    final num n => n.toInt(),
    _ => 0,
  };

  /// La valeur lue comme un booleen.
  bool get versBooleen => valeur == true;
}

/// Lecture et ecriture directe de `app_config` (admin uniquement -- RLS
/// `app_config_admin_read`/`app_config_admin_update`, migration `0001`).
///
/// **Jamais par RPC** : contrairement a `video_config` (Classe en ligne, qui
/// n'a pas encore de fonction d'ecriture), `app_config` porte deja les trois
/// policies admin directement sur la table.
abstract interface class ServiceConfiguration {
  /// Les valeurs actuelles des [cles] demandees, dans l'ordre demande.
  Future<List<ValeurConfig>> lire(List<String> cles);

  /// Ecrit une valeur. Le trigger `app_config_history` journalise l'ancienne
  /// valeur automatiquement -- rien a faire ici pour l'historique.
  Future<void> ecrire(String cle, Object valeur);
}

/// L'implementation reelle.
class ServiceConfigurationSupabase implements ServiceConfiguration {
  /// Cree le service.
  const ServiceConfigurationSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async {
    final List<Map<String, dynamic>> lignes = await _client
        .from('app_config')
        .select()
        .inFilter('key', cles);
    final Map<String, ValeurConfig> parCle = <String, ValeurConfig>{
      for (final Map<String, dynamic> ligne in lignes)
        (ligne['key'] as String): ValeurConfig.depuisJson(ligne),
    };
    // L'ordre demande, jamais celui rendu par postgrest : une cle jamais
    // seedee ne doit pas disparaitre silencieusement de l'ecran.
    return <ValeurConfig>[
      for (final String cle in cles)
        parCle[cle] ?? ValeurConfig(cle: cle, valeur: null),
    ];
  }

  @override
  Future<void> ecrire(String cle, Object valeur) async {
    final List<Map<String, dynamic>> ecrites = await _client
        .from('app_config')
        .update(<String, dynamic>{
          'value': valeur,
          'updated_by': _client.auth.currentUser?.id,
        })
        .eq('key', cle)
        .select('key');
    // Aucune ligne touchee (cle absente, droit perdu) : jamais une reussite.
    if (ecrites.isEmpty) {
      throw PostgrestException(
        message: 'reglage $cle non ecrit',
        code: 'P0002',
      );
    }
  }
}

/// Le service de configuration employe par l'application.
final Provider<ServiceConfiguration> serviceConfigurationProvider =
    Provider<ServiceConfiguration>(
      (Ref ref) => ServiceConfigurationSupabase(Supabase.instance.client),
    );

/// La devise de reference de l'academie (`app_config`), pour dire un montant
/// de reglage en unite de la devise.
const String cleDeviseReference = 'devise_reference';

/// Les defauts d'Academie de l'observation par les tuteurs.
///
/// **Aucun ecran de Configuration ne les edite aujourd'hui**, et cette liste ne
/// les y inscrit pas : elle sert a les LIRE, pour qu'un groupe personnalise
/// puisse afficher honnetement ce dont il herite. Le reglage par groupe, lui,
/// passe par `definir_politique_observation_groupe` depuis Operations >
/// Groupes -- deux natures differentes, jamais le meme reglage a deux endroits.
const List<String> clesObservation = <String>[
  'observation.policy_version',
  'observation.max_visits_per_session',
  'observation.max_total_seconds',
  'observation.max_seconds_per_visit',
];

/// L'effacement de nuit des fichiers dont la duree est passee est-il allume ?
const String cleEffacementActif = 'conservation.effacement_actif';

/// Ce que l'effacement a devant lui (`effacement_etat`,
/// `20261226200000_effacement_pieces_identite.sql`).
typedef EtatEffacement = ({int dus, int attenteTropLongue});

/// L'etat de l'effacement ; `null` : serveur d'avant ce lot, la ligne n'est pas
/// montree.
final FutureProvider<EtatEffacement?> etatEffacementProvider =
    FutureProvider<EtatEffacement?>((Ref ref) async {
      try {
        final Map<String, dynamic> lu = await Supabase.instance.client
            .rpc<Map<String, dynamic>>('effacement_etat');
        return (
          dus: (lu['aEffacer'] as num).toInt(),
          attenteTropLongue: (lu['enAttenteTropLongue'] as num).toInt(),
        );
      } on PostgrestException catch (e) {
        if (e.code == 'PGRST202') return null;
        rethrow;
      }
    });
