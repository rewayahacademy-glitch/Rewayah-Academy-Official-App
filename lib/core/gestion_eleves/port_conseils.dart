// SOCLE TEMPORAIRE (V1-E-ELEVES-FAMILLES-B, 29/11/2026) : suit CONTRAT-V1
// §3.4 et §4.3, limite aux classes conseillees d'un eleve. A la fusion du
// socle de `V1-E-BARRE-INSCRIPTIONS`, garder SA version.
//
// Ecart a relever (rapport) : le contrat §3.4 ne porte ni `bande` ni
// `blocages`, MOTEURS.md §3.6 et §7.4 si. La lecture est tolerante : `bande`
// quand le serveur la rend ; sinon `conforme` vrai = « possible » et faux =
// « ne convient pas ». Le client n'invente jamais « conseille » : l'ordre et
// la bande sont ceux du serveur (MOTEURS P8).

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

  /// Lit une ligne ; nulle si la cible n'a pas d'identifiant.
  static Conseil? depuisJson(Map<String, dynamic> j) {
    final Map<String, dynamic> c =
        ((j['cible'] as Map?) ?? const <String, dynamic>{})
            .cast<String, dynamic>();
    final String? id = (c['id'] ?? j['classe_id']) as String?;
    if (id == null) return null;
    final Object? e = c['enseignant'];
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
    final Object? r = j['raisons'];
    return Conseil(
      rang: (j['rang'] as num?)?.toInt() ?? 0,
      score: (j['score'] as num?)?.toDouble(),
      bande: bande,
      raisons: r is List
          ? r
                .whereType<Map<dynamic, dynamic>>()
                .map((m) => RaisonConseil.depuisJson(m.cast<String, dynamic>()))
                .toList()
          : const <RaisonConseil>[],
      cible: CibleClasseConseil(
        id: id,
        libelle: (c['libelle'] ?? j['libelle']) as String? ?? '',
        numero: ((c['numero'] ?? j['numero']) as num?)?.toInt(),
        places: (c['places'] as num?)?.toInt(),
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
        'p_eleve': eleve,
        'p_apprenant': apprenant,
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
    return PageCurseur<Conseil>(
      lignes: lignes,
      total: (m['total'] as num?)?.toInt() ?? lignes.length,
      suivant: m['suivant'] as String?,
      taille: (m['taille'] as num?)?.toInt() ?? taille,
    );
  }
}

/// Le port des conseils.
final Provider<PortConseils> portConseilsProvider = Provider<PortConseils>(
  (Ref ref) => ConseilsSupabase(Supabase.instance.client),
);
