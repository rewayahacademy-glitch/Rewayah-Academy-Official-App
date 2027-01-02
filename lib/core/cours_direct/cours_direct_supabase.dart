// « Cours en direct » servi par Supabase : `cours_en_ce_moment`,
// `enseignants_pour_cours`, `confier_cours`, `donner_ce_cours`,
// `reporter_cours_en_direct` (migration 20261227100000), puis la fonction
// `salle-gestes` (`suivre_decision`), qui fait sortir de la salle celui qui
// tenait le cours.

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../observabilite/journal_dev.dart';
import 'cours_direct.dart';

DateTime? _instant(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

PersonneDuCours _personne(Object? v) => v is Map
    ? (id: '${v['id']}', nom: v['nom'] as String? ?? '')
    : (id: '', nom: '');

GenrePersonne _genre(Object? v) => switch (v) {
  'male' => GenrePersonne.homme,
  'female' => GenrePersonne.femme,
  _ => GenrePersonne.inconnu,
};

MotifEleveDehors? _motif(Object? v) => switch (v) {
  'exclu' => MotifEleveDehors.exclu,
  'paiement' => MotifEleveDehors.paiement,
  'compte' => MotifEleveDehors.compte,
  _ => null,
};

/// Un code que cette version ne connait pas ne se devine pas : rien.
ProblemeDuCours? _probleme(Object? v) {
  if (v is! Map) return null;
  final CodeProbleme? code = switch (v['code']) {
    'eleves_seuls' => CodeProbleme.elevesSeuls,
    'remplacant_attendu' => CodeProbleme.remplacantAttendu,
    'enseignant_absent' => CodeProbleme.enseignantAbsent,
    'eleve_bloque' => CodeProbleme.eleveBloque,
    'va_et_vient' => CodeProbleme.vaEtVient,
    'eleves_absents' => CodeProbleme.elevesAbsents,
    'depassement' => CodeProbleme.depassement,
    _ => null,
  };
  if (code == null) return null;
  return ProblemeDuCours(
    code: code,
    depuis: _instant(v['depuis']),
    minutes: (v['minutes'] as num?)?.toInt() ?? 0,
    geste: switch (v['geste']) {
      'remplacer' => GesteProbleme.remplacer,
      'regler_paiement' => GesteProbleme.reglerPaiement,
      'regler_compte' => GesteProbleme.reglerCompte,
      'readmettre' => GesteProbleme.readmettre,
      'ecrire' => GesteProbleme.ecrire,
      'ecrire_famille' => GesteProbleme.ecrireFamille,
      _ => null,
    },
    prise: switch (v['pris_en_main']) {
      'enseignant_designe' => PriseEnMain.enseignantDesigne,
      'remplacant_cherche' => PriseEnMain.remplacantCherche,
      _ => null,
    },
    personnes: <PersonneDuProbleme>[
      for (final Object? p in v['personnes'] as List<dynamic>? ?? const [])
        if (p is Map)
          PersonneDuProbleme(
            id: '${p['id']}',
            appel: p['prenom'] as String? ?? p['nom'] as String? ?? '',
            genre: _genre(p['genre']),
            enseignant: p['qui'] == 'enseignant',
            motif: _motif(p['motif']),
            fois: (p['fois'] as num?)?.toInt() ?? 0,
          ),
    ],
  );
}

CauseCommune? _cause(Object? v) {
  if (v is! Map) return null;
  final DateTime? depuis = _instant(v['depuis']);
  final int? salles = (v['salles'] as num?)?.toInt();
  return depuis == null || salles == null
      ? null
      : (salles: salles, depuis: depuis);
}

/// Une ligne de `cours_en_ce_moment`. Pure, pour les tests. [recuLe] : l'heure de
/// l'appareil a la reception.
CoursDirect coursDirectJson(Map<String, dynamic> m, {DateTime? recuLe}) {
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
    personneDepuis: _instant(m['sans_personne_depuis']),
    termineTotLe: _instant(m['termine_tot_le']),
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
            motif: _motif(e['motif']),
            prenom: e['prenom'] as String?,
            genre: _genre(e['genre']),
            depuis: _instant(e['depuis']),
            prevenu: e['prevenu'] == true,
            foyer: e['foyer'] is Map
                ? (
                    id: '${(e['foyer'] as Map<dynamic, dynamic>)['id']}',
                    nom:
                        (e['foyer'] as Map<dynamic, dynamic>)['nom']
                            as String? ??
                        '',
                  )
                : null,
            age: (e['age'] as num?)?.toInt(),
            fuseau: e['fuseau'] as String?,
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
    probleme: _probleme(m['probleme']),
    prochainChangement: _instant(m['prochain_changement']),
    causeCommune: _cause(m['cause_commune']),
    tenuPrenom: tenu['prenom'] as String?,
    tenuGenre: _genre(tenu['genre']),
    tenuSortiLe: _instant(tenu['sorti_le']),
    fuseau: m['fuseau'] as String?,
    recuLe: recuLe,
    faits: m['faits'] is List
        ? <FaitDuCours>[
            for (final Object? f in m['faits'] as List<dynamic>)
              if (f is Map)
                if (_instant(f['quand']) case final DateTime quand)
                  (
                    quand: quand,
                    nature: switch (f['nature']) {
                      'entree' => NatureFait.entree,
                      'sortie' => NatureFait.sortie,
                      'nomme' => NatureFait.nomme,
                      _ => NatureFait.recherche,
                    },
                    nom: f['nom'] as String? ?? '',
                  ),
          ]
        : null,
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
    final Object? r = await _appeler('cours_en_ce_moment', <String, dynamic>{
      'p_classe': classeId,
      'p_session': seanceId,
    });
    return <CoursDirect>[
      if (r is List)
        for (final Object? l in r)
          if (l is Map<String, dynamic>)
            coursDirectJson(l, recuLe: DateTime.now()),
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

/// Les signaux de `public.cours_signaux` (migration 20261227100400), lus par la
/// direction seule : la RLS est appliquee par Realtime. Le paquet ne porte
/// aucune personne.
class SignauxCoursSupabase implements PortSignauxCours {
  /// Cree l'adaptateur.
  SignauxCoursSupabase(this._client);

  final SupabaseClient _client;
  int _rang = 0;

  @override
  Stream<SignalCours> ecouter() {
    late final StreamController<SignalCours> flux;
    RealtimeChannel? canal;
    void recu(PostgresChangePayload paquet) {
      final Object? id = paquet.newRecord['session_id'];
      if (id is String && !flux.isClosed) flux.add(CoursAChange(id));
    }

    flux = StreamController<SignalCours>(
      onListen: () {
        canal = _client.channel('cours-signaux:${++_rang}');
        for (final PostgresChangeEvent e in const <PostgresChangeEvent>[
          PostgresChangeEvent.insert,
          PostgresChangeEvent.update,
        ]) {
          canal!.onPostgresChanges(
            event: e,
            schema: 'public',
            table: 'cours_signaux',
            callback: recu,
          );
        }
        canal!.subscribe((RealtimeSubscribeStatus statut, Object? erreur) {
          if (flux.isClosed) return;
          if (erreur != null) {
            journalDev('Signaux des cours : ${statut.name}, $erreur');
          }
          flux.add(
            statut == RealtimeSubscribeStatus.subscribed
                ? const SignauxVivants()
                : const SignauxCoupes(),
          );
        });
      },
      onCancel: () async {
        final RealtimeChannel? c = canal;
        canal = null;
        if (c != null) await _client.removeChannel(c);
        await flux.close();
      },
    );
    return flux.stream;
  }
}
