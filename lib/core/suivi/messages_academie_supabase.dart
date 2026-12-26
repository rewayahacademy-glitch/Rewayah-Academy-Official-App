// L'adaptateur Supabase des messages de l'academie, sur `messages_academie_page`
// (migration 20261226398955, lecture seule), qui tourne les pages de la vue
// `concern_famille_v`. La vue decide qui lit quoi et ne porte aucune note
// interne ; l'adaptateur ne fait que lire.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../gestion_eleves/page_curseur.dart';
import '../tc_parcours/student_concern.dart';
import 'port_messages_academie.dart';

/// Lit les lignes d'une page. Pure, pour les tests. Un message compte plus que
/// sa categorie : une categorie que cette version ne connait pas se range dans
/// « Autre ». Un message vide et la securite d'un enfant, que le serveur ne rend
/// jamais, sont ecartes.
List<ResumeFamilleSignalement> messagesAcademieDepuisJson(Object? lignes) =>
    <ResumeFamilleSignalement>[
      for (final Object? l in lignes is List ? lignes : const <Object?>[])
        if (l is Map)
          if ((
                CategorieSignalement.depuisSql('${l['categorie']}') ??
                    CategorieSignalement.autre,
                (l['family_summary'] as String? ?? '').trim(),
              )
              case (final CategorieSignalement categorie, final String message)
              when message.isNotEmpty && !categorie.estSecuriteEnfant)
            ResumeFamilleSignalement(
              concernId: '${l['id']}',
              categorie: categorie,
              message: message,
              transmisA: CibleTransmission.depuisSql('${l['transmis_a']}'),
              transmisLeUtc: DateTime.tryParse('${l['transmis_le']}')?.toUtc(),
            ),
    ];

/// Les messages de l'academie servis par Supabase.
class MessagesAcademieSupabase implements PortMessagesAcademie {
  /// Cree l'adaptateur.
  const MessagesAcademieSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<ResumeFamilleSignalement>> page({
    String? eleveId,
    String? curseur,
  }) async {
    final PageCurseur<Map<String, Object?>> lue =
        PageCurseur<Map<String, Object?>>.depuisJson(
          await _client.rpc<Object?>(
            'messages_academie_page',
            params: <String, Object?>{
              'p_eleve_id': eleveId,
              'p_curseur': curseur,
            },
          ),
          (Map<String, Object?> l) => l,
        );
    return PageCurseur<ResumeFamilleSignalement>(
      lignes: messagesAcademieDepuisJson(lue.lignes),
      total: lue.total,
      suivant: lue.suivant,
      taille: lue.taille,
    );
  }
}
