// H7 (17/12/2026, directeur : « des lignes qui traversent l'ecran [...] très
// fines, comme s'il y avait un contenu en dessous qui se bat avec la premiere
// couche ») : le filet d'une carte a lignes reparaissait en trait fin sous une
// ligne a fond plein, a chaque position du defilement ou la ligne ne tombait
// pas juste sur un pixel (rapport de pixels 2,625 ou 2,75). [FondDeLigne]
// couvre le pixel partage ; ce test le mesure sur l'image rendue, et verifie
// que rien ne change a l'arret quand la ligne tombe juste.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/widgets/carte_lignes.dart';
import 'package:rewayah_academy/core/widgets/setting_row.dart';

import '../../support/harnais.dart';

/// La hauteur d'une ligne d'essai.
const double _hauteur = 56;

/// Trois lignes a fond plein dans une carte, decalees de [decalage] points
/// depuis le haut de la capture ; [commun] : le fond par [FondDeLigne], sinon
/// par un `ColoredBox` (le rendu d'avant H7).
Widget _carte({
  required GlobalKey cle,
  required double decalage,
  required bool commun,
}) => Builder(
  builder: (BuildContext context) {
    final Color fond = AppPalette.of(context).surfaceRaised.background;
    Widget ligne() => commun
        ? FondDeLigne(
            couleur: fond,
            child: const SizedBox(height: _hauteur),
          )
        : ColoredBox(
            color: fond,
            child: const SizedBox(height: _hauteur),
          );
    return Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: cle,
        child: SizedBox(
          width: 300,
          child: Padding(
            padding: EdgeInsets.only(top: decalage),
            child: CarteLignes(lignes: <Widget>[ligne(), ligne(), ligne()]),
          ),
        ),
      ),
    );
  },
);

/// L'ecart le plus fort, sur la colonne du milieu et loin des bords de la
/// carte, entre un pixel et la couleur du fond des lignes.
Future<int> _ecartMax(
  WidgetTester tester,
  GlobalKey cle,
  double ratio,
  double decalage,
) async {
  final RenderRepaintBoundary rendu =
      cle.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final (ui.Image, ByteData) lu = (await tester.runAsync(() async {
    final ui.Image image = await rendu.toImage(pixelRatio: ratio);
    final ByteData octets = (await image.toByteData())!;
    return (image, octets);
  }))!;
  final (ui.Image image, ByteData octets) = lu;
  final Color fond = AppPalette.of(cle.currentContext!)
      .surfaceRaised
      .background;
  final int x = image.width ~/ 2;
  // De la premiere ligne a la derniere, sans les bords haut et bas de la
  // carte (son propre filet).
  final int debut = ((decalage + 8) * ratio).ceil();
  final int fin = ((decalage + 3 * _hauteur - 8) * ratio).floor();
  int pire = 0;
  for (int y = debut; y <= fin; y++) {
    final int i = (y * image.width + x) * 4;
    final int r = octets.getUint8(i);
    final int g = octets.getUint8(i + 1);
    final int b = octets.getUint8(i + 2);
    final int e = <int>[
      (r - (fond.r * 255).round()).abs(),
      (g - (fond.g * 255).round()).abs(),
      (b - (fond.b * 255).round()).abs(),
    ].reduce((int a, int c) => a > c ? a : c);
    if (e > pire) pire = e;
  }
  image.dispose();
  return pire;
}

void main() {
  testWidgets('le fond deborde d un pixel physique apres un filet, jamais '
      'en premiere ligne ni hors d une carte', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      hote(
        Column(
          children: <Widget>[
            CarteLignes(
              lignes: <Widget>[
                for (int i = 0; i < 3; i++)
                  FondDeLigne(
                    key: ValueKey<int>(i),
                    couleur: const Color(0xFFFFFFFF),
                    child: const SizedBox(height: _hauteur),
                  ),
              ],
            ),
            const FondDeLigne(
              key: ValueKey<String>('seule'),
              couleur: Color(0xFFFFFFFF),
              child: SizedBox(height: _hauteur),
            ),
          ],
        ),
      ),
    );
    double debord(Key cle) =>
        tester.renderObject<RenderFondDeLigne>(find.byKey(cle)).debord;
    expect(debord(const ValueKey<int>(0)), 0);
    expect(debord(const ValueKey<int>(1)), closeTo(1 / 2.625, 1e-9));
    expect(debord(const ValueKey<int>(2)), closeTo(1 / 2.625, 1e-9));
    expect(debord(const ValueKey<String>('seule')), 0);
  });

  testWidgets('SettingRow a plat dans une carte : le meme fond commun', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hote(
        const CarteLignes(
          lignes: <Widget>[
            SettingRow(title: 'Un'),
            SettingRow(title: 'Deux'),
          ],
        ),
      ),
    );
    expect(find.byType(FondDeLigne), findsNWidgets(2));
  });

  for (final double ratio in <double>[2.625, 2.75]) {
    testWidgets('a $ratio, le filet ne reparait plus sous une ligne pleine '
        'placee entre deux pixels', (WidgetTester tester) async {
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      // Un decalage qui ne tombe pas juste sur un pixel physique, comme une
      // position quelconque du defilement.
      const double decalage = 0.3;
      final GlobalKey avant = GlobalKey();
      await tester.pumpWidget(
        hote(_carte(cle: avant, decalage: decalage, commun: false)),
      );
      final int ecartAvant = await _ecartMax(tester, avant, ratio, decalage);

      final GlobalKey apres = GlobalKey();
      await tester.pumpWidget(
        hote(_carte(cle: apres, decalage: decalage, commun: true)),
      );
      final int ecartApres = await _ecartMax(tester, apres, ratio, decalage);

      // Avant : le filet se voit (le trait fugitif) ; apres : rien.
      expect(ecartAvant, greaterThan(2), reason: 'le trait d avant H7');
      expect(ecartApres, lessThanOrEqualTo(1));
    });
  }

  testWidgets('a l arret, ligne tombee juste : la meme image qu avant', (
    WidgetTester tester,
  ) async {
    // Rapport 1, positions entieres : le filet etait deja cache ; le fond
    // commun ne change aucun pixel.
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GlobalKey avant = GlobalKey();
    await tester.pumpWidget(
      hote(_carte(cle: avant, decalage: 0, commun: false)),
    );
    final RenderRepaintBoundary rAvant =
        avant.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ByteData imageAvant = (await tester.runAsync(() async {
      final ui.Image i = await rAvant.toImage();
      final ByteData o = (await i.toByteData())!;
      i.dispose();
      return o;
    }))!;
    final GlobalKey apres = GlobalKey();
    await tester.pumpWidget(
      hote(_carte(cle: apres, decalage: 0, commun: true)),
    );
    final RenderRepaintBoundary rApres =
        apres.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ByteData imageApres = (await tester.runAsync(() async {
      final ui.Image i = await rApres.toImage();
      final ByteData o = (await i.toByteData())!;
      i.dispose();
      return o;
    }))!;
    expect(
      imageApres.buffer.asUint8List(),
      orderedEquals(imageAvant.buffer.asUint8List()),
    );
  });
}
