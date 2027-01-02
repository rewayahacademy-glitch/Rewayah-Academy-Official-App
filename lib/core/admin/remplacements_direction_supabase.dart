// L'adaptateur Supabase du bilan des remplacements de la direction
// (`remplacements_direction`) et des enseignants qui peuvent reprendre une
// classe (`enseignants_pour_reaffectation`). Le serveur decide de tout ;
// l'adaptateur traduit ses reponses. Remplacer l'enseignant d'un cours vit dans
// `cours_direct/cours_direct_supabase.dart`.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_remplacements_direction.dart';

/// Lit le bilan rendu par `remplacements_direction`. Pure, pour les tests.
BilanRemplacements bilanDepuisJson(Object? reponse) {
  final Map<dynamic, dynamic> racine = reponse is Map
      ? reponse
      : const <String, dynamic>{};
  final List<RemplacementsTitulaire> titulaires = <RemplacementsTitulaire>[
    for (final dynamic l in (racine['par_enseignant'] as List?) ?? const [])
      if (l is Map)
        RemplacementsTitulaire(
          titulaireId: '${l['titulaire_id']}',
          titulaire: l['titulaire'] as String? ?? '',
          groupeId: '${l['groupe_id']}',
          classe: l['classe'] as String? ?? '',
          numeroDansFamille: (l['numero_dans_famille'] as num?)?.toInt(),
          seances: (l['seances'] as num?)?.toInt() ?? 0,
          remplacees: (l['remplacees'] as num?)?.toInt() ?? 0,
          sansRemplacant: (l['sans_remplacant'] as num?)?.toInt() ?? 0,
        ),
  ];
  final Map<String, RemplacementSeanceDirection> seances =
      <String, RemplacementSeanceDirection>{};
  for (final dynamic s in (racine['seances'] as List?) ?? const []) {
    if (s is! Map) continue;
    final EtatRemplacementSeance? etat = switch (s['etat']) {
      'absence_declaree' => EtatRemplacementSeance.absenceDeclaree,
      'remplacee' => EtatRemplacementSeance.remplacee,
      // H18-BIS (migration 20261220100000) : le motif dit pourquoi aucun
      // eleve ne pouvait entrer.
      'sans_eleve' => switch (s['motif']) {
        'aucun_eleve' => EtatRemplacementSeance.sansEleveAucun,
        'acces_suspendu' => EtatRemplacementSeance.sansEleveAccesSuspendu,
        'absence_annoncee' => EtatRemplacementSeance.sansEleveAbsence,
        _ => null,
      },
      // Migration 20261226402200 : les absences annoncees des eleves.
      'eleves_absents' =>
        s['tous'] == true
            ? EtatRemplacementSeance.absencesAnnoncees
            : EtatRemplacementSeance.elevesAbsents,
      _ => null,
    };
    if (etat == null) continue;
    final String id = '${s['seance_id']}';
    seances[id] = RemplacementSeanceDirection(
      seanceId: id,
      etat: etat,
      remplacant: s['remplacant'] as String?,
      horsGenre: s['hors_genre'] == true,
      absents: (s['absents'] as num?)?.toInt() ?? 0,
    );
  }
  return BilanRemplacements(parTitulaire: titulaires, seances: seances);
}

/// Les remplacements de la direction servis par Supabase.
class RemplacementsDirectionSupabase implements PortRemplacementsDirection {
  /// Cree l'adaptateur sur le client de l'application.
  const RemplacementsDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<BilanRemplacements> periode(DateTime debut, DateTime fin) async {
    final Object? reponse = await _client.rpc<Object?>(
      'remplacements_direction',
      params: <String, dynamic>{
        'p_debut': debut.toUtc().toIso8601String(),
        'p_fin': fin.toUtc().toIso8601String(),
      },
    );
    return bilanDepuisJson(reponse);
  }

  @override
  Future<List<RemplacantPossible>> possiblesReaffectation(
    String groupeId,
  ) async {
    final Object? reponse = await _client.rpc<Object?>(
      'enseignants_pour_reaffectation',
      params: <String, dynamic>{'p_groupe_id': groupeId},
    );
    return <RemplacantPossible>[
      if (reponse is List)
        for (final dynamic l in reponse)
          if (l is Map)
            RemplacantPossible(
              id: '${l['enseignant_id']}',
              nom: l['nom'] as String? ?? '',
              identifiant: l['identifiant'] as String? ?? '',
              // Le serveur n'a rendu que des enseignants du genre du public.
              genreCompatible: true,
            ),
    ];
  }
}
