// FLUIDITE-1 (03/12/2026, videos du directeur sur son telephone Android) :
// la butee du defilement PRINCIPAL d'une page, posee a un seul endroit,
// `PageShell` (`lib/core/widgets/page_shell.dart`), par [AppDefilement.page].
//
// CE QUE CETTE PR NE FAIT PAS : elle ne corrige pas l'arrivee en bout de page
// en 1 ou 2 images. Dans la page, [PhysiqueButeeElastique] garde la
// simulation, les seuils et l'elan de `ClampingScrollPhysics`, la physique
// d'avant sur Android : un lancer atteint la butee a la meme image qu'avant
// (mesure dans test/core/app_defilement_test.dart). Seule la butee change :
// arret net avant, depassement amorti et retour elastique apres.
//
// Regles du pilote (consigne 34, arbitrages des 03 et 04/12/2026) :
// - le defilement principal d'une page (`PageShell`) qui ne se tire pas
//   pour actualiser, sur Android seul (web mobile compris : la plateforme
//   est celle du systeme du telephone), hors mouvement reduit :
//   [PhysiqueButeeElastique] ;
// - une page qui se tire pour actualiser garde la physique de main
//   (pilote, 04/12/2026) ;
// - tout le reste garde exactement sa physique d'avant, celle de
//   `MaterialScrollBehavior` : iOS, ordinateurs, mouvement reduit, et sur
//   Android tout autre defilement (`PageView` du mushaf et des visages,
//   defilements interieurs du mushaf, champs de texte de plusieurs lignes,
//   listes et feuilles). Aucun `ScrollBehavior` n'est pose dans
//   `MaterialApp` : seul `PageShell` lit cette physique.
//
// Repli pret, NON ACTIVE : [AppDefilement.repliPlafonne] (arret net, lancer
// plafonne).

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../observabilite/journal_dev.dart';

/// La physique du defilement principal d'une page.
abstract final class AppDefilement {
  /// La physique d'Android : celle d'avant, avec une butee elastique.
  static const ScrollPhysics physique = PhysiqueButeeElastique(
    parent: RangeMaintainingScrollPhysics(),
  );

  /// Repli PRET, NON ACTIVE (FLUIDITE-1, a decider par le directeur) :
  /// l'arret en butee d'avant, avec un lancer plafonne. Pour l'activer,
  /// [page] rend [repliPlafonne] a la place de [physique].
  static const ScrollPhysics repliPlafonne = PhysiqueLancerPlafonne(
    parent: RangeMaintainingScrollPhysics(),
  );

  /// La physique a poser sur le defilement principal de `PageShell`, sous
  /// [context]. [tirable] : la page se tire pour actualiser
  /// (`AlwaysScrollableScrollPhysics` par-dessus). Rend `null` quand rien ne
  /// change : le `ScrollBehavior` en vigueur decide, comme avant.
  ///
  /// Une page [tirable] garde TOUJOURS la physique de main, butee comprise
  /// (pilote, 04/12/2026, revue adverse de #819) : sous `RefreshIndicator`,
  /// la butee elastique allongeait le tirage d'environ 1,5 fois, faisait
  /// glisser la page sous le disque, et une pichenette en haut de page
  /// lancait une relecture.
  static ScrollPhysics? page(BuildContext context, {required bool tirable}) {
    final ScrollPhysics? choisie = !tirable && rebondit(context)
        ? physique
        : null;
    final ScrollPhysics? tracee = TraceLancer.active
        ? TraceLancer(parent: choisie)
        : choisie;
    if (!tirable) return tracee;
    return AlwaysScrollableScrollPhysics(parent: tracee);
  }

  /// Vrai quand la butee elastique s'applique sous [context] : Android,
  /// sans mouvement reduit.
  static bool rebondit(BuildContext context) =>
      defaultTargetPlatform == TargetPlatform.android &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
}

/// `ClampingScrollPhysics` (la physique d'Android d'avant) dont seule la
/// butee devient elastique (pilote, 04/12/2026).
///
/// Herite de `ClampingScrollPhysics` sans les toucher : le seuil de lancer
/// (`minFlingVelocity`), la vitesse maximale, la distance minimale, aucun
/// elan d'un lancer a l'autre (`carriedMomentum`), aucun seuil au debut du
/// glisse (`dragStartDistanceMotionThreshold`). Un lancer dans la page suit
/// `ClampingScrollSimulation` : meme deceleration, meme image d'arrivee.
///
/// Ne change que la butee, comme `BouncingScrollPhysics` (vitesse de
/// deceleration normale) : la resistance du glisse au-dela du bord, aucune
/// borne dure, et le ressort qui ramene au bord. Un lancer qui atteint le
/// bord y passe avec sa vitesse du moment, puis le ressort le ramene.
class PhysiqueButeeElastique extends ClampingScrollPhysics {
  /// Cree la physique.
  const PhysiqueButeeElastique({super.parent});

  @override
  PhysiqueButeeElastique applyTo(ScrollPhysics? ancestor) =>
      PhysiqueButeeElastique(parent: buildParent(ancestor));

  /// La resistance au-dela du bord : celle de `BouncingScrollPhysics`.
  double _frottement(double depassementRelatif) =>
      math.pow(1 - depassementRelatif, 2) * 0.52;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (!position.outOfRange) return offset;
    final double avant = math.max(
      position.minScrollExtent - position.pixels,
      0,
    );
    final double apres = math.max(
      position.pixels - position.maxScrollExtent,
      0,
    );
    final double depasse = math.max(avant, apres);
    final bool revient = (avant > 0 && offset < 0) || (apres > 0 && offset > 0);
    final double gamma = revient
        ? _frottement((depasse - offset.abs()) / position.viewportDimension)
        : _frottement(depasse / position.viewportDimension);
    // Comme `BouncingScrollPhysics._applyFriction`.
    double reste = offset.abs();
    double total = 0;
    if (depasse > 0) {
      final double jusquALimite = depasse / gamma;
      if (reste < jusquALimite) return offset.sign * reste * gamma;
      total += depasse;
      reste -= jusquALimite;
    }
    return offset.sign * (total + reste);
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) => 0;

  /// Le ressort qui ramene au bord : critique (aucune oscillation) et ferme,
  /// pour que la page soit posee au bord en moins d'une demi-seconde.
  ///
  /// Pourquoi pas celui de `BouncingScrollPhysics` (masse 0,5, raideur 100,
  /// amortissement 1,1) : il s'etire, et 800 ms apres un glisse au-dela de la
  /// fin, la liste des candidatures etait encore a 181,54 pour une fin a 180
  /// (`BallisticScrollActivity` en cours). Un dossier ouvert a cet instant
  /// memorisait une position transitoire, et le retour ne la retrouvait pas
  /// (CI #819, be_liste_test, 04/12/2026).
  static final SpringDescription ressort = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 400,
  );

  @override
  SpringDescription get spring => ressort;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final Tolerance tolerance = toleranceFor(position);
    // Hors des bords (glisse au-dela) : le ressort ramene au bord le plus
    // proche, et s'y pose exactement.
    if (position.outOfRange) {
      final double bord = position.pixels > position.maxScrollExtent
          ? position.maxScrollExtent
          : position.minScrollExtent;
      return _RessortAuBord(spring, position.pixels, bord, velocity, tolerance);
    }
    if (velocity.abs() < tolerance.velocity) return null;
    final double bord = velocity > 0
        ? position.maxScrollExtent
        : position.minScrollExtent;
    // Deja au bord, lance vers l'exterieur : le ressort, tout de suite.
    if ((velocity > 0 && position.pixels >= bord) ||
        (velocity < 0 && position.pixels <= bord)) {
      return _RessortAuBord(spring, bord, bord, velocity, tolerance);
    }
    final ClampingScrollSimulation lancer = ClampingScrollSimulation(
      position: position.pixels,
      velocity: velocity,
      tolerance: tolerance,
    );
    return _LancerPuisRessort.ou(lancer, bord, spring, tolerance);
  }
}

/// Le lancer de `ClampingScrollSimulation`, et, s'il atteint le bord, le
/// ressort a partir du bord avec la vitesse du moment.
class _LancerPuisRessort extends Simulation {
  _LancerPuisRessort._(
    this._lancer,
    this._t0,
    this._ressort, {
    required super.tolerance,
  });

  /// Rend [lancer] seul s'il s'arrete avant [bord], sinon le lancer suivi du
  /// ressort.
  static Simulation ou(
    ClampingScrollSimulation lancer,
    double bord,
    SpringDescription spring,
    Tolerance tolerance,
  ) {
    // La duree du lancer : il s'arrete en un temps fini.
    double fin = 0.25;
    while (!lancer.isDone(fin) && fin < 60) {
      fin *= 2;
    }
    final double sens = lancer.dx(0).sign;
    bool depasse(double t) => (lancer.x(t) - bord) * sens >= 0;
    if (!depasse(fin)) return lancer;
    // Le premier instant ou le lancer touche le bord (dichotomie).
    double a = 0;
    double b = fin;
    for (int i = 0; i < 40; i++) {
      final double m = (a + b) / 2;
      if (depasse(m)) {
        b = m;
      } else {
        a = m;
      }
    }
    return _LancerPuisRessort._(
      lancer,
      b,
      _RessortAuBord(spring, bord, bord, lancer.dx(b), tolerance),
      tolerance: tolerance,
    );
  }

  final ClampingScrollSimulation _lancer;
  final double _t0;
  final _RessortAuBord _ressort;

  @override
  double x(double time) =>
      time < _t0 ? _lancer.x(time) : _ressort.x(math.max(0, time - _t0));

  @override
  double dx(double time) =>
      time < _t0 ? _lancer.dx(time) : _ressort.dx(math.max(0, time - _t0));

  @override
  bool isDone(double time) =>
      time >= _t0 && _ressort.isDone(math.max(0, time - _t0));
}

/// Le ressort de [depart] vers [bord], qui rend EXACTEMENT [bord] des qu'il
/// est termine : la position de repos d'une page est son bord, au pixel pres
/// et sans fraction, comme avec l'arret net d'avant.
class _RessortAuBord extends Simulation {
  _RessortAuBord(
    SpringDescription spring,
    double depart,
    this._bord,
    double vitesse,
    Tolerance tolerance,
  ) : _ressort = ScrollSpringSimulation(
        spring,
        depart,
        _bord,
        vitesse,
        tolerance: tolerance,
      ),
      super(tolerance: tolerance);

  final double _bord;
  final ScrollSpringSimulation _ressort;

  @override
  double x(double time) => _ressort.isDone(time) ? _bord : _ressort.x(time);

  @override
  double dx(double time) => _ressort.isDone(time) ? 0 : _ressort.dx(time);

  @override
  bool isDone(double time) => _ressort.isDone(time);
}

/// L'arret net en butee (`ClampingScrollPhysics`), avec une vitesse de
/// lancer plafonnee : le repli de FLUIDITE-1 si le directeur refuse la butee
/// elastique, ou si la trace montre que la vitesse d'un petit geste est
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
/// lancer du defilement principal d'une page, une ligne avec la vitesse
/// mesuree au lacher du doigt, la position, la fin du contenu, la hauteur de
/// l'ecran et la butee en vigueur, par un mot fixe (`net`, `elastique`,
/// `rebond`), jamais un `runtimeType`, minifie hors debug. Aucune donnee
/// personnelle.
///
/// MESURE POSSIBLE SEULEMENT EN BUILD DEBUG LOCALE (pilote, 04/12/2026).
///
/// OU ELLE MARCHE : seulement dans un build DEBUG (`flutter run`), ouvert
/// avec `trace_lancer` dans l'adresse (ex. `/?trace_lancer=1`), lue une fois
/// au demarrage. Elle ecrit par `journalDev`, muet hors `kDebugMode`.
///
/// OU ELLE NE MARCHE PAS :
/// - l'application publiee et l'apercu Vercel d'une PR, builds `--release`
///   (`flutter-deploy.yml`) : jamais posee, rien d'ecrit ;
/// - une application Android installee (APK) : pas d'adresse, donc pas de
///   drapeau ;
/// - tout defilement autre que celui de `PageShell` : `PageView`, listes ou
///   feuilles qui posent leur propre physique, champs de texte.
///
/// La vitesse relevee est celle qui arrive a la physique : bornee par
/// `maxFlingVelocity` (8000), sans elan ajoute d'un lancer au suivant
/// (`carriedMomentum` a 0 dans [PhysiqueButeeElastique] comme dans
/// `ClampingScrollPhysics`). Une valeur de 8000 veut dire « au moins 8000 ».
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

  /// Le nom fixe de la butee en vigueur sous la trace.
  String get butee {
    for (ScrollPhysics? p = parent; p != null; p = p.parent) {
      if (p is PhysiqueButeeElastique) return 'elastique';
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
