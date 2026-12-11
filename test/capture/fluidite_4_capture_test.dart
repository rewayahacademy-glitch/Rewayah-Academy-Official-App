// FLUIDITE-4 : captures R3 de l'avatar sans clignotement, aux trois moments
// du chargement d'une photo (attente, milieu du fondu, photo posee). Jamais
// sans `CAPTURE_DIR` (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/FLUIDITE-4 \
//     flutter test test/capture/fluidite_4_capture_test.dart

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';

import 'outil_capture.dart';

class _ImageDifferee extends ImageProvider<_ImageDifferee> {
  _ImageDifferee();

  final Completer<ImageInfo> completer = Completer<ImageInfo>();

  @override
  Future<_ImageDifferee> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_ImageDifferee>(this);

  @override
  ImageStreamCompleter loadImage(_ImageDifferee key, ImageDecoderCallback _) =>
      OneFrameImageStreamCompleter(completer.future);
}

/// Une photo de test sans visage : un degrade de deux teintes unies.
Future<ui.Image> _photo() async {
  final ui.PictureRecorder enregistreur = ui.PictureRecorder();
  final Canvas toile = Canvas(enregistreur);
  toile.drawRect(
    const Rect.fromLTWH(0, 0, 64, 64),
    Paint()..color = const Color(0xFF6B8F71),
  );
  toile.drawCircle(
    const Offset(32, 26),
    14,
    Paint()..color = const Color(0xFFE8D5B9),
  );
  toile.drawRect(
    const Rect.fromLTWH(10, 44, 44, 20),
    Paint()..color = const Color(0xFF3D5A80),
  );
  return enregistreur.endRecording().toImage(64, 64);
}

void main() {
  group('Capture : FLUIDITE-4', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('412', const Size(412, 300)),
      ('1280', const Size(1280, 300)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String suffixe = '${l}_${mode.name}';
        testWidgets('fluidite4_$suffixe', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          final List<_ImageDifferee> images = <_ImageDifferee>[
            for (int i = 0; i < 3; i++) _ImageDifferee(),
          ];
          await tester.pumpWidget(
            hoteCapture(
              Scaffold(
                body: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.xxl,
                    children: <Widget>[
                      AvatarTile(
                        prenom: 'Hafsa Benali',
                        diametre: AppAvatar.petit,
                        imageDeTest: images[0],
                      ),
                      AvatarTile(
                        prenom: 'Hafsa Benali',
                        imageDeTest: images[1],
                      ),
                      AvatarTile(
                        prenom: 'Hafsa Benali',
                        diametre: AppAvatar.grand,
                        imageDeTest: images[2],
                      ),
                    ],
                  ),
                ),
              ),
              themeMode: mode,
            ),
          );
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'fluidite4_1_attente_$suffixe')}',
          );
          final ui.Image photo = (await tester.runAsync(_photo))!;
          await tester.runAsync(() async {
            for (final _ImageDifferee i in images) {
              i.completer.complete(ImageInfo(image: photo.clone()));
            }
            await Future<void>.delayed(Duration.zero);
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 48));
          debugPrint(
            'PNG ${await capturer(tester, 'fluidite4_2_fondu_$suffixe')}',
          );
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'fluidite4_3_photo_$suffixe')}',
          );
        });
      }
    }
  });
}
