// CY-E2 (03/12/2026) : la route de la demande en entier, sous « Demandes de
// creneaux » (`docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md`).
//
// Directeur, 01/12/2026 : « quand je clique sur la notif [...] ça ne permet
// pas de visualiser totalement ». La notification d'une seule demande et la
// ligne de la liste ouvrent cette page ; elle remplace la feuille « Voir la
// demande » de CY-E1 (supprimee dans la meme PR, une page par chose).
//
// **Aucun `GoRouter` n'est construit ici** (un seul routeur,
// `lib/core/router/app_router.dart`) : ce fichier rend une route, que le
// routeur monte d'une ligne (G8). La coquille de la direction lui est passee
// par le routeur, qui seul la connait. Le droit (`classes.voir`) est celui de
// la liste : la porte du bureau lit le prefixe de l'adresse, et le serveur
// reste la barriere.
library;

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/go_route_sure.dart';
import '../../core/router/page_differee.dart';
import 'demande_creneau_page.dart' deferred as d_demande_creneau_page;

/// Les chemins du lot.
abstract final class RoutesDemandesCreneaux {
  /// La liste (CY-E1).
  static const String liste = '/admin/operations/demandes-creneaux';

  /// Une demande en entier.
  static const String demande = '$liste/:demandeId';

  /// L'adresse de la demande [id].
  static String demandePour(String id) => '$liste/${Uri.encodeComponent(id)}';
}

/// Les routes du lot ; [coquille] habille la page comme les autres pages de
/// la direction.
List<RouteBase> routesDemandesCreneaux(Widget Function(Widget page) coquille) =>
    <RouteBase>[
      GoRouteSure(
        path: RoutesDemandesCreneaux.demande,
        // Chargee a la demande, comme la liste (lot ouverture rapide).
        builder: (BuildContext _, GoRouterState etat) {
          final String id = etat.pathParameters['demandeId'] ?? '';
          return coquille(
            PageDifferee(
              key: ValueKey<String>('cy-demande-page-$id'),
              cle: _cle,
              charger: d_demande_creneau_page.loadLibrary,
              construire: () =>
                  d_demande_creneau_page.DemandeCreneauPage(demandeId: id),
            ),
          );
        },
      ),
    ];

const String _cle = 'routes_demandes_creneaux.d_demande_creneau_page';

/// La page chargee a la demande, pour la precharger
/// (`test/flutter_test_config.dart`).
final List<MorceauDiffere> morceauxDifferesDemandesCreneaux = <MorceauDiffere>[
  (_cle, d_demande_creneau_page.loadLibrary),
];
