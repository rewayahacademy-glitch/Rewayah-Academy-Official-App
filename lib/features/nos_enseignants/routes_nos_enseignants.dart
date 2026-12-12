// NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2) : les routes de la page. Le
// routeur unique (`lib/core/router/app_router.dart`) ne recoit que deux lignes
// d'inclusion : sous `/compte` (eleve et direction, espace commun a tous les
// roles actifs) et sous `/tuteur/compte` (le tuteur, dont `/compte/...` est
// l'alias). **Cette fonction ne construit jamais un `GoRouter`.**
//
// La barriere reste le serveur (`nos_enseignants*` refusent tout autre role) ;
// la page dit « reservee » a qui n'y a pas droit.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/go_route_sure.dart';
import 'fiche_enseignant_vitrine_page.dart';
import 'nos_enseignants_page.dart';

/// Les adresses de la page.
abstract final class RoutesNosEnseignants {
  /// Le segment de la page, sous le Compte.
  static const String segment = 'nos-enseignants';

  /// La liste, pour l'eleve et la direction.
  static const String liste = '/compte/$segment';

  /// La liste, pour le tuteur (branche Compte de sa barre).
  static const String listeTuteur = '/tuteur/compte/$segment';

  /// La fiche d'une personne, sous la liste [base].
  static String fichePour(String base, String id) =>
      '$base/${Uri.encodeComponent(id)}';
}

/// La liste et sa fiche, sous [chemin] (absolu, ou relatif a la route
/// parente : [RoutesNosEnseignants.segment]). [cheminAbsolu] est l'adresse de
/// la liste, [retour] celle du Compte ; [habiller] pose la coquille de l'espace
/// (la coquille secondaire sous `/compte`).
List<GoRoute> routesNosEnseignants({
  required String chemin,
  required String cheminAbsolu,
  required String retour,
  Widget Function(Widget page)? habiller,
}) {
  Widget habille(Widget page) => habiller == null ? page : habiller(page);
  return <GoRoute>[
    GoRouteSure(
      path: chemin,
      builder: (BuildContext context, GoRouterState etat) => habille(
        NosEnseignantsPage(
          // `?genre=female|male` : le filtre pose par le choix d'un creneau.
          genreInitial: switch (etat.uri.queryParameters['genre']) {
            final String g when g == 'female' || g == 'male' => g,
            _ => null,
          },
          // Ouverte par-dessus un parcours (push) : le retour depile, le
          // parcours est retrouve tel quel ; sinon, le Compte.
          onRetour: () {
            final GoRouter routeur = GoRouter.of(context);
            if (routeur.canPop()) {
              routeur.pop();
            } else {
              routeur.go(retour);
            }
          },
          ouvrirFiche: (BuildContext c, String id) => unawaited(
            GoRouter.of(c)
                .push(RoutesNosEnseignants.fichePour(cheminAbsolu, id)),
          ),
        ),
      ),
      routes: <RouteBase>[
        GoRouteSure(
          path: ':id',
          builder: (BuildContext context, GoRouterState etat) => habille(
            FicheEnseignantVitrinePage(
              id: etat.pathParameters['id'] ?? '',
              onRetour: () {
                final GoRouter routeur = GoRouter.of(context);
                if (routeur.canPop()) {
                  routeur.pop();
                } else {
                  routeur.go(cheminAbsolu);
                }
              },
            ),
          ),
        ),
      ],
    ),
  ];
}
