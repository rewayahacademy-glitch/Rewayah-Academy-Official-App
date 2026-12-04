// IMAGES-MESSAGERIE : l'appel des fonctions Edge `message-image-depot` et
// `message-images-lecture` (contrat : `docs/current/IMAGES-MESSAGERIE.md`).
//
// Le client se regle sur le `code` du refus, jamais sur sa phrase ; un statut
// 0 (aucune reponse) est la seule cause qui soit « la connexion ».

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/communications/image_message.dart';

/// Un appel de fonction Edge : nom, corps JSON, reponse JSON. Echoue par
/// [EchecImage].
typedef AppelFonction = Future<Map<String, dynamic>> Function(
  String fonction,
  Map<String, dynamic> corps,
);

/// C3 PHOTOS DU CHAT (revue du 04/12, point 4) : l'etat de l'image du message
/// [messageId] (`en_attente`, `confirmee`, `supprimee`), ou `null` s'il n'en a
/// pas. Lu sur `com_message_images` (participants du fil, RLS).
typedef EtatImageDuMessage = Future<String?> Function(String messageId);

/// C3 (relecture adverse du 04/12, point 1) : la date de creation de l'image
/// [imageId] (`cree_le`, lisible par les participants), ou `null`.
typedef CreeLeImage = Future<DateTime?> Function(String imageId);

/// La date de creation d'une image, lue par le client Supabase.
CreeLeImage creeLeImageSupabase(SupabaseClient client) =>
    (String imageId) async {
      final Map<String, dynamic>? ligne = await client
          .from('com_message_images')
          .select('cree_le')
          .eq('id', imageId)
          .maybeSingle();
      final Object? quand = ligne?['cree_le'];
      return quand is String ? DateTime.tryParse(quand) : null;
    };

/// L'etat de l'image d'un message, lu par le client Supabase de l'application.
EtatImageDuMessage etatImageDuMessageSupabase(SupabaseClient client) =>
    (String messageId) async {
      final Map<String, dynamic>? ligne = await client
          .from('com_message_images')
          .select('etat')
          .eq('message_id', messageId)
          .maybeSingle();
      final Object? etat = ligne?['etat'];
      return etat is String ? etat : null;
    };

/// L'appel de fonction Edge du client Supabase de l'application.
AppelFonction appelFonctionSupabase(SupabaseClient client) =>
    (String fonction, Map<String, dynamic> corps) async {
      try {
        final FunctionResponse reponse = await client.functions.invoke(
          fonction,
          body: corps,
        );
        final Object? donnees = reponse.data;
        return donnees is Map
            ? Map<String, dynamic>.from(donnees)
            : const <String, dynamic>{};
      } on FunctionException catch (e) {
        if (e.status == 0) throw const EchecImage(RefusImage.reseau);
        final Object? details = e.details;
        throw EchecImage(
          RefusImage.depuisCode(details is Map ? details['code'] : null),
        );
      } on EchecImage {
        rethrow;
      } on Object {
        throw const EchecImage(RefusImage.reseau);
      }
    };
