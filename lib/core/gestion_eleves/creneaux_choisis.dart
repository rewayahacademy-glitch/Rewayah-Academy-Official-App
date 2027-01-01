// CLASSE-ET-PAIEMENT D (directeur, 31/12/2026 : « impossible pour la direction
// de savoir l'heure et le creneau choisis ») : le creneau que la famille a
// choisi, lu une fois pour tous les ecrans ou la direction decide (listes,
// apercu, dossier, inscriptions, placement).
//
// Chaque ecran demande SON eleve ; les demandes d'une meme image partent
// ensemble, en un seul appel.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import 'port_demandes_creneaux.dart' show JourHeure;

/// Le creneau choisi par la famille d'un eleve.
@immutable
class CreneauChoisi {
  /// Cree le creneau.
  const CreneauChoisi({required this.creneaux, required this.fuseau});

  /// Lit un creneau du serveur ; sans jour, il n'y a rien a dire.
  static CreneauChoisi? depuisJson(Object? brut) {
    if (brut is! Map) return null;
    final List<JourHeure> creneaux = JourHeure.liste(brut['creneaux']);
    return creneaux.isEmpty
        ? null
        : CreneauChoisi(
            creneaux: creneaux,
            fuseau: brut['fuseau'] as String?,
          );
  }

  /// Les jours et les heures, chez la famille.
  final List<JourHeure> creneaux;

  /// Le fuseau de la famille.
  final String? fuseau;
}

/// Lit le creneau choisi de plusieurs eleves.
typedef LectureCreneauxChoisis =
    Future<Map<String, CreneauChoisi>> Function(List<String> eleves);

/// Au plus ce nombre d'eleves par appel (la borne du serveur).
const int _tailleLot = 200;

/// La lecture de l'application.
final Provider<LectureCreneauxChoisis> lectureCreneauxChoisisProvider =
    Provider<LectureCreneauxChoisis>((Ref ref) {
      if (Env.playgroundActif) {
        return (List<String> _) async => const <String, CreneauChoisi>{};
      }
      return (List<String> eleves) async {
        try {
          final Object? brut = await Supabase.instance.client.rpc<Object?>(
            'creneaux_choisis_direction',
            params: <String, dynamic>{'p_eleves': eleves},
          );
          return <String, CreneauChoisi>{
            if (brut is Map)
              for (final MapEntry<Object?, Object?> e in brut.entries)
                if (CreneauChoisi.depuisJson(e.value) case final CreneauChoisi c)
                  '${e.key}': c,
          };
        } on PostgrestException catch (e) {
          // La fonction pas encore installee, ou un droit manquant : la ligne
          // garde ce qu'elle disait, sans rien inventer.
          if (e.code == 'PGRST202' || e.code == '42883' || e.code == '42501') {
            return const <String, CreneauChoisi>{};
          }
          rethrow;
        }
      };
    });

/// Rassemble les eleves demandes par une meme image.
class _Lot {
  _Lot(this._lire);

  final LectureCreneauxChoisis _lire;
  Map<String, Completer<CreneauChoisi?>> _attente =
      <String, Completer<CreneauChoisi?>>{};

  Future<CreneauChoisi?> demander(String eleve) {
    if (_attente.isEmpty) scheduleMicrotask(_partir);
    return _attente
        .putIfAbsent(eleve, Completer<CreneauChoisi?>.new)
        .future;
  }

  Future<void> _partir() async {
    final Map<String, Completer<CreneauChoisi?>> lot = _attente;
    _attente = <String, Completer<CreneauChoisi?>>{};
    final List<String> ids = lot.keys.toList();
    for (int i = 0; i < ids.length; i += _tailleLot) {
      final List<String> part = ids.skip(i).take(_tailleLot).toList();
      try {
        final Map<String, CreneauChoisi> lus = await _lire(part);
        for (final String id in part) {
          lot[id]!.complete(lus[id]);
        }
      } on Object catch (e, pile) {
        for (final String id in part) {
          lot[id]!.completeError(e, pile);
        }
      }
    }
  }
}

final Provider<_Lot> _lotProvider = Provider<_Lot>(
  (Ref ref) => _Lot(ref.watch(lectureCreneauxChoisisProvider)),
);

/// Le creneau choisi pour l'eleve donne, ou `null` (aucune demande en cours).
final FutureProviderFamily<CreneauChoisi?, String> creneauChoisiProvider =
    FutureProvider.autoDispose.family<CreneauChoisi?, String>(
      (Ref ref, String eleve) => ref.watch(_lotProvider).demander(eleve),
      retry: (int _, Object _) => null,
    );
