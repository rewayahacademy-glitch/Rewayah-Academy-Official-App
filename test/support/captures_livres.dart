// Les captures des livres de classe : la vraie application, les vraies polices,
// les vraies couvertures du depot, a double densite. La vue garde sa taille
// logique : la mise en page est celle que le test vient de verifier.
//
// Rien ne se passe sans `CAPTURE_DIR` : ni image, ni couverture chargee.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couvertures_livres.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';

import '../capture/outil_capture.dart';

/// A appeler dans `setUpAll` : les couvertures du depot, au lieu du reseau.
void vraiesCouverturesPourCapturer() {
  if (dossierCapture == null) return;
  ImageLivre.imageDesTests = (CouvertureLivre c) =>
      FileImage(File('web/livres/couvertures/${c.fichier}'));
  addTearDown(() => ImageLivre.imageDesTests = null);
}

/// L'ecran entier, dans `CAPTURE_DIR/<nom>.png`.
Future<void> capturerLivre(WidgetTester tester, String nom) async {
  if (dossierCapture == null) return;
  final double densite = tester.view.devicePixelRatio;
  final ui.Size taille = tester.view.physicalSize;
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = taille * (2 / densite);
  // Le disque se lit hors du temps simule : on alterne les deux.
  for (int i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
  final OffsetLayer couche =
      tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final ui.Rect tout = ui.Offset.zero & tester.view.physicalSize;
  final File fichier = File(cheminSortie(nom));
  await tester.runAsync(() async {
    final ui.Image image = await couche.toImage(tout);
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    await fichier.parent.create(recursive: true);
    await fichier.writeAsBytes(png!.buffer.asUint8List());
  });
  tester.view.devicePixelRatio = densite;
  tester.view.physicalSize = taille;
  await tester.pump();
}
