// H20 (directeur, 18/12/2026 : « [un candidat] que je pense Gambien mais le
// systeme lit son pays "Costa-Rica" ») : la ville choisie et le pays declare
// disent la meme chose.
//
// L'ecart se calcule au serveur, une fois (`private.ecart_ville_pays`,
// migration 20261219700000) : le pays de la ville retenue (ou, sans ville, le
// pays du fuseau de la candidature) compare au pays declare. Ce fichier ne fait
// que le lire et porter la reponse « Oui, c'est ma ville » : il ne corrige
// jamais une ville a la place de la personne (regles 3 et 4 du directeur).

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../domain/enums.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import 'lieu.dart';

/// L'ecart entre la ville d'une personne et le pays qu'elle a declare, tel que
/// le serveur le calcule.
@immutable
class EcartVillePays {
  /// Cree l'ecart.
  const EcartVillePays({
    required this.paysDeclare,
    required this.paysVille,
    required this.parLaVille,
    required this.ecart,
    required this.aCorriger,
    this.villeId,
    this.ville,
    this.villeAr,
    this.confirmeLe,
  });

  /// Lit la reponse de `mon_ecart_ville_pays` ou de
  /// `ecart_ville_pays_direction`, ou `null`.
  static EcartVillePays? lire(Object? brut) {
    if (brut is! Map) return null;
    final Object? ecart = brut['ecart'];
    final Object? aCorriger = brut['a_corriger'];
    if (ecart is! bool || aCorriger is! bool) return null;
    String? texte(String cle) {
      final Object? v = brut[cle];
      return v is String && v.isNotEmpty ? v : null;
    }

    final Object? villeId = brut['ville_id'];
    final String? confirme = texte('confirme_le');
    return EcartVillePays(
      paysDeclare: texte('pays_declare'),
      paysVille: texte('pays_ville'),
      parLaVille: brut['source'] != 'fuseau',
      ecart: ecart,
      aCorriger: aCorriger,
      villeId: villeId is int ? villeId : null,
      ville: texte('ville'),
      villeAr: texte('ville_ar'),
      confirmeLe: confirme == null ? null : DateTime.tryParse(confirme),
    );
  }

  /// Le pays declare (ISO 3166-1 alpha-2), ou `null`.
  final String? paysDeclare;

  /// Le pays de la ville (ou, sans ville, du fuseau), ou `null`.
  final String? paysVille;

  /// Vrai quand le pays vient de la ville choisie ; faux quand, faute de
  /// ville, il vient du fuseau de la candidature.
  final bool parLaVille;

  /// Vrai quand les deux pays different.
  final bool ecart;

  /// Vrai quand l'ecart n'est ni corrige ni confirme : la ligne se montre.
  final bool aCorriger;

  /// La ville retenue (liste des villes), ou `null` sans ville.
  final int? villeId;

  /// Le nom latin de la ville, ou `null`.
  final String? ville;

  /// Le nom arabe de la ville, quand la liste en donne un.
  final String? villeAr;

  /// La date de la reponse « Oui, c'est ma ville », quand elle vaut encore.
  final DateTime? confirmeLe;

  /// Vrai quand la personne a confirme sa ville hors du pays declare.
  bool get confirme => ecart && confirmeLe != null;
}

/// L'acces aux fonctions de l'ecart.
abstract interface class PortVillePays {
  /// Les villes du pays [paysCode] dont le nom commence par [texte].
  Future<List<Ville>> rechercherDansLePays(String texte, String paysCode);

  /// L'ecart de la personne connectee, ou `null` (famille, aucun ecart lisible).
  Future<EcartVillePays?> monEcart();

  /// « Oui, c'est ma ville » : enregistre la ville [villeId] si elle n'est pas
  /// deja celle de la personne, puis ecrit la reponse pour [paysDeclare].
  Future<ResultatVille> confirmer(int villeId, {String? paysDeclare});

  /// L'ecart de la personne d'une candidature, lu par la direction.
  Future<EcartVillePays?> ecartDuDossier(String candidatureId);
}

/// Sans serveur : aucun ecart, aucune ville.
class VillePaysAbsent implements PortVillePays {
  /// Cree le port vide.
  const VillePaysAbsent();

  @override
  Future<List<Ville>> rechercherDansLePays(
    String texte,
    String paysCode,
  ) async => const <Ville>[];

  @override
  Future<EcartVillePays?> monEcart() async => null;

  @override
  Future<ResultatVille> confirmer(int villeId, {String? paysDeclare}) async =>
      const ResultatVille(disponibilitesARelire: false);

  @override
  Future<EcartVillePays?> ecartDuDossier(String candidatureId) async => null;
}

/// L'adaptateur Supabase (migration 20261219700000_h20_ville_pays).
class VillePaysSupabase implements PortVillePays {
  /// Cree l'adaptateur.
  const VillePaysSupabase(this._client);

  final SupabaseClient _client;

  /// PGRST202 et 42883 : la fonction n'est pas encore installee.
  static bool _absente(PostgrestException e) =>
      e.code == 'PGRST202' || e.code == '42883';

  @override
  Future<List<Ville>> rechercherDansLePays(
    String texte,
    String paysCode,
  ) async {
    final Object? brut = await _client.rpc<Object?>(
      'rechercher_villes',
      params: <String, dynamic>{
        'p_texte': texte,
        'p_pays': paysCode,
        'p_limite': 12,
      },
    );
    if (brut is! List<dynamic>) return const <Ville>[];
    return <Ville>[for (final dynamic ligne in brut) ?Ville.lire(ligne)];
  }

  @override
  Future<EcartVillePays?> monEcart() async {
    try {
      return EcartVillePays.lire(
        await _client.rpc<Object?>('mon_ecart_ville_pays'),
      );
    } on PostgrestException catch (e) {
      if (_absente(e)) return null;
      rethrow;
    }
  }

  @override
  Future<ResultatVille> confirmer(int villeId, {String? paysDeclare}) async {
    Object? brut;
    try {
      brut = await _client.rpc<Object?>(
        'confirmer_ma_ville',
        params: <String, dynamic>{
          'p_ville_id': villeId,
          'p_pays_declare': paysDeclare,
        },
      );
    } on PostgrestException catch (e) {
      if (!_absente(e)) rethrow;
      // Tant que la fonction n'est pas installee, la ville s'enregistre
      // quand meme : le choix de la personne n'est jamais perdu.
      brut = await _client.rpc<Object?>(
        'enregistrer_ma_ville',
        params: <String, dynamic>{'p_ville_id': villeId},
      );
    }
    return ResultatVille(
      disponibilitesARelire:
          brut is Map && brut['disponibilites_a_relire'] == true,
    );
  }

  @override
  Future<EcartVillePays?> ecartDuDossier(String candidatureId) async {
    try {
      return EcartVillePays.lire(
        await _client.rpc<Object?>(
          'ecart_ville_pays_direction',
          params: <String, dynamic>{'p_candidature': candidatureId},
        ),
      );
    } on PostgrestException catch (e) {
      if (_absente(e)) return null;
      rethrow;
    }
  }
}

/// Le port employe par l'application.
final Provider<PortVillePays> portVillePaysProvider = Provider<PortVillePays>((
  Ref ref,
) {
  if (Env.playgroundActif) return const VillePaysAbsent();
  try {
    return VillePaysSupabase(Supabase.instance.client);
  } on Object {
    return const VillePaysAbsent();
  }
});

/// L'ecart de la personne connectee : lu seulement pour un compte enseignant
/// (candidat compris) ; une famille n'a aucun pays declare, rien ne change
/// pour elle.
final FutureProvider<EcartVillePays?> monEcartVillePaysProvider =
    FutureProvider.autoDispose<EcartVillePays?>((Ref ref) async {
      final AppRole? role = ref.watch(
        sessionProvider.select((SessionState s) => s.role),
      );
      ref.watch(sessionProvider.select((SessionState s) => s.profileId));
      if (role != AppRole.teacher) return null;
      return ref.watch(portVillePaysProvider).monEcart();
    }, retry: (int _, Object _) => null);

/// L'ecart de la personne d'une candidature, pour son dossier (direction).
final FutureProviderFamily<EcartVillePays?, String> ecartDuDossierProvider =
    FutureProvider.autoDispose.family<EcartVillePays?, String>(
      (Ref ref, String candidatureId) =>
          ref.watch(portVillePaysProvider).ecartDuDossier(candidatureId),
      retry: (int _, Object _) => null,
    );

/// Vrai quand la ville [v] n'est pas dans le pays declare [paysDeclare] : la
/// personne la confirme avant qu'elle soit retenue.
bool horsDuPaysDeclare(Ville v, String? paysDeclare) =>
    paysDeclare != null && paysDeclare.isNotEmpty && v.paysCode != paysDeclare;
