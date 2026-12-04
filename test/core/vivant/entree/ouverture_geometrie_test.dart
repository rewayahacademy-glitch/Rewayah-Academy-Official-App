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
/// ([reserve] : la hauteur gardee pour le pied, 64 d'ordinaire ; [rtl] : en
/// arabe, le logo range a cote se met a droite).
({Offset pied, Rect logo, double largeur, double cielHaut, double cielBas})
_page(double w, double h, {double reserve = 64, bool rtl = false}) {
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
  final double ll = lh * 680 / 489;
  double lx = w / 2 - ll / 2;
  final double lb = h - reserve - ecart;
  final double plancher = top + sh * (lw0 / sl) + h * 0.06;
  double sol = lb - lh - ecart;
  if (sol < plancher) {
    final double cx = w / 2 + (rtl ? 1 : -1) * (tP * 0.57 + ecart + ll / 2);
    if (cx - ll / 2 >= ecart && cx + ll / 2 <= w - ecart) {
      lx = cx - ll / 2;
      sol = lb;
    }
  }
  yP = math.min(math.max(math.min(yP, sol), plancher), sol);
  tP = math.min(tP, (yP - 8) / 1.095);
  final double bas = top + sh * (lw0 / sl) - h * 0.032;
  final double z = math.min(14, math.max(6, tP / (lw0 * 0.122)));
  final double hz = (bas - yP / z) / (1 - 1 / z), grand = yP - hz;
  return (
    pied: Offset(w / 2, yP),
    logo: Rect.fromLTWH(lx, lb - lh, ll, lh),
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
      'var ll = lh * 680 / 489, lx = w / 2 - ll / 2;',
      'var lb = h - reserve - ECART;',
      'var plancher = top + SH * (lw0 / SL) + h * 0.06;',
      'var sol = lb - lh - ECART;',
      'var cx = w / 2 + (rtl ? 1 : -1) * (tP * 0.57 + ECART + ll / 2);',
      'if (cx - ll / 2 >= ECART && cx + ll / 2 <= w - ECART) { lx = cx - ll / 2; sol = lb; }',
      'yP = Math.min(Math.max(Math.min(yP, sol), plancher), sol);',
      'tP = Math.min(tP, (yP - 8) / 1.095);',
      'var reserve = Math.max(RESERVE, pied.offsetHeight + bord);',
      "var g = geo(w, h, reserve, etat.langue === 'ar');",
      'var y0 = g.hz - 0.9 * g.H, y1 = g.hz + 1.5 * g.H, d = y1 - y0;',
      "logo.style.left = g.lx.toFixed(2) + 'px';",
      "logo.style.top = g.ly.toFixed(2) + 'px';",
      'return { tP: tP, yP: yP, lh: lh, ll: ll, lx: lx, ly: lb - lh, hz: hz, H: H };',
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

  // Revue du 04/12/2026 : la page et Flutter font le meme calcul aussi
  // quand le pied grandit (attente longue, echec, texte agrandi) et en
  // arabe : le logo se range du meme cote, a la meme place.
  for (final (Size taille, double reserve, bool rtl) cas
      in const <(Size, double, bool)>[
        (Size(915, 412), 200, false),
        (Size(915, 412), 200, true),
        (Size(740, 360), 220, false),
        (Size(740, 360), 280, true),
        (Size(1280, 600), 240, false),
        (Size(412, 915), 260, true),
        (Size(320, 568), 300, false),
      ]) {
    test('pied de ${cas.$2} : meme place, ${cas.$1} rtl ${cas.$3}', () {
      final ({
        Offset pied,
        Rect logo,
        double largeur,
        double cielHaut,
        double cielBas,
      })
      f = mesuresOuverture(cas.$1, reserve: cas.$2, rtl: cas.$3);
      final ({
        Offset pied,
        Rect logo,
        double largeur,
        double cielHaut,
        double cielBas,
      })
      p = _page(cas.$1.width, cas.$1.height, reserve: cas.$2, rtl: cas.$3);
      expect(p.pied.dy, closeTo(f.pied.dy, 0.5));
      expect(p.largeur, closeTo(f.largeur, 0.5));
      expect(p.cielHaut, closeTo(f.cielHaut, 0.5));
      expect(p.logo.left, closeTo(f.logo.left, 0.5));
      expect(p.logo.top, closeTo(f.logo.top, 0.5));
      // Les pieds de Praxis ne descendent jamais dans le pied (texte,
      // relance) : 16 points au-dessus au moins.
      expect(f.pied.dy, lessThanOrEqualTo(cas.$1.height - cas.$2 - 16 + 0.01));
    });
  }

  // Reprise du pilote (04/12/2026) : le pied a max(24, zone sure + 8) du
  // bord, des deux cotes ; la page mesure la zone et la donne a Flutter.
  test(
    'bord du pied : 24 quand la zone sure vaut 0, 42 quand elle vaut 34',
    () {
      expect(bordPiedOuverture(0), 24);
      expect(bordPiedOuverture(10), 24);
      expect(bordPiedOuverture(34), 42);
    },
  );

  test('la page fait le meme calcul et publie sa mesure pour Flutter', () {
    final String page = File('web/index.html').readAsStringSync();
    expect(
      page,
      contains(
        'bottom: max(24px, calc(env(safe-area-inset-bottom, 0px) + 8px));',
      ),
    );
    expect(page, contains('padding-bottom:env(safe-area-inset-bottom, 0px)'));
    expect(page, contains('window.rewayahZoneSureBas = v > 0 ? v : 0;'));
    // La reserve de placer() part du bord calcule par le navigateur.
    expect(
      page,
      contains('var bord = parseFloat(window.getComputedStyle(pied).bottom)'),
    );
    final String web = File('lib/core/vivant/entree/zone_sure_bas_web.dart')
        .readAsStringSync();
    expect(web, contains("@JS('window.rewayahZoneSureBas')"));
  });

  for (final double zone in const <double>[0, 34]) {
    test('zone sure de $zone : meme place des deux cotes, aucun saut', () {
      // La barre et la phrase (40 points) plus le bord : 64 sans zone, 82
      // avec 34.
      final double reserve = math.max(64, 40 + bordPiedOuverture(zone));
      expect(reserve, zone == 0 ? 64 : 82);
      for (final Size taille in const <Size>[Size(390, 844), Size(740, 360)]) {
        final ({
          Offset pied,
          Rect logo,
          double largeur,
          double cielHaut,
          double cielBas,
        })
        f = mesuresOuverture(taille, reserve: reserve);
        final ({
          Offset pied,
          Rect logo,
          double largeur,
          double cielHaut,
          double cielBas,
        })
        p = _page(taille.width, taille.height, reserve: reserve);
        expect(p.logo.top, closeTo(f.logo.top, 0.5));
        expect(p.logo.left, closeTo(f.logo.left, 0.5));
        expect(p.pied.dy, closeTo(f.pied.dy, 0.5));
        expect(
          f.pied.dy,
          lessThanOrEqualTo(taille.height - reserve - 16 + 0.01),
        );
      }
    });
  }
}
