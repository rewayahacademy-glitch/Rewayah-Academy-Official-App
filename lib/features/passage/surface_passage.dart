import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/passage/passage.dart';
import '../../core/passage/suite_reperes.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_elevation.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/texte_protege.dart';
import '../tc_mushaf/police_mushaf.dart';
import 'mots_du_passage.dart';

/// Un verset ou une ligne d'une page posee a l'ecran, et ou il se trouve.
@immutable
class ZoneDePage {
  /// Cree une zone.
  const ZoneDePage(
    this.borne,
    this.bandes, {
    this.commence = true,
    this.finit = true,
    this.fond,
    this.coin,
  });

  /// L'endroit du support.
  final Borne borne;

  /// Faux quand il a commence sur la page d'avant : un long verset, en grands
  /// mots.
  final bool commence;

  /// Faux quand il finit sur la page d'apres.
  final bool finit;

  /// Une bande par ligne ou il passe, dans l'ordre de lecture (de droite a
  /// gauche), dans le repere de la page.
  final List<Rect> bandes;

  /// La couleur que la page donne deja a ses bandes ; `null` : celle du papier.
  final Color? fond;

  /// Le rayon des bandes, quand la page les dessine : la couleur les couvre
  /// exactement. `null` : des lignes de texte, la couleur les depasse un peu.
  final double? coin;
}

/// La zone la plus proche de [point] : la ligne compte plus que la distance le
/// long de la ligne. Le doigt qui glisse le long d'une ligne y reste.
ZoneDePage? zoneProche(List<ZoneDePage> zones, Offset point) {
  ZoneDePage? proche;
  double mieux = double.infinity;
  for (final ZoneDePage zone in zones) {
    for (final Rect b in zone.bandes) {
      final double x = math.max(
        math.max(b.left - point.dx, 0),
        point.dx - b.right,
      );
      final double y = math.max(
        math.max(b.top - point.dy, 0),
        point.dy - b.bottom,
      );
      final double loin = x * x + 9 * y * y;
      if (loin < mieux) {
        mieux = loin;
        proche = zone;
      }
    }
  }
  return proche;
}

/// Le debut d'un endroit, en petit : ses premiers mots, ou la ligne elle-meme, a
/// la [taille] du Coran, sur [fond]. `null` tant qu'on ne l'a pas.
typedef Apercu = Widget? Function(
  Borne borne, {
  required double taille,
  required AppColorPair fond,
});

/// Des mots du Coran, sur une ligne : jamais coupes, plus petits s'il le faut.
/// Leur place reste vide tant que leur police n'est pas la.
class MotsDuCoran extends ConsumerWidget {
  /// Montre [mots].
  const MotsDuCoran(
    this.mots, {
    required this.taille,
    required this.fond,
    super.key,
  });

  /// Les mots.
  final String mots;

  /// Leur taille.
  final double taille;

  /// La surface ou ils se posent.
  final AppColorPair fond;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Directionality(
    textDirection: TextDirection.rtl,
    child: SizedBox(
      height: MediaQuery.textScalerOf(context).scale(taille * 1.6),
      child: ref.watch(policeMushafDisponibleProvider).value ?? false
          ? FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                mots,
                maxLines: 1,
                style: fond.applyTo(
                  AppTypography.mushaf15L(taille: taille, interligne: 1.6),
                ),
              ),
            )
          : null,
    ),
  );
}

/// Le trait d'un bout : sa place sur sa [ligne], et le milieu de son rond.
typedef TraitDuRond = ({double x, Rect ligne, double rond});

/// De combien un rond sort du texte : il tient dans la place du doigt, au bord des
/// lignes, et dans la [marge] que la carte y ajoute.
double margeDesRonds(double marge) =>
    marge > 0 ? AppSpacing.lg : AppSpacing.md - 2;

/// La page d'a cote, ou un bout peut aller : son nom, et le geste qui y mene.
typedef PageAuBord = ({String nom, VoidCallback tourner});

/// Une page ou un passage se voit en couleur, et se marque du doigt (cahier par
/// eleve, maquette validee par le directeur le 25/12/2026).
///
/// Les regles du geste, les memes pour le Coran et pour nos livres :
///
/// - un trait au premier et au dernier endroit ; son rond est dans la marge, le
///   debut a droite, la fin a gauche : aucun mot n'est cache (pilote,
///   25/12/2026) ; un rond se prend des que le doigt s'y pose : la page ne defile
///   pas, la carte ne glisse pas ;
/// - une bulle au-dessus du doigt dit ce qu'il montre ;
/// - un bout ne traverse jamais l'autre ;
/// - un toucher deplace le bout le plus proche ;
/// - tire au-dela de la derniere ligne et tenu la, un bout fait tourner la page ;
///   une liste, elle, avance quand le doigt arrive au bord de l'ecran ;
/// - au clavier, les fleches ; au lecteur d'ecran, deux curseurs.
///
/// Sans [onChange], la page se lit : le passage en couleur, le reste en retrait.
class SurfaceDuPassage extends StatefulWidget {
  /// Cree la surface.
  const SurfaceDuPassage({
    required this.passage,
    required this.suite,
    required this.zones,
    required this.child,
    this.apercu,
    this.details = const <Borne, String>{},
    this.auBord,
    this.onChange,
    this.onPose,
    this.onMontrer,
    this.onTenu,
    this.onAnnule,
    this.margeDesRonds = 0,
    super.key,
  });

  /// De combien les ronds sortent du texte. Zero : la page leur laisse deja leur
  /// place a ses deux bords.
  final double margeDesRonds;

  /// Le passage montre.
  final Passage passage;

  /// Les endroits du support, dans l'ordre.
  final SuiteDeReperes suite;

  /// Lit les zones de la page posee, dans le repere de cette surface.
  final List<ZoneDePage> Function(RenderBox surface) zones;

  /// Le debut d'un endroit, montre dans la bulle.
  final Apercu? apercu;

  /// Ce qui distingue les endroits qui portent le meme nom, pour le lecteur
  /// d'ecran.
  final Map<Borne, String> details;

  /// La page d'a cote, quand ce bout peut y aller (1 : la suivante, -1 : la
  /// precedente) ; `null` : une liste, sans page a tourner.
  final PageAuBord? Function(Bout bout, int sens)? auBord;

  /// Le passage change, le doigt encore pose ; `null` : la page se lit.
  final void Function(Passage passage, Bout bout)? onChange;

  /// Le geste est fini : le passage est pose.
  final VoidCallback? onPose;

  /// Le clavier arrive sur un bout, qui est peut-etre sur une autre page.
  final ValueChanged<Bout>? onMontrer;

  /// Le doigt prend un rond ; [onPose] ou [onAnnule] suit.
  final VoidCallback? onTenu;

  /// L'appareil a repris le doigt (un appel, un geste du systeme) : rien ne
  /// s'est passe.
  final VoidCallback? onAnnule;

  /// La page.
  final Widget child;

  /// La cle d'un rond.
  static Key cleRond(Bout bout) => ValueKey<String>('passage-${bout.name}');

  /// La cle de la bulle au-dessus du doigt.
  static const Key cleBulle = ValueKey<String>('passage-bulle');

  /// La place qu'un rond demande sous la derniere ligne.
  static const double sousLaDerniereLigne =
      _EtatSurfaceDuPassage._cote - _EtatSurfaceDuPassage._remonte;

  @override
  State<SurfaceDuPassage> createState() => _EtatSurfaceDuPassage();
}

class _EtatSurfaceDuPassage extends State<SurfaceDuPassage> {
  final GlobalKey _repere = GlobalKey();
  final OverlayPortalController _portail = OverlayPortalController();
  final ValueNotifier<Offset> _doigt = ValueNotifier<Offset>(Offset.zero);

  List<ZoneDePage>? _lues;

  /// Le bout que le doigt tient, et l'ecart entre le doigt et le texte : le
  /// doigt est sous la ligne, il montre pourtant la ligne.
  Bout? _tenu;
  Offset _ecart = Offset.zero;

  /// Le doigt est au-dela du texte : 1 apres la derniere ligne, -1 avant la
  /// premiere.
  int _dehors = 0;
  Timer? _attente;

  /// Fait avancer une liste sous le doigt.
  EdgeDraggingAutoScroller? _avance;

  /// Rend la liste ou elle etait quand le doigt a pris le rond.
  VoidCallback? _rendre;

  /// La page vient de tourner : le bout ne bouge plus tant que le doigt n'est
  /// pas revenu dans le texte.
  bool _tournee = false;

  /// Un doigt pose hors des ronds : un toucher, s'il se leve au meme endroit.
  ({int pointeur, Offset ou})? _pose;

  /// Ou le doigt a pris le rond, tant qu'il n'a pas bouge.
  Offset? _prise;

  /// Ou le doigt a pris un rond de la marge, peut-etre loin de son verset : rien ne
  /// change avant un vrai mouvement.
  Offset? _loin;

  @override
  void dispose() {
    _attente?.cancel();
    _avance?.stopAutoScroll();
    _doigt.dispose();
    super.dispose();
  }

  /// Les zones de la page qui vient de se peindre.
  List<ZoneDePage> _relire() {
    _lues = null;
    return _zones();
  }

  // Lues une fois la page posee, au premier besoin ; oubliees a chaque
  // construction et a chaque peinture, la page peut avoir change.
  List<ZoneDePage> _zones() {
    final List<ZoneDePage>? lues = _lues;
    if (lues != null) return lues;
    final RenderObject? surface = _repere.currentContext?.findRenderObject();
    return surface is RenderBox && surface.hasSize
        ? _lues = widget.zones(surface)
        : const <ZoneDePage>[];
  }

  Offset _ici(Offset global) =>
      (_repere.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        global,
      );

  /// La bande ou se pose le rond de [bout], quand il est sur cette page.
  Rect? _bande(Bout bout) {
    final Borne? ou = switch (bout) {
      Bout.debut => widget.passage.debut,
      Bout.fin => widget.passage.fin,
    };
    for (final ZoneDePage zone in _zones()) {
      if (zone.borne != ou) continue;
      return switch (bout) {
        Bout.debut => zone.commence ? zone.bandes.first : null,
        Bout.fin => zone.finit ? zone.bandes.last : null,
      };
    }
    return null;
  }

  /// Ou tombe le trait de [bout], sur sa [bande].
  static double _bord(Bout bout, Rect bande) =>
      bout == Bout.debut ? bande.right : bande.left;

  Iterable<TraitDuRond> _traits() sync* {
    for (final Bout bout in Bout.values) {
      final Rect? bande = _bande(bout);
      if (bande == null) continue;
      yield (
        x: _bord(bout, bande),
        ligne: bande,
        rond: _coteDuRond(bout, bande),
      );
    }
  }

  /// Ou est le rond de [bout] : dans la marge, au bout de sa ligne.
  double _coteDuRond(Bout bout, Rect bande) {
    if (widget.margeDesRonds == 0) return _bord(bout, bande);
    final Iterable<Rect> bandes = _zones().expand((ZoneDePage z) => z.bandes);
    return switch (bout) {
      Bout.debut =>
        bandes.map((Rect b) => b.right).reduce(math.max) + widget.margeDesRonds,
      Bout.fin =>
        bandes.map((Rect b) => b.left).reduce(math.min) - widget.margeDesRonds,
    };
  }

  /// La cible de [bout] : 48 points autour de son rond.
  Rect? _cible(Bout bout) {
    final Rect? b = _bande(bout);
    if (b == null) return null;
    return Offset(_coteDuRond(bout, b) - _cote / 2, b.bottom - _remonte) &
        const Size.square(_cote);
  }

  static const double _cote = AppTouchTarget.standard;
  static const double _remonte = 6;

  /// Vrai quand [global] touche le rond qui se voit, et pas ce qui l'entoure
  /// dans sa cible : des mots s'y lisent.
  bool _surLeRond(Bout bout, Offset global) =>
      (_ici(global) - _cible(bout)!.topCenter - const Offset(0, 16)).distance <=
      14;

  /// Le rond sous [global], le plus proche quand les deux se touchent.
  Bout? _rondSous(Offset global) {
    final Offset point = _ici(global);
    Bout? pris;
    double mieux = double.infinity;
    for (final Bout bout in Bout.values) {
      final Rect? cible = _cible(bout);
      if (cible == null || !cible.contains(point)) continue;
      final double loin = (cible.center - point).distance;
      if (loin < mieux) {
        mieux = loin;
        pris = bout;
      }
    }
    return pris;
  }

  void _prendre(Bout bout, Offset global) {
    final Rect b = _bande(bout)!;
    final Offset ici = _ici(global);
    final bool marge = widget.margeDesRonds != 0;
    // Le rond est au bord de son verset : six points dedans. Dans la marge, le
    // doigt montre ce qui est au-dessus de lui.
    _ecart = Offset(
      marge ? 0 : ici.dx - (_bord(bout, b) + (bout == Bout.debut ? -6 : 6)),
      ici.dy - b.center.dy,
    );
    _loin = marge ? global : null;
    _doigt.value = global;
    _prise = _surLeRond(bout, global) ? null : global;
    setState(() => _tenu = bout);
    if (Scrollable.maybeOf(context, axis: Axis.vertical)
        case final ScrollableState page when widget.auBord == null) {
      _avance = EdgeDraggingAutoScroller(
        page,
        velocityScalar: AppMouvement.avanceAuBord,
        onScrollViewScrolled: () {
          if (mounted && _tenu != null) _tirer(_doigt.value);
        },
      );
      final double depart = page.position.pixels;
      _rendre = () => page.position.jumpTo(depart);
    }
    widget.onTenu?.call();
    _portail.show();
  }

  void _tirer(Offset global) {
    _doigt.value = global;
    if (_prise case final Offset prise
        when (global - prise).distance >= kTouchSlop) {
      _prise = null;
    }
    if (_loin case final Offset pris) {
      if ((global - pris).distance < kTouchSlop) return;
      _loin = null;
    }
    final Offset doigt = _ici(global), point = doigt - _ecart;
    _surveillerLeBord(doigt.dy);
    if (_dehors == 0) {
      // Ce qui flotte en bas (la barre, le bouton d'une carte) couvre la page :
      // l'ecran finit au-dessus.
      _avance?.startAutoScrollIfNecessary(
        MediaQuery.viewPaddingOf(context).inflateRect(
          Rect.fromCenter(center: global, width: 1, height: 2 * _cote),
        ),
      );
    } else {
      _avance?.stopAutoScroll();
    }
    if (_tournee) return;
    final ZoneDePage? zone = zoneProche(_zones(), point);
    if (zone == null) return;
    _changer(widget.suite.glisser(widget.passage, _tenu!, zone.borne), _tenu!);
  }

  void _lacher({required bool annule}) {
    _attente?.cancel();
    _attente = null;
    _avance?.stopAutoScroll();
    _avance = null;
    _dehors = 0;
    _tournee = false;
    if (!mounted) return;
    _portail.hide();
    setState(() => _tenu = null);
    if (annule) _rendre?.call();
    _rendre = null;
    (annule ? widget.onAnnule : widget.onPose)?.call();
    // Un toucher a cote du rond choisit ce qui s'y lit.
    final Offset? prise = _prise;
    _prise = null;
    if (prise != null && !annule) _toucher(prise);
  }

  /// Rend vrai quand le passage a change.
  bool _changer(Passage nouveau, Bout bout) {
    if (nouveau == widget.passage) return false;
    unawaited(HapticFeedback.selectionClick());
    widget.onChange!(nouveau, bout);
    return true;
  }

  // Le [doigt] est au-dessus du texte, ou nettement en dessous : le rond de la
  // derniere ligne est deja sous elle. Une grande ligne n'y change rien.
  void _surveillerLeBord(double doigt) {
    final List<ZoneDePage> zones = _zones();
    if (zones.isEmpty) return;
    final int bord = doigt > zones.last.bandes.last.bottom + _cote
        ? 1
        : (doigt < zones.first.bandes.first.top ? -1 : 0);
    if (bord == 0) _tournee = false;
    if (bord == _dehors) return;
    setState(() => _dehors = bord);
    _attente?.cancel();
    _attente = bord == 0 ? null : Timer(AppMouvement.tourAuBord, _tourner);
  }

  void _tourner() {
    final PageAuBord? cote = widget.auBord?.call(_tenu!, _dehors);
    if (cote != null) {
      unawaited(HapticFeedback.selectionClick());
      _tournee = true;
      cote.tourner();
    }
    // Le doigt reste la : la page d'apres, ou celle d'a cote quand elle sera
    // lue.
    _attente = Timer(AppMouvement.tourAuBord, _tourner);
  }

  void _toucher(Offset global) {
    final Offset point = _ici(global);
    for (final ZoneDePage zone in _zones()) {
      if (!zone.bandes.any((Rect b) => b.contains(point))) continue;
      final Passage avant = widget.passage;
      final Passage apres = widget.suite.toucher(avant, zone.borne);
      final Bout bout = apres.debut == avant.debut ? Bout.fin : Bout.debut;
      if (_changer(apres, bout)) widget.onPose?.call();
      return;
    }
  }

  /// L'endroit ou [bout] arrive d'un cran ; `null` : il ne peut pas.
  Borne? _cran(Bout bout, int pas) {
    final Passage p = widget.passage;
    final int? ici = widget.suite.place(
      bout == Bout.debut ? p.debut : p.fin ?? p.debut,
    );
    final Borne? la = ici == null ? null : widget.suite.a(ici + pas);
    if (la == null) return null;
    final Passage apres = widget.suite.glisser(p, bout, la);
    return (bout == Bout.debut ? apres.debut : apres.fin) == la ? la : null;
  }

  void _avancer(Bout bout, int pas) {
    final Borne? la = _cran(bout, pas);
    if (la == null) return;
    if (_changer(widget.suite.glisser(widget.passage, bout, la), bout)) {
      widget.onPose?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    _lues = null;
    final AppPalette palette = AppPalette.of(context);
    final bool marque = widget.onChange != null;
    final Widget page = CustomPaint(
      key: _repere,
      foregroundPainter: _Couleurs(
        zones: _relire,
        passage: widget.passage,
        suite: widget.suite,
        palette: palette,
        lecture: !marque,
        densite: MediaQuery.devicePixelRatioOf(context),
        traits: marque ? _traits : null,
      ),
      // La page ne se repeint pas quand la couleur bouge, et son texte ne se
      // selectionne pas quand la souris tire un rond.
      child: TexteProtege(child: RepaintBoundary(child: widget.child)),
    );
    if (!marque) return page;
    return OverlayPortal(
      controller: _portail,
      overlayChildBuilder: _bulle,
      // Un toucher se lit hors de l'arene des gestes, comme sur la page du
      // Coran : un doigt leve la ou il s'est pose.
      child: Listener(
        onPointerDown: (PointerDownEvent e) => _pose =
            _pose != null || _tenu != null || _rondSous(e.position) != null
            ? null
            : (pointeur: e.pointer, ou: e.position),
        // Un doigt qui part puis revient a hesite : ce n'est pas un toucher.
        onPointerMove: (PointerMoveEvent e) {
          final ({int pointeur, Offset ou})? pose = _pose;
          if (pose != null &&
              pose.pointeur == e.pointer &&
              (e.position - pose.ou).distance >= kTouchSlop) {
            _pose = null;
          }
        },
        onPointerUp: (PointerUpEvent e) {
          final ({int pointeur, Offset ou})? pose = _pose;
          _pose = null;
          if (pose != null &&
              pose.pointeur == e.pointer &&
              (e.position - pose.ou).distance < kTouchSlop) {
            _toucher(e.position);
          }
        },
        onPointerCancel: (PointerCancelEvent _) => _pose = null,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            _PriseDuRond: GestureRecognizerFactoryWithHandlers<_PriseDuRond>(
              () => _PriseDuRond(debugOwner: this),
              (_PriseDuRond prise) => prise
                ..rond = _rondSous
                // Dans une liste, le rond ne se tire que de haut en bas : toute
                // sa cible le prend.
                ..dessus = ((Bout bout, Offset la) =>
                    widget.auBord == null || _surLeRond(bout, la))
                ..onPris = _prendre
                ..onTire = _tirer
                ..onLache = _lacher,
            ),
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              page,
              Positioned.fill(
                child: Flow(
                  clipBehavior: Clip.none,
                  delegate: _PlaceDesRonds(_cible),
                  children: <Widget>[
                    for (final Bout bout in Bout.values) _rond(bout),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rond(Bout bout) {
    final Passage p = widget.passage;
    final Borne? ou = bout == Bout.debut ? p.debut : p.fin;
    // Sans fin, il n'y a qu'un rond : le toucher pose l'autre.
    if (ou == null) return const SizedBox.shrink();
    final Borne? apres = _cran(bout, 1), avant = _cran(bout, -1);
    String? dire(Borne? b) => b == null
        ? null
        : <String>[p.boutEnMots(b), ?widget.details[b]].join(', ');
    return Semantics(
      key: SurfaceDuPassage.cleRond(bout),
      container: true,
      slider: true,
      label: bout == Bout.debut ? t.passage.debut : t.passage.fin,
      value: dire(ou),
      increasedValue: dire(apres),
      decreasedValue: dire(avant),
      onIncrease: apres == null ? null : () => _avancer(bout, 1),
      onDecrease: avant == null ? null : () => _avancer(bout, -1),
      child: _Rond(
        onFocus: () => widget.onMontrer?.call(bout),
        onFleche: (int pas) => _avancer(bout, pas),
      ),
    );
  }

  Widget _bulle(BuildContext context) {
    final Bout? bout = _tenu;
    if (bout == null) return const SizedBox.shrink();
    final Passage p = widget.passage;
    final Borne ou = bout == Bout.debut ? p.debut : p.fin ?? p.debut;
    final Widget bulle = _Bulle(
      apercu: widget.apercu?.call(
        ou,
        taille: 25,
        fond: AppPalette.of(context).surfaceInverse,
      ),
      lieu: t.passage.bout(
        bout: bout == Bout.debut ? t.passage.debut : t.passage.fin,
        ou: p.boutEnMots(ou),
      ),
      page: _dehors == 0 ? null : widget.auBord?.call(bout, _dehors)?.nom,
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: ValueListenableBuilder<Offset>(
          valueListenable: _doigt,
          builder: (BuildContext context, Offset doigt, Widget? bulle) =>
              CustomSingleChildLayout(
                delegate: _AuDessusDuDoigt(
                  (Overlay.of(context).context.findRenderObject()! as RenderBox)
                      .globalToLocal(doigt),
                  haut: MediaQuery.viewPaddingOf(context).top,
                ),
                child: bulle,
              ),
          child: bulle,
        ),
      ),
    );
  }
}

/// Un rond a tirer, dans sa cible de 48 points.
class _Rond extends StatefulWidget {
  const _Rond({required this.onFocus, required this.onFleche});

  final VoidCallback onFocus;
  final ValueChanged<int> onFleche;

  @override
  State<_Rond> createState() => _EtatRond();
}

class _EtatRond extends State<_Rond> {
  bool _focus = false;

  // La page se lit de droite a gauche : vers la gauche, on avance.
  static final Map<LogicalKeyboardKey, int> _pas = <LogicalKeyboardKey, int>{
    LogicalKeyboardKey.arrowLeft: 1,
    LogicalKeyboardKey.arrowDown: 1,
    LogicalKeyboardKey.arrowRight: -1,
    LogicalKeyboardKey.arrowUp: -1,
  };

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Focus(
      onFocusChange: (bool focus) {
        setState(() => _focus = focus);
        if (focus) widget.onFocus();
      },
      onKeyEvent: (FocusNode _, KeyEvent e) {
        final int? pas = _pas[e.logicalKey];
        if (pas == null || e is KeyUpEvent) return KeyEventResult.ignored;
        widget.onFleche(pas);
        return KeyEventResult.handled;
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: CircleBorder(
              side: _focus
                  ? palette.inkAccent.asBorderSide(width: 3)
                  : BorderSide.none,
            ),
          ),
          child: Align(
            // Colle au trait qui descend de la ligne, cinq points sous le haut de
            // la cible.
            alignment: const Alignment(0, -8 / 13),
            child: SizedBox.square(
              dimension: 22,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.inkAccent.asBorderSide().color,
                  border: Border.all(
                    color: palette.surfaceRaised.background,
                    width: 3,
                  ),
                  boxShadow: AppElevation.niveau1(palette.ombre),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ce que le doigt montre : les premiers mots, et le numero. Au bord de la page,
/// le nom de celle qui vient.
class _Bulle extends StatelessWidget {
  const _Bulle({required this.lieu, this.apercu, this.page});

  final Widget? apercu;
  final String lieu;
  final String? page;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle style = palette.surfaceInverse.applyTo(
      Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
    );
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        key: SurfaceDuPassage.cleBulle,
        decoration: palette.surfaceInverse.decoration(
          borderRadius: AppRadius.arrondiSm,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ?apercu,
              Text(lieu, textAlign: TextAlign.center, style: style),
              if (page case final String page)
                Text(page, textAlign: TextAlign.center, style: style),
            ],
          ),
        ),
      ),
    );
  }
}

/// La bulle, au-dessus du doigt, toujours entiere a l'ecran.
class _AuDessusDuDoigt extends SingleChildLayoutDelegate {
  const _AuDessusDuDoigt(this.doigt, {required this.haut});

  final Offset doigt;

  /// L'encoche de l'appareil.
  final double haut;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints ecran) =>
      ecran.loosen().deflate(const EdgeInsets.all(AppSpacing.sm));

  @override
  Offset getPositionForChild(Size ecran, Size bulle) => Offset(
    (doigt.dx - bulle.width / 2).clamp(
      AppSpacing.sm,
      math.max(AppSpacing.sm, ecran.width - bulle.width - AppSpacing.sm),
    ),
    math.max(haut + AppSpacing.sm, doigt.dy - 62 - bulle.height),
  );

  @override
  bool shouldRelayout(_AuDessusDuDoigt ancien) =>
      ancien.doigt != doigt || ancien.haut != haut;
}

/// Pose chaque rond sous son verset, au moment de peindre : la page est posee.
class _PlaceDesRonds extends FlowDelegate {
  const _PlaceDesRonds(this.cible);

  final Rect? Function(Bout bout) cible;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints page) =>
      const BoxConstraints.tightFor(
        width: AppTouchTarget.standard,
        height: AppTouchTarget.standard,
      );

  @override
  void paintChildren(FlowPaintingContext contexte) {
    for (final Bout bout in Bout.values) {
      final Rect? la = cible(bout);
      if (la == null) continue;
      contexte.paintChild(
        bout.index,
        transform: Matrix4.translationValues(la.left, la.top, 0),
      );
    }
  }

  @override
  bool shouldRepaint(_PlaceDesRonds ancien) => true;
}

/// La couleur du passage, posee sur la page comme un surligneur : le papier se
/// teinte, l'encre reste.
class _Couleurs extends CustomPainter {
  const _Couleurs({
    required this.zones,
    required this.passage,
    required this.suite,
    required this.palette,
    required this.lecture,
    required this.densite,
    this.traits,
  });

  final List<ZoneDePage> Function() zones;
  final Passage passage;
  final SuiteDeReperes suite;
  final AppPalette palette;
  final bool lecture;
  final double densite;

  /// Le trait de chaque rond : sa place, et sa ligne.
  final Iterable<TraitDuRond> Function()? traits;

  /// Ce qu'une ligne de texte laisse a sa voisine, et ce que la couleur depasse
  /// des mots.
  static const double _entreLignes = 1, _debord = 3;

  @override
  void paint(Canvas canvas, Size taille) {
    final int? debut = suite.place(passage.debut);
    final int? fin = suite.place(passage.fin ?? passage.debut);
    if (debut == null || fin == null) return;
    final Color papier = palette.surfaceRaised.background;
    final Paint voile = Paint()..color = papier.withValues(alpha: 0.7);
    // Une ligne a la fois : ses coins sont ronds a ses deux bouts seulement.
    final Map<double, List<({ZoneDePage zone, Rect bande})>> lignes =
        <double, List<({ZoneDePage zone, Rect bande})>>{};
    for (final ZoneDePage zone in zones()) {
      final int? ici = suite.place(zone.borne);
      if (ici == null) continue;
      final bool dedans = ici >= debut && ici <= fin;
      for (final Rect bande in zone.bandes) {
        if (dedans) {
          lignes
              .putIfAbsent(bande.top, () => <({ZoneDePage zone, Rect bande})>[])
              .add((zone: zone, bande: bande));
        } else if (lecture) {
          canvas.drawRect(bande, voile);
        }
      }
    }
    for (final List<({ZoneDePage zone, Rect bande})> ligne in lignes.values) {
      for (final (int i, (zone: ZoneDePage zone, bande: Rect b))
          in ligne.indexed) {
        final bool texte = zone.coin == null;
        final double debord = texte ? _debord : 0, entre = _entre(zone);
        final Radius rond = Radius.circular(zone.coin ?? AppRadius.xs);
        final Radius droite = i == 0 ? rond : Radius.zero;
        final Radius gauche = i == ligne.length - 1 ? rond : Radius.zero;
        final int ici = suite.place(zone.borne)!;
        _surligner(
          canvas,
          RRect.fromLTRBAndCorners(
            _pixel(i == ligne.length - 1 ? b.left - debord : b.left),
            b.top + entre,
            _pixel(i == 0 ? b.right + debord : b.right),
            b.bottom - entre,
            topRight: droite,
            bottomRight: droite,
            topLeft: gauche,
            bottomLeft: gauche,
          ),
          (ici == debut || ici == fin ? palette.passageBout : palette.passage)
              .background,
          zone.fond ?? papier,
        );
      }
    }
    // Le trait de chaque rond, haut comme sa ligne.
    final Paint encre = Paint()..color = palette.inkAccent.asBorderSide().color;
    for (final (:double x, :Rect ligne, :double rond)
        in traits?.call() ?? const <TraitDuRond>[]) {
      // Du trait au rond, entre deux lignes.
      canvas.drawRect(
        Rect.fromLTRB(
          math.min(x, rond),
          ligne.bottom,
          math.max(x, rond),
          ligne.bottom + 2,
        ),
        encre,
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          x - 1.5,
          ligne.top + _entreLignes,
          x + 1.5,
          ligne.bottom + 2,
          const Radius.circular(2),
        ),
        encre,
      );
    }
  }

  static double _entre(ZoneDePage zone) => zone.coin == null ? _entreLignes : 0;

  // Deux versets voisins se touchent au pixel pres : ni trait clair ni trait
  // fonce entre eux.
  double _pixel(double x) => (x * densite).roundToDouble() / densite;

  /// Change le [papier] en [voulu], sans toucher aux lettres : un papier clair
  /// se blanchit, puis s'assombrit ; un papier sombre s'eclaircit.
  void _surligner(Canvas canvas, RRect forme, Color voulu, Color papier) {
    void poser(BlendMode mode, double Function(double v, double p) canal) =>
        canvas.drawRRect(
          forme,
          Paint()
            ..blendMode = mode
            ..color = Color.from(
              alpha: 1,
              red: canal(voulu.r, papier.r),
              green: canal(voulu.g, papier.g),
              blue: canal(voulu.b, papier.b),
            ),
        );
    if (palette.estSombre) {
      poser(
        BlendMode.screen,
        (double v, double p) => ((v - p) / (1 - p)).clamp(0, 1),
      );
    } else {
      // Une bande deja en couleur redevient blanche ; l'encre, elle, ne bouge
      // pas.
      if (papier != palette.surfaceRaised.background) {
        poser(BlendMode.colorDodge, (double _, double p) => 1 - p);
      }
      poser(BlendMode.modulate, (double v, double _) => v);
    }
  }

  @override
  bool shouldRepaint(_Couleurs ancien) => true;
}

/// Prend le doigt des qu'il se pose sur un rond : rien d'autre ne l'aura, ni le
/// defilement, ni la carte d'a cote. Autour du rond, dans sa cible, un geste
/// vertical fait defiler la page ; tout autre geste prend le rond.
class _PriseDuRond extends OneSequenceGestureRecognizer {
  _PriseDuRond({super.debugOwner})
    : super(allowedButtonsFilter: (int boutons) => boutons == kPrimaryButton);

  late Bout? Function(Offset global) rond;

  /// Vrai quand le doigt est sur le rond lui-meme.
  late bool Function(Bout bout, Offset global) dessus;
  late void Function(Bout bout, Offset global) onPris;
  late ValueChanged<Offset> onTire;
  late void Function({required bool annule}) onLache;

  bool _tient = false;
  bool _annule = false;

  @override
  bool isPointerAllowed(PointerDownEvent e) =>
      !_tient && super.isPointerAllowed(e) && rond(e.position) != null;

  @override
  void addAllowedPointer(PointerDownEvent e) {
    super.addAllowedPointer(e);
    _tient = true;
    _annule = false;
    final Bout bout = rond(e.position)!;
    if (dessus(bout, e.position)) {
      _attend = null;
      resolve(GestureDisposition.accepted);
      onPris(bout, e.position);
    } else {
      _attend = (bout: bout, ou: e.position);
    }
  }

  /// Pose a cote du rond : on attend de savoir ou va le doigt.
  ({Bout bout, Offset ou})? _attend;

  void _saisir() {
    final ({Bout bout, Offset ou}) pose = _attend!;
    _attend = null;
    resolve(GestureDisposition.accepted);
    onPris(pose.bout, pose.ou);
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    // Le defilement l'a pris : le rond n'a jamais ete tenu.
    if (_attend == null) return;
    stopTrackingPointer(pointer);
  }

  @override
  void handleEvent(PointerEvent e) {
    if (e is PointerMoveEvent) {
      if (_attend case (bout: _, :final Offset ou)) {
        final Offset loin = e.position - ou;
        if (loin.distance < kTouchSlop) return;
        if (loin.dy.abs() > loin.dx.abs()) {
          resolve(GestureDisposition.rejected);
          if (_attend != null) stopTrackingPointer(e.pointer);
          return;
        }
        _saisir();
      }
      onTire(e.position);
    }
    if (e is PointerUpEvent || e is PointerCancelEvent) {
      if (_attend != null && e is PointerUpEvent) _saisir();
      _annule = e is PointerCancelEvent;
      stopTrackingPointer(e.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointeur) {
    _tient = false;
    if (_attend != null) {
      _attend = null;
      return;
    }
    onLache(annule: _annule);
  }

  @override
  String get debugDescription => 'un rond du passage';
}
