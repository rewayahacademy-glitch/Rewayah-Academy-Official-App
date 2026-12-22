// LOT 7 : les formes des affiches reprises sur les fiches (competence
// `affiches-rewayah`, sections A.7 et D.6 a D.8) : le pied de page a
// medaillon, le billet a encoches qui porte le QR, la bande lavande de la
// situation. Aucune forme banale, aucun degrade, aucune ombre, aucune bordure
// d'un seul cote (DECISION-ANTI-GENERIQUE-2026-12-03).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart' show QrCode;

import '../../core/icons/app_icons.dart';
import '../../core/marque/contact_academie.dart';
import '../../core/marque/logo_traces.g.dart';
import '../../core/marque/peinture_qr.dart';
import '../../core/marque/trace_svg.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/avatar_tile.dart';
import '../../core/widgets/brand_logo.dart';
import 'decor_papier.dart' show TexteMele;
import 'textes_fiche.dart' show insecableAuTrait;

/// Le pied de page des affiches (skill `affiches-rewayah`, section D.8),
/// repris tel quel : une bande violet profond pleine largeur, le medaillon du
/// symbole centre qui chevauche son bord haut (cercle de 42, anneau de 7 de la
/// couleur du fond), puis la rangee des reseaux (pastilles lavande, icones
/// violet profond, comptes en blanc, dans le meme ordre dans toutes les
/// langues) et la mention legale dans la langue de la fiche.
///
/// Les cotes sont celles de l'affiche (1080 de large) ; le pied est dessine a
/// cette echelle puis ramene a la largeur de la fiche, si bien que la feuille
/// A4 et la story portent exactement le meme pied que les affiches.
class PiedMedaillon extends StatelessWidget {
  /// Cree le pied de page.
  const PiedMedaillon({
    required this.fond,
    required this.mention,
    required this.styleReseaux,
    required this.styleMention,
    this.comptes = reseaux,
    super.key,
  });

  /// La rangee du pied : [reseaux], ou [joindre] sur un papier officiel.
  final List<(List<AppIcon>, String)> comptes;

  /// La couleur du fond de la fiche, au-dessus du pied : celle de l'anneau.
  final AppColorPair fond;

  /// La mention legale, dans la langue de la fiche.
  final String mention;

  /// Le style des comptes (Plus Jakarta 600) ; sa taille est celle de
  /// l'affiche.
  final TextStyle styleReseaux;

  /// Le style de la mention (Naskh en arabe) ; sa taille est celle de
  /// l'affiche.
  final TextStyle styleMention;

  /// La largeur de reference : celle de l'affiche.
  static const double largeurAffiche = 1080;

  /// La hauteur de la bande violet profond.
  static const double bande = 140;

  /// Le rayon du cercle du medaillon.
  static const double rayon = 42;

  /// L'epaisseur de l'anneau.
  static const double anneau = 7;

  /// Ce qui depasse au-dessus de la bande : le haut de l'anneau est a 52.
  static const double depassement = 52;

  /// La hauteur du symbole dans le cercle.
  static const double hauteurSymbole = 61;

  /// Les comptes de l'academie, dans l'ordre des affiches.
  static const List<(List<AppIcon>, String)> reseaux =
      <(List<AppIcon>, String)>[
        (<AppIcon>[AppIcons.facebook, AppIcons.instagram], '@rewayahacademy'),
        (<AppIcon>[AppIcons.tiktok], '@rewayah.academy'),
        (<AppIcon>[AppIcons.reseauX], '@rewayahA48452'),
      ];

  /// Comment joindre l'academie : un papier officiel se verifie et s'ecrit,
  /// il ne se suit pas.
  static const List<(List<AppIcon>, String)> joindre =
      <(List<AppIcon>, String)>[
        (<AppIcon>[AppIcons.langue], ContactAcademie.site),
        (<AppIcon>[AppIcons.whatsapp], ContactAcademie.whatsapp),
      ];

  /// La cle du pied de page.
  static const Key cle = ValueKey<String>('fiche-pied-medaillon');

  /// La cle de la rangee des reseaux.
  static const Key cleReseaux = ValueKey<String>('fiche-pied-reseaux');

  @override
  Widget build(BuildContext context) {
    // Le centre du cercle, 3 au-dessus du bord de la bande (affiche).
    const double centre = depassement - 3;
    Widget pastille(AppIcon icone) => ClipOval(
      child: ColoredBox(
        color: AppPaletteFiche.lavande.background,
        child: SizedBox.square(
          dimension: 36,
          child: IconTheme(
            data: AppPaletteFiche.encreProfonde.asIconTheme(size: 21),
            child: Icon(icone.actif),
          ),
        ),
      ),
    );
    final Widget rangee = Directionality(
      textDirection: TextDirection.ltr,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          key: cleReseaux,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < comptes.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: AppSpacing.xxxl),
              for (final AppIcon icone in comptes[i].$1) ...<Widget>[
                pastille(icone),
                Ecart.hSm,
              ],
              Text(
                comptes[i].$2,
                maxLines: 1,
                style: AppPaletteFiche.violetProfond.applyTo(
                  styleReseaux.copyWith(fontSize: 22, height: 1),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return SizedBox(
      key: cle,
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.fitWidth,
        child: SizedBox(
          width: largeurAffiche,
          height: depassement + bande,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(painter: _PeintreMedaillon(fond: fond)),
              ),
              const PositionedDirectional(
                top: centre - hauteurSymbole * (0.5 + BrandLogo.zoneProtection),
                start: 0,
                end: 0,
                child: Center(
                  child: BrandLogo(
                    variante: VarianteLogo.symbole,
                    hauteur: hauteurSymbole,
                    fond: FondLogo.violet,
                  ),
                ),
              ),
              PositionedDirectional(
                start: 96,
                end: 96,
                bottom: 18,
                height: 106 - 18,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    rangee,
                    Ecart.vMd,
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        mention,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: AppPaletteFiche.lavandeSurProfond.applyTo(
                          styleMention.copyWith(
                            fontSize:
                                Directionality.of(context) == TextDirection.rtl
                                ? 22
                                : 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeintreMedaillon extends CustomPainter {
  _PeintreMedaillon({required this.fond});

  final AppColorPair fond;

  @override
  void paint(Canvas canvas, Size size) {
    const double haut = PiedMedaillon.depassement;
    // Sur un fond violet profond, la bande et l'anneau s'y perdraient : encre.
    final Paint profond = Paint()
      ..color =
          (fond == AppPaletteFiche.violetProfond
                  ? AppPaletteFiche.encre
                  : AppPaletteFiche.violetProfond)
              .background;
    canvas.drawRect(Rect.fromLTRB(0, haut, size.width, size.height), profond);
    final Offset centre = Offset(size.width / 2, haut - 3);
    canvas
      ..drawCircle(
        centre,
        PiedMedaillon.rayon + PiedMedaillon.anneau,
        Paint()..color = fond.background,
      )
      ..drawCircle(centre, PiedMedaillon.rayon, profond);
  }

  @override
  bool shouldRepaint(_PeintreMedaillon ancien) => ancien.fond != fond;
}

/// Le billet : une plaque lavande a coins ronds, deux encoches face a face et
/// une perforation pointillee qui separent le texte du talon ; le talon porte
/// le QR sur sa plaque blanche. En arabe, le talon passe au debut de la ligne
/// (a gauche), comme sur les affiches.
class BilletQr extends StatelessWidget {
  /// Cree le billet.
  const BilletQr({
    required this.lien,
    required this.coteQr,
    required this.child,
    super.key,
  });

  /// Le lien encode dans le QR.
  final Uri lien;

  /// Le cote du QR, sans sa plaque.
  final double coteQr;

  /// Le texte du billet, avant la perforation.
  final Widget child;

  /// Le rayon d'une encoche.
  static const double rayonEncoche = 8;

  /// La cle du billet.
  static const Key cle = ValueKey<String>('fiche-billet');

  /// La cle du QR.
  static const Key cleQr = ValueKey<String>('fiche-qr');

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final double talon = coteQr + 2 * AppSpacing.md + 2 * AppSpacing.lg;
    return CustomPaint(
      key: cle,
      painter: _PeintreBillet(talon: talon, talonAuDebut: rtl),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxl,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: child,
            ),
          ),
          Container(
            width: talon,
            // La plaque blanche ne touche jamais le bord du billet.
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Center(
              child: DecoratedBox(
                key: cleQr,
                decoration: AppPaletteFiche.papier.decoration(
                  borderRadius: AppRadius.arrondiXs,
                ),
                child: Padding(
                  // La zone de silence du QR : 12 points de blanc.
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: QrPapier(lien: lien, cote: coteQr),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Le QR d'un papier ou d'une affiche, l'icone du logo en son centre ; rien pour
/// une adresse trop longue (elle est toujours ecrite a cote).
class QrPapier extends StatelessWidget {
  /// Cree le QR de [lien].
  const QrPapier({required this.lien, required this.cote, super.key});

  /// Le lien encode.
  final Uri lien;

  /// Le cote, sans marge.
  final double cote;

  @override
  Widget build(BuildContext context) {
    final QrCode? code = PeintreQrMarque.codeDe(lien.toString());
    return SizedBox.square(
      dimension: cote,
      child: code == null
          ? null
          : CustomPaint(
              painter: PeintreQrMarque(
                code: code,
                fond: AppPaletteFiche.papier.background,
                encre: AppPaletteFiche.papier.onBackground,
                icone: BrandLogo.couleur(FondLogo.page),
              ),
            ),
    );
  }
}

class _PeintreBillet extends CustomPainter {
  _PeintreBillet({required this.talon, required this.talonAuDebut});

  final double talon;
  final bool talonAuDebut;

  @override
  void paint(Canvas canvas, Size size) {
    final double x = talonAuDebut ? talon : size.width - talon;
    const double r = BilletQr.rayonEncoche;
    final Path plaque = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppRadius.md),
        ),
      );
    final Path encoches = Path()
      ..addOval(Rect.fromCircle(center: Offset(x, 0), radius: r))
      ..addOval(Rect.fromCircle(center: Offset(x, size.height), radius: r));
    canvas.drawPath(
      Path.combine(PathOperation.difference, plaque, encoches),
      Paint()..color = AppPaletteFiche.lavande.background,
    );
    // La perforation : des tirets violet profond entre les deux encoches.
    final Paint tiret = Paint()
      ..color = AppPaletteFiche.violetProfond.background
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const double pas = 9;
    const double longueur = 4;
    for (
      double y = r + AppSpacing.xs;
      y < size.height - r - longueur;
      y += pas
    ) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, math.min(y + longueur, size.height - r)),
        tiret,
      );
    }
  }

  @override
  bool shouldRepaint(_PeintreBillet ancien) =>
      ancien.talon != talon || ancien.talonAuDebut != talonAuDebut;
}

/// La bande lavande de la situation, legerement inclinee comme la bande de
/// l'annee des affiches (« 2027 »), depuis le debut de la ligne.
class BandeSituation extends StatelessWidget {
  /// Cree la bande.
  const BandeSituation({
    required this.texte,
    required this.style,
    this.couleur = AppPaletteFiche.lavande,
    this.surPapier = false,
    super.key,
  });

  /// Vrai sur un papier de l'academie : un code ou un nombre pose dans une
  /// phrase arabe garde la police latine des papiers.
  final bool surPapier;

  /// Le mot de la situation.
  final String texte;

  /// Son style, sans couleur : elle vient de [couleur].
  final TextStyle style;

  /// Le fond de la bande et l'encre posee dessus.
  final AppColorPair couleur;

  /// L'inclinaison, en radians (environ 2 degres).
  static const double inclinaison = -0.035;

  /// La cle de la bande.
  static const Key cle = ValueKey<String>('fiche-situation');

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Transform.rotate(
      angle: rtl ? -inclinaison : inclinaison,
      alignment: AlignmentDirectional.centerStart.resolve(
        Directionality.of(context),
      ),
      child: DecoratedBox(
        decoration: couleur.decoration(),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.xl,
            AppSpacing.xs,
          ),
          child: surPapier
              ? TexteMele(texte, key: cle, style: couleur.applyTo(style))
              : Text(texte, key: cle, style: couleur.applyTo(style)),
        ),
      ),
    );
  }
}

/// Un titre qui tient sans deborder (directeur, 13/12 : « certaines fiches
/// vont contenir des noms tres longs ») : la plus grande taille de [styles]
/// qui tient en [lignes] lignes a la largeur donnee, le retour a la ligne se
/// faisant entre les mots ou apres un trait d'union ; si rien ne tient, la plus
/// petite taille, sur autant de lignes qu'il faut. Jamais un texte coupe.
class TitreAjuste extends StatelessWidget {
  /// Cree le titre.
  const TitreAjuste(
    this.texte, {
    required this.styles,
    this.lignes = 2,
    this.hauteurMax = double.infinity,
    super.key,
  });

  /// Le texte.
  final String texte;

  /// Les tailles permises, de la plus grande a la plus petite.
  final List<TextStyle> styles;

  /// Le nombre de lignes au-dela duquel on passe a la taille suivante.
  final int lignes;

  /// La hauteur au-dela de laquelle on passe a la taille suivante.
  final double hauteurMax;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints contraintes) {
      final TextDirection sens = Directionality.of(context);
      final double largeur = contraintes.maxWidth;
      // D'abord sans couper un nom compose a son trait d'union (la ligne se
      // coupe a l'espace) ; puis, si aucune taille ne le permet, en coupant
      // au trait d'union, jamais au milieu d'un mot.
      final String colle = insecableAuTrait(texte);
      for (final String variante in <String>{colle, texte}) {
        for (final TextStyle style in styles) {
          if (_tient(variante, style, sens, largeur)) {
            return Text(variante, style: style, maxLines: lignes);
          }
        }
      }
      // Au-dela, la plus petite taille sur autant de lignes qu'il faut.
      for (final String variante in <String>{colle, texte}) {
        if (_tient(variante, styles.last, sens, largeur, sansLimite: true)) {
          return Text(variante, style: styles.last);
        }
      }
      return Text(texte, style: styles.last);
    },
  );

  // Vrai si [variante] tient en [lignes] lignes (en autant qu'il faut si
  // [sansLimite]) et qu'aucun de ses morceaux
  // insecables n'est plus large que la ligne (sinon il serait coupe en son
  // milieu).
  bool _tient(
    String variante,
    TextStyle style,
    TextDirection sens,
    double largeur, {
    bool sansLimite = false,
  }) {
    final TextPainter mesure = TextPainter(
      text: TextSpan(text: variante, style: style),
      textDirection: sens,
      maxLines: sansLimite ? null : lignes,
    )..layout(maxWidth: largeur);
    bool tient =
        !mesure.didExceedMaxLines &&
        mesure.width <= largeur &&
        (sansLimite || mesure.height <= hauteurMax);
    mesure.dispose();
    for (final String morceau in variante.split(' ')) {
      if (!tient) break;
      final TextPainter m = TextPainter(
        text: TextSpan(text: morceau, style: style),
        textDirection: sens,
        maxLines: 1,
      )..layout();
      tient = m.width <= largeur;
      m.dispose();
    }
    return tient;
  }
}

/// La silhouette lointaine d'une mosquee (coupole sur tambour, deux petites
/// coupoles, deux minarets), posee au bas de la fiche, tres fondue : un rappel
/// discret que l'ecole enseigne le Coran (directeur, 13/12 : « tres fondu et
/// tres discret », sur les imprimables seulement, jamais dans l'application).
/// Dessinee en code : aucune image, aucun etre vivant.
class SilhouetteMosquee extends StatelessWidget {
  /// Cree la silhouette.
  const SilhouetteMosquee({required this.teinte, super.key});

  /// La teinte : a peine differente du fond, le texte garde son contraste.
  final AppColorPair teinte;

  /// La cle de la silhouette.
  static const Key cle = ValueKey<String>('fiche-silhouette-mosquee');

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      key: cle,
      painter: _PeintreMosquee(teinte: teinte),
      size: Size.infinite,
    ),
  );
}

class _PeintreMosquee extends CustomPainter {
  _PeintreMosquee({required this.teinte});

  final AppColorPair teinte;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Paint p = Paint()..color = teinte.background;
    final Path forme = Path()
      // La salle de priere.
      ..addRect(Rect.fromLTRB(0.20 * w, 0.66 * h, 0.80 * w, h))
      // Le tambour et la grande coupole, sa fleche.
      ..addRect(Rect.fromLTRB(0.36 * w, 0.52 * h, 0.64 * w, 0.67 * h))
      ..addArc(
        Rect.fromCenter(
          center: Offset(0.5 * w, 0.53 * h),
          width: 0.30 * w,
          height: 0.40 * h,
        ),
        math.pi,
        math.pi,
      )
      ..addRect(Rect.fromLTRB(0.496 * w, 0.24 * h, 0.504 * w, 0.34 * h))
      ..addOval(
        Rect.fromCircle(center: Offset(0.5 * w, 0.24 * h), radius: 0.008 * w),
      );
    // Les deux petites coupoles.
    for (final double x in <double>[0.29, 0.71]) {
      forme.addArc(
        Rect.fromCenter(
          center: Offset(x * w, 0.67 * h),
          width: 0.14 * w,
          height: 0.20 * h,
        ),
        math.pi,
        math.pi,
      );
    }
    // Les deux minarets : fut, balcon, toit pointu.
    for (final double x in <double>[0.10, 0.90]) {
      forme
        ..addRect(Rect.fromLTRB((x - 0.022) * w, 0.20 * h, (x + 0.022) * w, h))
        ..addRect(
          Rect.fromLTRB((x - 0.034) * w, 0.40 * h, (x + 0.034) * w, 0.43 * h),
        )
        ..addPath(
          Path()
            ..moveTo((x - 0.026) * w, 0.20 * h)
            ..lineTo(x * w, 0.06 * h)
            ..lineTo((x + 0.026) * w, 0.20 * h)
            ..close(),
          Offset.zero,
        );
    }
    canvas.drawPath(forme, p);
  }

  @override
  bool shouldRepaint(_PeintreMosquee ancien) => ancien.teinte != teinte;
}

/// La porte en arc du symbole du logo, telle que livree : le contour interieur
/// du second trace de `assets/brand/logo/violet/symbole-plein.svg` (ses
/// commandes 5 a 8, lues par [lireTraceSvg] dans [logoSymbole], jamais
/// redessinees), ramenee a l'origine. Sa boite : [largeurArc] x [hauteurArc]
/// unites du logo.
final Path cheminArcLogo = () {
  final List<CommandeTrace> c = lireTraceSvg(logoSymbole.traces[1]);
  // Le point de depart : la fin de la commande 4, au pied droit de l'arc.
  final List<double> depart = c[4].coordonnees;
  final double x0 = c[7].coordonnees[4];
  final double y0 = c[6].coordonnees[5];
  final Path p = Path()..moveTo(depart[4] - x0, depart[5] - y0);
  for (final CommandeTrace k in c.sublist(5, 9)) {
    final List<double> v = k.coordonnees;
    switch (k.nature) {
      case NatureCommande.ligne:
        p.lineTo(v[0] - x0, v[1] - y0);
      case NatureCommande.cubique:
        p.cubicTo(
          v[0] - x0,
          v[1] - y0,
          v[2] - x0,
          v[3] - y0,
          v[4] - x0,
          v[5] - y0,
        );
      case NatureCommande.deplacer ||
          NatureCommande.quadratique ||
          NatureCommande.fermer:
        break;
    }
  }
  return p..close();
}();

/// La largeur de l'arc, en unites du logo.
double get largeurArc => cheminArcLogo.getBounds().width;

/// La hauteur de l'arc, en unites du logo.
double get hauteurArc => cheminArcLogo.getBounds().height;

/// L'arc du logo a la taille [taille].
Path _arcA(Size taille) => cheminArcLogo.transform(
  (Matrix4.identity()..scaleByDouble(
        taille.width / largeurArc,
        taille.height / hauteurArc,
        1,
        1,
      ))
      .storage,
);

/// Le portrait de l'eleve dans la porte en arc du logo (directeur, 14/12 :
/// « l'avatar de la personne et l'arc du logo pour le branding ») : sa photo
/// quand elle existe, sinon ses initiales sur sa couleur, dans le meme arc,
/// par le composant d'avatar de l'application ([AvatarTile]). Un liseré fin
/// reprend le contour de l'arc. Aucun drapeau (decision du 03/12).
class AvatarArc extends StatelessWidget {
  /// Cree le portrait.
  const AvatarArc({
    required this.prenom,
    required this.hauteur,
    required this.lisere,
    this.personneId,
    this.photo,
    super.key,
  });

  /// Le prenom, source des initiales.
  final String prenom;

  /// L'identifiant du profil : la couleur stable de l'eleve sans photo.
  final String? personneId;

  /// La photo, ou `null` : les initiales.
  final ImageProvider? photo;

  /// La hauteur de l'arc ; sa largeur suit la proportion du logo.
  final double hauteur;

  /// La couleur du liseré.
  final Color lisere;

  /// La cle du portrait.
  static const Key cle = ValueKey<String>('fiche-avatar-arc');

  @override
  Widget build(BuildContext context) {
    final double largeur = hauteur * largeurArc / hauteurArc;
    final double diagonale = math.sqrt(largeur * largeur + hauteur * hauteur);
    final ImageProvider? image = photo;
    // La couleur de la personne, celle de ses miniatures sans photo, prise
    // dans la palette claire : la fiche est sur papier.
    final AppColorPair teinte = AppPaletteFiche.portrait.teintePersonne(
      (personneId ?? '').isEmpty ? prenom : personneId!,
    );
    // Le cercle d'initiales couvre tout l'arc : seule la porte s'en voit,
    // centree sur les initiales.
    final Widget initiales = OverflowBox(
      maxWidth: diagonale,
      maxHeight: diagonale,
      // La palette claire, quel que soit le theme de l'ecran : la fiche est
      // sur papier (et une image exportee ne suit pas le theme).
      child: Theme(
        data: Theme.of(context).copyWith(
          extensions: <ThemeExtension<dynamic>>[AppPaletteFiche.portrait],
        ),
        child: AvatarTile(prenom: prenom, diametre: diagonale, teinte: teinte),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        key: cle,
        width: largeur,
        height: hauteur,
        child: CustomPaint(
          foregroundPainter: _PeintreLisere(couleur: lisere),
          child: ClipPath(
            clipper: const _DecoupeArc(),
            child: image != null
                ? Image(
                    image: image,
                    fit: BoxFit.cover,
                    width: largeur,
                    height: hauteur,
                    gaplessPlayback: true,
                    // En echec, les initiales (jamais une icone d'erreur).
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        initiales,
                  )
                : initiales,
          ),
        ),
      ),
    );
  }
}

class _DecoupeArc extends CustomClipper<Path> {
  const _DecoupeArc();

  @override
  Path getClip(Size size) => _arcA(size);

  @override
  bool shouldReclip(_DecoupeArc oldClipper) => false;
}

class _PeintreLisere extends CustomPainter {
  const _PeintreLisere({required this.couleur});

  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    _arcA(size),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = couleur,
  );

  @override
  bool shouldRepaint(_PeintreLisere old) => old.couleur != couleur;
}

/// Le petit arc du logo, en trait, devant le titre d'une section : le repere
/// de la marque, a la hauteur d'une majuscule.
class RepereArc extends StatelessWidget {
  /// Cree le repere.
  const RepereArc({required this.couleur, required this.hauteur, super.key});

  /// Sa couleur.
  final Color couleur;

  /// Sa hauteur.
  final double hauteur;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(hauteur * largeurArc / hauteurArc, hauteur),
      painter: _PeintreLisere(couleur: couleur),
    ),
  );
}
