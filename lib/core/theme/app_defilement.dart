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
//   (`AppBottomSheet`, ouvertes dans leur propre route), salle, mushaf ;
// - le feuilletage du mushaf, partout (MUSHAF-FLUIDE, 10/12/2026) : il pose
//   la physique native par [AppDefilement.feuilletage], meme dans une
//   `PageShell`.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Le plafond du lancer d'une page.
abstract final class AppDefilement {
  /// Pose le plafond du lancer autour de [child] (une page), par un
  /// `ScrollConfiguration` qui garde tout le comportement en vigueur sous
  /// [context] (barres, debordement, appareils) et n'ajoute que le plafond
  /// au-dessus de sa physique. Sur ordinateur, rend [child] tel quel.
  ///
  /// Le comportement rendu est STABLE d'une reconstruction a l'autre (revue
  /// adverse de #819, 04/12/2026) : le meme objet tant que le comportement
  /// et la physique du parent ne changent pas. Sinon, chaque reconstruction
  /// de la page (clavier qui s'ouvre, provider) notifiait tous ses
  /// defilements, qui recreaient leur position et perdaient un lancer en
  /// cours.
  static Widget plafonner(BuildContext context, {required Widget child}) {
    if (!tactile) return child;
    final ScrollBehavior parent = ScrollConfiguration.of(context);
    final ScrollPhysics physiqueParent = parent.getScrollPhysics(context);
    final ({ScrollPhysics physique, ScrollBehavior comportement})? connu =
        _plafonnes[parent];
    final ScrollBehavior comportement;
    if (connu != null && connu.physique == physiqueParent) {
      comportement = connu.comportement;
    } else {
      comportement = parent.copyWith(
        physics: PhysiqueLancerPlafonne(parent: physiqueParent),
      );
      _plafonnes[parent] = (
        physique: physiqueParent,
        comportement: comportement,
      );
    }
    return ScrollConfiguration(behavior: comportement, child: child);
  }

  /// MUSHAF-FLUIDE (directeur, 10/12/2026) : le feuilletage d'un mushaf
  /// (`PageView`) garde la physique native de la plateforme, quel que soit
  /// l'ecran qui l'entoure : `PageScrollPhysics` sur la physique par defaut
  /// de la plateforme (`BouncingScrollPhysics` sur iOS, `ClampingScrollPhysics`
  /// ailleurs), sans le plafond du lancer de [plafonner] ni aucune physique
  /// posee plus haut. Tout le reste du comportement (barres, appareils de
  /// glisser) reste celui de [context].
  ///
  /// Stable d'une reconstruction a l'autre, comme [plafonner] : le meme
  /// comportement tant que le parent ne change pas.
  static Widget feuilletage(BuildContext context, {required Widget child}) {
    final ScrollBehavior parent = ScrollConfiguration.of(context);
    final ScrollPhysics native = const ScrollBehavior().getScrollPhysics(
      context,
    );
    final ({ScrollPhysics physique, ScrollBehavior comportement})? connu =
        _feuilletages[parent];
    final ScrollBehavior comportement;
    if (connu != null && identical(connu.physique, native)) {
      comportement = connu.comportement;
    } else {
      comportement = parent.copyWith(physics: native);
      _feuilletages[parent] = (physique: native, comportement: comportement);
    }
    return ScrollConfiguration(behavior: comportement, child: child);
  }

  /// Le comportement de feuilletage deja cree pour un comportement parent.
  static final Expando<({ScrollPhysics physique, ScrollBehavior comportement})>
  _feuilletages =
      Expando<({ScrollPhysics physique, ScrollBehavior comportement})>(
        'feuilletage natif',
      );

  /// Le comportement plafonne deja cree pour un comportement parent, avec la
  /// physique du parent a sa creation.
  static final Expando<({ScrollPhysics physique, ScrollBehavior comportement})>
  _plafonnes = Expando<({ScrollPhysics physique, ScrollBehavior comportement})>(
    'plafond du lancer',
  );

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

  /// Deux plafonds sur le meme parent sont egaux : un comportement recree
  /// avec la meme physique ne notifie pas ses defilements.
  @override
  bool operator ==(Object other) =>
      other is PhysiqueLancerPlafonne &&
      other.runtimeType == runtimeType &&
      other.parent == parent;

  @override
  int get hashCode => Object.hash(runtimeType, parent, plafond);

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => super.createBallisticSimulation(
    position,
    velocity.clamp(-plafond, plafond),
  );
}
