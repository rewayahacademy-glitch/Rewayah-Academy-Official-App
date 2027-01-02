// Les classes qui ne suivent pas un reglage de l'academie. Le serveur sait en
// tenir deux sortes : le nombre de places d'une classe (`groupes.seuil_max`) et
// la visite des parents (`groupes.observation_source`). Aucune autre n'est
// inventee ici.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_reglages.dart';

/// Ce qu'une classe ouverte porte d'elle-meme.
@immutable
class ClasseReglee {
  /// Cree la classe.
  const ClasseReglee({
    required this.id,
    required this.nom,
    required this.enfants,
    required this.places,
    required this.visitesPropres,
  });

  /// La classe.
  final String id;

  /// Son nom.
  final String nom;

  /// Une classe d'enfants.
  final bool enfants;

  /// Son nombre de places.
  final int places;

  /// Sa visite des parents est reglee pour elle seule, ou eteinte.
  final bool visitesPropres;
}

/// La lecture des classes ouvertes et de ce qu'elles portent.
abstract interface class PortClassesReglees {
  /// Les classes ouvertes, cours individuels exclus.
  Future<List<ClasseReglee>> lire();
}

/// L'adaptateur du serveur.
class ClassesRegleesSupabase implements PortClassesReglees {
  /// Cree l'adaptateur.
  const ClassesRegleesSupabase(this._client);

  final SupabaseClient Function() _client;

  @override
  Future<List<ClasseReglee>> lire() async {
    final List<Map<String, dynamic>> lignes = await _client()
        .from('groupes')
        .select('id, libelle, type_public, seuil_max, observation_source')
        .isFilter('ended_at', null)
        .gt('seuil_max', 1)
        .order('libelle')
        .limit(500);
    return <ClasseReglee>[
      for (final Map<String, dynamic> l in lignes)
        ClasseReglee(
          id: l['id'] as String,
          nom: l['libelle'] as String? ?? '',
          enfants: l['type_public'] == 'enfant',
          places: (l['seuil_max'] as num).toInt(),
          visitesPropres: l['observation_source'] != 'academie',
        ),
    ];
  }
}

/// Le port.
final Provider<PortClassesReglees> portClassesRegleesProvider =
    Provider<PortClassesReglees>(
      (Ref ref) => ClassesRegleesSupabase(() => Supabase.instance.client),
    );

/// Les classes ouvertes.
final FutureProvider<List<ClasseReglee>> classesRegleesProvider =
    FutureProvider.autoDispose<List<ClasseReglee>>(
      (Ref ref) => ref.watch(portClassesRegleesProvider).lire(),
    );

/// Les reglages qu'une classe peut porter autrement.
const Set<String> reglagesAClassesAPart = <String>{
  'groupe.capacite_enfant',
  'groupe.capacite_adulte',
  'observation.max_visits_per_session',
  'observation.max_seconds_per_visit',
  'observation.max_total_seconds',
};

/// Les classes de [classes] qui ne suivent pas le reglage [id], dont la valeur
/// commune est [commune].
List<ClasseReglee> classesAPart(
  String id,
  int? commune,
  List<ClasseReglee> classes, {
  int? debutants,
}) => switch (id) {
  'groupe.capacite_enfant' || 'groupe.capacite_adulte' => <ClasseReglee>[
    for (final ClasseReglee c in classes)
      if (c.enfants == (id == 'groupe.capacite_enfant') &&
          c.places != commune &&
          // Une classe de debutants suit son propre reglage.
          c.places != debutants)
        c,
  ],
  'observation.max_visits_per_session' ||
  'observation.max_seconds_per_visit' ||
  'observation.max_total_seconds' => <ClasseReglee>[
    for (final ClasseReglee c in classes)
      if (c.visitesPropres) c,
  ],
  _ => const <ClasseReglee>[],
};

/// Les classes a part du reglage [id] ; vide tant que rien n'est lu.
final ProviderFamily<List<ClasseReglee>, String> exceptionsReglageProvider =
    Provider.autoDispose.family<List<ClasseReglee>, String>((
      Ref ref,
      String id,
    ) {
      if (!reglagesAClassesAPart.contains(id)) return const <ClasseReglee>[];
      final ValeursReglages? v = ref.watch(valeursReglagesProvider).value;
      if (v == null) return const <ClasseReglee>[];
      return classesAPart(
        id,
        v.entier(id),
        ref.watch(classesRegleesProvider).value ?? const <ClasseReglee>[],
        debutants: v.entier('groupe.capacite_debutant'),
      );
    });
