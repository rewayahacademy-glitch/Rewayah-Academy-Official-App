// La route de l'import des formulaires de candidature, sous Personnes >
// Candidatures.
//
// **Aucun `GoRouter` n'est construit ici** (un seul routeur,
// `lib/core/router/app_router.dart`) : ce fichier rend une route, que le
// routeur monte d'une ligne (G8). La coquille de la direction lui est passee
// par le routeur, qui seul la connait.
//
// La route se declare AVANT `Routes.adminPersonnesCandidature`
// (`/admin/personnes/candidatures/:reference`, contrainte R5) : sinon « import
// » serait lu comme une reference `CAND-...`.
library;

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/go_route_sure.dart';
import '../../core/router/page_differee.dart';
import 'import_formulaires_page.dart' deferred as d_import_formulaires_page;

/// Les chemins du lot.
abstract final class RoutesCandidatsFlux {
  /// L'import des formulaires de candidature (super administrateur, double
  /// verification demandee au geste ; le serveur reste la barriere).
  static const String importFormulaires =
      '/admin/personnes/candidatures/import';
}

/// Les routes du lot ; [coquille] habille la page comme les autres pages de
/// la direction.
List<RouteBase> routesCandidatsFlux(Widget Function(Widget page) coquille) =>
    <RouteBase>[
      GoRouteSure(
        path: RoutesCandidatsFlux.importFormulaires,
        builder: (BuildContext _, GoRouterState _) => coquille(
          PageDifferee(
            cle: 'd_import_formulaires_page',
            charger: d_import_formulaires_page.loadLibrary,
            construire: () => d_import_formulaires_page.ImportFormulairesPage(),
          ),
        ),
      ),
    ];

/// L'import des formulaires, charge a la demande.
final List<MorceauDiffere> morceauxDifferesCandidatsFlux = <MorceauDiffere>[
  ('d_import_formulaires_page', d_import_formulaires_page.loadLibrary),
];
