// « Cours en direct » servi par Supabase : `cours_en_direct`,
// `enseignants_pour_cours`, `confier_cours`, `donner_ce_cours`,
// `reporter_cours_en_direct` (migration 20261227100000), puis la fonction
// `salle-gestes` (`suivre_decision`), qui fait sortir de la salle celui qui
// tenait le cours.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../observabilite/journal_dev.dart';
import 'cours_direct.dart';

DateTime? _instant(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

PersonneDuCours _personne(Object? v) => v is Map
    ? (id: '${v['id']}', nom: v['nom'] as String? ?? '')
    : (id: '', nom: '');

/// Une ligne de `cours_en_direct`. Pure, pour les tests.
CoursDirect coursDirectJson(Map<String, dynamic> m) {
  final Map<dynamic, dynamic> tenu = m['tenu_par'] as Map<dynamic, dynamic>;
  return CoursDirect(
    seanceId: m['session_id'] as String,
    classeId: m['classe_id'] as String,
    classe: m['classe'] as String? ?? '',
    debut: _instant(m['debut'])!,
    fin: _instant(m['fin'])!,
    maintenant: _instant(m['maintenant'])!,
    commence: m['commence'] == true,
    tenuPar: _personne(tenu),
    role: switch (tenu['role']) {
      'direction' => RoleDuCours.direction,
      'remplacant' => RoleDuCours.remplacant,
      _ => RoleDuCours.titulaire,
    },
    present: tenu['present'] == true,
    parMoi: tenu['moi'] == true,
    depuis: _instant(tenu['depuis']),
    titulaire: _personne(m['titulaire']),
    personneDepuis: _instant(m['personne_depuis']),
    eleves: <EleveDuCours>[
      for (final Object? e in m['eleves'] as List<dynamic>? ?? const [])
        if (e is Map)
          EleveDuCours(
            id: '${e['id']}',
            nom: e['nom'] as String? ?? '',
            etat: switch (e['etat']) {
              'present' => EtatEleveDuCours.present,
              'bloque' => EtatEleveDuCours.bloque,
              'sorti' => EtatEleveDuCours.sorti,
              _ => EtatEleveDuCours.absent,
            },
            motif: switch (e['motif']) {
              'exclu' => MotifEleveDehors.exclu,
              'paiement' => MotifEleveDehors.paiement,
              'compte' => MotifEleveDehors.compte,
              _ => null,
            },
          ),
    ],
    directionPresente:
        (m['direction'] as List<dynamic>? ?? const []).isNotEmpty,
    recherche: m['recherche'] == true,
    designe: m['designe_le'] != null,
    designeEntre: m['designe_entre'] == true,
    proposerAutre: m['proposer_autre'] == true,
    peutRemplacer: m['peut_remplacer'] == true,
    peutDonner: m['peut_donner'] == true,
    peutReporter: m['peut_reporter'] == true,
    regarderPermis: m['regarder_permis'] == true,
  );
}

/// La reponse de `enseignants_pour_cours`. Pure, pour les tests.
ChoixPourCours choixPourCoursJson(Map<String, dynamic> m) {
  final Object? tenu = m['tenu_par'];
  return ChoixPourCours(
    classeId: m['classe_id'] as String,
    commence: m['commence'] == true,
    titulaire: _personne(m['titulaire']),
    tenuPar: _personne(tenu),
    present: tenu is Map && tenu['present'] == true,
    motif: m['motif_suggere'] == 'connexion'
        ? MotifRemplacement.connexion
        : MotifRemplacement.absent,
    enseignants: <EnseignantPourCours>[
      for (final Object? e in m['enseignants'] as List<dynamic>? ?? const [])
        if (e is Map)
          EnseignantPourCours(
            id: '${e['id']}',
            nom: e['nom'] as String? ?? '',
            identifiant: e['identifiant'] as String? ?? '',
            genreCompatible: e['genre_compatible'] == true,
            libre: e['libre'] == true,
            titulaire: e['lien'] == 'titulaire',
            dejaPasse: e['lien'] == 'deja_passe',
            tient: e['tient'] == true,
          ),
    ],
  );
}

/// Le refus dit par le serveur ; `null` : une panne, pas un refus.
RefusCours? refusCoursDepuis(PostgrestException e) => switch (e.message) {
  'SeanceTenue' => RefusCours.tenu,
  'SeanceIndisponible' || 'RemplacementDejaPris' => RefusCours.indisponible,
  'RemplacementSansEleve' => RefusCours.sansEleve,
  'RemplacantIncompatible' || 'RemplacantDejaRetenu' => RefusCours.incompatible,
  'RemplacantOccupe' => RefusCours.occupe,
  'DirectionHorsDeLaSalle' => RefusCours.horsDeLaSalle,
  _ when e.code == '42501' || e.code == 'PGRST202' => RefusCours.interdit,
  _ => null,
};

/// Le port servi par Supabase.
class CoursDirectSupabase implements PortCoursDirect {
  /// Cree l'adaptateur.
  const CoursDirectSupabase(this._client);

  final SupabaseClient _client;

  Future<Object?> _appeler(String fonction, Map<String, dynamic> params) async {
    try {
      return await _client.rpc<Object?>(fonction, params: params);
    } on PostgrestException catch (e) {
      final RefusCours? refus = refusCoursDepuis(e);
      if (refus != null) throw CoursRefuse(refus);
      rethrow;
    }
  }

  /// La salle suit ce que la base vient de retenir. Un echec ne defait rien :
  /// le jeton de celui qui tenait le cours n'est plus renouvele, et le prochain
  /// enseignant qui entre declenche la meme sortie.
  Future<void> _suivreLaDecision(String seanceId) async {
    try {
      await _client.functions.invoke(
        'salle-gestes',
        body: <String, dynamic>{
          'session_id': seanceId,
          'geste': 'suivre_decision',
        },
      );
    } on Object catch (e) {
      journalDev('salle : decision non suivie ($e)');
    }
  }

  @override
  Future<List<CoursDirect>> lire({String? classeId, String? seanceId}) async {
    final Object? r = await _appeler('cours_en_direct', <String, dynamic>{
      'p_classe': classeId,
      'p_session': seanceId,
    });
    return <CoursDirect>[
      if (r is List)
        for (final Object? l in r)
          if (l is Map<String, dynamic>) coursDirectJson(l),
    ];
  }

  @override
  Future<ChoixPourCours> enseignants(String seanceId) async {
    final Object? r = await _appeler(
      'enseignants_pour_cours',
      <String, dynamic>{'p_session_id': seanceId},
    );
    if (r is! Map<String, dynamic>) {
      throw const FormatException('Réponse enseignants_pour_cours invalide');
    }
    return choixPourCoursJson(r);
  }

  @override
  Future<void> confier({
    required String seanceId,
    required String enseignantId,
    required String cle,
    required MotifRemplacement motif,
    required bool horsGenre,
    required bool confirme,
    String? precision,
  }) async {
    await _appeler('confier_cours', <String, dynamic>{
      'p_session_id': seanceId,
      'p_enseignant_id': enseignantId,
      'p_cle': cle,
      'p_motif': motif.code,
      'p_hors_genre': horsGenre,
      'p_confirme': confirme,
      'p_precision': precision,
    });
    await _suivreLaDecision(seanceId);
  }

  @override
  Future<void> donner({required String seanceId, required String cle}) async {
    await _appeler('donner_ce_cours', <String, dynamic>{
      'p_session_id': seanceId,
      'p_cle': cle,
    });
    await _suivreLaDecision(seanceId);
  }

  @override
  Future<void> reporter(String seanceId) => _appeler(
    'reporter_cours_en_direct',
    <String, dynamic>{'p_session_id': seanceId},
  );
}
