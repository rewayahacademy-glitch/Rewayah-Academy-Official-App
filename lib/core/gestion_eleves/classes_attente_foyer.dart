// CL-SANS-PROF (directeur, 01/12/2026) : un eleve place dans une classe qui
// attend son enseignant a sa place ; la famille voit « Classe confirmee,
// enseignant a venir ». Une seule lecture groupee pour tout le foyer
// (`classes_attente_enseignant_foyer`, migration 20261210208000, index
// seulement) : l'ecran filtre par eleve, il ne relit rien par profil.
//
// Une classe sans enseignant n'apparait pas dans `mes_groupes_famille_v`
// (jointure sur l'enseignant) et n'a aucune seance : sans cette lecture,
// l'accueil dirait « Aucune classe », ce qui serait faux.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Une classe qui attend son enseignant, vue par la famille d'un eleve.
@immutable
class ClasseAttenteFoyer {
  /// Cree la ligne.
  const ClasseAttenteFoyer({
    required this.eleveId,
    required this.groupeId,
    required this.libelle,
    required this.fuseau,
    required this.creneaux,
  });

  /// Lit une ligne de `classes_attente_enseignant_foyer`.
  factory ClasseAttenteFoyer.depuisLigne(Map<String, dynamic> ligne) {
    final Object? brut = ligne['creneaux'];
    return ClasseAttenteFoyer(
      eleveId: ligne['eleve_id'] as String,
      groupeId: ligne['groupe_id'] as String,
      libelle: (ligne['libelle'] as String?)?.trim() ?? '',
      fuseau: ligne['timezone_iana'] as String? ?? '',
      creneaux: <({int jour, int heure, int minute})>[
        if (brut is List)
          for (final Object? c in brut)
            if (c is Map &&
                c['jour'] is num &&
                c['heure'] is num &&
                (c['jour'] as num).toInt() >= 1 &&
                (c['jour'] as num).toInt() <= 7)
              (
                jour: (c['jour'] as num).toInt(),
                heure: (c['heure'] as num).toInt(),
                // HORAIRES-MINUTES (20261210216000) : 18:30 ; absente, 0.
                minute: c['minute'] is num ? (c['minute'] as num).toInt() : 0,
              ),
      ],
    );
  }

  /// L'eleve place dans la classe.
  final String eleveId;

  /// La classe.
  final String groupeId;

  /// Le nom de la classe.
  final String libelle;

  /// Le fuseau des heures de la classe (IANA).
  final String fuseau;

  /// Les creneaux de la semaine, dans le fuseau de la classe, minute
  /// comprise (0, 15, 30 ou 45).
  final List<({int jour, int heure, int minute})> creneaux;
}

/// La lecture des classes qui attendent leur enseignant, pour le foyer.
abstract interface class PortClassesAttenteFoyer {
  /// Les classes sans enseignant des eleves du foyer (ou de l'eleve
  /// connecte), une ligne par eleve et par classe.
  Future<List<ClasseAttenteFoyer>> lire();
}

/// L'adaptateur reel.
class ClassesAttenteFoyerSupabase implements PortClassesAttenteFoyer {
  /// Cree l'adaptateur.
  const ClassesAttenteFoyerSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ClasseAttenteFoyer>> lire() async {
    final List<dynamic> lignes = await _client.rpc<List<dynamic>>(
      'classes_attente_enseignant_foyer',
    );
    return <ClasseAttenteFoyer>[
      for (final dynamic l in lignes)
        if (l is Map<String, dynamic>) ClasseAttenteFoyer.depuisLigne(l),
    ];
  }
}

/// Le port employe par l'application ; nul hors du demarrage applicatif
/// (tests, apercu isole) : l'accueil garde alors son comportement d'avant.
final Provider<PortClassesAttenteFoyer?> portClassesAttenteFoyerProvider =
    Provider<PortClassesAttenteFoyer?>((Ref ref) {
      try {
        return ClassesAttenteFoyerSupabase(Supabase.instance.client);
      } on Object {
        return null;
      }
    });

/// Les classes sans enseignant du foyer, lues une fois pour tous les profils.
final FutureProvider<List<ClasseAttenteFoyer>> classesAttenteFoyerProvider =
    FutureProvider<List<ClasseAttenteFoyer>>((Ref ref) async {
      final PortClassesAttenteFoyer? port = ref.watch(
        portClassesAttenteFoyerProvider,
      );
      if (port == null) return const <ClasseAttenteFoyer>[];
      return port.lire();
    });
