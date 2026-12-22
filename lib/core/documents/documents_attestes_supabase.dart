import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_delais.dart';
import 'carte_membre.dart' show CarteRefusee, LangueCarte, RefusCarte;
import 'carte_membre_supabase.dart' show raisonDuRefus;
import 'documents_attestes.dart';

/// Les documents attestes par les fonctions du serveur (migration
/// `20261222800000_documents_attestes.sql`).
class DocumentsAttestesSupabase implements PortDocumentsAttestes {
  /// Cree l'adaptateur.
  const DocumentsAttestesSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<DocumentsPersonne> lire(String? personneId) async =>
      DocumentsPersonne.depuis(
        await _appeler('documents_personne', <String, Object?>{
          'p_personne': personneId,
        }),
      );

  @override
  Future<DocumentAtteste> engagement({
    required String personneId,
    required String sorte,
    required String version,
    required LangueCarte langue,
  }) => _emettre('emettre_engagement', <String, Object?>{
    'p_personne': personneId,
    'p_sorte': sorte,
    'p_version': version,
    'p_langue': langue.name,
  });

  @override
  Future<DocumentAtteste> certificat({
    required String eleveId,
    required LangueCarte langue,
  }) => _emettre('emettre_certificat_inscription', <String, Object?>{
    'p_eleve': eleveId,
    'p_langue': langue.name,
  });

  @override
  Future<DocumentAtteste> recu({
    required String paiementId,
    required LangueCarte langue,
  }) => _emettre('emettre_recu', <String, Object?>{
    'p_paiement': int.tryParse(paiementId),
    'p_langue': langue.name,
  });

  Future<DocumentAtteste> _emettre(
    String fonction,
    Map<String, Object?> choix,
  ) async =>
      DocumentAtteste.depuis(await _appeler(fonction, choix)) ??
      (throw const CarteRefusee(RefusCarte.panne));

  Future<Object?> _appeler(String fonction, Map<String, Object?> choix) async {
    try {
      return await _client
          .rpc<Object?>(fonction, params: choix)
          .timeout(AppDelais.requeteMax);
    } on PostgrestException catch (e) {
      throw CarteRefusee(raisonDuRefus(e.code));
    }
  }
}
