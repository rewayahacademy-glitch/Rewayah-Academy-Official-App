// SOCLE TEMPORAIRE (V1-E-ELEVES-FAMILLES-B, 29/11/2026) : suit CONTRAT-V1
// §3.4 et §4.3, limite aux classes conseillees d'un eleve. A la fusion du
// socle de `V1-E-BARRE-INSCRIPTIONS`, garder SA version.
//
// Forme de la reponse : `MOTEURS.md` §7 et la migration
// `20261210152000_ge_moteurs_classes.sql` (PR #737). Les noms de parametres
// sont ceux de MOTEURS §7.1 (`p_eleve_id`, `p_apprenant_id`, `p_mode`), pas
// ceux de l'ancien CONTRAT §3.4. L'ordre et la bande sont ceux du serveur :
// le client n'ordonne, ne filtre et ne recalcule rien (MOTEURS P8). Une
// ligne sans `bande` (ancienne forme) se lit « possible » ou « ne convient
// pas » d'apres `conforme`, jamais « conseillee ».

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'page_curseur.dart';

/// La bande d'une ligne de conseil.
enum BandeConseil {
  /// Conseillee par le serveur.
  conseille,

  /// Possible.
  possible,

  /// Ne convient pas.
  neConvientPas,
}

/// Une raison, par son code.
class RaisonConseil {
  /// Cree une raison.
  const RaisonConseil({
    required this.code,
    required this.sens,
    this.poids = 0,
    this.params = const <String, Object?>{},
  });

  /// Lit une raison.
  factory RaisonConseil.depuisJson(Map<String, dynamic> j) => RaisonConseil(
    code: (j['code'] as String?) ?? '',
    sens: (j['sens'] as String?) ?? 'neutre',
    poids: (j['poids'] as num?)?.toInt() ?? 0,
    params:
        ((j['params'] ?? j['valeurs']) as Map?)?.cast<String, Object?>() ??
        const <String, Object?>{},
  );

  /// Le code (`meme_langue`, `CLASSE_PLEINE`...).
  final String code;

  /// `plus`, `moins`, `bloque` ou `neutre`.
  final String sens;

  /// Le poids.
  final int poids;

  /// Les valeurs.
  final Map<String, Object?> params;
}

/// Une classe cible d'un conseil.
class CibleClasseConseil {
  /// Cree la cible.
  const CibleClasseConseil({
    required this.id,
    required this.libelle,
    this.numero,
    this.places,
    this.enseignant,
  });

  /// La classe.
  final String id;

  /// Son nom.
  final String libelle;

  /// Son numero.
  final int? numero;

  /// Les places libres.
  final int? places;

  /// Son enseignant.
  final String? enseignant;
}

/// Une ligne de conseil.
class Conseil {
  /// Cree un conseil.
  const Conseil({
    required this.rang,
    required this.bande,
    required this.raisons,
    required this.cible,
    this.score,
  });

  /// Lit une ligne ; nulle si la classe n'a pas d'identifiant.
  static Conseil? depuisJson(Map<String, dynamic> j) {
    final Map<String, dynamic> c =
        ((j['cible'] as Map?) ?? const <String, dynamic>{})
            .cast<String, dynamic>();
    final Map<String, dynamic> classe =
        ((j['classe'] as Map?) ?? const <String, dynamic>{})
            .cast<String, dynamic>();
    final String? id = (j['classe_id'] ?? c['id']) as String?;
    if (id == null) return null;
    final Object? e = classe['enseignant'] ?? c['enseignant'];
    final String? ens = e is String
        ? e
        : e is Map
        ? '${e['prenom'] ?? ''} ${e['nom'] ?? ''}'.trim()
        : null;
    final BandeConseil bande = switch (j['bande']) {
      'conseille' => BandeConseil.conseille,
      'possible' => BandeConseil.possible,
      'ne_convient_pas' => BandeConseil.neConvientPas,
      _ =>
        j['conforme'] == false
            ? BandeConseil.neConvientPas
            : BandeConseil.possible,
    };
    List<RaisonConseil> liste(Object? v, String? sens) => v is List
        ? <RaisonConseil>[
            for (final Object? m in v)
              if (m is Map)
                RaisonConseil.depuisJson(<String, dynamic>{
                  ...m.cast<String, dynamic>(),
                  'sens': ?sens,
                }),
          ]
        : const <RaisonConseil>[];
    final List<RaisonConseil> raisons = liste(j['raisons'], null);
    final Set<String> deja = <String>{
      for (final RaisonConseil r in raisons)
        if (r.sens == 'moins' || r.sens == 'bloque') r.code,
    };
    // Les blocages et les reserves sont rendus a part par le serveur : ils
    // sont montres avec les raisons, jamais caches.
    return Conseil(
      rang: (j['rang'] as num?)?.toInt() ?? 0,
      score: (j['score'] as num?)?.toDouble(),
      bande: bande,
      raisons: <RaisonConseil>[
        ...raisons,
        for (final RaisonConseil r in liste(j['blocages'], 'bloque'))
          if (!deja.contains(r.code)) r,
        for (final RaisonConseil r in liste(j['reserves'], 'moins'))
          if (!deja.contains(r.code)) r,
      ],
      cible: CibleClasseConseil(
        id: id,
        libelle: (j['libelle'] ?? c['libelle']) as String? ?? '',
        numero: ((j['numero'] ?? c['numero']) as num?)?.toInt(),
        places: ((classe['places'] ?? c['places']) as num?)?.toInt(),
        enseignant: ens == null || ens.isEmpty ? null : ens,
      ),
    );
  }

  /// Le rang rendu par le serveur.
  final int rang;

  /// La bande.
  final BandeConseil bande;

  /// Le score.
  final double? score;

  /// Les raisons.
  final List<RaisonConseil> raisons;

  /// La classe.
  final CibleClasseConseil cible;
}

/// Lecture des conseils.
abstract interface class PortConseils {
  /// `classes_conseillees` pour un eleve, dans l'ordre du serveur.
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
  });
}

/// L'adaptateur Supabase.
class ConseilsSupabase implements PortConseils {
  /// Cree l'adaptateur.
  const ConseilsSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
  }) async {
    final Object? r = await _client.rpc<Object?>(
      'classes_conseillees',
      params: <String, dynamic>{
        'p_eleve_id': eleve,
        'p_apprenant_id': apprenant,
        'p_mode': 'placement',
        'p_curseur': curseur,
        'p_taille': taille,
      },
    );
    final Map<String, dynamic> m = ((r as Map?) ?? const <String, dynamic>{})
        .cast<String, dynamic>();
    final List<dynamic> l = (m['lignes'] as List?) ?? const <dynamic>[];
    final List<Conseil> lignes = <Conseil>[
      for (final Object? e in l)
        if (e is Map) ?Conseil.depuisJson(e.cast<String, dynamic>()),
    ];
    final Map<String, dynamic> page =
        ((m['page'] as Map?) ?? const <String, dynamic>{})
            .cast<String, dynamic>();
    final Object? compte = ((m['meta'] as Map?)?['compte'] as Map?)?['total'];
    return PageCurseur<Conseil>(
      lignes: lignes,
      total: (compte as num?)?.toInt() ?? lignes.length,
      suivant: page['fin'] == true
          ? null
          : (page['curseur_suivant'] as String?) ?? m['suivant'] as String?,
      taille: (page['taille'] as num?)?.toInt() ?? taille,
    );
  }
}

/// Le port des conseils.
final Provider<PortConseils> portConseilsProvider = Provider<PortConseils>(
  (Ref ref) => ConseilsSupabase(Supabase.instance.client),
);
