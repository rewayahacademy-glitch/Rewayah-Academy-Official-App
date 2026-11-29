// Lectures partagees des pages Eleves, Familles et Famille.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_eleves.dart';

/// Une famille proposee dans un menu de filtre : son identifiant et son nom.
@immutable
class FamilleChoix {
  /// Cree un choix.
  const FamilleChoix({required this.id, required this.nom});

  /// Le foyer.
  final String id;

  /// Le nom de famille.
  final String nom;
}

/// Les familles du menu « Famille » de la page Eleves : les 100 premieres,
/// par nom. Au-dela, la recherche de la page Familles prend le relais ; un
/// echec laisse le menu absent, il ne casse pas la liste.
final FutureProvider<List<FamilleChoix>> famillesChoixProvider =
    FutureProvider.autoDispose<List<FamilleChoix>>((Ref ref) async {
      final PageCurseur<LigneFamille> page = await ref
          .watch(portFamillesProvider)
          .lister(VueFamilles.toutes, taille: 100);
      return <FamilleChoix>[
        for (final LigneFamille f in page.lignes)
          FamilleChoix(id: f.id, nom: f.nom),
      ];
    }, retry: (int _, Object _) => null);

/// La famille d'un foyer (l'arbre).
final FutureProviderFamily<Famille?, String> familleProvider = FutureProvider
    .autoDispose
    .family<Famille?, String>(
      (Ref ref, String foyer) => ref.watch(portFamillesProvider).lire(foyer),
      retry: (int _, Object _) => null,
    );
