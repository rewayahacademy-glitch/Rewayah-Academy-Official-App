// C6-CHARGEMENT (directeur, 03/12/2026 : « les pages de chargement, tout ce
// qui est lie a Praxis concernant les pages de chargement, et la page de mise
// a jour » ; PDF du 01/12 : « les pages se chargent brusquement sans aucune
// fluidite, on dirait quelque chose qui se detache d'un mur »).
//
// La scene pleine de Praxis : les ecrans de chargement et de mise a jour de la
// maquette « Praxis vous accueille » (confirmee le 20/11/2026), sur tout
// l'ecran, sans formulaire. Elle reprend le theatre de la page d'entree
// (`scene_entree.dart`), sans rien redessiner.
//
// Le passage depuis l'ouverture HTML (`web/index.html`) ne se voit pas :
//
// 1. **Meme ciel.** Le ciel de la scene ([CielPeintre]) est peint seul, des la
//    premiere image ; l'ouverture HTML peint le meme degrade, aux memes
//    hauteurs (meme calcul que [Geo] en cadre plein, camera posee).
// 2. **Meme Praxis, meme place.** Praxis est pose au premier plan, de face,
//    souriant, des la premiere image ([RegiePraxis.poser]) ; l'ouverture HTML
//    montre le meme Praxis (enregistre depuis `peindrePraxis`), aux memes
//    pieds, a la meme largeur.
// 3. **Meme logo, meme place.** La marque reste (DECISION-ANTI-GENERIQUE du
//    03/12/2026 : le logo reste a sa place sur les ecrans de chargement) : le
//    logo vertical ([BrandLogo]), a sa taille d'avant, centre sous Praxis,
//    au-dessus de la phrase ; l'ouverture HTML pose le meme fichier au meme
//    endroit ([logoOuverture]).
// 4. **Ni porte ni route.** ECRAN-CHARGEMENT-1216 (directeur, 16/12/2026 :
//    « Tu supprimes l'animation de Praxis qui sort du logo et arrive car ca
//    ne marche pas et en plus le temps ne le permet jamais ») : la porte du
//    logo, sa lumiere et la route ne s'allument plus derriere lui sur les
//    ecrans de chargement et de mise a jour. Praxis vit sur place (il
//    respire, il cligne), comme dans la salle. La page de connexion garde sa
//    scene, sans changement (`coquille_praxis.dart`).
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../theme/app_gabarit.dart';
import '../../theme/app_mouvement.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/brand_logo.dart';
import 'lumiere_entree.dart';
import 'outils_entree.dart';
import 'praxis_reference.dart';
import 'regie_praxis.dart';
import 'scene_entree.dart';
import 'zone_sure_bas.dart';

/// Le cadre plein qui convient a [taille] : l'ordinateur des 840 points de
/// large (Material 3, fenetre « expanded »), le telephone en dessous. Meme
/// seuil que l'ouverture HTML.
CadreScene cadrePlein(Size taille) => taille.width >= AppGabarit.seuilEtendu
    ? CadreScene.largePlein
    : CadreScene.telPlein;

/// Les couleurs du ciel de la scene, du haut au sol, et leurs positions dans
/// le degrade (meme degrade que le decor, celui de la scene de connexion, etape 1).
List<Color> couleursCiel() => <Color>[
  Teinte.cielHaut,
  melange(Teinte.cielHaut, Teinte.cielHorizon, 0.5),
  Teinte.cielHorizon,
  melange(Teinte.cielHorizon, Teinte.solProche, 0.55),
  Teinte.solProche,
];

/// La hauteur gardee en bas pour le pied : la barre et la phrase de
/// l'ouverture HTML (40 points) a 24 points du bord (`.ouverture-pied` de
/// `web/index.html`).
const double reservePiedOuverture = AppSpacing.respiration;

/// Le bord du pied (reprise du pilote, 04/12/2026) : 24 points, ou la zone
/// sure du bas plus 8 quand elle est plus grande (iPhone installe : 34 + 8 =
/// 42), pour que « Reessayer » reste hors de la zone du geste de retour a
/// l'accueil. Meme regle que `.ouverture-pied` de `web/index.html`
/// (`max(24px, calc(env(safe-area-inset-bottom) + 8px))`).
double bordPiedOuverture(double zoneSure) =>
    math.max(AppSpacing.xxl, zoneSure + AppSpacing.sm);

/// La zone sure du bas : la plus grande de celle que la page HTML a mesuree
/// (`window.rewayahZoneSureBas`, web seulement) et de celle de la vue. La vue
/// est lue sur `View`, pas sur `MediaQuery` : l'ecran de demarrage retire
/// les marges de `MediaQuery` pour poser sa scene sur tout l'ecran.
double zoneSureBas(BuildContext context) => math.max(
  zoneSureBasPage(),
  MediaQueryData.fromView(View.of(context)).viewPadding.bottom,
);

/// Le plus haut que les pieds de Praxis peuvent monter en cadre plein : un
/// peu sous le bas de la porte (meme calcul que `Geo`, cadres `telPlein` et
/// `largePlein`, `_solPlein`), sinon la route n'a plus de profondeur.
double plancherOuverture(Size taille) {
  final double w = taille.width, h = taille.height;
  final bool grand = cadrePlein(taille) == CadreScene.largePlein;
  final double lw0 = grand ? h * 0.33 : math.min(w * 0.52, h * 0.25);
  final double top = grand ? h * 0.06 : math.max(64, h * 0.115);
  return top + symboleHauteur * (lw0 / symboleLargeur) + h * 0.06;
}

/// L'ecart entre les pieds de Praxis et le haut du logo, quand le bloc est
/// centre (ECRAN-CHARGEMENT-1216, directeur, 16/12/2026 : « rien ne doit etre
/// sur le logo ») : chaque element a sa place, rien ne touche le logo.
const double ecartPraxisLogo = AppSpacing.xxxl;

/// L'ecart entre le bas du logo et le pied (la barre et la phrase), quand le
/// bloc est centre.
const double ecartLogoPied = AppSpacing.xxl;

/// La place du logo vertical, le sol de Praxis (le plus bas permis a ses
/// pieds) et le haut du pied ([piedHaut]), le pied gardant [reserve] de
/// hauteur (son bord compris).
///
/// ECRAN-CHARGEMENT-1216 (directeur, 16/12/2026 : « rien ne doit etre sur le
/// logo » ; la composition n'est plus « toute coincee en bas ») : d'ordinaire
/// Praxis, le logo et le pied forment un seul bloc, centre dans la hauteur de
/// l'ecran : Praxis, 32 points, le logo, 24 points, le pied. Le bloc ne monte
/// jamais au-dessus du plancher de Praxis ([plancherOuverture]) ; s'il ne
/// tient plus dans l'ecran (fenetre basse, attente longue avec sa relance,
/// texte agrandi), on revient a la disposition d'avant, le pied en bas
/// ([piedHaut] nul) : le logo 16 points au-dessus du pied, Praxis 16 points
/// au-dessus du logo, ou, si Praxis n'a plus sa place, le logo range a cote
/// de lui, du cote du debut de ligne.
///
/// Le logo a sa taille d'avant (55 % de la largeur, 256 au plus, l'ancien
/// `EcranDemarrage.largeurLogo`), bornee a 18 % de la hauteur pour laisser sa
/// place a Praxis, jamais sous le minimum du vertical. Meme calcul que
/// `geo()` de `web/index.html`. **Pure.**
({Rect logo, double sol, double? piedHaut}) placeOuverture(
  Size taille,
  double reserve, {
  bool rtl = false,
}) {
  final double w = taille.width, h = taille.height;
  final double proportion = BrandLogo.dessin(VarianteLogo.vertical).proportion;
  final double lh = math.max(
    BrandLogo.minimumVertical,
    math.min(
      math.min(w * 0.55, AppSpacing.respiration * 4) / proportion,
      h * 0.18,
    ),
  );
  final double lw = lh * proportion;
  final bool grand = cadrePlein(taille) == CadreScene.largePlein;
  final double tP = grand ? h * 0.25 : math.min(w * 0.50, h * 0.235);
  final double plancher = plancherOuverture(taille);
  // Le bloc centre : la boite du dessin de Praxis (1,095 fois sa largeur,
  // de la toque aux pieds), le logo, le pied.
  final double bloc =
      tP * 1.095 + ecartPraxisLogo + lh + ecartLogoPied + reserve;
  final double solCentre = math.max((h - bloc) / 2 + tP * 1.095, plancher);
  if (solCentre + ecartPraxisLogo + lh + ecartLogoPied + reserve <= h) {
    final Rect logo = Rect.fromLTWH(
      w / 2 - lw / 2,
      solCentre + ecartPraxisLogo,
      lw,
      lh,
    );
    return (logo: logo, sol: solCentre, piedHaut: logo.bottom + ecartLogoPied);
  }
  final double bas = h - reserve - AppSpacing.lg;
  final Rect dessous = Rect.fromLTWH(w / 2 - lw / 2, bas - lh, lw, lh);
  final double sol = dessous.top - AppSpacing.lg;
  if (sol >= plancher) return (logo: dessous, sol: sol, piedHaut: null);
  // A cote : la demi-largeur du dessin de Praxis (sa boite de 228 unites sur
  // 200, mains comprises), plus 16 points.
  final double ecart = tP * 0.57 + AppSpacing.lg + lw / 2;
  final double cx = rtl ? w / 2 + ecart : w / 2 - ecart;
  final Rect cote = Rect.fromCenter(
    center: Offset(cx, bas - lh / 2),
    width: lw,
    height: lh,
  );
  if (cote.left < AppSpacing.lg || cote.right > w - AppSpacing.lg) {
    // Ni dessous ni a cote : le logo reste dessous, Praxis au plus haut que
    // la porte permet (limite connue, fenetres tres basses).
    return (logo: dessous, sol: sol, piedHaut: null);
  }
  return (logo: cote, sol: bas, piedHaut: null);
}

/// La place du logo vertical ([placeOuverture]).
Rect logoOuverture(Size taille, double reserve, {bool rtl = false}) =>
    placeOuverture(taille, reserve, rtl: rtl).logo;

/// Le sol le plus bas permis aux pieds de Praxis ([placeOuverture]).
double solOuverture(Size taille, double reserve, {bool rtl = false}) =>
    placeOuverture(taille, reserve, rtl: rtl).sol;

/// Le haut du pied quand le bloc est centre, nul quand le pied est en bas
/// ([placeOuverture]).
double? piedHautOuverture(Size taille, double reserve, {bool rtl = false}) =>
    placeOuverture(taille, reserve, rtl: rtl).piedHaut;

/// Les positions des couleurs de [couleursCiel].
const List<double> positionsCiel = <double>[0, 0.2, 0.375, 0.5, 1];

/// Le ciel seul : le degrade du decor, cale sur l'horizon de [geo]. Il ne
/// bouge pas (ni porte ni route sur les ecrans de chargement, 16/12/2026).
class CielPeintre extends CustomPainter {
  /// Peint le ciel de [geo] ; [sombre] distingue les deux themes.
  CielPeintre(this.geo, {required this.sombre});

  /// La geometrie de la scene.
  final Geo geo;

  /// Vrai en theme sombre.
  final bool sombre;

  @override
  void paint(Canvas c, Size taille) {
    final double hz = geo.horizon, h = geo.H;
    c.drawRect(
      Offset.zero & taille,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, hz - 0.9 * h),
          Offset(0, hz + 1.5 * h),
          couleursCiel(),
          positionsCiel,
        ),
    );
  }

  @override
  bool shouldRepaint(CielPeintre o) =>
      o.geo.taille != geo.taille ||
      o.geo.cadre != geo.cadre ||
      o.sombre != sombre;
}

/// La scene pleine : ciel, Praxis, logo, et [pied] (sous le logo, ou en bas).
class ScenePleinePraxis extends StatefulWidget {
  /// Pose Praxis au premier plan, puis joue [scene] s'il y en a une.
  const ScenePleinePraxis({
    required this.pied,
    this.scene,
    this.libelle,
    super.key,
  });

  /// Ce qui se lit en bas de l'ecran : ou on en est, et au besoin une action.
  final Widget pied;

  /// Ce que Praxis fait une fois pose.
  final ScenePraxis? scene;

  /// L'annonce de la scene aux lecteurs d'ecran.
  final String? libelle;

  @override
  State<ScenePleinePraxis> createState() => ScenePleinePraxisState();
}

/// L'etat de la scene ; public pour que les ecrans y jouent d'autres scenes.
class ScenePleinePraxisState extends State<ScenePleinePraxis>
    with TickerProviderStateMixin<ScenePleinePraxis> {
  /// La regie du theatre.
  late final RegiePraxis regie = RegiePraxis(this);

  Size _taille = Size.zero;
  bool _rtl = false;
  bool _pose = false;

  /// La hauteur mesuree du pied ; il grandit quand une attente longue s'y
  /// ajoute, et le logo et Praxis montent au-dessus. Nulle tant qu'il n'est
  /// pas mesure : la premiere image prend son estimation ([_piedEstime]).
  double? _piedMesure;

  /// La hauteur gardee en bas, a l'image courante.
  double _reserve = reservePiedOuverture;

  void _piedMesureChange(Size taille) {
    final double? avant = _piedMesure;
    if (avant != null && (taille.height - avant).abs() < 0.5) return;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) setState(() => _piedMesure = taille.height);
    });
  }

  @override
  void initState() {
    super.initState();
    regie.cadrage = _cadrer;
    // Ni porte ni route ici : rien ne va vers elle (Theatre.sansPorte).
    regie.th.sansPorte = true;
    RegiePraxis.preparerLumiere();
  }

  @override
  void dispose() {
    regie.fermer();
    super.dispose();
  }

  Geo _cadrer(double cam) {
    final Size taille = _taille.isEmpty ? const Size(390, 844) : _taille;
    return Geo(
      taille,
      cadrePlein(taille),
      _rtl,
      solOuverture(taille, _reserve, rtl: _rtl),
      Rect.zero,
      cam: cam,
    );
  }

  /// Pose Praxis des la premiere image : il est la ou l'ouverture HTML le
  /// montrait, et la scene commence.
  void _poser() {
    if (_pose) return;
    _pose = true;
    regie.poser();
    reposerPraxis(regie.th.px);
    final ScenePraxis? scene = widget.scene;
    if (scene != null) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) unawaited(regie.jouer(scene));
      });
    }
  }

  /// Joue [scene] la ou se trouve Praxis.
  Future<void> jouer(ScenePraxis scene) => regie.jouer(scene);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    T.s = theme.brightness == Brightness.dark;
    _rtl = Directionality.of(context) == TextDirection.rtl;
    regie
      ..reduit = AppMouvement.mouvementReduit(context)
      ..th.arabe = _rtl
      ..th.styleBase = theme.textTheme.headlineSmall ?? const TextStyle();
    // Reprise du pilote (04/12/2026) : la page HTML et la scene font le meme
    // calcul, le pied a max(24, zone sure + 8) du bord, la zone sure etant
    // celle que la page a mesuree (Flutter web peut la voir a 0) : la
    // reserve est la meme des deux cotes, rien ne saute au passage.
    final double cible = math.max(
      reservePiedOuverture,
      _piedMesure ?? _piedEstime(context),
    );
    _reserveCible = cible;
    // Le pied qui grandit fait glisser le logo et Praxis, sans saut.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: cible, end: cible),
      duration: AppMouvement.duree(context, AppMouvement.descente),
      curve: AppMouvement.entree,
      builder: (BuildContext context, double reserve, Widget? _) =>
          _scene(context, reserve),
    );
  }

  /// La reserve gardee pour le pied, celle vers laquelle la scene va (les
  /// tests la comparent a celle de `placer()` dans `web/index.html`).
  @visibleForTesting
  double get reserveCible => _reserveCible;
  double _reserveCible = reservePiedOuverture;

  /// La hauteur du pied a la premiere image, avant sa mesure : la place de la
  /// barre de la page (16), sa phrase a la taille de texte de la personne
  /// (texte agrandi compris, interligne 1,5 comme la page), et son bord
  /// ([bordPiedOuverture]). La meme formule que la page. Sans cela, la premiere image prendrait 64 et le pied
  /// mesure ensuite ferait glisser le logo et Praxis (revue du 04/12/2026).
  double _piedEstime(BuildContext context) {
    final Widget pied = widget.pied;
    if (pied is! PiedScenePraxis || pied.suite != null) return 0;
    final double largeur =
        MediaQuery.sizeOf(context).width - 2 * AppSpacing.xxl;
    final TextPainter texte = TextPainter(
      text: TextSpan(
        text: pied.titre,
        style: PiedScenePraxis.stylePhrase(context),
      ),
      textAlign: TextAlign.center,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, largeur));
    final double hauteur =
        PiedScenePraxis.placeBarre +
        texte.height +
        bordPiedOuverture(zoneSureBas(context));
    texte.dispose();
    return hauteur;
  }

  Widget _scene(BuildContext context, double reserve) {
    final bool sombre = T.s;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        _taille = contraintes.biggest;
        _reserve = reserve;
        regie.th.geo = _cadrer(regie.th.cam.x);
        _poser();
        final Geo geo = regie.th.geo;
        final ({Rect logo, double sol, double? piedHaut}) place =
            placeOuverture(geo.taille, reserve, rtl: geo.rtl);
        final Rect logo = place.logo;
        final double? piedHaut = place.piedHaut;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: CielPeintre(geo, sombre: T.s),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Semantics(
              image: true,
              label: widget.libelle,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: const ValueKey<String>('scene-pleine-praxis'),
                    painter: ScenePeintre(regie.th),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            // Le logo, le vrai dessin (BrandLogo), a la place de l'ouverture
            // HTML ; la zone de protection l'entoure. Decoratif : la scene
            // dit deja « Rewayah » au lecteur d'ecran.
            PositionedDirectional(
              start:
                  (geo.rtl ? geo.taille.width - logo.right : logo.left) -
                  logo.height * BrandLogo.zoneProtection,
              top: logo.top - logo.height * BrandLogo.zoneProtection,
              child: ExcludeSemantics(
                child: BrandLogo(
                  key: cleLogoScene,
                  variante: VarianteLogo.vertical,
                  hauteur: logo.height,
                  fond: sombre ? FondLogo.violet : FondLogo.page,
                ),
              ),
            ),
            // Le pied suit le logo quand le bloc est centre ; sinon il est en
            // bas, comme avant (meme regle que `placer()` de la page).
            PositionedDirectional(
              start: 0,
              end: 0,
              top: piedHaut,
              bottom: piedHaut == null ? 0 : null,
              child: _MesureTaille(
                surTaille: _piedMesureChange,
                child: widget.pied,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// La geometrie de l'ouverture HTML, pour le test qui la compare : les pieds
/// de Praxis, la place du logo, la largeur de Praxis, et le haut et le bas du
/// degrade du ciel ; [reserve] est la hauteur gardee pour le pied.
({Offset pied, Rect logo, double largeur, double cielHaut, double cielBas})
mesuresOuverture(
  Size taille, {
  double reserve = reservePiedOuverture,
  bool rtl = false,
}) {
  final Geo g = Geo(
    taille,
    cadrePlein(taille),
    rtl,
    solOuverture(taille, reserve, rtl: rtl),
    Rect.zero,
    cam: 1,
  );
  return (
    pied: Offset(g.xProche, g.yProche),
    logo: logoOuverture(taille, reserve, rtl: rtl),
    largeur: g.largeur(1),
    cielHaut: g.horizon - 0.9 * g.H,
    cielBas: g.horizon + 1.5 * g.H,
  );
}

/// Le bas d'une scene pleine : ou on en est (meme place, meme corps et meme
/// encre que la phrase de l'ouverture HTML : 24 points au-dessus du bord,
/// 16 points, demi-gras), puis au besoin un etat et son action au-dessus.
class PiedScenePraxis extends StatelessWidget {
  /// Dit [titre] ; [suite] vient au-dessus (un etat, une relance), ou
  /// dessous si [suiteDessous].
  const PiedScenePraxis({
    required this.titre,
    this.suite,
    this.suiteDessous = false,
    super.key,
  });

  /// Ou on en est.
  final String titre;

  /// Ce qui s'ajoute quand l'attente dure.
  final Widget? suite;

  /// La disposition de l'attente longue de l'ouverture HTML
  /// (`.ouverture-lent` : la phrase, 16 points, puis le bouton ; ni barre ni
  /// sa place). Seconde reprise du pilote du 04/12/2026 : le meme etat a la
  /// meme mise en page des deux cotes.
  final bool suiteDessous;

  /// La place de la barre de la page au-dessus de la phrase : 4 de barre et
  /// 12 d'ecart (`.ouverture-barre`, `gap: 12px`). Flutter ne dessine pas la
  /// barre mais garde sa place : le pied a la meme hauteur des deux cotes,
  /// donc la meme reserve, et rien ne saute au passage (revue finale du
  /// 04/12/2026).
  static const double placeBarre = AppSpacing.lg;

  /// La phrase : 16 points, demi-gras (`labelLarge`), interligne 1,5 comme
  /// `.ouverture-phrase` (`line-height: 1.5`).
  static TextStyle stylePhrase(BuildContext context) =>
      (Theme.of(context).textTheme.labelLarge ?? const TextStyle()).copyWith(
        height: 1.5,
      );

  @override
  Widget build(BuildContext context) {
    final TextStyle base = stylePhrase(context);
    final Widget? s = suite;
    final Widget phrase = Semantics(
      liveRegion: true,
      child: Text(
        titre,
        key: const ValueKey<String>('scene-pleine-titre'),
        textAlign: TextAlign.center,
        style: base.copyWith(color: T.encre),
      ),
    );
    final Widget? boite = s == null
        ? null
        : ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppPage.largeurDialogue,
            ),
            child: s,
          );
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xxl,
        0,
        AppSpacing.xxl,
        bordPiedOuverture(zoneSureBas(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (boite != null && suiteDessous) ...<Widget>[
            phrase,
            const SizedBox(height: AppSpacing.lg),
            boite,
          ] else ...<Widget>[
            if (boite != null) ...<Widget>[
              boite,
              const SizedBox(height: AppSpacing.md),
            ],
            const SizedBox(height: placeBarre),
            phrase,
          ],
        ],
      ),
    );
  }
}

/// Met Praxis au repos exact de sa pose : ses ressorts (corps, toque, mains,
/// sourire) arrives, aucun clignement, regard droit, souffle au milieu. C'est
/// la pose que l'ouverture HTML montre (le SVG est enregistre depuis elle,
/// `test/core/vivant/entree/praxis_svg_test.dart`) : la premiere image de
/// Flutter la reprend telle quelle, sans que la bouche ni les mains bougent
/// au passage.
void reposerPraxis(Corps px) {
  for (int i = 0; i < 600; i++) {
    px.pas(1 / 120);
  }
  px
    ..clin = 0
    ..temps = 0
    ..pend = 0;
  for (final R r in <R>[
    px.gx,
    px.gy,
    px.bob,
    px.ecrase,
    px.etire,
    px.chapeau,
    px.toqueRoulis,
    px.penche,
    px.roulis,
    px.tangage,
    px.hoche,
    px.secoue,
    px.pupille,
    px.sourire,
    px.large,
    px.ouvert,
  ]) {
    r
      ..x = r.cible
      ..v = 0;
  }
}

/// La cle du logo de la scene pleine, pour les tests qui le cherchent.
const Key cleLogoScene = ValueKey<String>('scene-pleine-logo');

/// Rend compte de la taille de [child] apres chaque mise en page.
class _MesureTaille extends SingleChildRenderObjectWidget {
  const _MesureTaille({required this.surTaille, required super.child});

  final ValueChanged<Size> surTaille;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduMesure(surTaille);

  @override
  void updateRenderObject(BuildContext context, _RenduMesure renderObject) {
    renderObject.surTaille = surTaille;
  }
}

class _RenduMesure extends RenderProxyBox {
  _RenduMesure(this.surTaille);

  ValueChanged<Size> surTaille;

  @override
  void performLayout() {
    super.performLayout();
    surTaille(size);
  }
}
