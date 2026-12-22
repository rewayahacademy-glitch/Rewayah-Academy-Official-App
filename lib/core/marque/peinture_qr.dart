import 'package:flutter/rendering.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../widgets/brand_logo.dart' show cheminDepuisTrace;
import 'logo_traces.g.dart';

/// Le QR d'un lien public de l'academie, l'icone du logo en son centre
/// (directeur, 22/12/2026 : « si les qr code peut afficher le logo (icone) tant
/// mieux »).
///
/// L'icone prend une fenetre blanche de modules entiers, moins de 8 % du dessin ;
/// le code est ecrit au niveau de correction Q (un quart du dessin peut
/// manquer) : plus haut, les modules seraient plus fins et se liraient de moins
/// loin. Le symbole est peint depuis les traces du logo, jamais redessine.
///
/// Pour un lien public seulement : un code d'appairage ou de double verification
/// reste nu.
class PeintreQrMarque extends CustomPainter {
  /// Cree le peintre de [code].
  PeintreQrMarque({
    required this.code,
    required this.fond,
    required this.encre,
    required this.icone,
  });

  /// Le code de [donnee], au niveau de correction que demande l'icone ; `null`
  /// quand elle est trop longue pour un QR.
  static QrCode? codeDe(String donnee) {
    final QrValidationResult lu = QrValidator.validate(
      data: donnee,
      errorCorrectionLevel: QrErrorCorrectLevel.Q,
    );
    return lu.isValid ? lu.qrCode : null;
  }

  /// Le code.
  final QrCode code;

  /// Le blanc du code.
  final Color fond;

  /// L'encre des modules.
  final Color encre;

  /// La couleur du symbole.
  final Color icone;

  /// Les modules que prend la fenetre d'un code de [modules] : un nombre impair,
  /// comme lui, un quart du cote environ.
  static int fenetre(int modules) => 2 * (modules * 0.135).floor() + 1;

  /// Le symbole dans sa fenetre : un quart de sa hauteur reste libre autour.
  static const double _symbole = 1 / 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    QrPainter.withQr(
      qr: code,
      gapless: true,
      eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: encre),
      dataModuleStyle: QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: encre,
      ),
    ).paint(canvas, size);
    // La fenetre tombe juste sur la grille : `qr_flutter` arrondit un module au
    // demi-point et centre le dessin.
    final double module =
        (size.width / code.moduleCount * 2).roundToDouble() / 2;
    final Offset centre = size.center(Offset.zero);
    final double cote = fenetre(code.moduleCount) * module;
    canvas.drawRect(
      Rect.fromCenter(center: centre, width: cote, height: cote),
      Paint()..color = fond,
    );
    final double echelle = cote * _symbole / logoSymbole.hauteur;
    canvas
      ..save()
      ..translate(
        centre.dx - logoSymbole.largeur * echelle / 2,
        centre.dy - logoSymbole.hauteur * echelle / 2,
      )
      ..scale(echelle);
    final Paint peinture = Paint()
      ..color = icone
      ..isAntiAlias = true;
    for (final String trace in logoSymbole.traces) {
      canvas.drawPath(
        cheminDepuisTrace(trace, pairImpair: logoSymbole.pairImpair),
        peinture,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PeintreQrMarque ancien) =>
      ancien.code != code ||
      ancien.fond != fond ||
      ancien.encre != encre ||
      ancien.icone != icone;
}
