import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/pressable.dart';
import 'histoire_points.dart';
import 'peintre_page_livre.dart';
import 'plan_points.dart';

/// Khadija ou Bilal, dans son arche : le dessin de la maquette, tel quel.
///
/// Celui qui parle est un peu plus grand ; il remue les levres le temps d'une
/// phrase, l'autre cligne des yeux. Rien ne bouge quand l'appareil demande
/// moins d'animations.
class PortraitPoints extends StatefulWidget {
  /// Cree le portrait ; il remplit [PlanPoints.cadreDe].
  const PortraitPoints({
    required this.qui,
    required this.pose,
    required this.parle,
    required this.phrase,
    required this.dessins,
    required this.palette,
    super.key,
  });

  /// Qui.
  final QuiPoints qui;

  /// Comment il se tient.
  final DessinJeu pose;

  /// Vrai quand c'est lui qui parle.
  final bool parle;

  /// La phrase, pour savoir quand il en commence une autre.
  final RepliquePoints? phrase;

  /// Les dessins.
  final LivreLu dessins;

  /// Les couleurs.
  final AppPaletteJeu palette;

  @override
  State<PortraitPoints> createState() => _PortraitPointsEtat();
}

class _PortraitPointsEtat extends State<PortraitPoints> {
  Timer? _minuteur;
  final TextesPageLivre _textes = TextesPageLivre();

  /// Le dessin d'un instant : une paupiere, une bouche ouverte.
  DessinJeu? _instant;
  bool _calme = false;

  bool get _bilal => widget.qui == QuiPoints.bilal;
  DessinJeu get _repos =>
      _bilal ? DessinJeu.bilalCalme : DessinJeu.khadijaCalme;
  DessinJeu get _bouche =>
      _bilal ? DessinJeu.bilalParle : DessinJeu.khadijaParle;
  DessinJeu get _paupieres =>
      _bilal ? DessinJeu.bilalCligne : DessinJeu.khadijaCligne;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calme = AppMouvement.mouvementReduit(context);
    _animer();
  }

  @override
  void didUpdateWidget(PortraitPoints ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.pose != widget.pose ||
        ancien.parle != widget.parle ||
        !identical(ancien.phrase, widget.phrase)) {
      _animer();
    }
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _textes.liberer();
    super.dispose();
  }

  void _animer() {
    _minuteur?.cancel();
    _instant = null;
    if (_calme) return;
    if (widget.parle && (widget.pose == _bouche || widget.pose == _repos)) {
      _parler();
    } else {
      _cligner();
    }
  }

  void _parler() {
    int reste =
        AppMouvement.jeuPhrase.inMilliseconds ~/
        AppMouvement.jeuBouche.inMilliseconds;
    _minuteur = Timer.periodic(AppMouvement.jeuBouche, (Timer m) {
      setState(() => _instant = reste.isOdd ? _bouche : _repos);
      if (--reste > 0) return;
      m.cancel();
      setState(() => _instant = null);
      _cligner();
    });
  }

  /// Un clin d'oeil de temps en temps ; Khadija et Bilal ne clignent pas
  /// ensemble.
  void _cligner({bool premier = true}) {
    if (widget.pose != _repos) return;
    final Duration attente = premier && !_bilal
        ? AppMouvement.jeuEntreClins ~/ 2
        : AppMouvement.jeuEntreClins;
    _minuteur = Timer(attente, () {
      setState(() => _instant = _paupieres);
      _minuteur = Timer(AppMouvement.jeuClin, () {
        setState(() => _instant = null);
        _cligner(premier: false);
      });
    });
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedScale(
      scale: widget.parle ? 1 : 0.86,
      alignment: Alignment.bottomCenter,
      duration: AppMouvement.duree(context, AppMouvement.descente),
      curve: AppMouvement.entree,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _PeintrePortrait(
            bilal: _bilal,
            dessin: _instant ?? widget.pose,
            dessins: widget.dessins,
            palette: widget.palette,
            textes: _textes,
          ),
        ),
      ),
    ),
  );
}

class _PeintrePortrait extends CustomPainter {
  _PeintrePortrait({
    required this.bilal,
    required this.dessin,
    required this.dessins,
    required this.palette,
    required this.textes,
  });

  final bool bilal;
  final DessinJeu dessin;
  final LivreLu dessins;
  final AppPaletteJeu palette;
  final TextesPageLivre textes;

  @override
  bool shouldRepaint(_PeintrePortrait ancien) =>
      ancien.dessin != dessin || ancien.palette != palette;

  @override
  void paint(Canvas canvas, Size size) {
    // Le cadre fait 600 de large dans le dessin ; l'arche commence a 35.
    final double k = size.width / 600;
    final double bas = size.height / k + 60;
    canvas
      ..save()
      ..scale(k)
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(65, 35, 535, bas),
          topLeft: const Radius.circular(235),
          topRight: const Radius.circular(235),
        ),
        Paint()
          ..color = bilal
              ? AppPaletteJeu.archeBilal
              : AppPaletteJeu.archeKhadija,
      )
      ..drawArc(
        Rect.fromCircle(center: const Offset(300, 270), radius: 265),
        (bilal ? 277 : 173) * math.pi / 180,
        math.pi / 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..color = palette.accent.background,
      )
      ..translate(0, 25);
    PeintrePageLivre(
      livre: dessins,
      page: dessins.page('', dessin.index + 1),
      textes: textes,
    ).paint(canvas, Size(dessins.largeur, dessins.hauteur));
    canvas.restore();
  }
}

/// De quel cote sort la pointe d'une bulle.
enum PointeBulle {
  /// Pas de pointe.
  aucune,

  /// En bas, au-dessus de celui qui parle.
  bas,

  /// A gauche.
  gauche,

  /// A droite.
  droite,
}

/// Ce que dit Khadija (en lavande) ou Bilal (en violet).
///
/// La phrase tient toujours : elle se resserre avant de deborder. Quand elle
/// attend, une fleche le dit ; un toucher, n'importe ou, passe a la suite.
class BullePoints extends StatelessWidget {
  /// Cree la bulle ; elle se place dans la boite qu'on lui donne, collee a
  /// [alignement].
  const BullePoints({
    required this.replique,
    required this.paire,
    required this.corps,
    required this.pointe,
    required this.libelleSuite,
    super.key,
    this.vers = 0,
    this.alignement = Alignment.bottomCenter,
    this.onSuite,
  });

  /// La phrase.
  final RepliquePoints replique;

  /// Ses couleurs.
  final AppColorPair paire;

  /// La taille voulue du texte.
  final double corps;

  /// Le cote de la pointe.
  final PointeBulle pointe;

  /// Ou elle vise, depuis le bord gauche (ou le haut) de la boite.
  final double vers;

  /// Ou se colle la bulle.
  final Alignment alignement;

  /// Passe a la suite ; `null` : elle n'attend rien.
  final VoidCallback? onSuite;

  /// Ce que lit le lecteur d'ecran pour la fleche.
  final String libelleSuite;

  /// La cle de la bulle.
  static const Key cle = ValueKey<String>('jeu-points-bulle');

  static const double _bord = 18, _haut = 10, _fleche = 34, _corne = 10;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final bool arabeInterface =
          Directionality.of(context) == TextDirection.rtl;
      final String? arabe = replique.arabe;
      // Dans une interface en arabe, la parole ne s'ecrit pas deux fois.
      final String texte = arabe != null && arabeInterface
          ? ''
          : replique.texte;
      final bool suite = onSuite != null;
      final double corne = pointe == PointeBulle.aucune ? 0 : _corne;
      final bool cote =
          pointe == PointeBulle.gauche || pointe == PointeBulle.droite;
      final double place =
          c.maxWidth -
          2 * _bord -
          (suite ? _fleche + AppSpacing.sm : 0) -
          (cote ? corne : 0);
      final double hauteur = c.maxHeight - 2 * _haut - (cote ? 0 : corne);
      final TexteQuiTient t = TexteQuiTient(
        context,
        texte: texte,
        arabe: arabe,
        corps: corps,
        largeur: place,
        hauteur: hauteur,
        paire: paire,
        enLigne: pointe == PointeBulle.aucune,
      );
      final Widget contenu = Padding(
        padding: const EdgeInsets.symmetric(horizontal: _bord, vertical: _haut),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            t.widget(),
            if (suite) ...<Widget>[
              Ecart.hSm,
              _FlecheSuite(paire: paire, cote: _fleche),
            ],
          ],
        ),
      );
      final Widget bulle = TweenAnimationBuilder<double>(
        key: ValueKey<String>('${replique.qui.name}-${replique.texte}'),
        tween: Tween<double>(begin: 0.9, end: 1),
        duration: AppMouvement.duree(context, AppMouvement.descente),
        curve: AppMouvement.ressortAvis,
        builder: (BuildContext context, double k, Widget? enfant) =>
            Transform.scale(scale: k, child: enfant),
        child: Semantics(
          liveRegion: true,
          container: true,
          child: suite
              ? Pressable(
                  key: cle,
                  onPress: onSuite,
                  libelleSemantique: <String>[
                    if (texte.isNotEmpty) texte,
                    ?arabe,
                    libelleSuite,
                  ].join(' '),
                  arrondiFocus: AppRadius.arrondiLg,
                  // Le bouton dit deja la phrase : elle ne se lit pas deux
                  // fois.
                  child: ExcludeSemantics(child: contenu),
                )
              : KeyedSubtree(key: cle, child: contenu),
        ),
      );
      final Size taille = Size(
        math.min(
          t.largeur + c.maxWidth - place - (cote ? corne : 0),
          c.maxWidth,
        ),
        math.min(
          math.max(suite ? _fleche + 2 * _haut : 0, t.hauteur + 2 * _haut),
          c.maxHeight,
        ),
      );
      // La boite, moins la place de la pointe : du cote de celui qui parle.
      final Rect ou = alignement.inscribe(
        taille,
        Offset(pointe == PointeBulle.gauche ? corne : 0, 0) &
            Size(
              c.maxWidth - (cote ? corne : 0),
              c.maxHeight - (cote ? 0 : corne),
            ),
      );
      return Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fromRect(
            rect: ou,
            child: CustomPaint(
              painter: _FondBulle(
                couleur: paire.background,
                pointe: pointe,
                vers: vers - (pointe == PointeBulle.bas ? ou.left : ou.top),
              ),
              child: Center(child: bulle),
            ),
          ),
        ],
      );
    },
  );
}

/// Un texte, et sa parole en arabe, a la plus grande taille qui tient dans une
/// boite ; ses lignes ont a peu pres la meme longueur.
class TexteQuiTient {
  /// Mesure le texte. [serre] : jusqu'a quelle part de sa taille il se reduit
  /// pour tenir sur une seule ligne.
  factory TexteQuiTient(
    BuildContext context, {
    required String texte,
    required double corps,
    required double largeur,
    required double hauteur,
    required AppColorPair paire,
    String? arabe,
    bool enLigne = false,
    double serre = 1,
  }) {
    // `Text` herite du style autour de lui : la mesure aussi.
    final TextStyle autour = DefaultTextStyle.of(context).style;
    final TextStyle base = AppTypography.avecNomsDeLettres(
      autour.merge(Theme.of(context).textTheme.titleMedium),
    );
    TextStyle arabeDe(double t) => autour.merge(
      paire.applyTo(AppTypography.document(taille: t * 1.45, interligne: 1.5)),
    );
    final double agrandi = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1, 1.4)
        .toDouble();
    TexteQuiTient? dernier;
    bool? uneLigne;
    for (double t = corps * agrandi; t >= 12; t -= 1) {
      final TextPainter p = TextPainter(
        text: TextSpan(
          text: texte,
          style: paire.applyTo(base.copyWith(fontSize: t, height: 1.24)),
        ),
        textAlign: TextAlign.center,
        textDirection: Directionality.of(context),
        textScaler: TextScaler.noScaling,
        textWidthBasis: TextWidthBasis.longestLine,
      );
      final TextPainter? a = arabe == null
          ? null
          : (TextPainter(
              text: TextSpan(text: arabe, style: arabeDe(t)),
              textDirection: TextDirection.rtl,
              textScaler: TextScaler.noScaling,
              maxLines: 1,
            )..layout());
      final double cote = enLigne && a != null && texte.isNotEmpty
          ? a.width + AppSpacing.md
          : 0;
      final double permis = math.max(0, largeur - cote);
      double l = 0, h = 0;
      int lignes = 1;
      if (texte.isNotEmpty) {
        if (uneLigne == null) {
          p.layout();
          uneLigne = p.width > permis && p.width * serre <= permis;
        }
        p.layout(maxWidth: permis);
        lignes = p.computeLineMetrics().length;
        // La plus petite largeur qui garde le meme nombre de lignes : pas de
        // mot tout seul a la fin.
        double bas = p.minIntrinsicWidth, haut = permis;
        for (int i = 0; i < 9 && haut - bas > 1 && lignes > 1; i++) {
          final double m = (bas + haut) / 2;
          p.layout(maxWidth: m);
          if (p.computeLineMetrics().length > lignes) {
            bas = m;
          } else {
            haut = m;
          }
        }
        p.layout(maxWidth: haut);
        l = p.width.ceilToDouble();
        h = p.height;
      }
      if (a != null) {
        l = cote > 0 ? l + cote : math.max(l, a.width.ceilToDouble());
        h = cote > 0 ? math.max(h, a.height) : h + a.height;
      }
      final bool mot = texte.isEmpty || p.minIntrinsicWidth <= permis + 0.5;
      final double texteLarge = texte.isEmpty ? 0 : p.width.ceilToDouble();
      p.dispose();
      a?.dispose();
      dernier = TexteQuiTient._(
        texte: texte,
        arabe: arabe,
        style: paire.applyTo(base.copyWith(fontSize: t, height: 1.24)),
        styleArabe: arabeDe(t),
        largeur: math.min(l, largeur),
        hauteur: h,
        texteLarge: texteLarge,
        enLigne: cote > 0,
        plusieurs: lignes > 1,
      );
      if (h <= hauteur &&
          l <= largeur + 0.5 &&
          mot &&
          !(uneLigne == true && lignes > 1)) {
        break;
      }
    }
    return dernier!;
  }

  const TexteQuiTient._({
    required this.texte,
    required this.arabe,
    required this.style,
    required this.styleArabe,
    required this.largeur,
    required this.hauteur,
    required this.texteLarge,
    required this.enLigne,
    required this.plusieurs,
  });

  /// Le texte.
  final String texte;

  /// La parole en arabe.
  final String? arabe;

  /// Le style du texte, a la taille retenue.
  final TextStyle style;

  /// Celui de l'arabe.
  final TextStyle styleArabe;

  /// La largeur prise.
  final double largeur;

  /// La hauteur prise.
  final double hauteur;

  /// La largeur du texte seul.
  final double texteLarge;

  /// Vrai : l'arabe est a cote du texte, pas dessous.
  final bool enLigne;

  /// Vrai : le texte prend plus d'une ligne.
  final bool plusieurs;

  /// Le texte et l'arabe, a cette taille.
  Widget widget() {
    final List<Widget> enfants = <Widget>[
      if (texte.isNotEmpty)
        SizedBox(
          width: texteLarge,
          child: Text(
            texte,
            style: style,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
          ),
        ),
      if (enLigne) Ecart.hMd,
      if (arabe != null)
        Text(
          arabe!,
          style: styleArabe,
          textDirection: TextDirection.rtl,
          textScaler: TextScaler.noScaling,
          maxLines: 1,
        ),
    ];
    return enLigne
        ? Row(mainAxisSize: MainAxisSize.min, children: enfants)
        : Column(mainAxisSize: MainAxisSize.min, children: enfants);
  }
}

/// La fleche ronde d'une phrase qui attend.
class _FlecheSuite extends StatelessWidget {
  const _FlecheSuite({required this.paire, required this.cote});

  final AppColorPair paire;
  final double cote;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: cote,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: paire.onBackground,
      ),
      child: Center(
        child: Transform.flip(
          flipX: Directionality.of(context) == TextDirection.rtl,
          child: Icon(
            AppIcons.suivant.repos,
            size: AppSpacing.xl,
            color: paire.background,
          ),
        ),
      ),
    ),
  );
}

/// Le fond d'une bulle, et sa pointe.
class _FondBulle extends CustomPainter {
  const _FondBulle({
    required this.couleur,
    required this.pointe,
    required this.vers,
  });

  final Color couleur;
  final PointeBulle pointe;
  final double vers;

  @override
  bool shouldRepaint(_FondBulle ancien) =>
      ancien.couleur != couleur ||
      ancien.pointe != pointe ||
      ancien.vers != vers;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fond = Paint()..color = couleur;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(math.min(22, size.height / 2)),
      ),
      fond,
    );
    if (pointe == PointeBulle.aucune) return;
    final double long = pointe == PointeBulle.bas ? size.width : size.height;
    final double ou = vers.clamp(32, math.max(32, long - 32)).toDouble();
    canvas
      ..save()
      ..translate(switch (pointe) {
        PointeBulle.gauche => 2,
        PointeBulle.droite => size.width - 2,
        _ => ou,
      }, pointe == PointeBulle.bas ? size.height - 2 : ou)
      ..rotate(math.pi / 4)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 20, height: 20),
          const Radius.circular(4),
        ),
        fond,
      )
      ..restore();
  }
}

/// Ce que l'eleve doit faire : « A toi », puis la consigne. Elle reste tant
/// que personne ne parle.
class ConsignePoints extends StatelessWidget {
  /// Cree la consigne.
  const ConsignePoints({
    required this.etiquette,
    required this.texte,
    required this.palette,
    required this.encre,
    required this.corps,
    super.key,
  });

  /// « A toi », « A vous ».
  final String etiquette;

  /// Quoi faire.
  final String texte;

  /// Les couleurs.
  final AppPaletteJeu palette;

  /// La surface dessous, pour son encre.
  final AppColorPair encre;

  /// La taille voulue.
  final double corps;

  /// La cle de la consigne.
  static const Key cle = ValueKey<String>('jeu-points-consigne');

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final TextStyle base =
          Theme.of(context).textTheme.titleMedium ?? const TextStyle();
      final TextStyle petit = palette.accent.applyTo(
        base.copyWith(fontSize: corps * 0.76, height: 1.24),
      );
      final TextPainter e = TextPainter(
        text: TextSpan(text: etiquette, style: petit),
        textDirection: Directionality.of(context),
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();
      final double pastille = e.width + 2 * AppSpacing.md;
      e.dispose();
      TexteQuiTient tenir(double largeur, double hauteur, {double serre = 1}) =>
          TexteQuiTient(
            context,
            texte: texte,
            corps: corps,
            largeur: largeur,
            hauteur: hauteur,
            paire: encre,
            serre: serre,
          );
      // A cote de la pastille tant que la consigne tient sur une ligne ; sinon
      // dessous, des qu'elle n'y perd presque rien : une ligne un peu moins
      // grosse se lit mieux que deux.
      final TexteQuiTient enLigne = tenir(
        c.maxWidth - pastille - AppSpacing.sm,
        c.maxHeight,
      );
      final TexteQuiTient dessous = tenir(
        c.maxWidth,
        c.maxHeight - corps * 0.95 - 2 * AppSpacing.xs - AppSpacing.sm,
        serre: 0.9,
      );
      final bool cote =
          !enLigne.plusieurs ||
          dessous.style.fontSize! <
              enLigne.style.fontSize! * (dessous.plusieurs ? 1 : 0.88);
      final TexteQuiTient t = cote ? enLigne : dessous;
      final Widget marque = DecoratedBox(
        decoration: BoxDecoration(
          color: palette.accent.background,
          borderRadius: AppRadius.arrondiFull,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Text(
            etiquette,
            style: petit,
            textScaler: TextScaler.noScaling,
          ),
        ),
      );
      return Center(
        child: Semantics(
          key: cle,
          liveRegion: true,
          container: true,
          child: cote
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[marque, Ecart.hSm, t.widget()],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[marque, Ecart.vSm, t.widget()],
                ),
        ),
      );
    },
  );
}
