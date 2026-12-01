// VT-CARTES-E (directeur, 01/12/2026 : « il faut donner tous les détails
// nécessaires y compris le prix ») : le prix mensuel public d'une place, lu
// au serveur (`tarifs_publics()`, politique `courante`,
// DECISION-TARIFS-2026-10-18), jamais ecrit en dur. Meme lecture que le delai
// de retractation (`delai_retractation.dart`).
//
// Non lu (hors ligne, lecture en erreur, reponse d'une autre forme), le prix
// est `null` : la carte n'a alors pas de ligne de prix, jamais un nombre
// invente.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'montant.dart';

/// Les prix mensuels publics, hors taxes, de la politique en vigueur.
@immutable
class PrixPublics {
  /// Cree les prix.
  const PrixPublics({required this.enfant, required this.adulte});

  /// Le prix mensuel d'un enfant (6-17 ans).
  final Montant enfant;

  /// Le prix mensuel d'un adulte (18 ans et plus).
  final Montant adulte;

  /// Le prix du public d'une carte.
  Montant pour({required bool adulte}) => adulte ? this.adulte : enfant;
}

/// Les prix lus dans la reponse de `tarifs_publics()`, ou `null` quand elle
/// ne les porte pas (cles absentes, d'un autre type, ou negatives).
PrixPublics? prixDepuisTarifs(Object? reponse) {
  if (reponse is! Map) return null;
  final Object? courante = reponse['courante'];
  if (courante is! Map) return null;
  final Object? devise = courante['devise'];
  final Object? enfant = courante['tarifEnfantMineur'];
  final Object? adulte = courante['tarifAdulteMineur'];
  if (devise is! String || devise.isEmpty) return null;
  if (enfant is! int || adulte is! int || enfant < 0 || adulte < 0) {
    return null;
  }
  return PrixPublics(
    enfant: Montant(enfant, devise),
    adulte: Montant(adulte, devise),
  );
}

/// La lecture brute de `tarifs_publics()`.
abstract interface class PortTarifsPublics {
  /// La reponse du serveur, telle quelle. Leve si la lecture n'a pas abouti.
  Future<Object?> lire();
}

/// L'adaptateur reel : `tarifs_publics()`, ouverte sans connexion.
class TarifsPublicsSupabase implements PortTarifsPublics {
  /// Cree l'adaptateur.
  const TarifsPublicsSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<Object?> lire() => _client.rpc<Object?>('tarifs_publics');
}

/// Le port employe par l'application.
final Provider<PortTarifsPublics> portTarifsPublicsProvider =
    Provider<PortTarifsPublics>(
      (Ref ref) => TarifsPublicsSupabase(Supabase.instance.client),
    );

/// Les prix mensuels publics, ou `null` quand ils n'ont pas pu etre lus (la
/// carte n'a alors pas de ligne de prix).
final FutureProvider<PrixPublics?> prixPublicsProvider =
    FutureProvider<PrixPublics?>((Ref ref) async {
      try {
        return prixDepuisTarifs(
          await ref.watch(portTarifsPublicsProvider).lire(),
        );
      } on Object {
        return null;
      }
    });
