import 'package:supabase_flutter/supabase_flutter.dart';

import '../documents/carte_membre.dart'
    show CarteRefusee, LangueCarte, RefusCarte;
import '../documents/carte_membre_supabase.dart' show raisonDuRefus;
import '../documents/documents_attestes.dart' show DocumentAtteste;
import '../theme/app_delais.dart';
import 'contrats.dart';

/// Les contrats complets par les fonctions du serveur (migration
/// `20261225100000_contrats.sql`).
class ContratsSupabase implements PortContrats {
  /// Cree l'adaptateur.
  const ContratsSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<EtatContrat> lire(LangueCarte langue) async {
    final Object? brut = await _appelerContrat(
      _client,
      'contrat_lire',
      <String, Object?>{'p_langue': langue.name},
    );
    final EtatContrat etat = EtatContrat.depuis(brut);
    // Un contrat attend, mais il ne se lit pas : une panne, jamais « rien a
    // signer ».
    if (brut is Map && brut['a_signer'] == true && etat.aLire == null) {
      throw const ContratRefuse(RefusContrat.panne);
    }
    return etat;
  }

  @override
  Future<ContratSigne> signer({
    required ContratALire contrat,
    required String nom,
    required bool religion,
    bool? debutImmediat,
  }) async =>
      ContratSigne.depuis(
        await _appelerContrat(_client, 'contrat_signer', <String, Object?>{
          'p_version': contrat.version,
          'p_langue': contrat.langue.name,
          'p_nom': nom,
          'p_empreinte': contrat.empreinte,
          'p_accords': <String, Object?>{
            'religion': religion,
            'debut_immediat': ?debutImmediat,
          },
        }),
      ) ??
      (throw const ContratRefuse(RefusContrat.panne));

  @override
  Future<List<PieceLue>> relire(String contratId, LangueCarte langue) async =>
      piecesDepuis(
        await _appelerContrat(_client, 'contrat_relire', <String, Object?>{
          'p_contrat': contratId,
          'p_langue': langue.name,
        }),
      );

  @override
  Future<IdentitePapiers> identite() async => IdentitePapiers.depuis(
    await _appelerContrat(
      _client,
      'contrat_identite',
      const <String, Object?>{},
    ),
  );

  @override
  Future<IdentitePapiers> enregistrerIdentite(IdentitePapiers identite) async =>
      IdentitePapiers.depuis(
        await _appelerContrat(
          _client,
          'contrat_identite_enregistrer',
          <String, Object?>{
            'p_identite': <String, Object?>{
              'nom': identite.nom,
              'naissance': _jour(identite.naissance),
              'nationalite': identite.nationalite,
              'adresse': identite.adresse,
              'piece_fin': identite.pieceFin,
            },
          },
        ),
      );

  @override
  Future<ContratsPersonne> personne(String? personneId) async =>
      ContratsPersonne.depuis(
        await _appelerContrat(_client, 'contrats_personne', <String, Object?>{
          'p_personne': personneId,
        }),
      );

  @override
  Future<DocumentAtteste> imprimer({
    required String contratId,
    required PieceContrat piece,
    required LangueCarte langue,
    Set<ChampPapier> champs = const <ChampPapier>{},
  }) => _emettre('contrat_imprimer', <String, Object?>{
    'p_contrat': contratId,
    'p_piece': piece.name,
    'p_langue': langue.name,
    'p_champs': _noms(champs),
  });

  @override
  Future<DocumentAtteste> papier({
    required String personneId,
    required PapierDemarche papier,
    required LangueCarte langue,
    DateTime? du,
    DateTime? au,
    Set<ChampPapier> champs = const <ChampPapier>{},
  }) => _emettre(
    switch (papier) {
      PapierDemarche.attestation => 'emettre_attestation_collaboration',
      PapierDemarche.activite => 'emettre_releve_activite',
      PapierDemarche.versements => 'emettre_releve_versements',
    },
    <String, Object?>{
      'p_personne': personneId,
      'p_langue': langue.name,
      'p_champs': _noms(champs),
      if (papier != PapierDemarche.attestation) ...<String, Object?>{
        'p_du': _jour(du),
        'p_au': _jour(au),
      },
    },
  );

  // Un exemplaire ou un papier se refuse comme tout document atteste : la meme
  // feuille dit la raison.
  Future<DocumentAtteste> _emettre(
    String fonction,
    Map<String, Object?> choix,
  ) async {
    try {
      return DocumentAtteste.depuis(
            await _client
                .rpc<Object?>(fonction, params: choix)
                .timeout(AppDelais.requeteMax),
          ) ??
          (throw const CarteRefusee(RefusCarte.panne));
    } on PostgrestException catch (e) {
      throw CarteRefusee(raisonDuRefus(e.code));
    }
  }
}

/// Les contrats, cote direction, par les memes fonctions.
class ContratsDirectionSupabase implements PortContratsDirection {
  /// Cree l'adaptateur.
  const ContratsDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<ContratsDirection> lire() async => ContratsDirection.depuis(
    await _appelerContrat(
      _client,
      'contrats_direction',
      const <String, Object?>{},
    ),
  );

  @override
  Future<List<PieceLue>> apercu(
    SorteContratComplet sorte,
    String version,
    LangueCarte langue,
  ) async => piecesDepuis(
    await _appelerContrat(_client, 'contrat_apercu', <String, Object?>{
      'p_sorte': sorte.valeurBase,
      'p_version': version,
      'p_langue': langue.name,
    }),
  );

  @override
  Future<ContratsDirection> mettreEnVigueur({
    required VersionContratComplet version,
    required String nom,
    required FonctionSignataire fonction,
  }) async => ContratsDirection.depuis(
    await _appelerContrat(
      _client,
      'contrat_mettre_en_vigueur',
      <String, Object?>{
        'p_sorte': version.sorte.valeurBase,
        'p_version': version.version,
        'p_nom': nom,
        'p_fonction': fonction.valeurBase,
      },
    ),
  );
}

List<String> _noms(Set<ChampPapier> champs) => <String>[
  for (final ChampPapier c in champs) c.valeurBase,
];

String? _jour(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

Future<Object?> _appelerContrat(
  SupabaseClient client,
  String fonction,
  Map<String, Object?> choix,
) async {
  try {
    return await client
        .rpc<Object?>(fonction, params: choix)
        .timeout(AppDelais.requeteMax);
  } on PostgrestException catch (e) {
    // La fonction n'existe pas : ce serveur ne sert pas encore les contrats. Il
    // n'y a donc rien a lire, et ce n'est pas une panne.
    if (e.code == 'PGRST202') return null;
    throw ContratRefuse(raisonDuRefusContrat(e.code, e.message));
  }
}

/// La raison d'un refus du serveur. Pure, testee.
RefusContrat raisonDuRefusContrat(String? code, String message) =>
    switch (code) {
      '42501' => RefusContrat.acces,
      'PT409' || '409' => RefusContrat.texteChange,
      '22023' when message.contains('accord') => RefusContrat.accord,
      '22023' => RefusContrat.nom,
      _ => RefusContrat.panne,
    };
