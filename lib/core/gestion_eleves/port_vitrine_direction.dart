// VT-D : ce que la direction lit et fait sur la vitrine. Le placement dans la
// classe choisie par la famille, « ce que la famille voit
// » et l'interrupteur du placement direct. Le serveur decide de tout (la porte
// du placement, la projection de la vitrine) ; l'ecran montre ce qu'il rend et
// ne classe rien.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../offres/vitrine.dart' as vitrine;
import 'reponse_geste.dart';
import 'vitrine_direction_supabase.dart';

/// Les reglages de la vitrine.
@immutable
class ReglagesVitrine {
  /// Cree les reglages.
  const ReglagesVitrine({
    required this.placementDirectFamille,
    required this.placementDirectBranche,
    required this.cartesMax,
  });

  /// Lit `lire_reglages_vitrine`.
  factory ReglagesVitrine.depuisJson(Object? brut) {
    if (brut is! Map) throw const FormatException('Reglages illisibles');
    return ReglagesVitrine(
      placementDirectFamille: brut['placementDirectFamille'] == true,
      placementDirectBranche: brut['placementDirectBranche'] == true,
      cartesMax: (brut['cartesMax'] as num?)?.toInt() ?? 24,
    );
  }

  /// La famille est placee d'un clic, sans la direction.
  final bool placementDirectFamille;

  /// Le serveur sait le faire. Faux tant que le placement direct n'est pas
  /// branche : le reglage ne peut pas etre allume.
  final bool placementDirectBranche;

  /// Le nombre de cartes au plus par page.
  final int cartesMax;
}

/// VT-CARTES-E (directeur, 01/12/2026 : « Les vitrines doivent être visibles
/// sinon on navigue à l'aveugle ») : le profil d'une famille, choisi par la
/// direction pour voir la vitrine comme elle la voit. Rien n'est ecrit.
@immutable
class ProfilVitrine {
  /// Cree un profil.
  const ProfilVitrine({
    required this.cohorte,
    required this.genre,
    required this.langue,
    required this.fuseau,
  });

  /// Le code de la tranche d'age (`enfant_6_9`, `adulte_18_plus`).
  final String cohorte;

  /// `female` ou `male`.
  final String genre;

  /// Le code de la langue du cours.
  final String langue;

  /// Le fuseau de la famille (IANA).
  final String fuseau;

  /// Vrai pour une tranche d'adultes (le prix lu est celui d'un adulte).
  bool get adulte => cohorte.startsWith('adulte');

  /// Le meme profil, un champ change.
  ProfilVitrine copie({
    String? cohorte,
    String? genre,
    String? langue,
    String? fuseau,
  }) => ProfilVitrine(
    cohorte: cohorte ?? this.cohorte,
    genre: genre ?? this.genre,
    langue: langue ?? this.langue,
    fuseau: fuseau ?? this.fuseau,
  );

  @override
  bool operator ==(Object other) =>
      other is ProfilVitrine &&
      other.cohorte == cohorte &&
      other.genre == genre &&
      other.langue == langue &&
      other.fuseau == fuseau;

  @override
  int get hashCode => Object.hash(cohorte, genre, langue, fuseau);
}

/// Une carte de la vitrine vue par la direction : **la meme carte que la
/// famille** (meme lecture, meme liste blanche), et d'ou elle vient.
@immutable
class CarteVitrineDirection {
  /// Cree la carte.
  const CarteVitrineDirection({required this.carte, this.offre, this.groupe});

  /// La carte, lue comme chez la famille.
  final vitrine.CarteVitrine carte;

  /// L'identifiant du creneau publie a la main, ou `null` (classe, cellule).
  final String? offre;

  /// L'identifiant de la classe, ou `null`.
  final String? groupe;
}

/// Une page de la vitrine d'un profil, vue par la direction.
@immutable
class PageVitrineDirection {
  /// Cree une page.
  const PageVitrineDirection({required this.cartes, this.curseurSuivant});

  /// Lit `vitrine_profil_direction` : les cartes de la famille, plus
  /// `offre` et `groupe`.
  factory PageVitrineDirection.depuisJson(Object? brut) {
    if (brut is! Map) throw const FormatException('Vitrine illisible');
    final Object? cartes = brut['cartes'];
    final Object? page = brut['page'];
    return PageVitrineDirection(
      cartes: <CarteVitrineDirection>[
        if (cartes is List<dynamic>)
          for (final Object? c in cartes)
            if (c is Map)
              CarteVitrineDirection(
                carte: vitrine.CarteVitrine.depuisJson(
                  c.cast<String, dynamic>(),
                ),
                offre: c['offre'] as String?,
                groupe: c['groupe'] as String?,
              ),
      ],
      curseurSuivant: page is Map && page['fin'] != true
          ? page['curseur_suivant'] as String?
          : null,
    );
  }

  /// Les cartes, dans l'ordre du serveur.
  final List<CarteVitrineDirection> cartes;

  /// Le curseur de la page suivante ; `null` a la fin.
  final String? curseurSuivant;
}

/// Ce que la direction lit et fait sur la vitrine.
abstract interface class PortVitrineDirection {
  /// Place l'eleve dans la classe que sa famille a choisie (un clic). Leve
  /// [GesteRefuse] quand la porte du placement refuse, [CapaciteManquante]
  /// sans la capacite.
  Future<ReponseGeste> placer(
    String demande, {
    required String motif,
    required String cle,
  });

  /// La vitrine telle qu'une famille de [profil] la voit
  /// (`vitrine_profil_direction`), page par page.
  Future<PageVitrineDirection> vitrineProfil(
    ProfilVitrine profil, {
    String? curseur,
  });

  /// Les reglages de la vitrine.
  Future<ReglagesVitrine> reglages();

  /// Regle le placement direct par la famille (super administrateur).
  Future<ReponseGeste> reglerPlacementDirect(
    bool actif, {
    required String motif,
    required String cle,
  });
}

/// Le port employe par l'application.
final Provider<PortVitrineDirection> portVitrineDirectionProvider =
    Provider<PortVitrineDirection>(
      (Ref ref) => VitrineDirectionSupabase(Supabase.instance.client),
    );

/// Les reglages de la vitrine.
final reglagesVitrineProvider = FutureProvider.autoDispose<ReglagesVitrine>(
  (Ref ref) => ref.watch(portVitrineDirectionProvider).reglages(),
);

/// Une page de la vitrine d'un profil (le curseur `null` : la premiere).
final vitrineProfilProvider = FutureProvider.autoDispose
    .family<PageVitrineDirection, (ProfilVitrine, String?)>(
      (Ref ref, (ProfilVitrine, String?) cle) => ref
          .watch(portVitrineDirectionProvider)
          .vitrineProfil(cle.$1, curseur: cle.$2),
    );
