// GESTION-CLASSES, CL-E2 : les lectures de la page Classes. Deux requetes
// egales partagent la meme lecture ; la page suivante est une autre requete
// (son curseur). Un echec n'est pas relance en boucle : il se dit, avec
// « Reessayer ».

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import 'modeles_classes.dart';
import 'port_classes.dart';

/// Ce que la liste demande au serveur (toutes les vues sauf `par_horaire`).
@immutable
class RequeteListeClasses {
  /// Cree une requete.
  const RequeteListeClasses({
    this.vue = VueClasses.ouvertes,
    this.recherche = '',
    this.filtre = const FiltreListeClasses(),
    this.tri = TriClasses.nom,
    this.curseur,
    this.taille = 50,
  });

  /// La vue.
  final VueClasses vue;

  /// Le texte cherche ; vide : aucune recherche.
  final String recherche;

  /// Les filtres.
  final FiltreListeClasses filtre;

  /// Le tri.
  final TriClasses tri;

  /// Le curseur de la page, nul pour la premiere.
  final String? curseur;

  /// La taille de page (1 a 100).
  final int taille;

  @override
  bool operator ==(Object other) =>
      other is RequeteListeClasses &&
      other.vue == vue &&
      other.recherche == recherche &&
      other.filtre == filtre &&
      other.tri == tri &&
      other.curseur == curseur &&
      other.taille == taille;

  @override
  int get hashCode => Object.hash(vue, recherche, filtre, tri, curseur, taille);
}

/// Ce que la vue par horaire demande au serveur.
@immutable
class RequeteHorairesClasses {
  /// Cree une requete.
  const RequeteHorairesClasses({
    this.filtre = const FiltreListeClasses(),
    this.curseur,
  });

  /// Les filtres (`type`, `jour`, `heure`, `fuseau`, `signal`).
  final FiltreListeClasses filtre;

  /// Le curseur de la page, nul pour la premiere.
  final String? curseur;

  @override
  bool operator ==(Object other) =>
      other is RequeteHorairesClasses &&
      other.filtre == filtre &&
      other.curseur == curseur;

  @override
  int get hashCode => Object.hash(filtre, curseur);
}

/// Une page de la liste des classes.
final FutureProviderFamily<PageListeClasses, RequeteListeClasses>
listeClassesProvider = FutureProvider.autoDispose
    .family<PageListeClasses, RequeteListeClasses>(
      (Ref ref, RequeteListeClasses r) => ref
          .watch(portClassesProvider)
          .lister(
            r.vue,
            recherche: r.recherche.isEmpty ? null : r.recherche,
            filtre: r.filtre,
            tri: r.tri,
            curseur: r.curseur,
            taille: r.taille,
          ),
      retry: (int _, Object _) => null,
    );

/// Une page de la vue par horaire.
final FutureProviderFamily<PageHoraires, RequeteHorairesClasses>
horairesClassesProvider = FutureProvider.autoDispose
    .family<PageHoraires, RequeteHorairesClasses>(
      (Ref ref, RequeteHorairesClasses r) => ref
          .watch(portClassesProvider)
          .listerParHoraire(filtre: r.filtre, curseur: r.curseur),
      retry: (int _, Object _) => null,
    );

/// Relit toutes les listes de classes apres un geste (une classe creee, un
/// eleve place, une classe fermee).
void relireListesClasses(WidgetRef ref) => ref
  ..invalidate(listeClassesProvider)
  ..invalidate(horairesClassesProvider);
