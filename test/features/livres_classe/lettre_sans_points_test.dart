// Une lettre du jeu sans ses points : il n'en reste rien. Les points de la
// police sont caches, jamais redessines ; un cache trop juste laissait un filet
// au-dessus de la lettre, lu comme un point.

import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/features/livres_classe/scene_points.dart';

import '../../capture/outil_capture.dart';

/// Le cote de l'image.
const int _cote = 900;

/// Des tailles de tous les ecrans, a leur densite, un peu tournees par la
/// houle : le bord d'un cache ne tombe jamais deux fois au meme endroit.
const List<(double, double)> _tailles = <(double, double)>[
  (148, 0),
  (187.3, 1.3),
  (296, -2.4),
  (444, 0.7),
  (516.5, 2.1),
];

/// Les taches d'encre de [signe] : combien de pixels chacune, la plus grande
/// d'abord. La moindre trace compte, meme presque transparente.
Future<List<int>> _taches(
  EcrituresPoints ecritures,
  String signe,
  double em,
  double angle, {
  required bool points,
}) async {
  final ui.PictureRecorder image = ui.PictureRecorder();
  final Canvas canvas = Canvas(image)
    ..translate(_cote / 2 + 0.37, _cote * 0.64 + 0.21)
    ..rotate(angle * 3.1416 / 180);
  ecritures.peindreLettre(
    canvas,
    signe,
    em,
    const Color(0xFFFFFFFF),
    points: points,
  );
  final ui.Image rendu = await image.endRecording().toImage(_cote, _cote);
  final Uint8List octets = (await rendu.toByteData())!.buffer.asUint8List();
  rendu.dispose();
  bool encre(int i) => octets[i * 4 + 3] > 0;
  final Uint8List vu = Uint8List(_cote * _cote);
  final List<int> taches = <int>[];
  for (int d = 0; d < vu.length; d++) {
    if (vu[d] != 0 || !encre(d)) continue;
    int n = 0;
    final Queue<int> file = Queue<int>()..add(d);
    vu[d] = 1;
    while (file.isNotEmpty) {
      final int i = file.removeLast();
      n++;
      final int x = i % _cote;
      for (final int v in <int>[
        if (x > 0) i - 1,
        if (x < _cote - 1) i + 1,
        if (i >= _cote) i - _cote,
        if (i < vu.length - _cote) i + _cote,
      ]) {
        if (vu[v] != 0 || !encre(v)) continue;
        vu[v] = 1;
        file.add(v);
      }
    }
    taches.add(n);
  }
  return taches..sort((int a, int b) => b - a);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  testWidgets('sans ses points, une lettre est d\'un seul trait', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      final EcrituresPoints ecritures = EcrituresPoints();
      final List<String> restes = <String>[];
      for (final MapEntry<String, FormeLettre> l in formesDesLettres.entries) {
        for (final (double em, double angle) in _tailles) {
          final List<int> nue = await _taches(
            ecritures,
            l.key,
            em,
            angle,
            points: false,
          );
          // Le kaf porte un petit kaf dans son creux.
          if (nue.length != (l.key == 'ك' ? 2 : 1)) {
            restes.add('${l.key} a $em : $nue');
          }
          // Avec les notres : autant de ronds que de points, de la meme taille.
          final List<int> entiere = await _taches(
            ecritures,
            l.key,
            em,
            angle,
            points: true,
          );
          final double rayon = FormeLettre.rayon * em + 0.6;
          final double aire = 3.1416 * rayon * rayon;
          final int ronds = entiere
              .where((int n) => (n - aire).abs() < aire * 0.12)
              .length;
          if (entiere.length != nue.length + l.value.nombre ||
              ronds != l.value.nombre) {
            restes.add('${l.key} a $em, avec ses points : $entiere ($aire)');
          }
        }
      }
      expect(restes, isEmpty, reason: restes.join('\n'));
      ecritures.liberer();
    });
  });
}
