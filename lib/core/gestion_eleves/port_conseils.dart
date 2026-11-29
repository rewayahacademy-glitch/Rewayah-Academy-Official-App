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

/// Un conseil.
class Conseil {
  /// Cree le conseil.
  const Conseil({
    required this.rang,
    required this.score,
    required this.conforme,
    required this.raisons,
    required this.cible,
  });

  /// Lit une ligne.
  factory Conseil.depuisJson(Map<String, Object?> j) => Conseil(
    rang: (j['rang'] as num?)?.toInt() ?? 0,
    score: (j['score'] as num?)?.toInt() ?? 0,
    conforme: j['conforme'] == true,
    raisons: <RaisonConseil>[
      if (j['raisons'] is List)
        for (final Object? r in j['raisons'] as List<dynamic>)
          if (r is Map)
            RaisonConseil.depuisJson(<String, Object?>{
              for (final MapEntry<dynamic, dynamic> e in r.entries)
                e.key.toString(): e.value,
            }),
    ],
    cible: CibleConseil.depuisJson(
      j['cible'] is Map
          ? <String, Object?>{
              for (final MapEntry<dynamic, dynamic> e
                  in (j['cible'] as Map<dynamic, dynamic>).entries)
                e.key.toString(): e.value,
            }
          : const <String, Object?>{},
    ),
  );

  /// Le rang, a partir de 1.
  final int rang;

  /// Le score, de 0 a 100.
  final int score;

  /// Vrai quand le placement est permis.
  final bool conforme;

  /// Les raisons.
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
