// LOT 7 : le rendu d'une fiche en image. La fiche est peinte par Flutter, puis
// lue en PNG a l'echelle de son export (`FeuilleFiche.echelleExport`,
// `StoryFiche.echelleExport`). Aucun serveur n'intervient : rien ne s'ecrit,
// rien ne se compte.
//
// Dependance injectable, comme `rendu_carte.dart` : sous `flutter test`,
// `toImage` ne rend la main que dans `tester.runAsync`.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lit en PNG, a [echelle] pixels par point, la fiche que porte la
/// `RepaintBoundary` de [cle].
typedef RenduFiche = Future<Uint8List> Function(GlobalKey cle, double echelle);

/// Le rendu reel : la bordure de repeinture est lue a sa taille propre, quelle
/// que soit l'echelle a laquelle l'ecran l'affiche en apercu.
Future<Uint8List> rendreFicheEnPng(GlobalKey cle, double echelle) async {
  final RenderObject? objet = cle.currentContext?.findRenderObject();
  if (objet is! RenderRepaintBoundary) {
    throw StateError('La fiche n\'est pas encore peinte.');
  }
  final ui.Image image = await objet.toImage(pixelRatio: echelle);
  try {
    final ByteData? donnees = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (donnees == null) {
      throw StateError('La fiche n\'a pas pu etre encodee.');
    }
    return donnees.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// Le rendu employe par la page.
final Provider<RenduFiche> renduFicheProvider = Provider<RenduFiche>(
  (Ref _) => rendreFicheEnPng,
);
