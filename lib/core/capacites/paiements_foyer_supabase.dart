// Le serveur verifie le titulaire en base (households.primary_guardian_id) : le
// second adulte et l'enfant sont refuses (42501).
//
// `soldes()` reste indisponible : sa forme rend des soldes deja rediges en
// texte, que le serveur ne produit pas ; `finances()` porte les memes soldes en
// unites mineures.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../finance/finances_profil.dart';
import '../finance/mouvements_profil.dart';
import '../gestion_eleves/page_curseur.dart';
import 'capacite_indisponible.dart';
import 'port_paiements_foyer.dart';
import 'rpc_finance_supabase.dart';

/// Les paiements du foyer servis par Supabase.
class PaiementsFoyerSupabase implements PortPaiementsFoyer {
  /// Cree l'adaptateur sur le client de l'application.
  PaiementsFoyerSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  PaiementsFoyerSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  @override
  Future<PageCurseur<PaiementFoyer>> historique({String? curseur}) async =>
      pageFinanceJson(
        await appelerFinance(
          _appel,
          'paiements_foyer_page',
          'DB-CPT-03',
          <String, dynamic>{'p_curseur': curseur},
        ),
        _paiement,
      );

  @override
  Future<PaiementFoyer?> detail(String id) async {
    final int? cle = int.tryParse(id);
    if (cle == null) return null;
    final List<Object?> l = listeJson(
      await appelerFinance(
        _appel,
        'paiements_foyer',
        'DB-CPT-03',
        <String, dynamic>{'p_id': cle},
      ),
      'paiements',
    );
    return l.isEmpty ? null : _paiement(l.first);
  }

  @override
  Future<SoldesFoyer> soldes() =>
      Future<SoldesFoyer>.error(const CapaciteIndisponible('FI-BR-03'));

  @override
  Future<FinancesFoyer> finances() async {
    final Object? brut = await appelerFinance(
      _appel,
      'finances_foyer',
      'FI-BR-03',
    );
    // Aucun portefeuille pour ce foyer : la finance n'est pas encore ouverte,
    // mais le foyer peut payer.
    if (brut == null) throw const FinancesNonOuvertes();
    final Map<String, dynamic> j = objetJson(brut, 'foyer');
    final Map<String, dynamic> s = objetJson(j['synthese'], 'synthese');
    return FinancesFoyer(
      synthese: SyntheseFoyer(
        totalSoldes: montantJson(s['totalSoldes'], 'totalSoldes'),
        aPayerCeMois: montantJson(s['aPayerCeMois'], 'aPayerCeMois'),
        profilsFinances: entierJson(s, 'profilsFinances'),
        profils: entierJson(s, 'profils'),
        paiementsDuMois: entierJson(s, 'paiementsDuMois'),
      ),
      profils: List<FinancesProfil>.unmodifiable(<FinancesProfil>[
        for (final Object? p in listeJson(j['profils'], 'profils'))
          financesProfilJson(p),
      ]),
    );
  }

  @override
  Future<PageCurseur<MouvementProfil>> mouvements(
    String profilId, {
    String? curseur,
  }) async => pageFinanceJson(
    await appelerFinance(
      _appel,
      'mouvements_profil_foyer_page',
      'FI-BR-05',
      <String, dynamic>{'p_profil': profilId, 'p_curseur': curseur},
    ),
    mouvementProfilJson,
  );

  @override
  Future<List<MouvementFoyer>> derniersMouvements({int limite = 3}) async {
    final Object? brut = await appelerFinance(
      _appel,
      'derniers_mouvements_foyer',
      'FI-BR-05',
      <String, dynamic>{'p_limite': limite},
    );
    return List<MouvementFoyer>.unmodifiable(<MouvementFoyer>[
      for (final Object? m in listeJson(brut, 'derniers'))
        _mouvementFoyer(objetJson(m, 'dernier')),
    ]);
  }

  static MouvementFoyer _mouvementFoyer(Map<String, dynamic> m) =>
      MouvementFoyer(
        profilId: texteJson(m, 'profilId'),
        prenom: texteJson(m, 'prenom'),
        mouvement: mouvementProfilJson(m['mouvement']),
      );

  static PaiementFoyer _paiement(Object? brut) {
    final Map<String, dynamic> p = objetJson(brut, 'paiement');
    final String devise = texteJson(p, 'devise');
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(devise)) {
      throw const FormatException('devise invalide');
    }
    return PaiementFoyer(
      id: texteJson(p, 'id'),
      montantMineur: entierJson(p, 'montantMineur'),
      devise: devise,
      statutServeur: switch (p['statut']) {
        final String s when s == 'confirme' || s == 'en_confirmation' => s,
        final Object? s => throw FormatException('statut inconnu: $s'),
      },
      date: instantJson(p['date'], 'date'),
      justificatifDisponible: booleenJson(p, 'justificatifDisponible'),
      // H1-SUITE R2 : seulement sur un paiement rembourse.
      remboursement: remboursementJson(p['remboursement']),
    );
  }
}
