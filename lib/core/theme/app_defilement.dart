// FLUIDITE-1 (03-04/12/2026, videos du directeur sur son telephone) : un
// petit geste envoyait la page a son bout. Arbitrages du pilote du
// 04/12/2026 (consigne 34) : la vitesse d'un lancer est plafonnee a
// [PhysiqueLancerPlafonne.plafond] dans toute page `PageShell`
// (`lib/core/widgets/page_shell.dart`), par [AppDefilement.plafonner], qui
// pose un `ScrollConfiguration` autour de la page.
//
// Ce qui change : la vitesse du lancer seule, sur les plateformes tactiles
// (Android et iOS, web mobile compris : la plateforme est celle du systeme
// du telephone), pour tout defilement de la page, vertical ou horizontal :
// le defilement principal, les listes d'une page qui porte son propre
// defilement (`DataCollection`, `defilante: false`), les rangees de filtres.
// Une physique posee par un defilement s'applique par-dessus le
// `ScrollConfiguration` (`applyTo`) : le plafond s'y ajoute aussi, sauf si
// elle fixe elle-meme sa vitesse maximale. Mouvement reduit compris : le
// plafond y est plus sur (moins de mouvement).
//
// Ce qui ne change pas :
// - le bord : celui de la plateforme (`ClampingScrollPhysics` sur Android,
//   `BouncingScrollPhysics` sur iOS), comme sur main ;
// - un lancer plus lent que le plafond : meme distance qu'avant ;
// - les ordinateurs (souris, molette, pave tactile) : rien n'est pose ;
// - ce qui n'est pas dans une `PageShell` : feuilles du bas
//   (`AppBottomSheet`, ouvertes dans leur propre route), salle, mushaf.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Le plafond du lancer d'une page.
abstract final class AppDefilement {
  /// Pose le plafond du lancer autour de [child] (une page), par un
  /// `ScrollConfiguration` qui garde tout le comportement en vigueur sous
  /// [context] (barres, debordement, appareils) et n'ajoute que le plafond
  /// au-dessus de sa physique. Sur ordinateur, rend [child] tel quel.
  static Widget plafonner(BuildContext context, {required Widget child}) {
    if (!tactile) return child;
    final ScrollBehavior comportement = ScrollConfiguration.of(context);
    return ScrollConfiguration(
      behavior: comportement.copyWith(
        physics: PhysiqueLancerPlafonne(
          parent: comportement.getScrollPhysics(context),
        ),
      ),
      child: child,
    );
  }

  /// Vrai sur une plateforme tactile (Android, iOS, web mobile compris) :
  /// le plafond s'y applique. Faux sur ordinateur.
  static bool get tactile =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

/// Le plafond de la vitesse d'un lancer, au-dessus de la physique de la
/// plateforme, qui garde tout le reste : bord, deceleration, seuils.
///
/// Le plafond s'applique deux fois, pour qu'aucune vitesse ne le depasse :
/// a la mesure du geste (`maxFlingVelocity`, lu par la reconnaissance du
/// glisse) et au lancement de la simulation (l'elan ajoute d'un lancer au
/// suivant sur iOS, `carriedMomentum`, ne le depasse pas non plus).
class PhysiqueLancerPlafonne extends ScrollPhysics {
  /// Cree la physique.
  const PhysiqueLancerPlafonne({super.parent});

  /// Le plafond d'un lancer, en points par seconde (pilote, 04/12/2026).
  /// Flutter : 8000 par defaut (`kMaxFlingVelocity`).
  static const double plafond = 4000;

  @override
  PhysiqueLancerPlafonne applyTo(ScrollPhysics? ancestor) =>
      PhysiqueLancerPlafonne(parent: buildParent(ancestor));

  @override
  double get maxFlingVelocity => math.min(plafond, super.maxFlingVelocity);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => super.createBallisticSimulation(
    position,
    velocity.clamp(-plafond, plafond),
  );
}
