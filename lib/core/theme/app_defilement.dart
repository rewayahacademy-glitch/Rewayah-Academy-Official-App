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
//
// Exception (pilote, 04/12/2026 : « rien ne bouge sans l'ordre du directeur,
// et le mushaf est sensible ») : un defilement PAGINE (`PageView` : le
// mushaf, la grille des visages, et tout autre) garde exactement la physique
// de la plateforme d'avant cette PR, donc aucun rebond a la premiere ni a la
// derniere page. Le defilement pagine se reconnait a sa physique propre, qui
// contient `PageScrollPhysics` ; aucun ecran n'est retouche.

import 'package:flutter/material.dart';

/// Le comportement de defilement unique de l'application.
class AppDefilement extends MaterialScrollBehavior {
  /// Cree le comportement.
  const AppDefilement();

  /// La physique de toute l'application : decelere puis rebondit en butee.
  static const ScrollPhysics physique = BouncingScrollPhysics(
    parent: RangeMaintainingScrollPhysics(),
  );

  /// Repli PRET, NON ACTIVE (FLUIDITE-1, a decider par le directeur) :
  /// l'arret en butee d'avant, avec un lancer plafonne. Pour l'activer,
  /// [getScrollPhysics] rend [repliPlafonne] a la place de [physique].
  static const ScrollPhysics repliPlafonne = PhysiqueLancerPlafonne(
    parent: RangeMaintainingScrollPhysics(),
  );

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    // `context` est celui du `Scrollable` qui demande sa physique.
    final Widget defileur = context.widget;
    if (defileur is Scrollable && estPagine(defileur.physics)) {
      return super.getScrollPhysics(context);
    }
    return physique;
  }

  /// Vrai quand [physique] (ou l'un de ses parents) pagine le defilement.
  static bool estPagine(ScrollPhysics? physique) {
    for (ScrollPhysics? p = physique; p != null; p = p.parent) {
      if (p is PageScrollPhysics) return true;
    }
    return false;
  }
}

/// L'arret net en butee (`ClampingScrollPhysics`), avec une vitesse de
/// lancer plafonnee : le repli de FLUIDITE-1 si le directeur refuse le
/// rebond, ou si la video montre que la vitesse d'un petit geste est
/// surestimee (Flutter web dans le navigateur d'un telephone). Pret, non
/// active.
class PhysiqueLancerPlafonne extends ClampingScrollPhysics {
  /// Cree la physique.
  const PhysiqueLancerPlafonne({super.parent});

  /// Le plafond d'un lancer, en points par seconde. Flutter : 8000 par
  /// defaut (`kMaxFlingVelocity`). Valeur de depart, a regler sur le
  /// telephone du directeur.
  static const double plafond = 4000;

  @override
  PhysiqueLancerPlafonne applyTo(ScrollPhysics? ancestor) =>
      PhysiqueLancerPlafonne(parent: buildParent(ancestor));

  @override
  double get maxFlingVelocity => plafond;
}
