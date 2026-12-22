import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart' show QrCode;

import '../../core/marque/peinture_qr.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/widgets/brand_logo.dart';

/// Le QR de [adresse] en PNG, aux [couleurs] du QR (noir sur blanc dans les deux
/// thèmes), avec sa marge de silence, assez grand pour une affiche.
Future<Uint8List> imageQr(Uri adresse, AppColorPair couleurs) async {
  const double cote = 1200;
  const double marge = 120;
  final ui.PictureRecorder enregistreur = ui.PictureRecorder();
  final Canvas toile = Canvas(enregistreur)
    ..drawRect(
      const Rect.fromLTWH(0, 0, cote, cote),
      Paint()..color = couleurs.background,
    )
    ..translate(marge, marge);
  final QrCode? code = PeintreQrMarque.codeDe(adresse.toString());
  if (code == null) throw StateError('adresse trop longue pour un QR');
  PeintreQrMarque(
    code: code,
    fond: couleurs.background,
    encre: couleurs.onBackground,
    icone: BrandLogo.couleur(FondLogo.page),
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
