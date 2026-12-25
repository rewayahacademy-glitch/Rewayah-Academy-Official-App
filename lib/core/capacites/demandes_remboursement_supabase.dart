// Demander un remboursement, servi par `remboursement_prevoir`,
// `remboursement_demander` et `mes_demandes_remboursement`.
//
// **Aucun calcul** : une somme absente reste absente, une date absente aussi.
// Une fonction absente (base d'avant) se dit [CapaciteIndisponible] ; un refus
// de la base devient [RefusRemboursement], rien n'est enregistre ; une coupure
// remonte telle quelle, personne ne sait alors si le geste est enregistre.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../finance/montant.dart';
import 'capacite_indisponible.dart';
import 'port_demandes_remboursement.dart';
import 'rpc_finance_supabase.dart';

const String _dependance = DemandesRemboursementIndisponibles.dependance;

/// Les demandes de remboursement servies par Supabase.
class DemandesRemboursementSupabase implements PortDemandesRemboursement {
  /// Cree l'adaptateur sur le client de l'application.
  DemandesRemboursementSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  DemandesRemboursementSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  /// La base a deja dit qu'elle n'a pas ce suivi.
  bool _suiviAbsent = false;

  @override
  Future<PrevisionRemboursement> prevoir(String paiementId) async =>
      previsionRemboursementJson(
        await appelerRemboursement(
          _appel,
          'remboursement_prevoir',
          <String, dynamic>{'p_paiement': idPaiementJson(paiementId)},
        ),
      );

  @override
  Future<DemandeRemboursement> demander({
    required String paiementId,
    required RaisonRemboursement raison,
    required String cle,
    String? mot,
  }) async => demandeRemboursementJson(
    await appelerRemboursement(
      _appel,
      'remboursement_demander',
      <String, dynamic>{
        'p_paiement': idPaiementJson(paiementId),
        'p_raison': raison.code,
        'p_mot': mot,
        'p_cle': cle,
      },
    ),
  );

  @override
  Future<List<DemandeRemboursement>> mesDemandes() async {
    final Object? lues;
    try {
      lues = await appelerRemboursement(_appel, 'mes_demandes_remboursement');
    } on CapaciteIndisponible {
      _suiviAbsent = true;
      rethrow;
    } on RefusRemboursement {
      // La fonction a repondu : elle est la.
      _suiviAbsent = false;
      rethrow;
    } on Object {
      // Une coupure ne cache rien quand il n'y a pas de suivi a lire.
      if (_suiviAbsent) throw const CapaciteIndisponible(_dependance);
      rethrow;
    }
    _suiviAbsent = false;
    return List<DemandeRemboursement>.unmodifiable(<DemandeRemboursement>[
      for (final Object? d in listeJson(lues, 'demandes'))
        demandeRemboursementJson(d),
    ]);
  }
}

/// Appelle [fonction] et type ses refus. Partage avec la direction.
Future<Object?> appelerRemboursement(
  AppelRpc appel,
  String fonction, [
  Map<String, dynamic>? params,
]) async {
  try {
    return await appelerFinance(appel, fonction, _dependance, params);
  } on PostgrestException catch (e) {
    // Postgres ne connait pas la fonction : absente, elle n'a rien refuse.
    if (e.code == '42883') throw const CapaciteIndisponible(_dependance);
    final RefusRemboursement? refus = refusRemboursement(e);
    if (refus == null) rethrow;
    throw refus;
  }
}

/// Un refus de la base (SQLSTATE) : la transaction est annulee, rien n'est
/// ecrit. Une connexion perdue (08, 57P) ou une reponse de la passerelle
/// (« 504 ») n'en est pas un : le geste est peut-etre enregistre.
final RegExp _refusDeLaBase = RegExp(r'^(?!08|57P)[0-9A-Z]{5}$');

/// Le refus que porte [e], ou `null` quand la base n'a pas repondu : l'erreur
/// remonte alors telle quelle.
RefusRemboursement? refusRemboursement(PostgrestException e) {
  final String code = e.code ?? '';
  final MotifRefusRemboursement? motif = _refusDeLaBase.hasMatch(code)
      ? MotifRefusRemboursement.deCode(code) ?? MotifRefusRemboursement.autre
      : null;
  if (motif == null) return null;
  final Object? detail = e.details;
  return RefusRemboursement(
    motif,
    cause: motif == MotifRefusRemboursement.raisonNonApplicable
        ? CauseImpossible.deCode(detail)
        : null,
    mineur: switch (motif) {
      MotifRefusRemboursement.sommeTropBasse ||
      MotifRefusRemboursement.sommeTropHaute ||
      MotifRefusRemboursement.sommeRequise => int.tryParse('$detail'),
      _ => null,
    },
    demandeId: switch (detail) {
      final String id
          when motif == MotifRefusRemboursement.dejaRenduALInstant &&
              id.isNotEmpty =>
        id,
      _ => null,
    },
  );
}

/// L'identifiant numerique d'un paiement. Un identifiant d'une autre forme
/// n'existe pas pour le serveur : le refus est dit sans l'appeler.
int idPaiementJson(String id) =>
    int.tryParse(id) ??
    (throw const RefusRemboursement(MotifRefusRemboursement.introuvable));

/// Ce que rend `remboursement_prevoir`.
PrevisionRemboursement previsionRemboursementJson(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'prevision');
  final Object? demande = j['demande'];
  // La direction lit la forme de « A valider », qui n'a pas de `paiementId` a
  // son premier niveau : seul son identifiant sert.
  final Map<String, dynamic>? ouverte = demande == null
      ? null
      : objetJson(demande, 'demande');
  return PrevisionRemboursement(
    paiementId: texteJson(j, 'paiementId'),
    eleveId: texteJson(j, 'eleveId'),
    prenom: texteJson(j, 'prenom'),
    payeLe: instantJson(j['payeLe'], 'payeLe'),
    paye: montantJson(j['paye'], 'paye'),
    dejaRendu: montantJson(j['dejaRendu'], 'dejaRendu'),
    reste: montantJson(j['reste'], 'reste'),
    parCarte: _parCarte(j['moyen']),
    enClasse: booleenJson(j, 'enClasse'),
    dansDelai: booleenJson(j, 'dansDelai'),
    finDelai: _instantOuNul(j, 'finDelai'),
    finDuMois: dateJson(j['finDuMois'], 'finDuMois'),
    demande: ouverte == null || ouverte.containsKey('nature')
        ? null
        : demandeRemboursementJson(ouverte),
    demandeOuverteId: ouverte == null ? null : texteJson(ouverte, 'id'),
    cas: List<CasRemboursement>.unmodifiable(<CasRemboursement>[
      for (final Object? r in listeJson(j['raisons'], 'raisons')) ?_cas(r),
    ]),
    jamais: List<JamaisRembourse>.unmodifiable(<JamaisRembourse>[
      for (final Object? q in listeJson(
        j['jamais'] ?? const <Object?>[],
        'jamais',
      ))
        ?JamaisRembourse.deCode(objetJson(q, 'jamais')['code']),
    ]),
  );
}

/// Une demande, telle que la lit celui qui paie.
DemandeRemboursement demandeRemboursementJson(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'demande');
  final EtapeRemboursement? etape = EtapeRemboursement.deCode(j['etat']);
  if (etape == null) throw FormatException('etape inconnue: ${j['etat']}');
  return DemandeRemboursement(
    id: texteJson(j, 'id'),
    paiementId: texteJson(j, 'paiementId'),
    eleveId: texteJson(j, 'eleveId'),
    prenom: texteJson(j, 'prenom'),
    raison: RaisonRemboursement.deCode(j['raison']),
    etape: etape,
    demandeLe: instantJson(j['demandeLe'], 'demandeLe'),
    parCarte: _parCarte(j['moyen']),
    mot: texteNullableJson(j, 'mot'),
    decideLe: _instantOuNul(j, 'decideLe'),
    motif: texteNullableJson(j, 'motif'),
    montant: montantNullableJson(j['montant'], 'montant'),
    classe: EffetClasse.deCode(j['classe']),
    finLe: _dateOuNul(j, 'finLe'),
    sortiLe: _instantOuNul(j, 'sortiLe'),
    envoyeLe: _instantOuNul(j, 'envoyeLe'),
    rembourseLe: _instantOuNul(j, 'rembourseLe'),
    echecLe: _instantOuNul(j, 'echecLe'),
  );
}

/// L'objet `remboursement` d'une demande de « A valider » ; [demande] est la
/// demande entiere, qui porte la raison, la reference et ce que la personne
/// connectee peut faire.
RemboursementAValider remboursementAValiderJson(Map<String, dynamic> demande) {
  final Map<String, dynamic> j = objetJson(
    demande['remboursement'],
    'remboursement',
  );
  final EtapeRemboursement? etape = EtapeRemboursement.deCode(j['etape']);
  if (etape == null) throw FormatException('etape inconnue: ${j['etape']}');
  final OrigineRemboursement? origine = OrigineRemboursement.deCode(
    j['origine'],
  );
  if (origine == null) {
    throw FormatException('origine inconnue: ${j['origine']}');
  }
  final RaisonRemboursement? raison = RaisonRemboursement.deCode(
    demande['raison'],
  );
  final EffetClasse? classe = EffetClasse.deCode(j['classe']);
  final List<Object?> actions = listeJson(demande['actions'], 'actions');
  final Object? seances = j['seancesSuivies'];
  final Object? reste = j['resteEnClasse'];
  final bool aSaisir = j['aSaisir'] == true;
  return RemboursementAValider(
    paiementId: texteJson(j, 'paiementId'),
    paiementReference: texteNullableJson(j, 'paiementReference'),
    payeLe: instantJson(j['payeLe'], 'payeLe'),
    parCarte: _parCarte(j['moyen']),
    origine: origine,
    raison: raison,
    mot: texteNullableJson(j, 'mot'),
    paye: montantJson(j['paye'], 'paye'),
    dejaRendu: montantJson(j['dejaRendu'], 'dejaRendu'),
    reste: montantJson(j['reste'], 'reste'),
    conseille: montantJson(j['conseille'], 'conseille'),
    plancher: montantJson(j['plancher'], 'plancher'),
    seancesSuivies: seances is int ? seances : 0,
    dansDelai: booleenJson(j, 'dansDelai'),
    refusPossible: booleenJson(j, 'refusPossible'),
    classe: classe,
    finLe: _dateOuNul(j, 'finLe'),
    geste: montantNullableJson(j['geste'], 'geste'),
    enClasse: booleenJson(j, 'enClasse'),
    etape: etape,
    resteEnClasse: reste is bool ? reste : null,
    sortiLe: _instantOuNul(j, 'sortiLe'),
    reference: texteNullableJson(demande, 'reference'),
    envoiId: texteNullableJson(j, 'remboursementId'),
    aEnvoyer: booleenJson(j, 'aEnvoyer'),
    incertainLe: _instantOuNul(j, 'incertainLe'),
    // Sans somme conseillee, les deux issues valent pour une somme de zero.
    issues: aSaisir ? null : issuesRemboursementJson(j['issues']),
    aSaisir: aSaisir,
    creditParrainage: _montantPositif(j, 'creditParrainage'),
    departAEnregistrer: j['departAEnregistrer'] == true,
    // Un code que cette version ne connait pas : la demande se lit, elle
    // s'accepte depuis une version a jour, qui sait dire ce qui suivra.
    peutAccepter:
        actions.contains('accepter') && raison != null && classe != null,
    peutRefuser: actions.contains('refuser'),
  );
}

/// Les deux issues d'une decision libre, ou `null` quand le serveur ne les rend
/// pas.
IssuesRemboursement? issuesRemboursementJson(Object? brut) {
  if (brut == null) return null;
  final Map<String, dynamic> j = objetJson(brut, 'issues');
  final Map<String, dynamic> sort = objetJson(j['sort'], 'sort');
  final Map<String, dynamic> reste = objetJson(j['reste'], 'reste');
  return IssuesRemboursement(
    sort: montantJson(sort['montant'], 'sort'),
    reste: montantJson(reste['montant'], 'reste'),
    geste: montantNullableJson(reste['geste'], 'geste'),
    aVenir: montantNullableJson(reste['aVenir'], 'aVenir'),
  );
}

/// Ce que la direction lit avant d'ecrire une somme, ou `null` quand le serveur
/// ne le rend pas.
FaitsRemboursement? _faits(Object? brut) {
  if (brut == null) return null;
  final Map<String, dynamic> j = objetJson(brut, 'faits');
  return FaitsRemboursement(
    seancesSuivies: entierJson(j, 'seancesSuivies'),
    seancesManquees: entierJson(j, 'seancesManquees'),
    seancesRestantes: entierJson(j, 'seancesRestantes'),
    moisAVenir: montantJson(j['moisAVenir'], 'moisAVenir'),
  );
}

/// Un montant qui n'a de sens que s'il est positif ; `null` sinon.
Montant? _montantPositif(Map<String, dynamic> j, String cle) {
  final Montant? m = montantNullableJson(j[cle], cle);
  return m != null && m.mineur > 0 ? m : null;
}

/// Une raison ; `null` pour un code ou un effet que cette version ne connait
/// pas : elle n'est pas montree, plutot que mal dite.
CasRemboursement? _cas(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'raison');
  final RaisonRemboursement? raison = RaisonRemboursement.deCode(j['code']);
  final EffetClasse? classe = EffetClasse.deCode(j['classe']);
  if (raison == null || classe == null) return null;
  final bool possible = booleenJson(j, 'possible');
  final Object? seances = j['seancesSuivies'];
  if (seances != null && seances is! int) {
    throw const FormatException('seances suivies invalides');
  }
  final bool aSaisir = j['aSaisir'] == true;
  return CasRemboursement(
    raison: raison,
    possible: possible,
    cause: possible ? null : CauseImpossible.deCode(j['cause']),
    classe: classe,
    finLe: _dateOuNul(j, 'finLe'),
    motRequis: j['motRequis'] == true,
    seancesSuivies: seances as int?,
    montant: montantNullableJson(j['montant'], 'montant'),
    issues: aSaisir ? null : issuesRemboursementJson(j['issues']),
    aSaisir: aSaisir,
    faits: _faits(j['faits']),
    creditParrainage: _montantPositif(j, 'creditParrainage'),
  );
}

bool _parCarte(Object? moyen) => switch (moyen) {
  'carte' => true,
  'autrement' => false,
  _ => throw FormatException('moyen inconnu: $moyen'),
};

DateTime? _instantOuNul(Map<String, dynamic> j, String cle) =>
    j[cle] == null ? null : instantJson(j[cle], cle);

DateTime? _dateOuNul(Map<String, dynamic> j, String cle) =>
    j[cle] == null ? null : dateJson(j[cle], cle);
