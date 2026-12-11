// Adaptateur REGLAGES-PAIE (11/12/2026) : les reglages de la paie lus par
// `reglages_paie_direction` (migration 20261211297000), le minimum de
// versement des remplacements fixe par `fixer_minimum_remplacement`
// (migration 20261211261000). Le serveur garde les deux appels (direction,
// compte valide) ; rien n'est recalcule ici.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_reglages_paie.dart';
import 'rpc_finance_supabase.dart';

const String _dependance = 'REGLAGES-PAIE';

/// Les reglages de la paie servis par Supabase.
class ReglagesPaieSupabase implements PortReglagesPaie {
  /// Cree l'adaptateur sur le client de l'application.
  ReglagesPaieSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  ReglagesPaieSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  @override
  Future<ReglagesPaie> lire() async => decoder(
    await appelerFinance(_appel, 'reglages_paie_direction', _dependance),
  );

  @override
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  }) async {
    try {
      await appelerFinance(
        _appel,
        'fixer_minimum_remplacement',
        _dependance,
        <String, dynamic>{
          'p_montant_minor': montantMineur,
          'p_mois': _jour(mois),
        },
      );
    } on PostgrestException catch (e) {
      // Un refus du serveur n'est jamais dit « connexion » (LOT-DEPOT-SIMPLE).
      if (e.code == '22023') {
        throw const ReglagePaieRefuse(RefusReglagePaie.valeur);
      }
      if (e.code == '42501') {
        throw const ReglagePaieRefuse(RefusReglagePaie.droit);
      }
      rethrow;
    }
  }

  /// Decode la reponse de `reglages_paie_direction`, sans rien recalculer.
  static ReglagesPaie decoder(Object? brut) {
    final Map<String, dynamic> j = objetJson(brut, 'reglages');
    final Map<String, dynamic> m = objetJson(
      j['minimumRemplacement'],
      'minimumRemplacement',
    );
    final Object? depuis = m['depuis'];
    return ReglagesPaie(
      moisCourant: dateJson(j['moisCourant'], 'moisCourant'),
      devise: texteJson(j, 'devise'),
      minimumEnVigueur: montantJson(m['enVigueur'], 'enVigueur'),
      minimumDepuis: depuis == null ? null : dateJson(depuis, 'depuis'),
      minimumsAVenir: List<MinimumAVenir>.unmodifiable(<MinimumAVenir>[
        for (final Object? l in listeJson(m['aVenir'], 'aVenir'))
          if (objetJson(l, 'aVenir') case final Map<String, dynamic> a)
            MinimumAVenir(
              moisEffet: dateJson(a['moisEffet'], 'moisEffet'),
              montant: montantJson(a['montant'], 'montant'),
            ),
      ]),
    );
  }

  static String _jour(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-01';
}
