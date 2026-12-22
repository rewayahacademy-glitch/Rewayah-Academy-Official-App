// Le rendu d'une page hors de l'ecran : Flutter la peint avec les polices, le
// logo et le sens de lecture de l'application, sans la montrer. Le PDF,
// l'impression et le partage sortent donc du meme dessin que l'apercu, au
// pixel pres, sur tous les appareils.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Une page peinte : ses pixels, sur fond blanc, prets pour un PDF ou un PNG.
class PagePeinte {
  /// Cree la page. [image] appartient a la page : [fermer] la rend.
  PagePeinte(this.image);

  /// L'image peinte.
  final ui.Image image;

  /// La largeur, en pixels.
  int get largeur => image.width;

  /// La hauteur, en pixels.
  int get hauteur => image.height;

  /// Le PNG de la page.
  Future<Uint8List> enPng() async {
    final ByteData? octets = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (octets == null) throw StateError('page non encodee');
    return octets.buffer.asUint8List(
      octets.offsetInBytes,
      octets.lengthInBytes,
    );
  }

  /// Les pixels rouge, vert, bleu, ligne par ligne. Un PDF n'a pas de fond : ce
  /// qui serait transparent est pose sur du blanc.
  Future<Uint8List> enRvb() async {
    final ByteData? octets = await image.toByteData();
    if (octets == null) throw StateError('page non lue');
    final Uint8List rgba = octets.buffer.asUint8List(
      octets.offsetInBytes,
      octets.lengthInBytes,
    );
    final Uint8List rvb = Uint8List(largeur * hauteur * 3);
    // `rawRgba` est premultiplie : couleur + blanc * (1 - alpha).
    for (int i = 0, j = 0; j < rvb.length; i += 4, j += 3) {
      final int blanc = 255 - rgba[i + 3];
      rvb[j] = rgba[i] + blanc;
      rvb[j + 1] = rgba[i + 1] + blanc;
      rvb[j + 2] = rgba[i + 2] + blanc;
    }
    return rvb;
  }

  /// Rend la memoire de l'image.
  void fermer() => image.dispose();
}

/// Peint [page] a sa taille propre [taille], a [echelle] pixels par unite, dans
/// le sens [sens].
typedef PeindrePage = Future<PagePeinte> Function(
  Widget page, {
  required Size taille,
  required double echelle,
  required TextDirection sens,
});

/// Le rendu reel. L'arbre est monte, dispose et peint en une fois, sans jamais
/// etre attache a l'ecran : les images de [page] doivent deja etre decodees
/// (`RawImage`) et ses polices chargees.
Future<PagePeinte> peindrePageHorsEcran(
  Widget page, {
  required Size taille,
  required double echelle,
  required TextDirection sens,
}) async {
  final RenderRepaintBoundary toile = RenderRepaintBoundary();
  final RenderView vue = RenderView(
    view: WidgetsBinding.instance.platformDispatcher.views.first,
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints.tight(taille),
      physicalConstraints: BoxConstraints.tight(taille),
    ),
    child: toile,
  );
  final PipelineOwner chaine = PipelineOwner()..rootNode = vue;
  final FocusManager focus = FocusManager();
  final BuildOwner atelier = BuildOwner(focusManager: focus);
  vue.prepareInitialFrame();
  final RenderObjectToWidgetElement<RenderBox>
  racine = RenderObjectToWidgetAdapter<RenderBox>(
    container: toile,
    child: Directionality(
      textDirection: sens,
      // Un papier ne suit ni la taille de texte ni la densite de l'appareil.
      child: MediaQuery(
        data: MediaQueryData(size: taille),
        child: DefaultTextStyle(
          style: const TextStyle(decoration: TextDecoration.none),
          child: page,
        ),
      ),
    ),
  ).attachToRenderTree(atelier);
  try {
    atelier
      ..buildScope(racine)
      ..finalizeTree();
    chaine
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();
    return PagePeinte(await toile.toImage(pixelRatio: echelle));
  } finally {
    // Demonter l'arbre : ses etats, ses minuteries et ses images partent avec.
    RenderObjectToWidgetAdapter<RenderBox>(container: toile)
        .attachToRenderTree(atelier, racine);
    atelier
      ..buildScope(racine)
      ..finalizeTree();
    chaine.rootNode = null;
    vue.dispose();
    chaine.dispose();
    focus.dispose();
  }
}

/// Le rendu employe par l'application.
final Provider<PeindrePage> peindrePageProvider = Provider<PeindrePage>(
  (Ref _) => peindrePageHorsEcran,
);
