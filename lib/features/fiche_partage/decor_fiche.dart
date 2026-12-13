// LOT 7 : les formes des affiches reprises sur les fiches (competence
// `affiches-rewayah`, sections A.7 et D.6 a D.8) : le pied de page a
// medaillon, le billet a encoches qui porte le QR, la bande lavande de la
// situation. Aucune forme banale, aucun degrade, aucune ombre, aucune bordure
// d'un seul cote (DECISION-ANTI-GENERIQUE-2026-12-03).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/brand_logo.dart';

/// Le pied de page a medaillon : une bande violet profond sur toute la
/// largeur, et, a cheval sur son bord haut, un cercle parfait qui porte le
/// symbole blanc, cerne d'un anneau de la couleur du fond de la fiche.
class PiedMedaillon extends StatelessWidget {
  /// Cree le pied de page.
  const PiedMedaillon({
    required this.fond,
    required this.hauteurBande,
    required this.child,
    super.key,
  });

  /// La couleur du fond de la fiche, au-dessus du pied : celle de l'anneau.
  final AppColorPair fond;

  /// La hauteur de la bande, sous le medaillon.
  final double hauteurBande;

  /// Ce que porte la bande (la mention legale), centre sous le medaillon.
  final Widget child;

  /// Le rayon du cercle du medaillon.
  static const double rayon = 20;

  /// L'epaisseur de l'anneau.
  static const double anneau = 4;

  /// La hauteur du medaillon qui depasse au-dessus de la bande.
  static const double depassement = rayon + anneau + 2;

  /// La hauteur du symbole dans le cercle (zone de protection comprise dans
  /// le composant du logo).
  static const double hauteurSymbole = BrandLogo.minimumSymbole;

  /// La cle du pied de page.
  static const Key cle = ValueKey<String>('fiche-pied-medaillon');

  @override
  Widget build(BuildContext context) => SizedBox(
    key: cle,
    height: depassement + hauteurBande,
    width: double.infinity,
    child: Stack(
      children: <Widget>[
        Positioned.fill(
          child: CustomPaint(painter: _PeintreMedaillon(fond: fond)),
        ),
        const PositionedDirectional(
          top:
              depassement -
              2 -
              hauteurSymbole * (0.5 + BrandLogo.zoneProtection),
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
          top: depassement + rayon - anneau,
          start: AppSpacing.xxl,
          end: AppSpacing.xxl,
          bottom: AppSpacing.sm,
          child: Center(child: child),
        ),
      ],
    ),
  );
}

class _PeintreMedaillon extends CustomPainter {
  _PeintreMedaillon({required this.fond});

  final AppColorPair fond;

  @override
  void paint(Canvas canvas, Size size) {
    const double bande = PiedMedaillon.depassement;
    final Paint profond = Paint()
      ..color = AppPaletteFiche.violetProfond.background;
    canvas.drawRect(Rect.fromLTRB(0, bande, size.width, size.height), profond);
    final Offset centre = Offset(size.width / 2, bande - 2);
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
          SizedBox(
            width: talon,
            child: Center(
              child: DecoratedBox(
                key: cleQr,
                decoration: AppPaletteFiche.papier.decoration(
                  borderRadius: AppRadius.arrondiXs,
                ),
                child: Padding(
                  // La zone de silence du QR : 12 points de blanc.
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: QrImageView(
                    data: lien.toString(),
                    padding: EdgeInsets.zero,
                    size: coteQr,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    backgroundColor: AppPaletteFiche.papier.background,
                    eyeStyle: QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: AppPaletteFiche.papier.onBackground,
                    ),
                    dataModuleStyle: QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: AppPaletteFiche.papier.onBackground,
                    ),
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
  const BandeSituation({required this.texte, required this.style, super.key});

  /// Le mot de la situation.
  final String texte;

  /// Son style (encre sur lavande).
  final TextStyle style;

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
        decoration: AppPaletteFiche.lavande.decoration(),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.xl,
            AppSpacing.xs,
          ),
          child: Text(
            texte,
            key: cle,
            style: AppPaletteFiche.lavande.applyTo(style),
          ),
        ),
      ),
    );
  }
}
