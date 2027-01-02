// La couverture du Coran quand son image n'est pas la (directeur, 02/01/2027 :
// l'ancien dessin ne doit plus s'entrevoir). Une rangee par cas : l'image arrive
// encore, elle ne vient pas, elle est la ; une colonne par taille de
// l'application (carte du cours, accueil, Interface guidee, Bibliotheque).
// Saute sans CAPTURE_DIR.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui show Codec;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/widgets/couverture_support.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';

import 'outil_capture.dart';

/// Une image qui n'arrive jamais.
class _EnChemin extends ImageProvider<_EnChemin> {
  const _EnChemin();

  @override
  Future<_EnChemin> obtainKey(ImageConfiguration _) =>
      SynchronousFuture<_EnChemin>(this);

  @override
  ImageStreamCompleter loadImage(_EnChemin _, ImageDecoderCallback _) =>
      MultiFrameImageStreamCompleter(
        codec: Completer<ui.Codec>().future,
        scale: 1,
      );
}

void main() {
  group('Capture : le Coran sans son image', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (String nom, ImageProvider Function(String)? source)
        in <(String, ImageProvider Function(String)?)>[
          ('image-en-attente', (String _) => const _EnChemin()),
          ('image-absente', null),
          (
            'image-arrivee',
            (String chemin) => FileImage(File('web/livres/$chemin')),
          ),
        ]) {
      testWidgets(nom, (WidgetTester tester) async {
        ImageDuSite.imageDesTests = source;
        addTearDown(() => ImageDuSite.imageDesTests = null);
        fixerVueCapture(tester, const Size(620, 300), 2);
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 20,
                  children: <Widget>[
                    for (final double largeur in const <double>[
                      64,
                      98,
                      146,
                      190,
                    ])
                      SizedBox(
                        width: largeur,
                        child: const CouvertureSupport(
                          titre: 'Le Coran',
                          couverture: CouvertureRessource.coran(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        for (int i = 0; i < 8; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        await capturer(tester, 'coran-$nom');
      });
    }
  });
}
