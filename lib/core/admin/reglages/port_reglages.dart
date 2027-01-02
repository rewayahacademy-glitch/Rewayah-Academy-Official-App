// La lecture et l'ecriture des reglages de l'academie : une seule valeur par
// reglage, pour la page dediee et pour les sections posees ailleurs. Le serveur
// garde l'ancienne valeur, qui l'a changee et quand (`app_config_history`).

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../recrutement/port_signature_contrat.dart' show nomComplet;
import '../service_configuration.dart';
import 'catalogue_reglages.dart';
import 'reglage.dart';

/// Les valeurs lues, une par cle de `app_config`.
@immutable
class ValeursReglages {
  /// Cree les valeurs.
  const ValeursReglages(this.brutes);

  /// Ce que le serveur porte, cle par cle.
  final Map<String, Object?> brutes;

  /// La valeur lisible de [r] ; `null` : le serveur ne connait pas ce reglage.
  Object? de(Reglage r) => r.lire(brutes[r.cle]);

  /// La valeur entiere du reglage [id], pour borner les autres.
  int? entier(String id) {
    final Reglage? r = reglageParId(id);
    final Object? v = r == null ? null : de(r);
    return v is int ? v : null;
  }

  /// La devise de l'academie, pour dire un montant.
  String? get devise => brutes[cleDeviseReference] as String?;

  /// [valeur] en mots pour [r].
  String dire(Reglage r, Object? valeur) => r.dire(valeur, devise: devise);
}

/// Toutes les valeurs montrees, lues par paquets (une adresse trop longue
/// serait refusee).
final FutureProvider<ValeursReglages> valeursReglagesProvider =
    FutureProvider<ValeursReglages>((Ref ref) async {
      final ServiceConfiguration service = ref.watch(
        serviceConfigurationProvider,
      );
      final List<String> cles = <String>{
        for (final Reglage r in catalogueReglages) r.cle,
        cleDeviseReference,
      }.toList();
      const int paquet = 50;
      final List<List<ValeurConfig>> lues = await Future.wait(
        <Future<List<ValeurConfig>>>[
          for (int i = 0; i < cles.length; i += paquet)
            service.lire(cles.sublist(i, math.min(i + paquet, cles.length))),
        ],
      );
      return ValeursReglages(<String, Object?>{
        for (final ValeurConfig v in lues.expand((List<ValeurConfig> l) => l))
          v.cle: v.valeur,
      });
    });

/// Un changement passe.
@immutable
class ChangementReglage {
  /// Cree le changement.
  const ChangementReglage({
    required this.cle,
    required this.avant,
    required this.apres,
    required this.quand,
    this.par,
  });

  /// La cle de `app_config`.
  final String cle;

  /// Ce qu'elle portait, et ce qu'elle porte depuis.
  final Object? avant;

  /// Voir [avant].
  final Object? apres;

  /// Quand.
  final DateTime quand;

  /// Le nom de la personne ; `null` : une mise a jour de l'application.
  final String? par;
}

/// Les changements passes, du plus recent au plus ancien.
abstract interface class PortHistoriqueReglages {
  /// Les [limite] derniers changements, ceux de [cle] si elle est donnee.
  Future<List<ChangementReglage>> lire({String? cle, int limite = 30});
}

/// L'adaptateur du serveur.
class HistoriqueReglagesSupabase implements PortHistoriqueReglages {
  /// Cree l'adaptateur.
  const HistoriqueReglagesSupabase(this._client);

  final SupabaseClient Function() _client;

  @override
  Future<List<ChangementReglage>> lire({String? cle, int limite = 30}) async {
    final SupabaseClient client = _client();
    final PostgrestFilterBuilder<List<Map<String, dynamic>>> tous = client
        .from('app_config_history')
        .select('key, old_value, new_value, changed_by, changed_at');
    final List<Map<String, dynamic>> lignes =
        await (cle == null
                ? tous.inFilter('key', <String>[
                    for (final Reglage r in catalogueReglages) r.cle,
                  ])
                : tous.eq('key', cle))
            .order('changed_at')
            .limit(limite);
    final Set<String> auteurs = <String>{
      for (final Map<String, dynamic> l in lignes)
        if (l['changed_by'] case final String id) id,
    };
    final Map<String, String> noms = auteurs.isEmpty
        ? const <String, String>{}
        : <String, String>{
            for (final Map<String, dynamic> p
                in await client
                    .from('profiles')
                    .select('id, first_name, last_name')
                    .inFilter('id', auteurs.toList()))
              p['id'] as String: nomComplet(
                p['first_name'] as String?,
                p['last_name'] as String?,
              ),
          };
    return <ChangementReglage>[
      for (final Map<String, dynamic> l in lignes)
        ChangementReglage(
          cle: l['key'] as String,
          avant: l['old_value'],
          apres: l['new_value'],
          quand: DateTime.parse(l['changed_at'] as String),
          par: noms[l['changed_by']],
        ),
    ];
  }
}

/// Le port de l'historique.
final Provider<PortHistoriqueReglages> portHistoriqueReglagesProvider =
    Provider<PortHistoriqueReglages>(
      (Ref ref) => HistoriqueReglagesSupabase(() => Supabase.instance.client),
    );

/// Le dernier changement d'une cle ; `null` : elle n'a jamais change.
final FutureProviderFamily<ChangementReglage?, String>
dernierChangementProvider = FutureProvider.autoDispose
    .family<ChangementReglage?, String>(
      (Ref ref, String cle) async =>
          (await ref
                  .watch(portHistoriqueReglagesProvider)
                  .lire(cle: cle, limite: 1))
              .firstOrNull,
    );

/// Les derniers changements de tous les reglages montres.
final FutureProvider<List<ChangementReglage>> changementsReglagesProvider =
    FutureProvider.autoDispose<List<ChangementReglage>>(
      (Ref ref) => ref.watch(portHistoriqueReglagesProvider).lire(),
    );
