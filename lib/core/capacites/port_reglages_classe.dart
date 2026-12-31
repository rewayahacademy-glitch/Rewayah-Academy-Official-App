// Les interrupteurs d'une classe, tenus par la direction (directeur,
// 31/12/2026) : « Alertes d'absence et de retard », allume par defaut. Le
// serveur decide et ecrit au journal (`reglages_classe`,
// `regler_alertes_classe`, migration 20261226401000).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../session/session_controleur.dart';
import 'capacite_indisponible.dart';
import 'permission_insuffisante.dart';

/// Les reglages d'une classe.
@immutable
class ReglagesClasse {
  /// Cree les reglages.
  const ReglagesClasse({
    required this.alertes,
    this.alertesPar,
    this.alertesLe,
    this.paiement,
    this.paiementPar,
    this.paiementLe,
  });

  /// Lit la reponse du serveur ; illisible, elle leve : jamais un interrupteur
  /// devine.
  factory ReglagesClasse.depuisJson(Object? brut) {
    if (brut is! Map || brut['alertes'] is! bool) {
      throw const FormatException('reglages de classe illisibles');
    }
    return ReglagesClasse(
      alertes: brut['alertes'] as bool,
      alertesPar: brut['alertes_par'] as String?,
      alertesLe: DateTime.tryParse('${brut['alertes_le']}'),
      paiement: brut['paiement'] as bool?,
      paiementPar: brut['paiement_par'] as String?,
      paiementLe: DateTime.tryParse('${brut['paiement_le']}'),
    );
  }

  /// Les alertes d'absence et de retard partent pour cette classe.
  final bool alertes;

  /// Qui a change ce reglage, et quand ; nuls tant que personne ne l'a fait.
  final String? alertesPar;
  final DateTime? alertesLe;

  /// Le paiement est demande aux eleves de cette classe ; `null` quand le
  /// serveur ne connait pas encore ce reglage.
  final bool? paiement;

  /// Qui a change ce reglage, et quand.
  final String? paiementPar;
  final DateTime? paiementLe;
}

/// La lecture et le changement des reglages d'une classe.
abstract interface class PortReglagesClasse {
  /// Lit les reglages de [classeId].
  Future<ReglagesClasse> lire(String classeId);

  /// Allume ou eteint les alertes de [classeId] ; rend les reglages relus.
  Future<ReglagesClasse> reglerAlertes(
    String classeId, {
    required bool actives,
  });

  /// Demande, ou ne demande plus, le paiement aux eleves de [classeId].
  Future<ReglagesClasse> reglerPaiement(
    String classeId, {
    required bool demande,
  });
}

/// L'adaptateur du serveur.
class ReglagesClasseSupabase implements PortReglagesClasse {
  /// Cree l'adaptateur.
  const ReglagesClasseSupabase(this._client);

  final SupabaseClient Function() _client;

  Future<ReglagesClasse> _appel(String nom, Map<String, dynamic> params) async {
    try {
      return ReglagesClasse.depuisJson(
        await _client().rpc<Object?>(nom, params: params),
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const CapaciteIndisponible('20261226401000');
      }
      if (e.code == '42501') throw PermissionInsuffisante(nom);
      rethrow;
    }
  }

  @override
  Future<ReglagesClasse> lire(String classeId) =>
      _appel('reglages_classe', <String, dynamic>{'p_classe': classeId});

  @override
  Future<ReglagesClasse> reglerAlertes(
    String classeId, {
    required bool actives,
  }) => _appel('regler_alertes_classe', <String, dynamic>{
    'p_classe': classeId,
    'p_actives': actives,
  });

  @override
  Future<ReglagesClasse> reglerPaiement(
    String classeId, {
    required bool demande,
  }) => _appel('regler_paiement_classe', <String, dynamic>{
    'p_classe': classeId,
    'p_demande': demande,
  });
}

/// Le port de l'application.
final Provider<PortReglagesClasse> portReglagesClasseProvider =
    Provider<PortReglagesClasse>(
      (Ref ref) => ReglagesClasseSupabase(() => Supabase.instance.client),
    );

/// Les reglages d'une classe, relus par compte.
final FutureProviderFamily<ReglagesClasse, String> reglagesClasseProvider =
    FutureProvider.autoDispose.family<ReglagesClasse, String>((
      Ref ref,
      String classeId,
    ) {
      ref.watch(sessionProvider.select((s) => (s.profileId, s.role)));
      return ref.watch(portReglagesClasseProvider).lire(classeId);
    });
