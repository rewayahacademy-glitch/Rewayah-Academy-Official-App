// FLUIDITE-1 (03/12/2026, videos du directeur sur son telephone Android) :
// la physique de defilement de TOUTE l'application, posee une fois sur
// `MaterialApp.router(scrollBehavior: const AppDefilement())`.
//
// Avant : aucun `ScrollBehavior` dans `lib/`. Sur Android (application et
// PWA), Flutter prenait `ClampingScrollPhysics` : un petit lancer sur un
// contenu court (Aujourd'hui, environ 1,5 ecran ; la feuille de reprise du
// cahier) amenait la page a sa fin et l'y arretait net.
//
// Maintenant : `BouncingScrollPhysics` partout, sur toutes les plateformes
// (decision du pilote, consigne 34 du 03/12, reversible) : la vitesse
// s'amortit image apres image et la butee rend un retour elastique.
// `RangeMaintainingScrollPhysics` garde la position quand le contenu change
// de taille pendant le defilement.
//
// Repli, si le directeur refuse le rebond : `ClampingScrollPhysics` avec un
// `maxFlingVelocity` plus bas (voir la description de la PR FLUIDITE-1).
//
// Tout le reste est celui de `MaterialScrollBehavior`, inchange : barres de
// defilement sur ordinateur (`buildScrollbar`), indicateur de debordement,
// appareils qui glissent (`dragDevices` : doigt, stylet, pave tactile ; la
// souris garde sa molette, comme avant). Une liste qui pose sa propre
// physique la garde ; une physique posee sans parent
// (`AlwaysScrollableScrollPhysics()` de `PageShell`, tirer pour actualiser)
// se pose au-dessus de celle-ci.

import 'package:flutter/material.dart';

/// Le comportement de defilement unique de l'application.
class AppDefilement extends MaterialScrollBehavior {
  /// Cree le comportement.
  const AppDefilement();

  /// La physique de toute l'application : decelere puis rebondit en butee.
  static const ScrollPhysics physique = BouncingScrollPhysics(
    parent: RangeMaintainingScrollPhysics(),
  );

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => physique;
}
