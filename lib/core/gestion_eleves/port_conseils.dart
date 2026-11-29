// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS (CONTRAT-V1 §3.4, `MOTEURS.md`) :
// les classes conseillees pour un eleve ou un apprenant, les enseignants
// conseilles pour une classe, les profils semblables. Un moteur a regles :
// rien de valide n'est ecarte, rien d'invalide n'est cache (M1).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'conseils_supabase.dart';
import 'page_curseur.dart';

/// Une raison d'un conseil (`sens` : plus, moins, bloque).
class RaisonConseil {
  /// Cree la raison.
  const RaisonConseil({
    required this.code,
    required this.sens,
    this.poids = 0,
    this.params = const <String, Object?>{},
  });

  /// Lit une raison.
  factory RaisonConseil.depuisJson(Map<String, Object?> j) => RaisonConseil(
    code: j['code'] as String? ?? '',
    sens: j['sens'] as String? ?? 'plus',
    poids: (j['poids'] as num?)?.toInt() ?? 0,
    params: j['params'] is Map
        ? <String, Object?>{
            for (final MapEntry<dynamic, dynamic> e
                in (j['params'] as Map<dynamic, dynamic>).entries)
              e.key.toString(): e.value,
          }
        : const <String, Object?>{},
  );

  /// Le code de `MOTEURS.md`.
  final String code;

  /// `plus`, `moins` ou `bloque`.
  final String sens;

  /// Le poids du score.
  final int poids;

  /// Les valeurs de la phrase.
  final Map<String, Object?> params;

  /// Vrai quand la raison empeche le placement.
  bool get bloque => sens == 'bloque';
}

/// La cible d'un conseil.
sealed class CibleConseil {
  const CibleConseil({required this.id});

  /// Lit une cible selon son `type`.
  static CibleConseil depuisJson(Map<String, Object?> j) {
    final String id = j['id'] as String? ?? '';
    return switch (j['type']) {
      'enseignant' => CibleEnseignant(
        id: id,
        prenom: j['prenom'] as String? ?? '',
        nom: j['nom'] as String? ?? '',
        classes: (j['classes'] as num?)?.toInt() ?? 0,
      ),
      'eleve' => CibleEleve(
        id: id,
        prenom: j['prenom'] as String? ?? '',
        phase: j['phase'] as String?,
      ),
      _ => CibleClasse(
        id: id,
        libelle: j['libelle'] as String? ?? '',
        numero: (j['numero'] as num?)?.toInt(),
        places: (j['places'] as num?)?.toInt() ?? 0,
        enseignant: j['enseignant'] as String?,
        creneaux: <({int jour, int heure})>[
          if (j['creneaux'] is List)
            for (final Object? c in j['creneaux'] as List<dynamic>)
              if (c is Map)
                (
                  jour: (c['jour'] as num?)?.toInt() ?? 0,
                  heure: (c['heure'] as num?)?.toInt() ?? 0,
                ),
        ],
        fuseau: j['fuseau'] as String?,
      ),
    };
  }

  /// L'identifiant.
  final String id;
}

/// Une classe conseillee.
class CibleClasse extends CibleConseil {
  /// Cree la cible.
  const CibleClasse({
    required super.id,
    required this.libelle,
    this.numero,
    this.places = 0,
    this.enseignant,
    this.creneaux = const <({int jour, int heure})>[],
    this.fuseau,
  });

  /// Le libelle.
  final String libelle;

  /// Le numero de la classe parallele.
  final int? numero;

  /// Les places libres.
  final int places;

  /// Le nom de l'enseignant.
  final String? enseignant;

  /// Les creneaux (jour 1 a 7, heure de 0 a 23).
  final List<({int jour, int heure})> creneaux;

  /// Le fuseau des creneaux.
  final String? fuseau;
}

/// Un enseignant conseille.
class CibleEnseignant extends CibleConseil {
  /// Cree la cible.
  const CibleEnseignant({
    required super.id,
    required this.prenom,
    required this.nom,
    this.classes = 0,
  });

  /// Le prenom.
  final String prenom;

  /// Le nom.
  final String nom;

  /// Le nombre de classes.
  final int classes;
}

/// Un profil semblable.
class CibleEleve extends CibleConseil {
  /// Cree la cible.
  const CibleEleve({required super.id, required this.prenom, this.phase});

  /// Le prenom.
  final String prenom;

  /// La phase.
  final String? phase;
}

/// La bande d'un conseil (`MOTEURS.md` §7.4) : l'ordre est celui du serveur.
enum BandeConseil {
  /// Conseillee.
  conseille('conseille'),

  /// Aussi possible.
  possible('possible'),

  /// Ne convient pas : le placement est refuse, la raison est montree.
  neConvientPas('ne_convient_pas');

  const BandeConseil(this.code);

  /// La valeur serveur.
  final String code;

  /// Lit une bande ; `possible` si elle est inconnue.
  static BandeConseil depuis(Object? code) {
    for (final BandeConseil b in BandeConseil.values) {
      if (b.code == code) return b;
    }
    return BandeConseil.possible;
  }
}

Map<String, Object?> _objet(Object? v) => v is Map
    ? <String, Object?>{
        for (final MapEntry<dynamic, dynamic> e in v.entries)
          e.key.toString(): e.value,
      }
    : const <String, Object?>{};

/// Un conseil : une classe, son rang, son score et ses raisons.
class Conseil {
  /// Cree le conseil.
  const Conseil({
    required this.rang,
    required this.score,
    required this.conforme,
    required this.raisons,
    required this.cible,
    this.bande,
  });

  /// Lit une ligne de `classes_conseillees` (`MOTEURS.md` §7, migration
  /// 20261210152000) : `classe_id`, `libelle`, `numero`, `score` (0 a 1),
  /// `rang`, `bande`, `classe`, `blocages`, `reserves`, `raisons`.
  factory Conseil.depuisJson(Map<String, Object?> j) {
    final Map<String, Object?> classe = _objet(j['classe']);
    final Object? ens = classe['enseignant'];
    final Map<String, Object?> e = _objet(ens);
    final String nomEnseignant = <String>[
      if (e['prenom'] is String) e['prenom']! as String,
      if (e['nom'] is String) e['nom']! as String,
    ].join(' ');
    List<RaisonConseil> lire(Object? brut, String sensParDefaut) =>
        <RaisonConseil>[
          if (brut is List)
            for (final Object? r in brut)
              if (r is Map)
                RaisonConseil(
                  code: (_objet(r)['code'] as String? ?? '').toLowerCase(),
                  sens: _objet(r)['sens'] as String? ?? sensParDefaut,
                  poids: (_objet(r)['poids'] as num?)?.round() ?? 0,
                  params: _objet(_objet(r)['valeurs']),
                ),
        ];
    final List<RaisonConseil> blocages = lire(j['blocages'], 'bloque');
    final BandeConseil bande = BandeConseil.depuis(j['bande']);
    return Conseil(
      rang: (j['rang'] as num?)?.toInt() ?? 0,
      score: (((j['score'] as num?) ?? 0) * 100).round().clamp(0, 100),
      conforme: blocages.isEmpty && bande != BandeConseil.neConvientPas,
      bande: bande,
      raisons: <RaisonConseil>[
        ...blocages.map(
          (RaisonConseil r) => RaisonConseil(
            code: r.code,
            sens: 'bloque',
            params: r.params,
          ),
        ),
        // Une reserve ne bloque pas, mais elle pese contre.
        ...lire(j['reserves'], 'moins').map(
          (RaisonConseil r) => RaisonConseil(
            code: r.code,
            sens: 'moins',
            params: r.params,
          ),
        ),
        ...lire(j['raisons'], 'plus').where(
          (RaisonConseil r) => r.sens == 'plus' || r.sens == 'moins',
        ),
      ],
      cible: CibleClasse(
        id: j['classe_id'] as String? ?? '',
        libelle: j['libelle'] as String? ?? '',
        numero: (j['numero'] as num?)?.toInt(),
        places: (classe['places'] as num?)?.toInt() ?? 0,
        enseignant: nomEnseignant.isNotEmpty
            ? nomEnseignant
            : e['titre_public'] as String?,
        creneaux: <({int jour, int heure})>[
          if (classe['creneaux'] is List)
            for (final Object? c in classe['creneaux'] as List<dynamic>)
              if (c is Map)
                (
                  jour: (_objet(c)['jour'] as num?)?.toInt() ?? 0,
                  heure: (_objet(c)['heure'] as num?)?.toInt() ?? 0,
                ),
        ],
      ),
    );
  }

  /// Le rang, a partir de 1.
  final int rang;

  /// Le score, de 0 a 100.
  final int score;

  /// Vrai quand le placement est permis (aucun blocage).
  final bool conforme;

  /// La bande rendue par le serveur.
  final BandeConseil? bande;

  /// Les raisons : blocages, reserves, puis criteres.
  final List<RaisonConseil> raisons;

  /// La cible.
  final CibleConseil cible;
}

/// Les conseils du moteur.
abstract interface class PortConseils {
  /// Les classes conseillees pour [eleve] ou pour [apprenant] (exactement un).
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
  });

  /// Les enseignants conseilles pour la classe [classe].
  Future<PageCurseur<Conseil>> enseignantsConseilles(
    String classe, {
    String? curseur,
    int taille = 20,
  });

  /// Les profils qui ressemblent a [eleve] ou [apprenant].
  Future<PageCurseur<Conseil>> profilsSemblables({
    String? eleve,
    String? apprenant,
    Map<String, Object?> filtre = const <String, Object?>{},
    String? curseur,
    int taille = 50,
  });
}

/// Le port employe par l'application.
final Provider<PortConseils> portConseilsProvider = Provider<PortConseils>(
  (Ref ref) => ConseilsSupabase(Supabase.instance.client),
);
