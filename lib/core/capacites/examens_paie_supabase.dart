// Adaptateur H13-EXAMEN (18/12/2026, migration 20261218600100) : les gestes
// de l'examen de la paie d'un cours (`paie_contester`, `paie_retenir_cours`,
// `paie_examen_decider`) et la lecture de ce que le serveur en rend (cle
// `examen` des revenus de l'enseignant et du releve, cle `examens` d'une
// seance de la file). Le serveur garde chaque geste (role, compte valide,
// double verification de la direction, delai, plafond) ; rien n'est
// recalcule ici.

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../finance/montant.dart';
import 'port_examens_paie.dart';
import 'port_reglages_paie.dart' show SeancePaie;
import 'reglages_paie_supabase.dart';
import 'rpc_finance_supabase.dart';

const String _dependance = 'H13-EXAMEN';

/// Les examens de la paie servis par Supabase.
class ExamensPaieSupabase implements PortExamensPaie {
  /// Cree l'adaptateur sur le client de l'application.
  ExamensPaieSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  ExamensPaieSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  @override
  Future<ExamenSeanceEnseignant> contester({
    required String seanceId,
    required String phrase,
  }) async => decoderEnseignant(
    await _geste('paie_contester', <String, dynamic>{
      'p_seance': seanceId,
      'p_phrase': phrase,
    }),
  )!;

  @override
  Future<void> retenirCours({
    required String seanceId,
    required String enseignantId,
    required OrigineExamenPaie origine,
    required String note,
  }) async {
    await _geste('paie_retenir_cours', <String, dynamic>{
      'p_seance': seanceId,
      'p_enseignant': enseignantId,
      'p_origine': origine.name,
      'p_phrase': note,
    });
  }

  @override
  Future<SeancePaie> decider({
    required String examenId,
    required int? montantMineur,
    required String phrase,
  }) async => ReglagesPaieSupabase.decoderSeance(
    await _geste('paie_examen_decider', <String, dynamic>{
      'p_examen': examenId,
      'p_montant_minor': montantMineur,
      'p_phrase': phrase,
    }),
  );

  /// Un geste. Un refus de valeur (22023) devient [ExamenPaieRefuse] ; un
  /// refus de droit (42501) remonte tel quel, pour que l'ecran de la
  /// direction demande la double verification puis rejoue le geste.
  Future<Object?> _geste(String fonction, Map<String, dynamic> p) async {
    try {
      return await appelerFinance(_appel, fonction, _dependance, p);
    } on PostgrestException catch (e) {
      if (e.code == '22023') {
        final RefusExamenPaie raison = refusDe(e.message);
        throw ExamenPaieRefuse(
          raison,
          manque: raison == RefusExamenPaie.fondsInsuffisants
              ? manqueDe(e.details)
              : null,
        );
      }
      rethrow;
    }
  }

  /// Le refus dit par le premier mot du message du serveur.
  static RefusExamenPaie refusDe(String message) => switch (message) {
    // Le plafond d'abord : ses phrases disent aussi « montant ».
    final String m when m.contains('plafond_absent') =>
      RefusExamenPaie.plafondAbsent,
    final String m when m.contains('montant_au_dessus_du_plafond') =>
      RefusExamenPaie.plafond,
    final String m when m.startsWith('phrase_requise') =>
      RefusExamenPaie.phrase,
    final String m when m.startsWith('cours_introuvable') =>
      RefusExamenPaie.coursIntrouvable,
    final String m when m.startsWith('deja_contestee') =>
      RefusExamenPaie.dejaContestee,
    final String m when m.startsWith('cours_en_file') =>
      RefusExamenPaie.coursEnFile,
    final String m when m.startsWith('contestation_close') =>
      RefusExamenPaie.contestationClose,
    final String m when m.startsWith('mois_deja_verse') =>
      RefusExamenPaie.moisDejaVerse,
    final String m when m.startsWith('deja_signale') =>
      RefusExamenPaie.dejaSignale,
    final String m
        when m.startsWith('examen_deja_decide') ||
            m.startsWith('examen_introuvable') =>
      RefusExamenPaie.dejaDecide,
    final String m
        when m.startsWith('politique_absente') ||
            m.startsWith('taux_change_absent') =>
      RefusExamenPaie.calculImpossible,
    final String m when m.startsWith('fonds_insuffisants') =>
      RefusExamenPaie.fondsInsuffisants,
    _ => RefusExamenPaie.montant,
  };

  /// H16-CAISSE : ce qui manque, lu dans le detail JSON du refus
  /// (`{"manqueMineur": 60, "devise": "USD"}`) ; `null` s'il est illisible.
  static Montant? manqueDe(Object? details) {
    try {
      final Object? j = details is String ? jsonDecode(details) : details;
      if (j is! Map<String, dynamic>) return null;
      final Object? mineur = j['manqueMineur'];
      final Object? devise = j['devise'];
      if (mineur is! int || mineur <= 0 || devise is! String) return null;
      return Montant(mineur, devise);
    } on FormatException {
      return null;
    }
  }

  /// Decode la cle `examen` d'une seance des revenus de l'enseignant ;
  /// `null` pour un serveur d'avant le lot.
  static ExamenSeanceEnseignant? decoderEnseignant(Object? brut) {
    if (brut == null) return null;
    final Map<String, dynamic> j = objetJson(brut, 'examen');
    final Object? jusquAu = j['contesterJusquAu'];
    return ExamenSeanceEnseignant(
      peutContester: j['peutContester'] == true,
      contesterJusquAu: jusquAu == null ? null : dateJson(jusquAu, 'jusquAu'),
      contestation: _suivi(j['contestation']),
      signalement: _suivi(j['signalement']),
    );
  }

  /// Decode la cle `examen` d'une seance du releve d'un enseignant ; `null`
  /// pour un serveur d'avant le lot.
  static ExamenLigneReleve? decoderReleve(Object? brut) {
    if (brut == null) return null;
    final Map<String, dynamic> j = objetJson(brut, 'examen');
    return ExamenLigneReleve(
      peutRetenir: j['peutRetenir'] == true,
      signalement: _suivi(j['signalement']),
      contestation: _suivi(j['contestation']),
    );
  }

  /// Decode la cle `examens` d'une seance de la file ; une liste vide pour un
  /// serveur d'avant le lot.
  static List<ExamenPaie> decoderExamens(Object? brut) {
    if (brut == null) return const <ExamenPaie>[];
    return List<ExamenPaie>.unmodifiable(<ExamenPaie>[
      for (final Object? e in listeJson(brut, 'examens'))
        _examen(objetJson(e, 'examen')),
    ]);
  }

  static ExamenPaie _examen(Map<String, dynamic> j) {
    final Map<String, dynamic> ens = objetJson(j['enseignant'], 'enseignant');
    final Object? minutes = j['minutesMesurees'];
    return ExamenPaie(
      id: texteJson(j, 'id'),
      nature: _nature(j['nature']),
      origine: _origine(j['origine']),
      enseignantId: texteJson(ens, 'id'),
      enseignant: texteNullableJson(ens, 'nom'),
      phrase: texteJson(j, 'phrase'),
      ouvertLe: instantJson(j['ouvertLe'], 'ouvertLe'),
      ouvertPar: texteNullableJson(j, 'ouvertPar'),
      statut: _statut(j['statut']),
      devise: texteNullableJson(j, 'devise'),
      montantActuel: montantNullableJson(j['montantActuel'], 'montantActuel'),
      minutesMesurees: switch (minutes) {
        null => null,
        final int n => n,
        final num n => n.floor(),
        _ => throw FormatException('minutes invalides: $minutes'),
      },
      presences: List<PassageSalle>.unmodifiable(<PassageSalle>[
        for (final Object? p in listeJson(
          j['presences'] ?? const <Object?>[],
          'presences',
        ))
          if (objetJson(p, 'presence') case final Map<String, dynamic> q)
            PassageSalle(
              entree: q['type'] == 'joined',
              le: instantJson(q['le'], 'le'),
            ),
      ]),
      decision: _decision(j['decision']),
    );
  }

  static SuiviExamenPaie? _suivi(Object? brut) {
    if (brut == null) return null;
    final Map<String, dynamic> j = objetJson(brut, 'suivi');
    final Object? origine = j['origine'];
    return SuiviExamenPaie(
      statut: _statut(j['statut']),
      ouvertLe: instantJson(j['ouvertLe'], 'ouvertLe'),
      phrase: texteNullableJson(j, 'phrase'),
      origine: origine == null ? null : _origine(origine),
      ouvertPar: texteNullableJson(j, 'ouvertPar'),
      decision: _decision(j['decision']),
    );
  }

  static DecisionExamenPaie? _decision(Object? brut) {
    if (brut == null) return null;
    final Map<String, dynamic> j = objetJson(brut, 'decision');
    return DecisionExamenPaie(
      statut: _statut(j['statut']),
      phrase: texteJson(j, 'phrase'),
      le: instantJson(j['le'], 'le'),
      par: texteNullableJson(j, 'par'),
      avant: montantNullableJson(j['avant'], 'avant'),
      montant: montantNullableJson(j['montant'], 'montant'),
    );
  }

  static NatureExamenPaie _nature(Object? v) => switch (v) {
    'contestation' => NatureExamenPaie.contestation,
    'signalement' => NatureExamenPaie.signalement,
    _ => throw FormatException('nature d\'examen inconnue: $v'),
  };

  static OrigineExamenPaie _origine(Object? v) => switch (v) {
    'enseignant' => OrigineExamenPaie.enseignant,
    'famille' => OrigineExamenPaie.famille,
    'eleve' => OrigineExamenPaie.eleve,
    'direction' => OrigineExamenPaie.direction,
    _ => throw FormatException('origine d\'examen inconnue: $v'),
  };

  static StatutExamenPaie _statut(Object? v) => switch (v) {
    'ouvert' => StatutExamenPaie.ouvert,
    'maintenu' => StatutExamenPaie.maintenu,
    'montant_fixe' => StatutExamenPaie.montantFixe,
    _ => throw FormatException('statut d\'examen inconnu: $v'),
  };
}
