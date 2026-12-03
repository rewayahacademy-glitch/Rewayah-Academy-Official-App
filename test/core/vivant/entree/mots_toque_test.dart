// PE-F8 (defaut vu en production le 21/11/2026 : « pendant l'ecriture de sa
// phrase, un mot passe sur la toque de Praxis ») : aucun mot, a aucun instant
// de son vol de la bouche a sa place, ne recouvre la toque. Teste sur le
// chemin reel ([trajetMot]) et la geometrie reelle de la scene (telephone,
// ordinateur, page d'entree et ecrans pleins), pour des mots a toutes les
// places de la phrase.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_entree.dart';

void main() {
  final List<(String, Size, CadreScene, double, Rect)> cas =
      <(String, Size, CadreScene, double, Rect)>[
        (
          'telephone 390',
          const Size(390, 844),
          CadreScene.tel,
          844 * 0.42,
          Rect.zero,
        ),
        (
          'telephone 320',
          const Size(320, 568),
          CadreScene.tel,
          568 * 0.42,
          Rect.zero,
        ),
        (
          'telephone 412 plein',
          const Size(412, 915),
          CadreScene.telPlein,
          915,
          Rect.zero,
        ),
        (
          'ordinateur 1280',
          const Size(1280, 800),
          CadreScene.large,
          800,
          const Rect.fromLTWH(1280 - 448 - 64, 0, 448, 800),
        ),
        (
          'ordinateur 1440 plein',
          const Size(1440, 900),
          CadreScene.largePlein,
          900,
          Rect.zero,
        ),
      ];
  for (final (
        String nom,
        Size taille,
        CadreScene cadre,
        double haut,
        Rect carte,
      )
      in cas) {
    test('aucun mot ne passe sur la toque : $nom', () {
      final Theatre th = Theatre()
        ..geo = Geo(taille, cadre, false, haut, carte, cam: 1);
      th.px
        ..lnZ = th.geo.lnZ
        ..hc = th.geo.hc
        ..placer(1);
      final Rect toque = th.zoneSansMots;
      expect(toque.contains(th.toquePraxis.center), isTrue);
      final Offset bouche = th.bouchePraxis;
      expect(
        bouche.dy,
        greaterThan(toque.bottom),
        reason: 'la bouche est sous la toque et les yeux',
      );
      // Une ligne au-dessus de sa tete (comme `Theatre.dire`), des mots de 40
      // a 140 points, de part et d'autre de lui et juste au-dessus de lui.
      final double ligne = th.toquePraxis.top - 22;
      for (final double largeur in <double>[40, 90, 140]) {
        for (double x = toque.left - 120; x <= toque.right + 120; x += 15) {
          final Offset fin = Offset(x, ligne);
          for (int i = 0; i <= 60; i++) {
            final double tt = i / 50; // jusqu'a 1,2 : le mot reste pose
            final double sc = 0.12 + 0.88 * tt.clamp(0, 1.2);
            final Size mot = Size(largeur, 30) * sc;
            final Offset p = trajetMot(
              bouche,
              fin,
              tt,
              toque,
              Size(largeur, 30),
            );
            final Rect r = Rect.fromCenter(
              center: p,
              width: mot.width,
              height: mot.height,
            );
            expect(
              r.overlaps(toque),
              isFalse,
              reason: 'mot de $largeur a x=$x, t=$tt : $r touche $toque',
            );
          }
        }
      }
    });
  }
}
