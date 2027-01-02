// L'habillage commun de tous les imprimables : l'en-tete aux arches avec la
// porte et le nom du service autour, le pied reduit en miroir avec le QR dans
// une petite porte (modele final choisi par le directeur, 02/01/2027, pied
// reduit le meme jour : « trop haut trop gros »). La page mesure 1190 x 1683
// unites, les mesures du modele. Aucun element incline sur un papier. En arabe,
// les portes passent a gauche et le logo a droite.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../features/fiche_partage/decor_papier.dart' show TexteMele;
import '../marque/ornement_traces.g.dart';
import '../marque/peinture_ornement.dart';
import '../marque/peinture_qr.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';
import '../widgets/brand_logo.dart';
import 'format_page.dart';

/// Le format des papiers : l'A4, une unite pour un pixel du modele.
const FormatPage formatPapier = FormatPage(
  largeurMm: 210,
  hauteurMm: 297,
  unitesParMm: 1190 / 210,
);

/// Les mesures du modele.
abstract final class MesuresPapier {
  /// La largeur de la page.
  static const double largeur = 1190;

  /// La hauteur de la page.
  static const double hauteur = 1683;

  /// La hauteur de l'en-tete, hors la porte qui depasse.
  static const double entete = 205;

  /// La marge des textes.
  static const double marge = 84;

  /// Le haut de la place du contenu.
  static const double hautCorps = 303;

  /// Le bas de la place du contenu.
  static const double basCorps = 1500;

  /// L'ecart entre le site et la mention, au pied.
  static const double ecartSite = 22;

  /// Les marges du cartouche.
  static const double cartoucheCote = 18;

  /// Voir [cartoucheCote].
  static const double cartoucheHaut = 5;

  /// Le cote du QR : 14,5 mm.
  static const double qr = 82;
}

/// Ce qu'un papier dit de lui-meme.
@immutable
class EnveloppePapier {
  /// Cree l'enveloppe.
  const EnveloppePapier({
    required this.service,
    required this.titre,
    required this.etiquette,
    required this.signature,
    required this.mention,
    required this.site,
    required this.lien,
    required this.legendeQr,
    required this.arabe,
  });

  /// Le nom du service, dans la langue du papier.
  final String service;

  /// Le nom en grand.
  final String titre;

  /// La nature du papier, dans son cartouche.
  final String etiquette;

  /// La ligne sous le nom du service, au pied.
  final String signature;

  /// La mention legale.
  final String mention;

  /// Le site, ecrit au pied.
  final String site;

  /// L'adresse du QR.
  final Uri lien;

  /// La phrase autour du QR : elle ne promet que ce que le lien fait.
  final String legendeQr;

  /// Le papier est en arabe.
  final bool arabe;
}

/// Une page A4 habillee, [corps] au milieu.
class PagePapier extends StatelessWidget {
  /// Cree la page.
  const PagePapier({
    required this.enveloppe,
    required this.styles,
    required this.corps,
    super.key,
  });

  /// L'en-tete et le pied.
  final EnveloppePapier enveloppe;

  /// Les styles de la langue.
  final StylesPapier styles;

  /// Le contenu.
  final Widget corps;

  @override
  Widget build(BuildContext context) {
    final EnveloppePapier e = enveloppe;
    final StylesPapier s = styles;
    return Directionality(
      textDirection: e.arabe ? TextDirection.rtl : TextDirection.ltr,
      child: SizedBox(
        width: MesuresPapier.largeur,
        height: MesuresPapier.hauteur,
        child: ColoredBox(
          color: AppPaletteFiche.papier.background,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: PeintreHabillage(
                    enveloppe: e,
                    style: s.autourDeLaPorte,
                  ),
                ),
              ),
              // Le dessin a 84 et 28 : `BrandLogo` ajoute sa zone de
              // protection autour.
              const PositionedDirectional(
                start: MesuresPapier.marge - 62 * BrandLogo.zoneProtection,
                top: 28 - 62 * BrandLogo.zoneProtection,
                child: BrandLogo(
                  variante: VarianteLogo.horizontal,
                  fond: FondLogo.violet,
                  hauteur: 62,
                ),
              ),
              PositionedDirectional(
                start: 81,
                top: 96,
                // La porte occupe la fin : le nom s'arrete avant elle.
                width: 798,
                height: 106,
                child: _Nom(titre: e.titre, etiquette: e.etiquette, styles: s),
              ),
              PositionedDirectional(
                start: MesuresPapier.marge,
                end: MesuresPapier.marge,
                top: MesuresPapier.hautCorps,
                height: MesuresPapier.basCorps - MesuresPapier.hautCorps,
                child: corps,
              ),
              PositionedDirectional(
                start: MesuresPapier.marge,
                bottom: 76,
                width: 900,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TexteMele(e.service, maxLines: 1, style: s.signatureForte),
                    TexteMele(e.signature, maxLines: 1, style: s.signature),
                  ],
                ),
              ),
              PositionedDirectional(
                start: MesuresPapier.marge,
                bottom: 14,
                width: 860,
                height: 28,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Row(
                    children: <Widget>[
                      Text(
                        e.site,
                        textDirection: TextDirection.ltr,
                        style: s.site,
                      ),
                      const SizedBox(width: MesuresPapier.ecartSite),
                      TexteMele(e.mention, style: s.mention),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le nom et son cartouche sur une ligne. Un nom long rapetisse, puis passe sur
/// deux lignes ; il ne va jamais sous la porte.
class _Nom extends StatelessWidget {
  const _Nom({
    required this.titre,
    required this.etiquette,
    required this.styles,
  });

  final String titre;
  final String etiquette;
  final StylesPapier styles;

  static const double _ecart = 26;

  double _largeur(String texte, TextStyle style, TextDirection sens) {
    final TextPainter p = TextPainter(
      text: TextSpan(text: texte, style: style),
      textDirection: sens,
    )..layout();
    final double l = p.width;
    p.dispose();
    return l;
  }

  bool _tientEnDeux(TextStyle style, double largeur, TextDirection sens) {
    final TextPainter p = TextPainter(
      text: TextSpan(text: titre, style: style),
      textDirection: sens,
      maxLines: 2,
    )..layout(maxWidth: largeur);
    final bool ok = !p.didExceedMaxLines && p.height <= 106;
    p.dispose();
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection sens = Directionality.of(context);
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) {
        final Widget cartouche = Container(
          padding: const EdgeInsets.symmetric(
            horizontal: MesuresPapier.cartoucheCote,
            vertical: MesuresPapier.cartoucheHaut,
          ),
          decoration: BoxDecoration(
            color: AppPaletteFiche.lavande.background,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Text(etiquette, maxLines: 1, style: styles.cartouche),
        );
        final double place =
            c.maxWidth -
            _largeur(etiquette, styles.cartouche, sens) -
            36 -
            _ecart -
            2;
        double taille = 70;
        while (taille > 46 &&
            _largeur(titre, styles.nom(titre, taille), sens) > place) {
          taille -= 2;
        }
        final bool deux =
            _largeur(titre, styles.nom(titre, taille), sens) > place;
        if (deux) {
          taille = 44;
          while (taille > 20 &&
              !_tientEnDeux(styles.nom(titre, taille), place, sens)) {
            taille -= 2;
          }
        }
        return Row(
          children: <Widget>[
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.max(place, 0)),
              child: Text(
                titre,
                maxLines: deux ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: styles.nom(titre, taille),
              ),
            ),
            const SizedBox(width: _ecart),
            cartouche,
          ],
        );
      },
    );
  }
}

/// Les arches, les portes, les textes courbes et le QR : tout ce que
/// l'habillage dessine, en vectoriel.
class PeintreHabillage extends CustomPainter {
  /// Cree le peintre.
  PeintreHabillage({required this.enveloppe, required this.style});

  /// L'enveloppe.
  final EnveloppePapier enveloppe;

  /// Le style des textes autour des portes.
  final TextStyle style;

  static const double _l = MesuresPapier.largeur;
  static const double _h = MesuresPapier.hauteur;

  /// Une arche autour de [cx] : deux montants et un plein cintre.
  Path _arche(double cx, double top, double r, double bas) =>
      _cintre(cx, top, r, bas)..close();

  /// Le meme chemin, ouvert : le texte le suit.
  Path _cintre(double cx, double top, double r, double bas) => Path()
    ..moveTo(cx - r, bas)
    ..lineTo(cx - r, top + r)
    ..arcTo(
      Rect.fromCircle(center: Offset(cx, top + r), radius: r),
      math.pi,
      math.pi,
      false,
    )
    ..lineTo(cx + r, bas);

  void _profondeur(Canvas canvas, double cx, double top, double r, double bas) {
    const List<(double, int)> arches = <(double, int)>[
      (560, 1),
      (445, 0),
      (340, 1),
      (245, 0),
      (165, 2),
      (95, 0),
    ];
    final List<Color> teintes = <Color>[
      AppPaletteFiche.violet.background,
      AppPaletteFiche.archeSombre.background,
      AppPaletteFiche.archeProfonde.background,
    ];
    for (final (double g, int teinte) in arches) {
      canvas.drawPath(
        _arche(cx, top - g * .62, r + g, bas),
        Paint()..color = teintes[teinte],
      );
    }
  }

  /// La bande violette : toute la largeur entre [haut] et [bas], et le cote de
  /// la porte jusqu'a [coin].
  Path _bande(double cx, double haut, double bas, double coin) {
    final double debut = enveloppe.arabe ? 0 : cx;
    final double fin = enveloppe.arabe ? cx : _l;
    return Path.combine(
      PathOperation.union,
      Path()..addRect(Rect.fromLTRB(0, haut, _l, bas)),
      Path()..addRect(
        Rect.fromLTRB(debut, math.min(coin, haut), fin, math.max(coin, bas)),
      ),
    );
  }

  void _filet(Canvas canvas, Path chemin, double epaisseur) => canvas.drawPath(
    chemin,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = epaisseur
      ..color = AppPaletteFiche.lavande.background,
  );

  /// [texte] le long de [chemin], centre. Il est ecrit d'un seul tenant puis
  /// courbe tranche par tranche : l'arabe garde ses liaisons.
  void _autour(Canvas canvas, Path chemin, String texte, double corps) {
    final ui.PathMetric mesure = chemin.computeMetrics().first;
    final TextDirection sens = enveloppe.arabe
        ? TextDirection.rtl
        : TextDirection.ltr;
    TextPainter peindre(double taille) => TextPainter(
      text: TextSpan(
        text: texte,
        style: style.copyWith(fontSize: taille),
      ),
      textDirection: sens,
    )..layout();
    TextPainter p = peindre(corps);
    final double place = mesure.length - 12;
    if (p.width > place) {
      final double taille = corps * place / p.width;
      p.dispose();
      p = peindre(taille);
    }
    final double base = p.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final double largeur = p.width;
    final double hauteur = p.height;
    final ui.PictureRecorder prise = ui.PictureRecorder();
    p.paint(Canvas(prise), Offset.zero);
    p.dispose();
    final ui.Picture image = prise.endRecording();
    final double debut = (mesure.length - largeur) / 2;
    for (double x = 0; x < largeur; x += 1) {
      final ui.Tangent? t = mesure.getTangentForOffset(debut + x + .5);
      if (t == null) continue;
      canvas
        ..save()
        ..translate(t.position.dx, t.position.dy)
        // `vector.direction` en repere d'ecran : atan2 du vecteur.
        ..rotate(math.atan2(t.vector.dy, t.vector.dx))
        ..clipRect(
          Rect.fromLTRB(-.8, -base - 2, .8, hauteur - base + 2),
          doAntiAlias: false,
        )
        ..translate(-x - .5, -base)
        ..drawPicture(image)
        ..restore();
    }
    image.dispose();
  }

  void _qr(Canvas canvas, Rect place) {
    final code = PeintreQrMarque.codeDe(enveloppe.lien.toString());
    if (code == null) return;
    canvas
      ..save()
      ..translate(place.left, place.top);
    PeintreQrMarque(
      code: code,
      fond: AppPaletteFiche.papier.background,
      encre: AppPaletteFiche.papier.onBackground,
      icone: BrandLogo.couleur(FondLogo.page),
    ).paint(canvas, place.size);
    canvas.restore();
  }

  void _entete(Canvas canvas) {
    final double cx = enveloppe.arabe ? 190 : 1000;
    const double t = 46;
    const double r = 63;
    const double bas = 262;
    final Paint violet = Paint()..color = AppPaletteFiche.violet.background;
    canvas
      ..save()
      ..clipPath(_bande(cx, 0, MesuresPapier.entete, bas))
      ..drawRect(const Rect.fromLTRB(0, 0, _l, bas), violet);
    _profondeur(canvas, cx, t, r, 900);
    _filet(canvas, _arche(cx, t - 52, r + 52, 900), 3);
    canvas
      ..restore()
      ..drawPath(
        _arche(cx, t - 34, r + 34, bas),
        Paint()..color = AppPaletteFiche.violetProfond.background,
      );
    const double haut = r * 2 * 744 / 457;
    // La porte officielle, jamais redessinee ni retournee.
    peindreOrnement(
      canvas,
      ornementPlein,
      Offset(cx, t + haut / 2),
      haut,
      Paint()..color = AppPaletteFiche.papier.background,
    );
    _autour(
      canvas,
      _cintre(cx, t - 10, r + 10, bas - 12),
      enveloppe.arabe ? enveloppe.service : enveloppe.service.toUpperCase(),
      style.fontSize!,
    );
  }

  void _pied(Canvas canvas) {
    final double cx = enveloppe.arabe ? 160 : 1030;
    const double r = 56;
    const double a = 22;
    const double haut = _h - 158;
    const double bande = _h - 54;
    const double interieur = haut + a;
    canvas
      ..save()
      ..clipPath(_bande(cx, bande, _h, _h - 84))
      ..drawRect(
        const Rect.fromLTRB(0, _h - 300, _l, _h),
        Paint()..color = AppPaletteFiche.violet.background,
      );
    _profondeur(canvas, cx, interieur, r - 20, 1900);
    _filet(canvas, _arche(cx, haut - 12, r + a + 12, 1900), 2.5);
    canvas
      ..restore()
      ..drawPath(
        _arche(cx, haut, r + a, _h),
        Paint()..color = AppPaletteFiche.violetProfond.background,
      )
      ..drawPath(
        _arche(cx, interieur, r, _h - 10),
        Paint()..color = AppPaletteFiche.papier.background,
      );
    _autour(
      canvas,
      _cintre(cx, interieur - 6, r + 6, _h - 20),
      enveloppe.legendeQr,
      style.fontSize! - 2,
    );
    const double cote = MesuresPapier.qr;
    _qr(canvas, Rect.fromLTWH(cx - cote / 2, interieur + 32, cote, cote));
  }

  @override
  void paint(Canvas canvas, Size size) {
    _entete(canvas);
    _pied(canvas);
  }

  @override
  bool shouldRepaint(PeintreHabillage old) => old.enveloppe != enveloppe;
}

/// Ce que les styles d'un papier demandent a une famille de styles.
abstract interface class StylesDeBase {
  /// Un nom, dans la police de son ecriture.
  TextStyle nom(String nom, double taille);

  /// Un titre.
  TextStyle titre(double taille);

  /// Un intitule.
  TextStyle corps(double taille);

  /// Une valeur.
  TextStyle valeur(double taille);
}

/// Les textes des papiers : DM Sans pour les titres, Plus Jakarta Sans pour le
/// reste, le Naskh en arabe.
class StylesPapier {
  /// Cree les styles d'un papier en arabe ou non.
  StylesPapier({required this.arabe, required this.base});

  /// Le papier est en arabe.
  final bool arabe;

  /// Les styles de base, partages avec les cartes de membre.
  final StylesDeBase base;

  TextStyle _sur(AppColorPair fond, TextStyle s) => fond.applyTo(s);

  /// Le nom, en grand, blanc.
  TextStyle nom(String nom, double taille) => _sur(
    AppPaletteFiche.violet,
    AppTypography.nomDePapier(base.nom(nom, taille), serre: !arabe),
  );

  /// Le cartouche a cote du nom.
  TextStyle get cartouche =>
      _sur(AppPaletteFiche.lavande, base.valeur(arabe ? 21 : 25));

  /// Le nom du service autour des portes.
  TextStyle get autourDeLaPorte => _sur(
    AppPaletteFiche.violetProfond,
    AppTypography.autourDUnePorte(base.valeur(arabe ? 14 : 15), espace: !arabe),
  );

  /// La signature du pied.
  TextStyle get signature =>
      _sur(AppPaletteFiche.papier, base.corps(arabe ? 17 : 20));

  /// Le service, en tete de signature.
  TextStyle get signatureForte =>
      _sur(AppPaletteFiche.papier, base.valeur(arabe ? 17 : 20));

  /// Le site, sur la bande du pied.
  TextStyle get site =>
      _sur(AppPaletteFiche.violet, base.valeur(arabe ? 16 : 18));

  /// La mention legale.
  TextStyle get mention =>
      _sur(AppPaletteFiche.violet, base.corps(arabe ? 14 : 16));

  /// Le titre d'un bloc.
  TextStyle get titreBloc =>
      AppPaletteFiche.encreProfonde.applyTo(base.titre(arabe ? 27 : 30));

  /// L'intitule d'une ligne.
  TextStyle get intitule =>
      AppPaletteFiche.encreProfonde.applyTo(base.corps(arabe ? 21 : 24));

  /// La valeur d'une ligne.
  TextStyle get valeur =>
      _sur(AppPaletteFiche.papier, base.valeur(arabe ? 21 : 24));

  /// La grande phrase d'ouverture.
  TextStyle get ouverture => AppPaletteFiche.encreProfonde.applyTo(
    base.titre(arabe ? 28 : 31).copyWith(height: 1.45),
  );

  /// La grande heure.
  TextStyle get heure => AppPaletteFiche.encreProfonde.applyTo(
    AppTypography.heureDePapier(base.nom('0', 50)),
  );
}
