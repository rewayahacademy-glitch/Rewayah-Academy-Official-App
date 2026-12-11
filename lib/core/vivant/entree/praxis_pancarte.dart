// PRAXIS-PANCARTE (directeur, 11/12/2026, mot pour mot : « Pour la pancarte
// je préfère B mais praxis devra faire des mouvements avec et ne pas rester
// figé. »). La planche validee : la proposition B, un panneau au bout d'un
// manche, tenu d'une main et leve a cote de lui ; l'autre main reste au repos.
//
// Praxis est le dessin de reference ([peindrePraxis], `praxis_reference.dart`),
// jamais redessine : seuls le bras qui tient le manche (la main,
// [Geste.pancarte]), le manche et le panneau s'ajoutent (competence
// `praxis-rewayah`). Le panneau est du vrai texte : traduit, lu par le lecteur
// d'ecran (spec de la salle, §9).
//
// Les mouvements (`DECISION-FLUIDITE-2026-11-07.md`, jetons de
// `app_mouvement.dart`) :
// - a l'apparition, il leve la pancarte ([AppMouvement.leveePancarte]) ;
// - puis il la balance doucement ([AppMouvement.balancementPancarte]), le
//   corps rebondit un peu a chaque bout du balancement, il cligne (le corps
//   de reference cligne de lui-meme) ;
// - la phrase change : il retourne la pancarte sur son manche, la phrase
//   change au milieu du tour ([AppMouvement.retournementPancarte]) ;
// - il la baisse quand il disparait ([presente] faux,
//   [AppMouvement.baissePancarte]).
// « Reduire les animations » : aucun mouvement, la pancarte levee, immobile et
// lisible ; la phrase change d'un coup.
//
// En arabe, la pancarte passe de l'autre cote de Praxis (la main gauche de
// l'ecran tient le manche).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../accessibilite/mode_accessibilite.dart';
import '../../theme/app_color_pair.dart';
import '../../theme/app_mouvement.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import 'gestes_praxis.dart';
import 'lumiere_entree.dart';
import 'outils_entree.dart';
import 'praxis_reference.dart';

/// La geometrie de la pancarte, dans les unites du dessin de Praxis (boite de
/// 200 de large, sol a y = 206 ; planche B du 11/12/2026).
abstract final class _Dessin {
  /// Le manche au-dessus de la main (de y = 140 a y = -10 sur la planche).
  static const double mancheHaut = 150;

  /// Le manche sous la main (jusqu'a y = 196).
  static const double mancheBas = 56;

  /// Le panneau chevauche le haut du manche.
  static const double recouvrement = 2;

  /// L'epaisseur du trait d'encre du manche (le cerne) et de son ame lilas.
  static const double cerne = 10;
  static const double ame = 4;

  /// Le trait d'encre du panneau.
  static const double traitPanneau = 4;

  /// Le dessin, de la main de repos (x = 8 - 19) a la main qui tient le
  /// manche (x = 212 + 19), un peu de marge comprise.
  static const double bordRepos = 12;
  static const double bordPrise = 232;

  /// Sous les pieds.
  static const double sol = 216;

  /// L'inclinaison du manche baisse (la pancarte tenue sur le cote, vers le
  /// sol) et l'ampleur du balancement, en radians.
  static const double baisse = 1.1;
  static const double balancement = 0.06;

  /// La poussee du rebond du corps, a chaque bout du balancement (le contact
  /// d'un pied pose donne 0,85 : ici, un rebond leger).
  static const double rebond = 0.3;
}

/// Praxis et sa pancarte : une phrase et, s'il y en a une, une ligne de
/// precision.
class PraxisPancarte extends StatefulWidget {
  /// Cree Praxis et sa pancarte.
  const PraxisPancarte({
    required this.phrase,
    super.key,
    this.precision,
    this.largeur = largeurStandard,
    this.presente = true,
  });

  /// La phrase de la pancarte.
  final String phrase;

  /// La ligne de precision, sous la phrase, ou `null`.
  final String? precision;

  /// La largeur du dessin de Praxis (la boite de 200 unites).
  final double largeur;

  /// Faux : il baisse la pancarte et s'efface (il disparait).
  final bool presente;

  /// La largeur ordinaire de Praxis dans la scene : une respiration et demie.
  static const double largeurStandard =
      AppSpacing.respiration + AppSpacing.xxxl;

  /// Sous cette largeur, Praxis n'est plus lisible : la scene ne le pose pas.
  static const double largeurMinimale = AppSpacing.respiration;

  /// La largeur la plus grande du panneau (le texte va a la ligne au-dela).
  static const double largeurPanneauMax =
      AppSpacing.respiration * 3 + AppSpacing.lg;

  /// La marge du texte dans le panneau.
  static const EdgeInsetsDirectional margePanneau =
      EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      );

  /// La cle du panneau (tests, captures).
  static const Key clePanneau = ValueKey<String>('praxis-pancarte-panneau');

  /// La cle du dessin (tests).
  static const Key cleDessin = ValueKey<String>('praxis-pancarte-dessin');

  /// Faux : aucune horloge continue (le balancement reste pose).
  ///
  /// **Reserve aux tests** : une boucle sans fin empeche `pumpAndSettle` de
  /// rendre la main. `test/flutter_test_config.dart` la coupe pour toute la
  /// suite ; le test du composant la rallume. Jamais touche par l'application.
  @visibleForTesting
  static bool boucle = true;

  /// La taille du panneau pour ces textes, dans ce contexte (police, taille
  /// du texte choisie par la personne).
  static Size panneau(
    BuildContext context,
    String phrase,
    String? precision, {
    double largeurMax = largeurPanneauMax,
  }) {
    final (TextStyle haut, TextStyle bas) = _styles(context);
    final double marge = margePanneau.horizontal;
    final double texteMax = math.max(0, largeurMax - marge);
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    final TextDirection sens = Directionality.of(context);
    double largeur = 0, hauteur = 0;
    for (final (String? texte, TextStyle style) in <(String?, TextStyle)>[
      (phrase, haut),
      (precision, bas),
    ]) {
      if (texte == null || texte.isEmpty) continue;
      final TextPainter mesure = TextPainter(
        text: TextSpan(text: texte, style: style),
        textDirection: sens,
        textScaler: echelle,
      )..layout(maxWidth: texteMax);
      largeur = math.max(largeur, mesure.width);
      hauteur += mesure.height;
      mesure.dispose();
    }
    return Size(
      (largeur + marge).ceilToDouble(),
      (hauteur + margePanneau.vertical).ceilToDouble(),
    );
  }

  /// La taille de toute la composition (Praxis, le manche et le panneau)
  /// pour un Praxis de [largeur] et un panneau de [panneau].
  static Size taillePour(double largeur, Size panneau) {
    final double u = largeur / 200;
    final _Cadre c = _Cadre(u, panneau, 1);
    return Size(c.largeur, c.hauteur);
  }

  /// Ou se trouve le milieu du corps de Praxis dans la composition (en
  /// partant du bord gauche), pour la poser centree sur lui.
  static double centreDuCorps(
    double largeur,
    Size panneau, {
    required bool rtl,
  }) {
    final double u = largeur / 200;
    return _Cadre(u, panneau, rtl ? -1 : 1).origine.dx + 100 * u;
  }

  /// La largeur qu'il faut pour poser la composition centree sur le corps de
  /// Praxis (la pancarte deborde d'un seul cote).
  static double largeurCentree(double largeur, Size panneau) {
    final double w = taillePour(largeur, panneau).width;
    final double c = centreDuCorps(largeur, panneau, rtl: false);
    return 2 * math.max(c, w - c);
  }

  static (TextStyle, TextStyle) _styles(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return (
      AppCouleursPraxis.encre.applyTo(textes.titleSmall ?? const TextStyle()),
      AppCouleursPraxis.encre.applyTo(textes.bodySmall ?? const TextStyle()),
    );
  }

  @override
  State<PraxisPancarte> createState() => _EtatPraxisPancarte();
}

/// Le cadre de la composition : ou se trouvent le dessin, le manche et le
/// panneau, en points, pour un cote [cote] (+1 : la pancarte a droite).
class _Cadre {
  _Cadre(this.u, this.panneau, this.cote);

  final double u;
  final Size panneau;
  final double cote;

  /// L'abscisse du manche dans la boite du dessin.
  double get xManche => 100 + cote * Corps.prisePancarte.dx;

  /// Les bords du dessin et du panneau, en points, dans le repere du dessin
  /// (origine au coin de la boite de 200).
  double get _gauche => math.min(
    (cote > 0 ? -_Dessin.bordRepos : 200 - _Dessin.bordPrise) * u,
    xManche * u - panneau.width / 2,
  );
  double get _droite => math.max(
    (cote > 0 ? _Dessin.bordPrise : 200 + _Dessin.bordRepos) * u,
    xManche * u + panneau.width / 2,
  );
  double get _haut =>
      (Corps.centre.dy + Corps.prisePancarte.dy - _Dessin.mancheHaut) * u +
      _Dessin.recouvrement * u -
      panneau.height;

  double get largeur => _droite - _gauche;
  double get hauteur => _Dessin.sol * u - _haut;

  /// Ou se pose le coin de la boite du dessin dans la composition.
  Offset get origine => Offset(-_gauche, -_haut);
}

class _EtatPraxisPancarte extends State<PraxisPancarte>
    with TickerProviderStateMixin {
  final Corps _corps = Corps();
  late final Ticker _horloge = createTicker(_image);
  late final AnimationController _levee = AnimationController(
    vsync: this,
    duration: AppMouvement.leveePancarte,
    reverseDuration: AppMouvement.baissePancarte,
  );
  late final AnimationController _tour = AnimationController(
    vsync: this,
    duration: AppMouvement.retournementPancarte,
  );
  Duration _avant = Duration.zero;
  double _temps = 0;
  int _bout = 0;
  bool _reduit = false;

  /// La phrase et la precision montrees (l'ancienne jusqu'au milieu du tour).
  late String _phrase = widget.phrase;
  late String? _precision = widget.precision;

  @override
  void initState() {
    super.initState();
    _corps
      ..placer(1)
      ..poser(Expr.sourire)
      ..faire(widget.presente ? Geste.pancarte : Geste.aucun);
    _tour.addListener(_auMilieuDuTour);
    // Sans l'horloge continue (mouvement reduit, tests), la levee et le tour
    // redessinent eux-memes la pancarte.
    _levee.addListener(_redessiner);
    _tour.addListener(_redessiner);
  }

  void _redessiner() {
    if (!_horloge.isActive && mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    _corps.cotePancarte = rtl ? -1 : 1;
    _reduit =
        AppMouvement.mouvementReduit(context) || EffetsReduits.de(context);
    _corps.reduit = _reduit;
    if (_reduit) {
      _horloge.stop();
      _poserSansHorloge();
      _levee.value = widget.presente ? 1 : 0;
      _tour.value = 0;
      _phrase = widget.phrase;
      _precision = widget.precision;
      return;
    }
    if (!_levee.isAnimating) {
      // Present : il leve la pancarte. Cree deja absent (il s'en va) : il
      // la tient levee, puis la baisse.
      if (widget.presente) {
        if (_levee.value < 1) _levee.forward();
      } else {
        _levee.value = 1;
        _levee.reverse();
      }
    }
    if (PraxisPancarte.boucle) {
      if (!_horloge.isActive) _horloge.start();
    } else {
      _poserSansHorloge();
    }
  }

  /// Sans horloge (mouvement reduit, tests) : les ressorts du corps vont a
  /// leur place d'un coup.
  void _poserSansHorloge() {
    for (int i = 0; i < 90; i++) {
      _corps.pas(1 / 60);
    }
  }

  @override
  void didUpdateWidget(PraxisPancarte ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.presente != widget.presente) {
      _corps.faire(widget.presente ? Geste.pancarte : Geste.aucun);
      if (_reduit) {
        _levee.value = widget.presente ? 1 : 0;
      } else if (widget.presente) {
        _levee.forward();
      } else {
        _levee.reverse();
      }
      if (_reduit || !PraxisPancarte.boucle) _poserSansHorloge();
    }
    if (ancien.phrase != widget.phrase ||
        ancien.precision != widget.precision) {
      if (_reduit) {
        _phrase = widget.phrase;
        _precision = widget.precision;
      } else {
        // Il retourne la pancarte : la phrase change au milieu du tour.
        _tour.forward(from: 0);
        _corps.ecrase.v += _Dessin.rebond;
      }
    }
  }

  void _auMilieuDuTour() {
    if (_tour.value >= 0.5 &&
        (_phrase != widget.phrase || _precision != widget.precision)) {
      setState(() {
        _phrase = widget.phrase;
        _precision = widget.precision;
      });
    }
  }

  void _image(Duration d) {
    final double dt = _avant == Duration.zero
        ? 1 / 60
        : (d - _avant).inMicroseconds / 1e6;
    _avant = d;
    // Deux images au meme instant : rien n'a bouge.
    if (dt <= 0) return;
    final double pas = dt.clamp(0.001, 0.05);
    _corps.pas(pas);
    _temps += pas;
    // Un leger rebond du corps a chaque bout du balancement.
    final double demi = AppMouvement.balancementPancarte.inMicroseconds / 2e6;
    final int bout = (_temps / demi).floor();
    if (bout != _bout) {
      _bout = bout;
      if (widget.presente) _corps.ecrase.v += _Dessin.rebond;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _horloge.dispose();
    _levee.dispose();
    _tour.dispose();
    super.dispose();
  }

  /// L'angle du manche autour de la main : baisse, leve, puis balance.
  double _angle() {
    final double l = _levee.status == AnimationStatus.reverse
        ? AppMouvement.sortie.transform(_levee.value)
        : AppMouvement.ressortDeplacement.transform(_levee.value);
    final double periode =
        AppMouvement.balancementPancarte.inMicroseconds / 1e6;
    final double balance = _reduit
        ? 0
        : math.sin(_temps / periode * 2 * math.pi) * _Dessin.balancement;
    return _corps.cotePancarte * ((1 - l) * _Dessin.baisse + l * balance);
  }

  @override
  Widget build(BuildContext context) {
    T.s = AppPalette.of(context).estSombre;
    final double u = widget.largeur / 200;
    final Size taillePanneau = PraxisPancarte.panneau(
      context,
      _phrase,
      _precision,
    );
    final _Cadre cadre = _Cadre(u, taillePanneau, _corps.cotePancarte);
    final Offset origine = cadre.origine;
    final bool droite = _corps.cotePancarte >= 0;
    final Offset main = origine + _corps.mainVue(droite: droite) * u;
    final double angle = _angle();
    final double opacite = AppMouvement.courbeFondu.transform(
      (_levee.value * 2).clamp(0, 1),
    );
    // Le haut du manche, la ou se pose le bas du panneau.
    final Offset haut =
        main +
        Offset(math.sin(angle), -math.cos(angle)) *
            ((_Dessin.mancheHaut - _Dessin.recouvrement) * u);
    // Le tour : le panneau se replie sur son manche, puis se deplie.
    final double repli = _tour.isAnimating
        ? math
              .cos(
                AppMouvement.courbeRetournementPancarte.transform(_tour.value) *
                    math.pi,
              )
              .abs()
        : 1;
    final (TextStyle styleHaut, TextStyle styleBas) = PraxisPancarte._styles(
      context,
    );
    final Color encre = _v(AppCouleursPraxis.encre);
    final Widget panneau = DecoratedBox(
      key: PraxisPancarte.clePanneau,
      decoration: BoxDecoration(
        color: _v(AppCouleursEntree.paleClair),
        borderRadius: AppRadius.arrondiXs,
        border: Border.all(color: encre, width: _Dessin.traitPanneau * u),
      ),
      child: Padding(
        padding: PraxisPancarte.margePanneau,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(_phrase, style: styleHaut),
            if (_precision case final String p when p.isNotEmpty)
              Text(p, style: styleBas),
          ],
        ),
      ),
    );
    return SizedBox(
      width: cadre.largeur,
      height: cadre.hauteur,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(
                key: PraxisPancarte.cleDessin,
                painter: _Peintre(
                  corps: _corps,
                  origine: origine,
                  largeur: widget.largeur,
                  main: main,
                  angle: angle,
                  opacite: opacite,
                  u: u,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _PosePanneau(haut: haut, taille: taillePanneau),
              child: Opacity(
                opacity: opacite,
                child: Transform.rotate(
                  angle: angle,
                  alignment: Alignment.bottomCenter,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(repli, 1, 1),
                    child: Semantics(liveRegion: true, child: panneau),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _v(AppInkColor encre) => encre.asBorderSide().color;

/// Pose le panneau : son bas, au milieu, sur le haut du manche.
class _PosePanneau extends SingleChildLayoutDelegate {
  _PosePanneau({required this.haut, required this.taille});

  final Offset haut;
  final Size taille;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(taille);

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      haut - Offset(childSize.width / 2, childSize.height);

  @override
  bool shouldRelayout(_PosePanneau ancien) =>
      ancien.haut != haut || ancien.taille != taille;
}

/// Le manche, puis Praxis (sa main passe devant le manche).
class _Peintre extends CustomPainter {
  _Peintre({
    required this.corps,
    required this.origine,
    required this.largeur,
    required this.main,
    required this.angle,
    required this.opacite,
    required this.u,
  });

  final Corps corps;
  final Offset origine;
  final double largeur;
  final Offset main;
  final double angle;
  final double opacite;
  final double u;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacite > 0.01) {
      final Offset axe = Offset(math.sin(angle), -math.cos(angle));
      final Offset haut = main + axe * (_Dessin.mancheHaut * u);
      final Offset bas = main - axe * (_Dessin.mancheBas * u);
      final Paint trait = Paint()
        ..strokeCap = StrokeCap.round
        ..color = T.nuit.withValues(alpha: opacite)
        ..strokeWidth = _Dessin.cerne * u;
      canvas.drawLine(haut, bas, trait);
      trait
        ..color = T.lilas.withValues(alpha: opacite)
        ..strokeWidth = _Dessin.ame * u;
      canvas.drawLine(haut, bas, trait);
    }
    peindrePraxis(
      canvas,
      corps,
      origine + const Offset(100, 206) * u,
      largeur,
      Eclairage(couleur: Teinte.coeur, dir: const Offset(-0.6, -0.8)),
    );
  }

  @override
  bool shouldRepaint(_Peintre ancien) => true;
}
