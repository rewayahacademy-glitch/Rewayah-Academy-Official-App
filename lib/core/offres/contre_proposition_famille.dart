/// CY-S1 (01/12/2026) : la reponse de la famille a un autre creneau propose
/// par la direction (`public.repondre_contre_proposition`). Le serveur verifie
/// le droit (tuteur ou adulte de l'eleve), l'echeance et la place ; un refus
/// devient [GesteRefuse], un droit manquant [CapaciteManquante].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../gestion_eleves/reponse_geste.dart';

/// Le geste de la famille.
abstract interface class PortContreProposition {
  /// Accepte ([accepte] vrai) ou refuse le creneau propose pour [demande].
  Future<ReponseGeste> repondre(
    String demande, {
    required bool accepte,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class ContrePropositionSupabase implements PortContreProposition {
  /// Cree l'adaptateur.
  const ContrePropositionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ReponseGeste> repondre(
    String demande, {
    required bool accepte,
    required String cle,
  }) => appelerGeste(_client, 'repondre_contre_proposition', <String, Object?>{
    'p_demande': demande,
    'p_accepte': accepte,
    'p_cle': cle,
  });
}

/// Le port employe par l'application.
final Provider<PortContreProposition> portContrePropositionProvider =
    Provider<PortContreProposition>(
      (Ref ref) => ContrePropositionSupabase(Supabase.instance.client),
    );
