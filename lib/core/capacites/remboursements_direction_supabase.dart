// Adaptateur FN-115c : les remboursements de la direction, servis par les RPC
// de la migration 20261105100000 et la fonction Edge `remboursement-stripe`.
// Depuis le 24/12/2026, `remboursement_demande_decider` et
// `remboursement_rendre` decident une demande et rendent avec une raison ; la
// liste demande tous les paiements (`p_tout`), et revient a la lecture d'avant
// sur une base qui ne le connait pas encore, ou qui ne l'ouvre plus.
//
// **Aucun calcul** : le montant propose, son detail et le plafond de la
// confirmation sont arretes par le serveur. Une RPC absente (migration pas
// encore appliquee) se dit [CapaciteIndisponible] ; un refus d'un geste
// (42501, 22023) se dit `RefusRemboursement` : rien n'est enregistre.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';
import 'demandes_remboursement_supabase.dart'
    show appelerRemboursement, idPaiementJson;
import 'port_demandes_remboursement.dart' show RaisonRemboursement;
import 'port_remboursements_direction.dart';
import 'port_validations_finance.dart' show DemandeValidation;
import 'rpc_finance_supabase.dart';
import 'validations_finance_supabase.dart' show demandeValidationJson;

const String _dependance = 'FN-115c';

/// L'envoi au prestataire : le corps, la reponse de la fonction Edge.
typedef AppelEnvoiRemboursement = Future<Object?> Function(
  Map<String, dynamic> corps,
);

/// Les remboursements de la direction servis par Supabase.
class RemboursementsDirectionSupabase implements PortRemboursementsDirection {
  /// Cree l'adaptateur sur le client de l'application.
  RemboursementsDirectionSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client),
      _envoi = _envoiFonction(client);

  /// Cree l'adaptateur sur des appels injectes (tests).
  RemboursementsDirectionSupabase.avecAppels(this._appel, this._envoi);

  final AppelRpc _appel;
  final AppelEnvoiRemboursement _envoi;

  static AppelEnvoiRemboursement _envoiFonction(SupabaseClient client) =>
      (Map<String, dynamic> corps) async {
        try {
          return (await client.functions.invoke(
            'remboursement-stripe',
            body: corps,
          )).data;
        } on FunctionException catch (e) {
          return lireEchecEnvoi(e);
        }
      };

  /// Lit [fonction] pour tous les paiements, notes a la main compris ; sur une
  /// base d'avant, la lecture d'avant. Une base remise comme avant garde `p_tout`,
  /// mais ferme : la lecture d'avant dit alors si le compte a le droit.
  Future<Object?> _lireTout(
    String fonction, [
    Map<String, dynamic>? params,
  ]) async {
    try {
      return await appelerFinance(
        _appel,
        fonction,
        _dependance,
        <String, dynamic>{...?params, 'p_tout': true},
      );
    } on CapaciteIndisponible {
      return appelerFinance(_appel, fonction, _dependance, params);
    } on PostgrestException catch (e) {
      if (e.code != '42501') rethrow;
      return appelerFinance(_appel, fonction, _dependance, params);
    }
  }

  @override
  Future<Set<String>> elevesRemboursables() async {
    final Object? brut = await _lireTout('remboursement_eleves_remboursables');
    return <String>{
      for (final Object? v in listeJson(brut, 'eleves'))
        if (v is String)
          v
        else if (v is Map && v.values.firstOrNull is String)
          v.values.first as String,
    };
  }

  @override
  Future<List<PaiementRemboursable>> paiements(String profilId) async =>
      <PaiementRemboursable>[
        for (final Object? l in listeJson(
          await _lireTout('remboursement_paiements_eleve', <String, dynamic>{
            'p_profil': profilId,
          }),
          'paiements',
        ))
          paiementRemboursableJson(l),
      ];

  @override
  Future<String> confirmer({
    required String commandeId,
    required String profilId,
    required Montant montant,
    required String cle,
  }) async {
    final Object? id = await appelerRemboursement(
      _appel,
      'remboursement_confirmer',
      <String, dynamic>{
        'p_commande': commandeId,
        'p_profil': profilId,
        'p_montant': montant.mineur,
        'p_cle': cle,
      },
    );
    if (id is String && id.isNotEmpty) return id;
    throw const FormatException('demande de remboursement invalide');
  }

  @override
  Future<DemandeValidation> decider({
    required String demandeId,
    required bool accepter,
    required String cle,
    Montant? montant,
    bool? resteEnClasse,
    String? motif,
    String? reference,
  }) async => demandeValidationJson(
    await appelerRemboursement(
      _appel,
      'remboursement_demande_decider',
      <String, dynamic>{
        'p_demande': demandeId,
        'p_decision': accepter ? 'accepter' : 'refuser',
        'p_montant': montant?.mineur,
        'p_reste_en_classe': resteEnClasse,
        'p_motif': motif,
        'p_reference': reference,
        'p_cle': cle,
      },
    ),
  );

  @override
  Future<DemandeValidation> rendre({
    required String paiementId,
    required RaisonRemboursement raison,
    required String cle,
    Montant? montant,
    String? mot,
    bool? resteEnClasse,
    String? reference,
  }) async => demandeValidationJson(
    await appelerRemboursement(
      _appel,
      'remboursement_rendre',
      <String, dynamic>{
        'p_paiement': idPaiementJson(paiementId),
        'p_montant': montant?.mineur,
        'p_raison': raison.code,
        'p_mot': mot,
        'p_reste_en_classe': resteEnClasse,
        'p_reference': reference,
        'p_cle': cle,
      },
    ),
  );

  @override
  Future<IssueRemboursement> envoyer(String demandeId) async {
    final Object? r = await _envoi(<String, dynamic>{'demandeId': demandeId});
    final String etat = r is Map ? '${r['etat']}' : '';
    return switch (etat) {
      'envoyee' => IssueRemboursement.envoye,
      'remboursee' => IssueRemboursement.rembourse,
      'echec' => IssueRemboursement.refuse,
      _ => throw FormatException('issue de remboursement inconnue: $etat'),
    };
  }
}

/// Lit l'echec [e] de la fonction d'envoi : son corps d'abord, car un meme code
/// a plusieurs sens.
///
/// Une seule reponse est un refus : celle ou le prestataire a refuse. Un envoi
/// « a verifier » laisse un doute (la reponse du prestataire s'est perdue, ou
/// l'argent est parti sans etre note), comme toute reponse sans corps connu :
/// l'erreur remonte, et l'ecran relit la demande au lieu de dire « refuse ».
Map<String, dynamic> lireEchecEnvoi(FunctionException e) {
  final Object? corps = e.details;
  final Object? erreur = corps is Map ? corps['error'] : null;
  final bool doute =
      erreur == 'remboursement a verifier' ||
      corps is Map && corps['etat'] == 'incertain';
  if (doute) throw e;
  if (erreur == 'remboursement refuse par le prestataire') {
    return const <String, dynamic>{'etat': 'echec'};
  }
  if (e.status == 503 || e.status == 404) {
    throw const CapaciteIndisponible(_dependance);
  }
  throw e;
}

/// Un paiement rendu par `remboursement_paiements_eleve`.
PaiementRemboursable paiementRemboursableJson(Object? v) {
  final Map<String, dynamic> j = objetJson(v, 'paiement');
  final String devise = texteJson(j, 'devise');
  final Map<String, dynamic> d = j['detail'] is Map
      ? Map<String, dynamic>.from(j['detail'] as Map)
      : <String, dynamic>{};
  Montant? montant(Object? x) => x is int ? Montant(x, devise) : null;
  final int deja =
      (d['deja_rendu_mineur'] is int ? d['deja_rendu_mineur'] as int : 0) +
      (d['en_cours_mineur'] is int ? d['en_cours_mineur'] as int : 0);
  return PaiementRemboursable(
    commandeId: texteNullableJson(j, 'commande_id'),
    paiementId: texteNullableJson(d, 'paiement_id'),
    parCarte: d['moyen'] != 'autrement',
    reste: montant(d['reste_mineur']),
    // Un paiement note a la main n'a parfois aucune reference.
    reference: texteNullableJson(j, 'reference') ?? '',
    payeLe: DateTime.parse(texteJson(j, 'paye_le')),
    paye: Montant(entierJson(j, 'paye_mineur'), devise),
    propose: Montant(entierJson(j, 'montant_propose_mineur'), devise),
    regle: switch (d['regle']) {
      'delai' => RegleRemboursement.delai,
      'prepaiement' => RegleRemboursement.prepaiement,
      'hors_delai' => RegleRemboursement.horsDelai,
      'garantie' => RegleRemboursement.garantie,
      _ => RegleRemboursement.aucune,
    },
    dejaRendu: deja > 0 ? Montant(deja, devise) : null,
    seancesSuivies: d['seances_suivies'] is int
        ? d['seances_suivies'] as int
        : 0,
    prixSeance: montant(d['prix_seance_mineur']),
    moisCommences: d['mois_commences'] is int ? d['mois_commences'] as int : 0,
    prixMensuel: montant(d['prix_mensuel_mineur']),
    delaiJours: d['delai_jours'] is int ? d['delai_jours'] as int : null,
    pourUneDemande: d['pour_une_demande'] is bool
        ? d['pour_une_demande'] as bool
        : null,
    inutilise: montant(d['inutilise_mineur']),
  );
}
