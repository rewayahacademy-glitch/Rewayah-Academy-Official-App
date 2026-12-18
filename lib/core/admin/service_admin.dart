import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../matching/service_matching.dart';
import 'personnes_modifiees.dart';

/// Les compteurs de la grille de `ADM-01`, lus au serveur en un appel
/// (`indicateurs_direction`, H10-BIS du 18/12/2026).
///
/// Une donnee, une seule definition : chaque nombre est celui de la page que
/// sa case ouvre. Les deux compteurs d'avant les classes de
/// `indicateurs_admin()` (demandes de `matching_requests`, foyers sans
/// affectation individuelle) ne sont plus lus ; « Demandes à trancher » et
/// « Élèves à placer » lisent le nombre de leur page (`tableau_de_bord_page`).
///
/// **Le zero est une valeur comme une autre** : une case a zero reste, avec
/// son filet discret. Une exception : « Dossiers a valider », presque toujours
/// a zero depuis que les pieces des candidats sont comptees dans leur parcours
/// (H10-BIS), ne s'affiche que quand un dossier attend.
@immutable
class IndicateursAdmin {
  /// Cree un releve.
  const IndicateursAdmin({
    required this.dossiersAValider,
    required this.rapportsManquants,
    required this.incidents24h,
    required this.comptesEchus,
  });

  /// Lit la ligne rendue par `indicateurs_direction()`, ou, tant que la
  /// migration 20261218300000 n'est pas installee, par `indicateurs_admin()`.
  factory IndicateursAdmin.depuisJson(Map<String, dynamic> json) {
    int lire(String cle) => (json[cle] as num?)?.toInt() ?? 0;
    return IndicateursAdmin(
      dossiersAValider: json.containsKey('dossiers_a_valider')
          ? lire('dossiers_a_valider')
          : lire('dossiers_en_attente'),
      rapportsManquants: lire('rapports_manquants'),
      incidents24h: lire('incidents_24h'),
      comptesEchus: lire('comptes_echus'),
    );
  }

  /// Les personnes de « Dossiers a valider » : une piece en attente que le
  /// parcours des candidats ne compte pas deja (`dossiers_a_valider`).
  final int dossiersAValider;

  /// Seances terminees sans cahier de transmission.
  final int rapportsManquants;

  /// Seances en echec ou en absence sur les dernieres 24 heures.
  final int incidents24h;

  /// Comptes provisoires dont l'acces est echu (ADR-014).
  final int comptesEchus;
}

/// Le centre de commande et la file des demandes.
abstract interface class ServiceAdmin {
  /// Les compteurs de la grille, en une seule lecture.
  Future<IndicateursAdmin> indicateurs();

  /// La file de `ADM-06`, anciennete d'abord.
  Future<List<Demande>> demandesEnAttente();

  /// Tranche une demande. Un refus exige un motif, comme pour un dossier.
  ///
  /// L'effet metier est applique **en base** : l'affectation se clot, la regle
  /// se pose, le plafond change. L'ecran ne fait que rendre le verdict.
  Future<void> decider({
    required String demandeId,
    required bool accepte,
    String? motif,
  });
}

/// L'implementation reelle.
class ServiceAdminSupabase implements ServiceAdmin {
  /// Cree le service.
  const ServiceAdminSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<IndicateursAdmin> indicateurs() async {
    List<dynamic> reponse;
    try {
      reponse = await _client.rpc<List<dynamic>>('indicateurs_direction');
    } on PostgrestException catch (erreur) {
      // Fonction absente (migration H10-BIS pas encore installee) : les
      // compteurs d'avant, le temps de l'installer.
      if (erreur.code != 'PGRST202' && erreur.code != '42883') rethrow;
      reponse = await _client.rpc<List<dynamic>>('indicateurs_admin');
    }
    if (reponse.isEmpty) {
      throw StateError('aucun indicateur rendu');
    }
    return IndicateursAdmin.depuisJson(reponse.first as Map<String, dynamic>);
  }

  @override
  Future<List<Demande>> demandesEnAttente() async {
    final List<dynamic> reponse = await _client.rpc<List<dynamic>>(
      'demandes_en_attente',
    );
    return reponse
        .map(
          (dynamic ligne) => Demande.depuisJson(ligne as Map<String, dynamic>),
        )
        .toList();
  }

  @override
  Future<void> decider({
    required String demandeId,
    required bool accepte,
    String? motif,
  }) => _client.rpc<void>(
    'decider_demande',
    params: <String, dynamic>{
      'p_request_id': demandeId,
      'p_accepte': accepte,
      'p_motif': motif,
    },
  );
}

/// Le service d'administration employe par l'application.
final Provider<ServiceAdmin> serviceAdminProvider = Provider<ServiceAdmin>(
  (Ref ref) => ServiceAdminSupabase(Supabase.instance.client),
);

/// Les compteurs de la grille de `ADM-01`.
final FutureProvider<IndicateursAdmin> indicateursProvider =
    FutureProvider<IndicateursAdmin>((Ref ref) {
      ref.watch(personnesModifieesProvider);
      return ref.watch(serviceAdminProvider).indicateurs();
    });

/// La file de `ADM-06`.
final FutureProvider<List<Demande>> demandesProvider =
    FutureProvider<List<Demande>>(
      (Ref ref) => ref.watch(serviceAdminProvider).demandesEnAttente(),
    );
