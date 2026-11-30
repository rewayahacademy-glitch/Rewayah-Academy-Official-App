// GESTION-CLASSES, CL-E2 : le port de lecture de la liste des classes
// (`lister_classes`, contrat CL-S2). Les ecrans codent contre cette interface ;
// le provider rend l'adaptateur Supabase ; les tests le remplacent par un faux.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'classes_supabase.dart';
import 'modeles_classes.dart';

/// Lecture de la liste des classes. Ni tri ni filtre cote client : tout part
/// au serveur.
abstract interface class PortClasses {
  /// Une page de classes (toutes les vues sauf `par_horaire`).
  Future<PageListeClasses> lister(
    VueClasses vue, {
    String? recherche,
    FiltreListeClasses filtre = const FiltreListeClasses(),
    TriClasses tri = TriClasses.nom,
    String? curseur,
    int taille = 50,
  });

  /// Une page de la vue `par_horaire`.
  Future<PageHoraires> listerParHoraire({
    FiltreListeClasses filtre = const FiltreListeClasses(),
    String? curseur,
    int taille = 50,
  });
}

/// Le port des classes : l'adaptateur Supabase en production.
final Provider<PortClasses> portClassesProvider = Provider<PortClasses>(
  (Ref ref) => ClassesSupabase(Supabase.instance.client),
);
