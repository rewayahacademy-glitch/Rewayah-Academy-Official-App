/// Les deux gestes de la direction sur la demande d'une famille : lui poser la
/// question d'une autre heure, ou fermer la demande. Le reste du placement vit
/// dans `core/placer`.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'demandes_creneaux_supabase.dart';
import 'reponse_geste.dart';

/// Un jour et une heure (jour ISO, 1 pour lundi).
@immutable
class JourHeure {
  /// Cree le jour et l'heure.
  const JourHeure({required this.jour, required this.heure, this.minute = 0});

  /// Le jour ISO.
  final int jour;

  /// L'heure, de 0 a 23.
  final int heure;

  /// Les minutes.
  final int minute;

  /// Lit une liste du serveur ; un element illisible est tu.
  static List<JourHeure> liste(Object? brut) => <JourHeure>[
    if (brut is List)
      for (final Object? x in brut)
        if (x is Map && x['jour'] is num && x['heure'] is num)
          JourHeure(
            jour: (x['jour'] as num).toInt(),
            heure: (x['heure'] as num).toInt(),
            minute: x['minute'] is num ? (x['minute'] as num).toInt() : 0,
          ),
  ];
}

/// Chaque geste leve [GesteRefuse] sur un refus du serveur,
/// [CapaciteManquante] sans la capacite.
abstract interface class PortDemandesCreneaux {
  /// Proposer a la famille un autre creneau reel (jours ISO, heure, fuseau) ;
  /// [minute] par pas de 15.
  Future<ReponseGeste> contreProposer(
    String demande, {
    required List<int> jours,
    required int heure,
    required String? fuseau,
    required String motif,
    required String cle,
    int minute = 0,
  });

  /// Fermer une demande avec une raison ecrite.
  Future<ReponseGeste> fermer(
    String demande, {
    required String motif,
    required String cle,
  });
}

/// Le port employe par l'application.
final Provider<PortDemandesCreneaux> portDemandesCreneauxProvider =
    Provider<PortDemandesCreneaux>(
      (Ref ref) => DemandesCreneauxSupabase(Supabase.instance.client),
    );
