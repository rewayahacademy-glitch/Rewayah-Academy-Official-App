// FLUIDITE-1 (03-04/12/2026, videos du directeur sur son telephone) : un
// petit geste envoyait la page a son bout. Arbitrage du pilote du
// 04/12/2026 (consigne 34) : la vitesse d'un lancer du defilement PRINCIPAL
// d'une page est plafonnee a [PhysiqueLancerPlafonne.plafond], pose a un
// seul endroit, `PageShell` (`lib/core/widgets/page_shell.dart`), par
// [AppDefilement.page].
//
// Ce qui change : la vitesse du lancer seule, sur les plateformes tactiles
// (Android et iOS, web mobile compris : la plateforme est celle du systeme
// du telephone), pages tirables comprises, mouvement reduit compris (le
// plafond y est plus sur : moins de mouvement).
//
// Ce qui ne change pas :
// - le bord : celui de la plateforme (`ClampingScrollPhysics` sur Android,
//   `BouncingScrollPhysics` sur iOS), comme sur main ;
// - un lancer plus lent que le plafond : meme distance qu'avant ;
// - les ordinateurs (souris, molette, pave tactile) : rien n'est pose ;
// - tout autre defilement : `PageView` du mushaf et des visages, feuilles
//   (`AppBottomSheet`), champs de texte, listes qui posent leur physique.
//
// La butee elastique des versions precedentes de ce lot est retiree : elle
// ne servait plus nulle part.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../observabilite/journal_dev.dart';

/// La physique du defilement principal d'une page.
abstract final class AppDefilement {
  /// La physique a poser sur le defilement principal de `PageShell`, sous
  /// [context]. [tirable] : la page se tire pour actualiser
  /// (`AlwaysScrollableScrollPhysics` par-dessus, comme sur main). Rend
  /// `null` quand rien ne change : le `ScrollBehavior` en vigueur decide,
  /// comme avant.
  static ScrollPhysics? page(BuildContext context, {required bool tirable}) {
    final ScrollPhysics? choisie = tactile
        ? const PhysiqueLancerPlafonne()
        : null;
    final ScrollPhysics? tracee = TraceLancer.active
        ? TraceLancer(parent: choisie)
        : choisie;
    if (!tirable) return tracee;
    return AlwaysScrollableScrollPhysics(parent: tracee);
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

/// La mesure (pilote, 04/12/2026) : a chaque lancer du defilement principal
/// d'une page, une ligne avec la vitesse qui arrive a la physique, la
/// position, la fin du contenu, la hauteur de l'ecran et le bord en vigueur,
/// par un mot fixe (`net`, `rebond`), jamais un `runtimeType`, minifie hors
/// debug. Aucune donnee personnelle.
///
/// OU ELLE MARCHE : seulement dans un build DEBUG (`flutter run`), ouvert
/// avec `trace_lancer` dans l'adresse (ex. `/?trace_lancer=1`), lue une fois
/// au demarrage. Elle ecrit par `journalDev`, muet hors `kDebugMode`.
///
/// OU ELLE NE MARCHE PAS : l'application publiee et l'apercu Vercel d'une PR
/// (builds `--release`), une application installee (pas d'adresse), tout
/// defilement autre que celui de `PageShell`.
///
/// La vitesse relevee est deja plafonnee : une valeur de 4000 veut dire
/// « au moins 4000 ».
class TraceLancer extends ScrollPhysics {
  /// Pose la trace au-dessus de [parent].
  const TraceLancer({super.parent});

  /// Vrai quand la trace est posee : build debug et drapeau dans l'adresse.
  static bool active =
      kDebugMode && Uri.base.queryParameters.containsKey('trace_lancer');

  /// Ou ecrire une ligne : [journalDev] ; remplacable par les tests.
  static void Function(String ligne) ecrire = journalDev;

  @override
  TraceLancer applyTo(ScrollPhysics? ancestor) =>
      TraceLancer(parent: buildParent(ancestor));

  /// Le nom fixe du bord en vigueur sous la trace.
  String get butee {
    for (ScrollPhysics? p = parent; p != null; p = p.parent) {
      if (p is BouncingScrollPhysics) return 'rebond';
      if (p is ClampingScrollPhysics) return 'net';
    }
    return 'net';
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (velocity != 0) {
      ecrire(
        'trace_lancer vitesse=${velocity.toStringAsFixed(0)} '
        'position=${position.pixels.toStringAsFixed(0)} '
        'fin=${position.maxScrollExtent.toStringAsFixed(0)} '
        'ecran=${position.viewportDimension.toStringAsFixed(0)} '
        'butee=$butee',
      );
    }
    return super.createBallisticSimulation(position, velocity);
  }
}
