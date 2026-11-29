// V1-E-ELEVES-FAMILLES-B : ecrire un e-mail a la famille depuis le dossier de
// l'eleve (DECISIONS C9 : le formulaire dit « e-mail »).
//
// Le geste est `public.contacter_famille(p_foyer, p_sujet, p_message,
// p_cle_idempotence)` (migration `20261210131000_ge_contacter_famille.sql`,
// capacite `messages.ecrire_familles`) : il ecrit a la famille d'un eleve,
// quel que soit l'etat de sa demande. `contacter_admission` prend une
// candidature, pas un eleve accepte : il n'est pas employe ici. Reponse
// uniforme : succes `code = fait`, refus `ok = false` avec son code.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reponse_geste.dart';

/// Ecrire a une famille.
abstract interface class PortEcrireFamille {
  /// Envoie un e-mail libre au titulaire du foyer [foyerId] ; leve
  /// [GesteRefuse] si le serveur refuse, [CapaciteManquante] sans le droit.
  Future<ReponseGeste> envoyer(
    String foyerId, {
    required String sujet,
    required String message,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class EcrireFamilleSupabase implements PortEcrireFamille {
  /// Cree l'adaptateur.
  const EcrireFamilleSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ReponseGeste> envoyer(
    String foyerId, {
    required String sujet,
    required String message,
    required String cle,
  }) => appelerGeste(_client, 'contacter_famille', <String, Object?>{
    'p_foyer': foyerId,
    'p_sujet': sujet,
    'p_message': message,
    'p_cle_idempotence': cle,
  });
}

/// Le port.
final Provider<PortEcrireFamille> portEcrireFamilleProvider =
    Provider<PortEcrireFamille>(
      (Ref ref) => EcrireFamilleSupabase(Supabase.instance.client),
    );
