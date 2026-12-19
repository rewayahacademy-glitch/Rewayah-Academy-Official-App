// Adaptateur REGLAGES-PAIE (11/12/2026) : les reglages de la paie lus par
// `reglages_paie_direction` (migration 20261211297000), le minimum de
// versement des remplacements fixe par `fixer_minimum_remplacement`
// (migration 20261211261000). Le serveur garde les deux appels (direction,
// compte valide) ; rien n'est recalcule ici. Les reglages du point de fin de
// seance : `reglages_point_seance_direction` et `fixer_reglages_point_seance`
// (migration 20261211297100). H1-SUITE (18/12/2026, migration
// 20261218100000) : la file des seances dont la paie attend la direction
// (`paie_seances_a_regler`) et ses trois gestes (`paie_seance_fixer_montant`,
// `paie_seance_retenir_duree`, `paie_seance_reprendre`), qui rendent la
// seance telle qu'elle est ecrite. H16-TER (19/12/2026, migration
// 20261221200000) : la meme lecture rend les sommes qui manquaient a un
// remboursement (`manques`), et « J'ai remis la somme »
// (`paie_remboursement_somme_remise`) ferme l'une d'elles.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'capacite_indisponible.dart';
import 'examens_paie_supabase.dart';
import 'port_reglages_paie.dart';
import 'rpc_finance_supabase.dart';

const String _dependance = 'REGLAGES-PAIE';
const String _dependancePoint = 'REGLAGES-PAIE-POINT-SEANCE';
const String _dependanceFile = 'H1-SUITE';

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

  @override
  Future<ReglagesPointSeance> lirePointSeance() async => decoderPointSeance(
    await appelerFinance(
      _appel,
      'reglages_point_seance_direction',
      _dependancePoint,
    ),
  );

  @override
  Future<ReglagesPointSeance> fixerPointSeance(
    ReglagesPointSeance reglages,
  ) async {
    try {
      return decoderPointSeance(
        await appelerFinance(
          _appel,
          'fixer_reglages_point_seance',
          _dependancePoint,
          <String, dynamic>{
            'p_modifiable_heures': reglages.modifiableHeures,
            'p_a_suivi_par_semaine': reglages.aSuiviParSemaine,
            'p_tient_lieu_de_cahier': reglages.tientLieuDeCahier,
          },
        ),
      );
    } on PostgrestException catch (e) {
      if (e.code == '22023') {
        throw const ReglagePaieRefuse(RefusReglagePaie.valeur);
      }
      if (e.code == '42501') {
        throw const ReglagePaieRefuse(RefusReglagePaie.droit);
      }
      rethrow;
    }
  }

  @override
  Future<SeancesPaieADecider> seancesADecider() async {
    try {
      return decoderFile(
        await appelerFinance(_appel, 'paie_seances_a_regler', _dependanceFile),
      );
    } on PostgrestException catch (e) {
      // Une personne hors direction et comptabilite : rien a montrer.
      if (e.code == '42501') {
        throw const CapaciteIndisponible(_dependanceFile);
      }
      rethrow;
    }
  }

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) => _geste('paie_seance_fixer_montant', <String, dynamic>{
    'p_seance': seanceId,
    'p_montant_minor': montantMineur,
    'p_motif': motif,
  });

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) => _geste(
    'paie_seance_retenir_duree',
    <String, dynamic>{'p_seance': seanceId},
  );

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) =>
      _geste('paie_seance_reprendre', <String, dynamic>{'p_seance': seanceId});

  @override
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) async {
    try {
      return decoderManque(
        await appelerFinance(
          _appel,
          'paie_remboursement_somme_remise',
          _dependanceFile,
          <String, dynamic>{'p_ligne': ligne, 'p_cle_idempotence': cle},
        ),
      );
    } on PostgrestException catch (e) {
      // La ligne n'est plus une somme a remettre (ou n'existe pas).
      if (e.code == '22023') {
        throw const SeancePaieRefusee(RefusSeancePaie.dejaReglee);
      }
      rethrow;
    }
  }

  /// Un geste de la file. Un refus de valeur (22023) devient
  /// [SeancePaieRefusee] ; un refus de droit (42501) remonte tel quel, pour
  /// que l'ecran demande la double verification puis rejoue le geste.
  Future<SeancePaie> _geste(String fonction, Map<String, dynamic> p) async {
    try {
      return decoderSeance(
        await appelerFinance(_appel, fonction, _dependanceFile, p),
      );
    } on PostgrestException catch (e) {
      if (e.code == '22023') {
        // Le plafond d'abord : ses phrases disent aussi « montant ».
        throw SeancePaieRefusee(switch (e.message) {
          final String m when m.contains('plafond_absent') =>
            RefusSeancePaie.plafondAbsent,
          final String m when m.contains('montant_au_dessus_du_plafond') =>
            RefusSeancePaie.plafond,
          final String m when m.contains('montant') => RefusSeancePaie.montant,
          final String m when m.contains('motif') => RefusSeancePaie.motif,
          final String m when m.contains('fenetre') => RefusSeancePaie.fenetre,
          _ => RefusSeancePaie.dejaReglee,
        });
      }
      rethrow;
    }
  }

  /// Decode la reponse de `paie_seances_a_regler`, sans rien recalculer.
  static SeancesPaieADecider decoderFile(Object? brut) {
    final Map<String, dynamic> j = objetJson(brut, 'file');
    return SeancesPaieADecider(
      peutDecider: booleenJson(j, 'peutDecider'),
      seances: List<SeancePaie>.unmodifiable(<SeancePaie>[
        for (final Object? s in listeJson(j['seances'], 'seances'))
          decoderSeance(s),
      ]),
      // H16-TER : absent d'un serveur d'avant le lot.
      manques: j['manques'] == null
          ? const <SommeARemettre>[]
          : List<SommeARemettre>.unmodifiable(<SommeARemettre>[
              for (final Object? m in listeJson(j['manques'], 'manques'))
                decoderManque(m),
            ]),
    );
  }

  /// Decode une somme a remettre (`private.h16ter_manque_json`).
  static SommeARemettre decoderManque(Object? brut) {
    final Map<String, dynamic> j = objetJson(brut, 'manque');
    final String? famille = texteNullableJson(j, 'famille');
    final bool remise = switch (j['etat']) {
      'a_remettre' => false,
      'remise' => true,
      final Object? e => throw FormatException('etat de somme inconnu: $e'),
    };
    return SommeARemettre(
      id: entierJson(j, 'id'),
      remboursement: montantJson(j['remboursement'], 'remboursement'),
      manque: montantJson(j['manque'], 'manque'),
      le: instantJson(j['le'], 'le'),
      famille: famille == null || famille.trim().isEmpty ? null : famille,
      remise: remise,
      remisePar: remise ? texteNullableJson(j, 'remisePar') : null,
      // Une somme remise porte toujours son moment (contrainte de la file).
      remiseLe: remise ? instantJson(j['remiseLe'], 'remiseLe') : null,
      // Reponse du geste seulement (H16-TER) : absents de la liste.
      deja: j['deja'] == true,
      seancesPayees: switch (j['seancesPayees']) {
        final int n when n > 0 => n,
        _ => 0,
      },
    );
  }

  /// Decode une seance de la file (`private.h1s_seance_json`).
  static SeancePaie decoderSeance(Object? brut) {
    final Map<String, dynamic> j = objetJson(brut, 'seance');
    final Map<String, dynamic> ens = j['enseignant'] == null
        ? const <String, dynamic>{}
        : objetJson(j['enseignant'], 'enseignant');
    final Object? tarif = j['tarifAujourdhui'];
    final Object? decision = j['decision'];
    final Object? traiteLe = j['traiteLe'];
    final Object? payeeLe = j['payeeLe'];
    return SeancePaie(
      seanceId: texteJson(j, 'seanceId'),
      debut: instantJson(j['debut'], 'debut'),
      etat: switch (j['etat']) {
        'en_file' => EtatSeancePaie.enFile,
        'payee' => EtatSeancePaie.payee,
        'abandonnee' => EtatSeancePaie.abandonnee,
        'rien_du' => EtatSeancePaie.rienDu,
        final Object? e => throw FormatException('etat de seance inconnu: $e'),
      },
      devise: texteJson(j, 'devise'),
      classe: texteNullableJson(j, 'classe'),
      adulte: j['public'] == 'adulte',
      enseignant: texteNullableJson(ens, 'nom'),
      cause: switch (j['cause']) {
        null => null,
        'politique_sans_taux' => CauseSeancePaie.politiqueSansTaux,
        'echec_technique' => CauseSeancePaie.echecTechnique,
        'duree_non_mesuree' => CauseSeancePaie.dureeNonMesuree,
        'reglage_duree_absent' => CauseSeancePaie.reglageDureeAbsent,
        'taux_change_absent' => CauseSeancePaie.tauxChangeAbsent,
        'deja_payee' => CauseSeancePaie.dejaPayee,
        'fonds_insuffisants' => CauseSeancePaie.fondsInsuffisants,
        _ => CauseSeancePaie.autre,
      },
      geste: switch (j['geste']) {
        null => null,
        'fixer_montant' => GesteSeancePaie.fixerMontant,
        'retenir_duree' => GesteSeancePaie.retenirDuree,
        'reprendre' => GesteSeancePaie.reprendre,
        final Object? g => throw FormatException('geste inconnu: $g'),
      },
      enseignantMinutes: _entier(j['enseignantMinutes']) ?? 0,
      elevesPresents: _entier(j['elevesPresents']) ?? 0,
      elevesInscrits: _entier(j['elevesInscrits']) ?? 0,
      fenetreMinutes: _entier(j['fenetreMinutes']),
      montantDuree: montantNullableJson(j['montantDuree'], 'montantDuree'),
      tarifAujourdhui: tarif == null ? null : _tarif(objetJson(tarif, 'tarif')),
      decision: decision == null
          ? null
          : _decision(objetJson(decision, 'decision')),
      montant: montantNullableJson(j['montant'], 'montant'),
      traiteLe: traiteLe == null ? null : instantJson(traiteLe, 'traiteLe'),
      traitePar: texteNullableJson(j, 'traitePar'),
      traiteSysteme: j['traiteSysteme'] != null,
      traiteMotif: texteNullableJson(j, 'traiteMotif'),
      montantMax: montantNullableJson(j['montantMax'], 'montantMax'),
      payeeLe: payeeLe == null ? null : instantJson(payeeLe, 'payeeLe'),
      dejaPayee: j['dejaPayee'] == true,
      // H13 : les examens de ce cours (absents d'un serveur d'avant le lot).
      examens: ExamensPaieSupabase.decoderExamens(j['examens']),
      // H16-CAISSE : absent d'un serveur d'avant le lot.
      fonds: j['fonds'] == null ? null : _fonds(objetJson(j['fonds'], 'fonds')),
    );
  }

  static FondsSeancePaie _fonds(Map<String, dynamic> f) {
    final Object? constateLe = f['constateLe'];
    return FondsSeancePaie(
      du: montantJson(f['du'], 'du'),
      manque: montantJson(f['manque'], 'manque'),
      depuis: instantJson(f['depuis'], 'depuis'),
      constateLe: constateLe == null
          ? null
          : instantJson(constateLe, 'constateLe'),
    );
  }

  static TarifAujourdhui _tarif(Map<String, dynamic> t) => TarifAujourdhui(
    politique: texteJson(t, 'politique'),
    montant: montantJson(t['montant'], 'montant'),
    taux: montantJson(t['taux'], 'taux'),
    presents: _entier(t['presents']) ?? 0,
    minutes: _entier(t['minutes']) ?? 0,
  );

  static DecisionSeancePaie _decision(Map<String, dynamic> d) {
    final Object? le = d['le'];
    return DecisionSeancePaie(
      montant: montantNullableJson(d['montant'], 'montant'),
      minutes: _entier(d['minutes']),
      motif: texteNullableJson(d, 'motif'),
      par: texteNullableJson(d, 'par'),
      le: le == null ? null : instantJson(le, 'le'),
    );
  }

  /// Un entier JSON, ou `null` ; un nombre a virgule est refuse.
  static int? _entier(Object? v) => switch (v) {
    null => null,
    final int n => n,
    _ => throw FormatException('entier invalide: $v'),
  };

  /// Decode la reponse de `reglages_point_seance_direction` et de
  /// `fixer_reglages_point_seance`.
  static ReglagesPointSeance decoderPointSeance(Object? brut) {
    final Map<String, dynamic> j = objetJson(brut, 'pointSeance');
    return ReglagesPointSeance(
      modifiableHeures: entierJson(j, 'modifiableHeures'),
      aSuiviParSemaine: entierJson(j, 'aSuiviParSemaine'),
      tientLieuDeCahier: booleenJson(j, 'tientLieuDeCahier'),
    );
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
