// L1 des listes (01/11/2026), CL-E2 puis CL-E3 (30/11/2026) : la page Classes
// de la direction, le dossier d'une classe empile au-dessus, la page « Creer
// une classe » et la page d'un geste (meme forme que le routeur de
// l'application), pour les tests qui ouvrent une classe.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/admin_classes/dossier_classe_page.dart';
import 'package:rewayah_academy/features/admin_classes/geste/geste_classe_page.dart';

/// La liste des classes, et le dossier d'une classe en route enfant.
List<RouteBase> routesClassesAdmin() => <RouteBase>[
  GoRoute(
    path: Routes.adminOperationsGroupes,
    builder: (BuildContext _, GoRouterState etat) =>
        ClassesPage(vueInitiale: etat.uri.queryParameters['vue']),
    routes: <RouteBase>[
      GoRoute(
        path: 'nouvelle',
        builder: (BuildContext _, GoRouterState _) =>
            const GesteCreerClassePage(),
      ),
      GoRoute(
        path: ':groupeId',
        builder: (BuildContext _, GoRouterState etat) =>
            DossierClassePage(classeId: etat.pathParameters['groupeId']!),
        routes: <RouteBase>[
          GoRoute(
            path: ':geste',
            builder: (BuildContext _, GoRouterState etat) => GesteClassePage(
              classeId: etat.pathParameters['groupeId']!,
              geste: etat.pathParameters['geste']!,
              eleve: etat.uri.queryParameters['eleve'],
              report: etat.uri.queryParameters['report'],
              seance: etat.uri.queryParameters['seance'],
            ),
          ),
        ],
      ),
    ],
  ),
];
