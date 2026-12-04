// C6-CHARGEMENT (directeur, 03/12/2026 : « on dirait quelque chose qui se
// detache d'un mur ») : l'ouverture HTML (`web/index.html`) place Praxis et
// le ciel aux memes endroits que la premiere image de Flutter (la scene
// pleine, `scene_pleine.dart`). Le calcul de la page est recopie ici ligne a
// ligne ; le test verifie que la page porte bien ces lignes, puis que leur
// resultat egale celui de la scene Flutter, du petit telephone au grand
// ecran. Si `Geo` change, ce test casse : la page change avec lui.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';

/// Le calcul de `geo()` et `placer()` dans `web/index.html`, transcrit
/// (etat normal : le pied garde 64 points).
({Offset pied, Rect logo, double largeur, double cielHaut, double cielBas})
_page(double w, double h, {double reserve = 64}) {
  const double sl = 716, sh = 707, ecart = 16;
  double lw0, top, tP, yP;
  if (w >= 840) {
    lw0 = h * 0.33;
    top = h * 0.06;
    tP = h * 0.25;
    yP = h * 0.72;
  } else {
    lw0 = math.min(w * 0.52, h * 0.25);
    top = math.max(64, h * 0.115);
    tP = math.min(w * 0.50, h * 0.235);
    yP = math.min(h * 0.735, h - 232);
  }
  final double lh = math.max(
    56,
    math.min(math.min(w * 0.55, 256) * 489 / 680, h * 0.18),
  );
  final double lb = h - reserve - ecart;
  yP = math.max(
    math.min(yP, lb - lh - ecart),
    top + sh * (lw0 / sl) + h * 0.06,
  );
  tP = math.min(tP, (yP - 8) / 1.095);
  final double bas = top + sh * (lw0 / sl) - h * 0.032;
  final double z = math.min(14, math.max(6, tP / (lw0 * 0.122)));
  final double hz = (bas - yP / z) / (1 - 1 / z), grand = yP - hz;
  final double ll = lh * 680 / 489;
  return (
    pied: Offset(w / 2, yP),
    logo: Rect.fromLTWH(w / 2 - ll / 2, lb - lh, ll, lh),
    largeur: tP,
    cielHaut: hz - 0.9 * grand,
    cielBas: hz + 1.5 * grand,
  );
}

void main() {
  test('la page porte le calcul transcrit ici', () {
    final String page = File('web/index.html').readAsStringSync();
    for (final String ligne in <String>[
      'lw0 = h * 0.33; top = h * 0.06; tP = h * 0.25; yP = h * 0.72;',
      'lw0 = Math.min(w * 0.52, h * 0.25); top = Math.max(64, h * 0.115);',
      'tP = Math.min(w * 0.50, h * 0.235); yP = Math.min(h * 0.735, h - 232);',
      'var bas = top + SH * (lw0 / SL) - h * 0.032;',
      'var Z = Math.min(14, Math.max(6, tP / (lw0 * 0.122)));',
      'var hz = (bas - yP / Z) / (1 - 1 / Z), H = yP - hz;',
      'if (w >= 840) {',
      'var SL = 716, SH = 707, RESERVE = 64, ECART = 16;',
      'var lh = Math.max(56, Math.min(Math.min(w * 0.55, 256) * 489 / 680, h * 0.18));',
      'var lb = h - reserve - ECART;',
      'yP = Math.max(Math.min(yP, lb - lh - ECART), top + SH * (lw0 / SL) + h * 0.06);',
      'tP = Math.min(tP, (yP - 8) / 1.095);',
      'var y0 = g.hz - 0.9 * g.H, y1 = g.hz + 1.5 * g.H, d = y1 - y0;',
      "logo.style.top = (lb - g.lh).toFixed(2) + 'px';",
      'var ll = g.lh * 680 / 489;',
    ]) {
      expect(page.contains(ligne), isTrue, reason: ligne);
    }
  });

  for (final Size taille in const <Size>[
    Size(320, 568),
    Size(390, 844),
    Size(412, 915),
    Size(839, 1000),
    Size(840, 700),
    Size(915, 412),
    Size(1280, 600),
    Size(1280, 800),
    Size(1440, 900),
    Size(2560, 1440),
  ]) {
    test('meme place que la scene Flutter : $taille', () {
      final ({
        Offset pied,
        Rect logo,
        double largeur,
        double cielHaut,
        double cielBas,
      })
      f = mesuresOuverture(taille);
      final ({
        Offset pied,
        Rect logo,
        double largeur,
        double cielHaut,
        double cielBas,
      })
      p = _page(taille.width, taille.height);
      expect(p.pied.dx, closeTo(f.pied.dx, 0.5));
      expect(p.pied.dy, closeTo(f.pied.dy, 0.5));
      expect(p.largeur, closeTo(f.largeur, 0.5));
      expect(p.cielHaut, closeTo(f.cielHaut, 0.5));
      expect(p.cielBas, closeTo(f.cielBas, 0.5));
      expect(p.logo.left, closeTo(f.logo.left, 0.5));
      expect(p.logo.top, closeTo(f.logo.top, 0.5));
      expect(p.logo.width, closeTo(f.logo.width, 0.5));
      expect(p.logo.height, closeTo(f.logo.height, 0.5));
      // Praxis au-dessus du logo, le logo au-dessus du pied.
      expect(f.pied.dy, lessThanOrEqualTo(f.logo.top - 16 + 0.01));
      expect(f.logo.bottom, closeTo(taille.height - 64 - 16, 0.01));
    });
  }
}
