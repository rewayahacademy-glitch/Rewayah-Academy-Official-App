import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/go_route_sure.dart';
import '../../core/router/page_differee.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import 'mushaf_page.dart' deferred as d_mushaf_page;

/// Les routes du moteur Coran.
///
/// **Cette fonction ne construit jamais un `GoRouter`, elle en retourne les
/// routes** (decision D-04). `lib/core/router/app_router.dart` est PROTECTED,
/// et `tool/verifier_jetons.dart` fait echouer la CI sur tout second `GoRouter`
/// construit dans `lib/`. Agent Z appelle cette fonction depuis `app_router`,
/// promeut la constante dans `routes.dart` et ajuste `redirection.dart` --
/// sans quoi la route sera redirigee vers la racine du role.
///
/// **Une route sans entree de navigation n'existe pas.** L'entree reste a
/// arbitrer : `nav_shell.dart` est PROTECTED et plafonne a quatre destinations
/// par assertion, et le Coran en a deja une (`/eleve/coran`). Le detail est
/// dans `docs/archive/2026-09-pre-remise-a-plat/teaching-core/TC_CONTRACT_REQUEST_C.md`.
List<RouteBase> routesTcC() => <RouteBase>[
  GoRouteSure(
    // Une seule constante pour ce chemin : `Routes.tcMushaf` (NETTOYAGE-1).
    path: Routes.tcMushaf,
    // Charge a la demande (lot ouverture rapide, 29/10/2026).
    builder: (BuildContext contexte, GoRouterState _) => PageDifferee(
      cle: 'routes_tc_c.d_mushaf_page',
      charger: d_mushaf_page.loadLibrary,
      construire: () => d_mushaf_page.MushafPage(
        // FIN-04 : la fleche d'en-tete, comme les pages du Compte ; le repli
        // est la fiche d'ou l'on vient (la Bibliotheque).
        onRetour: () => retourBureau(contexte, repli: Routes.tcBibliotheque),
      ),
    ),
  ),
];

/// L'ecran du Coran charge a la demande, pour le precharger
/// (`test/flutter_test_config.dart`).
final List<MorceauDiffere> morceauxDifferesTcC = <MorceauDiffere>[
  ('routes_tc_c.d_mushaf_page', d_mushaf_page.loadLibrary),
];
