// Le papier de l'academie.
//
// Tout part d'une seule forme, la porte du logo :
// - la frise : une rangee de portes en tete de chaque papier, dont la premiere
// est allumee ; on reconnait le papier avant de lire le logo ;
// - le micro-texte : le nom de l'academie et le code du papier, en lettres d'un
// millimetre, la ou un filet suffirait ; un repere, jamais une preuve (la
// preuve est la page de verification) ;
// - le sceau : la porte entrouverte du logo, le micro-texte autour de son
// arche.
//
// Les formes deja validees (pied a medaillon, billet, bande inclinee, repere en
// arc, silhouette) restent dans `decor_fiche.dart`. Aucun degrade, aucune
// ombre, aucun trait d'un seul cote.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/marque/ornement_traces.g.dart';
import '../../core/marque/peinture_ornement.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import 'decor_fiche.dart';

/// L'arche du logo a la largeur de [taille], ses montants prolonges jusqu'au
/// bas : la porte se tient debout, sa courbe n'est jamais etiree.
Path cheminPorte(Size taille) {
  final double echelle = taille.width / largeurArc;
  final double pied = hauteurArc * echelle;
  final Path arche = cheminArcLogo.transform(
    (Matrix4.identity()..scaleByDouble(echelle, echelle, 1, 1)).storage,
  );
  if (pied >= taille.height) return arche;
  return Path.combine(
    PathOperation.union,
    arche,
    Path()..addRect(Rect.fromLTRB(0, pied - 1, taille.width, taille.height)),
  );
}

/// Un texte de papier : dans une phrase en arabe, les chiffres et les lettres
/// latines gardent la police latine des papiers (Plus Jakarta Sans), a l'oeil
/// de meme hauteur que le Naskh ; ailleurs, un texte ordinaire.
class TexteMele extends StatelessWidget {
  /// Cree le texte.
  const TexteMele(
    this.texte, {
    required this.style,
    this.maxLines,
    this.overflow,
    this.textDirection,
    this.reduit = false,
    super.key,
  });

  /// Le texte.
  final String texte;

  /// Vrai : un texte trop long pour [maxLines] rapetisse, jusqu'aux sept
  /// dixiemes, avant d'etre coupe.
  final bool reduit;

  /// Son style, couleur comprise.
  final TextStyle style;

  /// Le plus de lignes.
  final int? maxLines;

  /// Ce qui depasse.
  final TextOverflow? overflow;

  /// Son sens, s'il n'est pas celui du papier.
  final TextDirection? textDirection;

  static final RegExp _latin = RegExp(
    r"[0-9A-Za-z\u00c0-\u024f][0-9A-Za-z\u00c0-\u024f\u2010-\u2013\-.:/@']*",
  );

  /// Le Naskh des papiers est agrandi d'autant.
  static const double _reduction = 1 / 1.2;

  @override
  Widget build(BuildContext context) => reduit
      ? LayoutBuilder(
          builder: (BuildContext context, BoxConstraints b) => _texte(
            style.copyWith(
              fontSize:
                  (style.fontSize ?? AppSpacing.lg) *
                  _echelle(textDirection ?? Directionality.of(context), b),
            ),
          ),
        )
      : _texte(style);

  Widget _texte(TextStyle s) => Text.rich(
    morceaux(texte, s),
    maxLines: maxLines,
    overflow: overflow,
    textDirection: textDirection,
  );

  double _echelle(TextDirection sens, BoxConstraints b) {
    for (final double e in const <double>[1, 0.9, 0.8]) {
      final TextPainter p = TextPainter(
        text: morceaux(
          texte,
          style.copyWith(fontSize: (style.fontSize ?? AppSpacing.lg) * e),
        ),
        maxLines: maxLines,
        textDirection: sens,
      )..layout(maxWidth: b.maxWidth);
      final bool tient = !p.didExceedMaxLines;
      p.dispose();
      if (tient) return e;
    }
    return 0.7;
  }

  /// Le texte tel qu'il se peint, pour qui le mesure avant de le poser.
  static TextSpan morceaux(String texte, TextStyle style) {
    if (style.fontFamily != AppFontFamily.arabeDocument) {
      return TextSpan(text: texte, style: style);
    }
    final TextStyle latin = AppTypography.latinDansCommunication(
      style,
      taille: (style.fontSize ?? AppSpacing.lg) * _reduction,
    );
    final List<InlineSpan> l = <InlineSpan>[];
    int fin = 0;
    for (final RegExpMatch m in _latin.allMatches(texte)) {
      l
        ..add(TextSpan(text: texte.substring(fin, m.start)))
        ..add(TextSpan(text: m.group(0), style: latin));
      fin = m.end;
    }
    l.add(TextSpan(text: texte.substring(fin)));
    return TextSpan(style: style, children: l);
  }
}

/// La frise des portes : une bande violet profond pleine largeur, percee de
/// portes. La premiere, au debut de la ligne (a droite en arabe), est allumee.
class FrisePortes extends StatelessWidget {
  /// Cree la frise, haute de [hauteur] ; la porte allumee se cale sur [marge].
  const FrisePortes({required this.hauteur, required this.marge, super.key});

  /// La hauteur de la bande.
  final double hauteur;

  /// La marge du papier : la porte allumee est a l'aplomb du logo.
  final double marge;

  /// La cle de la frise.
  static const Key cle = ValueKey<String>('papier-frise');

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      key: cle,
      width: double.infinity,
      height: hauteur,
      child: CustomPaint(
        painter: _PeintreFrise(
          marge: marge,
          droite: Directionality.of(context) == TextDirection.rtl,
        ),
      ),
    ),
  );
}

class _PeintreFrise extends CustomPainter {
  _PeintreFrise({required this.marge, required this.droite});

  final double marge;
  final bool droite;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = AppPaletteFiche.violetProfond.background,
    );
    // Une porte se tient sur le bord de la bande, un peu plus d'un vide entre
    // deux : un mur perce de portes, jamais un feston.
    final double haut = size.height * 0.64;
    final double large = haut * 0.64;
    // Le pas est ajuste pour que la derniere porte finisse sur l'autre marge.
    final double utile = size.width - 2 * marge - large;
    final double pas = utile / (utile / (large * 2.4)).round();
    final Path porte = cheminPorte(Size(large, haut));
    final Paint blanc = Paint()..color = AppPaletteFiche.papier.background;
    final Paint lumiere = Paint()..color = AppPaletteFiche.lavande.background;
    final int dehors = (marge / pas).ceil();
    final int dedans = (utile / pas).round();
    for (int i = -dehors; i <= dedans + dehors; i++) {
      final double x = droite
          ? size.width - marge - large - i * pas
          : marge + i * pas;
      canvas
        ..save()
        ..translate(x, size.height - haut)
        ..drawPath(porte, i == 0 ? lumiere : blanc)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PeintreFrise ancien) =>
      ancien.marge != marge || ancien.droite != droite;
}

/// Une ligne de micro-texte, d'un bord a l'autre : [texte] repete un nombre
/// entier de fois, jamais coupe.
class LigneMicro extends StatelessWidget {
  /// Cree la ligne.
  const LigneMicro(
    this.texte, {
    required this.style,
    required this.couleur,
    super.key,
  });

  /// Le texte repete (« REWAYAH ACADEMY 7K2M-9QXR-4TBD »).
  final String texte;

  /// Le style, sans couleur : la suite latine du papier.
  final TextStyle style;

  /// L'encre.
  final AppInkColor couleur;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: double.infinity,
      height: (style.fontSize ?? AppSpacing.sm) * 1.2,
      child: CustomPaint(painter: _PeintreMicro(texte, couleur.applyTo(style))),
    ),
  );
}

class _PeintreMicro extends CustomPainter {
  _PeintreMicro(this.texte, this.style);

  final String texte;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final TextPainter p = TextPainter(
      text: TextSpan(text: texte, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double blanc = style.fontSize ?? AppSpacing.sm;
    final int fois = math.max(
      1,
      ((size.width + blanc) / (p.width + blanc)).floor(),
    );
    final double pas = fois == 1 ? 0 : (size.width - p.width) / (fois - 1);
    for (int i = 0; i < fois; i++) {
      p.paint(canvas, Offset(i * pas, (size.height - p.height) / 2));
    }
    p.dispose();
  }

  @override
  bool shouldRepaint(_PeintreMicro ancien) =>
      ancien.texte != texte || ancien.style != style;
}

/// Un micro-texte qui suit le contour d'une porte de [taille], a [ecart] d'elle,
/// du pied gauche au pied droit : toujours lisible de l'exterieur, dans toutes
/// les langues. [texte] se repete un nombre entier de fois.
class PeintreTexteDePorte extends CustomPainter {
  /// Cree le peintre.
  PeintreTexteDePorte({
    required this.texte,
    required this.style,
    this.ecart = AppSpacing.xs,
  });

  /// Le texte, en lettres latines.
  final String texte;

  /// Son style, couleur comprise.
  final TextStyle style;

  /// L'espace entre la porte et le bas des lettres.
  final double ecart;

  @override
  void paint(Canvas canvas, Size size) {
    // Le contour ouvert de la porte, du pied gauche au pied droit. La courbe
    // du logo va du pied droit au pied gauche : elle se parcourt a rebours.
    final double echelle = size.width / largeurArc;
    final double pied = math.min(hauteurArc * echelle, size.height);
    final ui.PathMetric arc = cheminArcLogo
        .transform(
          (Matrix4.identity()..scaleByDouble(echelle, echelle, 1, 1)).storage,
        )
        .computeMetrics()
        .first;
    final double courbe = arc.length - size.width;
    final double montant = size.height - pied;
    final double total = courbe + 2 * montant;
    (Offset, double) point(double s) {
      if (s < montant) return (Offset(0, size.height - s), -math.pi / 2);
      if (s > montant + courbe) {
        return (Offset(size.width, pied + s - montant - courbe), math.pi / 2);
      }
      final ui.Tangent t = arc.getTangentForOffset(
        (courbe - (s - montant)).clamp(0, courbe),
      )!;
      return (t.position, math.atan2(-t.vector.dy, -t.vector.dx));
    }

    final List<TextPainter> lettres = <TextPainter>[
      for (final String c in texte.split(''))
        TextPainter(
          text: TextSpan(text: c, style: style),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final double espace = (style.letterSpacing ?? 0) + 0.5;
    final double large = lettres.fold(
      0,
      (double l, TextPainter p) => l + p.width + espace,
    );
    final double blanc = (style.fontSize ?? AppSpacing.sm) * 1.4;
    // Un nombre impair : un texte se centre au sommet de l'arche.
    final int tient = math.max(1, (total / (large + blanc)).floor());
    final int fois = tient.isEven ? tient - 1 : tient;
    final double entre = (total - fois * large) / fois;
    double s = entre / 2;
    for (int i = 0; i < fois; i++) {
      for (final TextPainter p in lettres) {
        final (Offset o, double angle) = point(s + p.width / 2);
        canvas
          ..save()
          ..translate(o.dx, o.dy)
          ..rotate(angle);
        p.paint(canvas, Offset(-p.width / 2, -p.height - ecart));
        canvas.restore();
        s += p.width + espace;
      }
      s += entre;
    }
    for (final TextPainter p in lettres) {
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(PeintreTexteDePorte ancien) =>
      ancien.texte != texte || ancien.style != style || ancien.ecart != ecart;
}

/// Le sceau de l'academie : la porte entrouverte du logo, jamais redessinee, et
/// autour de son arche le nom de l'academie et le code du papier.
class SceauPorte extends StatelessWidget {
  /// Cree le sceau, dont la porte est haute de [hauteur].
  const SceauPorte({
    required this.texte,
    required this.style,
    required this.hauteur,
    this.fond = FondLogo.page,
    this.encre = AppPaletteFiche.encreProfonde,
    this.photo,
    super.key,
  });

  /// Le fond qui le porte, d'ou la couleur de la porte.
  final FondLogo fond;

  /// L'encre du micro-texte.
  final AppInkColor encre;

  /// La personne debout dans la porte ; `null` : la porte entrouverte.
  final Widget? photo;

  /// Le micro-texte.
  final String texte;

  /// Son style, sans couleur.
  final TextStyle style;

  /// La hauteur de la porte.
  final double hauteur;

  /// La cle du sceau.
  static const Key cle = ValueKey<String>('papier-sceau');

  @override
  Widget build(BuildContext context) {
    final double lettres = (style.fontSize ?? AppSpacing.sm) * 1.3;
    return ExcludeSemantics(
      child: Padding(
        key: cle,
        padding: EdgeInsetsDirectional.fromSTEB(lettres, lettres, lettres, 0),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
            0,
          ),
          child: CustomPaint(
            size: Size(hauteur * ornementPlein.proportion, hauteur),
            painter: photo == null
                ? _PeintreSceau(BrandLogo.couleur(fond))
                : null,
            foregroundPainter: PeintreTexteDePorte(
              texte: texte,
              style: encre.applyTo(style),
              ecart: AppSpacing.sm,
            ),
            child: switch (photo) {
              final Widget p => SizedBox(
                width: hauteur * ornementPlein.proportion,
                height: hauteur,
                child: ClipPath(clipper: const _DansLaPorte(), child: p),
              ),
              null => null,
            },
          ),
        ),
      ),
    );
  }
}

class _DansLaPorte extends CustomClipper<Path> {
  const _DansLaPorte();

  @override
  Path getClip(Size size) => cheminPorte(size);

  @override
  bool shouldReclip(_DansLaPorte ancien) => false;
}

class _PeintreSceau extends CustomPainter {
  _PeintreSceau(this.couleur);

  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) => peindreOrnement(
    canvas,
    ornementPlein,
    size.center(Offset.zero),
    size.height,
    Paint()
      ..color = couleur
      ..isAntiAlias = true,
  );

  @override
  bool shouldRepaint(_PeintreSceau ancien) => ancien.couleur != couleur;
}

/// L'en-tete de tout papier A4 : la frise, le logo violet au debut de la ligne,
/// la date a la fin.
class EntetePapier extends StatelessWidget {
  /// Cree l'en-tete.
  const EntetePapier({
    required this.date,
    required this.styleDate,
    required this.marge,
    this.precision,
    super.key,
  });

  /// Le rang de la page (« Page 1 sur 2 »), quand il y en a plusieurs.
  final String? precision;

  /// La date, en toutes lettres.
  final String date;

  /// Son style, sans couleur.
  final TextStyle styleDate;

  /// La marge du papier.
  final double marge;

  /// La hauteur de la frise.
  static const double frise = 48;

  /// La hauteur du logo.
  static const double logo = 72;

  /// La hauteur de l'en-tete.
  static const double hauteur = frise + AppSpacing.xxxl + logo;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      FrisePortes(hauteur: frise, marge: marge),
      const SizedBox(height: AppSpacing.xxxl),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: marge),
        child: SizedBox(
          height: logo,
          child: Row(
            children: <Widget>[
              const LogoCale(hauteur: logo, fond: FondLogo.page),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    TexteMele(
                      date,
                      style: AppPaletteFiche.papier.applyTo(styleDate),
                    ),
                    if (precision case final String p)
                      TexteMele(
                        p,
                        style: AppPaletteFiche.encreProfonde.applyTo(styleDate),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// Le logo cale sur la marge : sa zone de protection deborde dans la marge, le
/// dessin, lui, s'aligne sur le texte.
class LogoCale extends StatelessWidget {
  /// Cree le logo.
  const LogoCale({required this.hauteur, required this.fond, super.key});

  /// La hauteur du dessin.
  final double hauteur;

  /// Le fond qui le porte.
  final FondLogo fond;

  @override
  Widget build(BuildContext context) {
    final double zone = hauteur * BrandLogo.zoneProtection;
    final double largeur =
        hauteur * BrandLogo.dessin(VarianteLogo.horizontal).proportion;
    return SizedBox(
      width: largeur,
      height: hauteur,
      child: OverflowBox(
        maxWidth: largeur + 2 * zone,
        maxHeight: hauteur + 2 * zone,
        child: BrandLogo(
          variante: VarianteLogo.horizontal,
          hauteur: hauteur,
          fond: fond,
        ),
      ),
    );
  }
}
