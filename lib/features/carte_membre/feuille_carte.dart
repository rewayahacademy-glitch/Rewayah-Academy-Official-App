// La feuille A4 de l'impression : les deux faces de la carte a leur taille
// reelle, cote a cote, a decouper, plier et coller. Le pli passe entre les deux
// portes. Un trait de 5 cm dit si l'imprimante a garde la taille.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/documents/carte_membre.dart';
import '../../core/documents/format_page.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/brand_logo.dart';
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';
import 'dessin_carte.dart';
import 'textes_carte.dart';

/// La feuille a decouper.
class FeuilleCarte extends StatelessWidget {
  /// Cree la feuille.
  const FeuilleCarte({
    required this.faits,
    required this.textes,
    this.photo,
    super.key,
  });

  /// Les faits imprimes.
  final FaitsCarte faits;

  /// Les mots, dans la langue de la carte.
  final Traductions textes;

  /// La photo, deja decodee.
  final ui.Image? photo;

  /// Le papier.
  static const FormatPage format = FormatPage.a4;

  /// La cle des deux faces.
  static const Key cleFaces = ValueKey<String>('feuille-carte-faces');

  static double _mm(double mm) => mm * format.unitesParMm;

  /// Le fond deborde de 2 mm hors des reperes : une coupe un peu large ne
  /// laisse pas de filet blanc.
  static final double _debord = _mm(2);

  @override
  Widget build(BuildContext context) {
    final bool arabe = faits.langue == LangueCarte.ar;
    final StylesCarte s = StylesCarte(arabe: arabe);
    final k = textes.carteMembre.feuille;
    const double marge = AppSpacing.respiration;
    final TextStyle encre = AppPaletteFiche.papier.applyTo(s.corps(28));
    final Size face = Size(
      _mm(FormatPage.carte.largeurMm),
      _mm(FormatPage.carte.hauteurMm),
    );
    Widget reduite(Widget w) => SizedBox.fromSize(
      size: face,
      child: FittedBox(child: w),
    );
    return Directionality(
      textDirection: arabe ? TextDirection.rtl : TextDirection.ltr,
      child: ColoredBox(
        color: AppPaletteFiche.papier.background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const FrisePortes(hauteur: EntetePapier.frise, marge: marge),
            Padding(
              padding: const EdgeInsets.all(marge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const LogoCale(hauteur: 88, fond: FondLogo.page),
                  Ecart.vTitreEcran,
                  Text(
                    k.titre,
                    style: AppPaletteFiche.papier.applyTo(s.titre(48)),
                  ),
                ],
              ),
            ),
            Ecart.vRespiration,
            Center(
              child: CustomPaint(
                painter: _Reperes(face: face, debord: _debord),
                child: ColoredBox(
                  color: RobeCarte.de(faits.espace).fond.background,
                  child: Padding(
                    padding: EdgeInsets.all(_debord),
                    child: Row(
                      key: cleFaces,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        reduite(
                          RectoCarte(
                            faits: faits,
                            textes: textes,
                            photo: photo,
                          ),
                        ),
                        reduite(VersoCarte(faits: faits, textes: textes)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Ecart.vRespiration,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: marge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Ecart.vXl,
                  for (final (int i, String etape) in <String>[
                    k.decouper,
                    k.plier,
                    k.coller,
                  ].indexed) ...<Widget>[
                    Text('${i + 1}. $etape', style: encre),
                    Ecart.vSm,
                  ],
                  Ecart.vSection,
                  CustomPaint(
                    size: Size(_mm(50), AppSpacing.lg),
                    painter: _Regle(),
                  ),
                  Ecart.vSm,
                  Text(k.regle, style: encre),
                ],
              ),
            ),
            const Spacer(),
            PiedMedaillon(
              fond: AppPaletteFiche.papier,
              mention: mentionCarte(textes),
              styleReseaux: StylesCarte.latin(22),
              styleMention: s.corps(20),
            ),
          ],
        ),
      ),
    );
  }
}

/// Le fond qui deborde, les reperes de coupe aux quatre coins, et le pli.
class _Reperes extends CustomPainter {
  _Reperes({required this.face, required this.debord});

  final Size face;
  final double debord;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint trait = Paint()
      ..color = AppPaletteFiche.papier.onBackground
      ..strokeWidth = 1;
    final Rect coupe = Rect.fromLTWH(
      debord,
      debord,
      2 * face.width,
      face.height,
    );
    const double ecart = AppSpacing.lg;
    const double longueur = AppSpacing.xxl;
    for (final double x in <double>[coupe.left, coupe.right]) {
      canvas
        ..drawLine(Offset(x, -ecart), Offset(x, -ecart - longueur), trait)
        ..drawLine(
          Offset(x, size.height + ecart),
          Offset(x, size.height + ecart + longueur),
          trait,
        );
    }
    for (final double y in <double>[coupe.top, coupe.bottom]) {
      canvas
        ..drawLine(Offset(-ecart, y), Offset(-ecart - longueur, y), trait)
        ..drawLine(
          Offset(size.width + ecart, y),
          Offset(size.width + ecart + longueur, y),
          trait,
        );
    }
    // Le pli : deux traits pointilles, hors de la carte.
    for (int i = 0; i < 4; i++) {
      final double d = ecart + i * AppSpacing.sm;
      canvas
        ..drawLine(
          Offset(coupe.center.dx, -d),
          Offset(coupe.center.dx, -d - AppSpacing.xs),
          trait,
        )
        ..drawLine(
          Offset(coupe.center.dx, size.height + d),
          Offset(coupe.center.dx, size.height + d + AppSpacing.xs),
          trait,
        );
    }
  }

  @override
  bool shouldRepaint(_Reperes ancien) =>
      ancien.face != face || ancien.debord != debord;
}

/// Un trait de 5 cm, ses deux bouts marques.
class _Regle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint trait = Paint()
      ..color = AppPaletteFiche.papier.onBackground
      ..strokeWidth = 2;
    final double y = size.height / 2;
    canvas
      ..drawLine(Offset(0, y), Offset(size.width, y), trait)
      ..drawLine(Offset.zero, Offset(0, size.height), trait)
      ..drawLine(Offset(size.width, 0), Offset(size.width, size.height), trait);
  }

  @override
  bool shouldRepaint(_Regle ancien) => false;
}
