// V1-E-ELEVES-FAMILLES-B : les signalements ouverts d'un eleve, lus par la
// direction (CONTRAT-V1 §3.2 : `signalements_ouverts_direction` est « inchangee
// (vague 2) » ; DECISIONS C7).
//
// Une seule source existe aujourd'hui : `student_concern`, depose par un
// enseignant. Il n'existe aucune lecture serveur des signalements de la
// famille ni de l'eleve adulte : l'ecran le dit, il n'invente rien. La file
// existante n'a pas de filtre par eleve : l'adaptateur garde les lignes dont
// `academy_id` (le matricule) est celui du dossier ; ce filtre est un tri
// d'affichage, pas une autorisation (la fonction serveur decide de ce qu'elle
// rend).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../tc_parcours/student_concern.dart'
    show CategorieSignalement, StatutSignalement;
import 'reponse_geste.dart' show CapaciteManquante;

/// Un signalement ouvert.
class SignalementEleve {
  /// Cree un signalement.
  const SignalementEleve({
    required this.id,
    required this.prioritaire,
    this.categorie,
    this.statut,
    this.creeLe,
    this.note,
  });

  /// Lit une ligne de `signalements_ouverts_direction`.
  factory SignalementEleve.depuisJson(Map<String, dynamic> j) =>
      SignalementEleve(
        id: (j['id'] as String?) ?? '',
        prioritaire: j['prioritaire'] == true,
        categorie: CategorieSignalement.depuisSql(j['categorie'] as String?),
        statut: StatutSignalement.depuisSql(j['statut'] as String?),
        creeLe: DateTime.tryParse((j['cree_le'] as String?) ?? ''),
        note: (j['internal_details'] as String?)?.trim(),
      );

  /// L'identifiant.
  final String id;

  /// Un signalement de securite d'un enfant.
  final bool prioritaire;

  /// La categorie.
  final CategorieSignalement? categorie;

  /// Le statut.
  final StatutSignalement? statut;

  /// La date du depot.
  final DateTime? creeLe;

  /// La note de l'enseignant, lue par la direction seulement.
  final String? note;
}

/// Lecture des signalements d'un eleve.
abstract interface class PortSignalementsEleve {
  /// Les signalements ouverts de l'eleve de matricule [matricule], le plus
  /// recent d'abord (l'ordre du serveur). Leve [CapaciteManquante] quand le
  /// serveur refuse la lecture.
  Future<List<SignalementEleve>> ouverts(String matricule);
}

/// L'adaptateur Supabase.
class SignalementsEleveSupabase implements PortSignalementsEleve {
  /// Cree l'adaptateur.
  const SignalementsEleveSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<List<SignalementEleve>> ouverts(String matricule) async {
    final Object? brut;
    try {
      brut = await _client.rpc<Object?>('signalements_ouverts_direction');
    } on PostgrestException catch (e) {
      // La garde leve P0001 sans code propre : c'est un refus de lecture.
      if (e.code == '42501' || e.code == 'P0001') {
        throw const CapaciteManquante();
      }
      rethrow;
    }
    if (brut is! List) return const <SignalementEleve>[];
    return <SignalementEleve>[
      for (final Object? l in brut)
        if (l is Map && l['academy_id'] == matricule)
          SignalementEleve.depuisJson(l.cast<String, dynamic>()),
    ];
  }
}

/// Le port des signalements d'un eleve.
final Provider<PortSignalementsEleve> portSignalementsEleveProvider =
    Provider<PortSignalementsEleve>(
      (Ref ref) => SignalementsEleveSupabase(Supabase.instance.client),
    );
