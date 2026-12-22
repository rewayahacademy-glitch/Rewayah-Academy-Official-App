import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_delais.dart';
import 'carte_membre.dart';

/// La carte de membre par les fonctions du serveur (migration
/// `20261222300000_documents_verifiables.sql`).
class CarteMembreSupabase implements PortCarteMembre {
  /// Cree l'adaptateur.
  const CarteMembreSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<DossierCartes> lire(String? personneId) => _refusTraduit(
    () async => DossierCartes.depuis(
      await _client
          .rpc<Object?>(
            'carte_membre_lire',
            params: <String, Object?>{'p_personne': personneId},
          )
          .timeout(AppDelais.requeteMax),
    ),
  );

  @override
  Future<CarteEmise> creer({
    required String personneId,
    required EspaceCarte espace,
    required LangueCarte langue,
    required bool photo,
    required bool refaire,
  }) => _refusTraduit(() async {
    final CarteEmise? carte = CarteEmise.depuis(
      await _client
          .rpc<Object?>(
            'emettre_carte_membre',
            params: <String, Object?>{
              'p_personne': personneId,
              'p_espace': espace.name,
              'p_langue': langue.name,
              'p_photo': photo,
              'p_refaire': refaire,
            },
          )
          .timeout(AppDelais.requeteMax),
    );
    if (carte == null) throw const CarteRefusee(RefusCarte.panne);
    return carte;
  });

  @override
  Future<void> annuler(String code, {String? motif}) => _refusTraduit(
    () => _client
        .rpc<void>(
          'annuler_document',
          params: <String, Object?>{'p_code': code, 'p_motif': motif},
        )
        .timeout(AppDelais.requeteMax),
  );

  /// Un refus du serveur devient une raison que l'ecran sait dire ; une panne de
  /// reseau reste ce qu'elle est.
  Future<T> _refusTraduit<T>(Future<T> Function() appel) async {
    try {
      return await appel();
    } on PostgrestException catch (e) {
      throw CarteRefusee(raisonDuRefus(e.code));
    }
  }
}

/// La raison d'un code d'erreur du serveur. Pure, testee.
RefusCarte raisonDuRefus(String? code) => switch (code) {
  '42501' => RefusCarte.acces,
  'P0002' => RefusCarte.pasMembre,
  'PT429' || '429' => RefusCarte.tropDeCartes,
  _ => RefusCarte.panne,
};
