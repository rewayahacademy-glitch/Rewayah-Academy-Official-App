// FLUIDITE-1 (03/12/2026, videos du directeur sur son telephone Android) :
// la physique de defilement de toute l'application, posee une fois sur
// `MaterialApp.router(scrollBehavior: const AppDefilement())`.
//
// CE QUE CETTE PR NE FAIT PAS : elle ne corrige pas l'arrivee en bout de page
// en 1 ou 2 images. A vitesse egale, l'arret net et le rebond decelerent au
// meme rythme (mesure dans test/core/app_defilement_test.dart) ; seule la
// butee change. Pour trancher la cause (vitesse du geste surestimee ?), la
// trace [TraceLancer] releve la vitesse de chaque lancer, en build debug
// seulement (voir sa documentation).
//
// Avant : aucun `ScrollBehavior` dans `lib/`. Sur Android (application et
// PWA dans Chrome), Flutter prenait `ClampingScrollPhysics` : la page
// s'arretait net en butee.
//
// Maintenant, regles du pilote (consigne 34, 03-04/12/2026) :
// - Android seul, web mobile compris (sur le web, la plateforme est celle du
//   systeme du telephone) : `BouncingScrollPhysics`, retour elastique en
//   butee. `RangeMaintainingScrollPhysics` garde la position quand le
//   contenu change de taille pendant le defilement.
// - Tout le reste garde exactement sa physique d'avant (`super`) :
//   - iOS (il a deja son rebond) ; Windows, macOS, Linux et le web sur
//     ordinateur (pas de rebond au pave tactile) ;
//   - mouvement reduit (`MediaQuery.disableAnimations`, que pose
//     `ReglageMouvement` : appareil ou preference) : arret net, sans rebond ;
//   - tout defilement PAGINE (`PageView` : le mushaf, la grille des visages,
//     et tout autre) : « rien ne bouge sans l'ordre du directeur, et le mushaf
//     est sensible ». Il se reconnait a sa physique propre, qui contient
//     `PageScrollPhysics` ; aucun ecran n'est retouche.
//
// Repli pret, NON ACTIVE : [AppDefilement.repliPlafonne] (arret net, lancer
// plafonne).
//
// Tout le reste est celui de `MaterialScrollBehavior`, inchange : barres de
// defilement sur ordinateur (`buildScrollbar`), indicateur de debordement,
// appareils qui glissent (`dragDevices` : doigt, stylet, pave tactile ; la
// souris garde sa molette, comme avant). Une liste qui pose sa propre
// physique la garde ; une physique posee sans parent
// (`AlwaysScrollableScrollPhysics()` de `PageShell`, tirer pour actualiser)
// se pose au-dessus de celle-ci.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../observabilite/journal_dev.dart';

/// Le comportement de defilement unique de l'application.
class AppDefilement extends MaterialScrollBehavior {
  /// Cree le comportement.
  const AppDefilement();

  /// La physique d'Android : decelere puis rebondit en butee.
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
    final ScrollPhysics choisie = rebondit(context)
        ? physique
        : super.getScrollPhysics(context);
    return TraceLancer.active ? TraceLancer(parent: choisie) : choisie;
  }

  /// Vrai quand le rebond s'applique sous [context] (celui du `Scrollable`
  /// qui demande sa physique) : Android, sans mouvement reduit, hors
  /// defilement pagine.
  static bool rebondit(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return false;
    final Widget defileur = context.widget;
    return !(defileur is Scrollable && estPagine(defileur.physics));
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
/// rebond, ou si la trace montre que la vitesse d'un petit geste est
/// surestimee. Pret, non active.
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

/// La mesure qui permettra de trancher (pilote, 04/12/2026) : a chaque
/// lancer, une ligne dans la console avec la vitesse que Flutter a mesuree
/// au lacher du doigt, la position et la longueur du contenu, la physique en
/// vigueur. Aucune donnee personnelle : des nombres et des noms de classes.
///
/// RESERVEE AUX BUILDS DEBUG (`flutter run`, en mode debug) : elle ecrit par
/// `journalDev`, muet hors `kDebugMode` (revue P2-11, aucun `debugPrint`
/// direct dans `lib/`). L'application publiee ET l'apercu Vercel d'une PR sont
/// des builds `--release` (`flutter-deploy.yml`) : la trace n'y est jamais
/// posee et n'y ecrit rien. Dans un build debug, elle se pose quand l'adresse
/// d'ouverture porte `trace_lancer` (ex. `/?trace_lancer=1`), lue une fois au
/// demarrage. Inactive, la physique est exactement celle d'avant.
///
/// Limite : la vitesse relevee est celle qui arrive a la physique, deja
/// bornee par `maxFlingVelocity` (8000 par defaut). Une valeur de 8000 veut
/// dire « au moins 8000 ».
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
        'physique=${parent.runtimeType}',
      );
    }
    return super.createBallisticSimulation(position, velocity);
  }
}
