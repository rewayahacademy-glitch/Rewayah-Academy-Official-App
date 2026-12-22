import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/app_palette.dart';

/// Le QR de [adresse] en PNG, noir sur blanc avec sa marge de silence, assez
/// grand pour une affiche.
Future<Uint8List> imageQr(Uri adresse) async {
  const double cote = 1200;
  const double marge = 120;
  final couleurs = AppPalette.claire().contenuQr;
  final ui.PictureRecorder enregistreur = ui.PictureRecorder();
  final Canvas toile = Canvas(enregistreur)
    ..drawRect(
      const Rect.fromLTWH(0, 0, cote, cote),
      Paint()..color = couleurs.background,
    )
    ..translate(marge, marge);
  QrPainter(
    data: adresse.toString(),
    version: QrVersions.auto,
    errorCorrectionLevel: QrErrorCorrectLevel.Q,
    eyeStyle: QrEyeStyle(
      eyeShape: QrEyeShape.square,
      color: couleurs.onBackground,
    ),
    dataModuleStyle: QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: couleurs.onBackground,
    ),
  ).paint(toile, const Size.square(cote - 2 * marge));
  final ui.Image image = await enregistreur.endRecording().toImage(
    cote.toInt(),
    cote.toInt(),
  );
  final ByteData? octets = await image.toByteData(
    format: ui.ImageByteFormat.png,
  );
  image.dispose();
  if (octets == null) throw StateError('QR sans octets');
  return octets.buffer.asUint8List();
}
