// Ecrire un e-mail a une famille (CONTRAT C9, PR #741) : le port, son
// adaptateur Supabase et le provider. Le serveur decide de tout (capacite
// `messages.ecrire_familles`, adresse du titulaire, file des courriels).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reponse_geste.dart';

/// L'envoi d'un e-mail a la famille d'un foyer.
abstract interface class PortContactFamille {
  /// Met l'e-mail en file (`contacter_famille`). Leve [GesteRefuse] pour un
  /// refus metier (`introuvable`, `titulaire_sans_adresse`,
  /// `parametre_invalide`, `cle_deja_utilisee`) et [CapaciteManquante] sans la
  /// capacite. [cle] : un UUID par envoi (8 a 200 signes), rejoue tel quel
  /// apres une reponse non confirmee.
  Future<ReponseGeste> ecrire(
    String foyer, {
    required String sujet,
    required String message,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class ContactFamilleSupabase implements PortContactFamille {
  /// Cree l'adaptateur.
  const ContactFamilleSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ReponseGeste> ecrire(
    String foyer, {
    required String sujet,
    required String message,
    required String cle,
  }) => appelerGeste(_client, 'contacter_famille', <String, Object?>{
    'p_foyer': foyer,
    'p_sujet': sujet,
    'p_message': message,
    'p_cle_idempotence': cle,
  });
}

/// Le port employe par l'application.
final Provider<PortContactFamille> portContactFamilleProvider =
    Provider<PortContactFamille>(
      (Ref ref) => ContactFamilleSupabase(Supabase.instance.client),
    );
