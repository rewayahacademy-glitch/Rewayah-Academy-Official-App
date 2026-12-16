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
/// ([reserve] : la hauteur gardee pour le pied, 64 d'ordinaire).
({
  Offset pied,
  Rect logo,
  double largeur,
  double cielHaut,
  double cielBas,
  double piedHaut,
})
_page(double w, double h, {double reserve = 64}) {
  const double sl = 716, sh = 707;
  const double ecartLogoPraxis = 64, ecartPied = 24, marge = 24;
  const double boiteHaut = 1.12, boiteBas = 0.02;
  double lw0, top, tP;
  if (w >= 840) {
    lw0 = h * 0.33;
    top = h * 0.06;
    tP = h * 0.25;
  } else {
    lw0 = math.min(w * 0.52, h * 0.25);
    top = math.max(64, h * 0.115);
    tP = math.min(w * 0.50, h * 0.235);
  }
  final double lh = math.max(
    56,
    math.min(math.min(w * 0.55, 256) * 489 / 680, h * 0.18),
  );
  final double ll = lh * 680 / 489;
  final double lx = w / 2 - ll / 2;
  double ecart = ecartLogoPraxis;
  double fixe = lh + ecart + ecartPied + reserve;
  double libre = h - 2 * marge - fixe;
  if (libre < 0) libre = h - fixe;
  if (libre < 0) {
    ecart = math.max(0, ecart + libre);
    fixe = lh + ecart + ecartPied + reserve;
  }
  tP = math.max(0, math.min(tP, libre / (boiteHaut + boiteBas)));
  final double bloc = fixe + tP * (boiteHaut + boiteBas);
  final double ly = math.max(0, (h - bloc) / 2);
  final double yP = ly + lh + ecart + tP * boiteHaut;
  final double piedHaut = yP + tP * boiteBas + ecartPied;
  final double bas = top + sh * (lw0 / sl) - h * 0.032;
  final double z = math.min(14, math.max(6, tP / (lw0 * 0.122)));
  final double hz = (bas - yP / z) / (1 - 1 / z), grand = yP - hz;
  return (
    pied: Offset(w / 2, yP),
    logo: Rect.fromLTWH(lx, ly, ll, lh),
    largeur: tP,
    cielHaut: hz - 0.9 * grand,
    cielBas: hz + 1.5 * grand,
    piedHaut: piedHaut,
  );
}

/// La boite du SVG de Praxis dans la page (`placer()` : viewBox -14 -13 228
/// 223, pieds en (100, 206), u = largeur / 200), lumiere comprise.
Rect _boiteSvg(Offset pied, double largeur) {
  final double u = largeur / 200;
  return Rect.fromLTWH(
    pied.dx + (-14 - 100) * u,
    pied.dy + (-13 - 206) * u,
    228 * u,
    223 * u,
  );
}

void main() {
  test('la page porte le calcul transcrit ici', () {
    final String page = File('web/index.html').readAsStringSync();
    for (final String ligne in <String>[
      'lw0 = h * 0.33; top = h * 0.06; tP = h * 0.25;',
      'lw0 = Math.min(w * 0.52, h * 0.25); top = Math.max(64, h * 0.115);',
      'tP = Math.min(w * 0.50, h * 0.235);',
      'var bas = top + SH * (lw0 / SL) - h * 0.032;',
      'var Z = Math.min(14, Math.max(6, tP / (lw0 * 0.122)));',
      'var hz = (bas - yP / Z) / (1 - 1 / Z), H = yP - hz;',
      'if (w >= 840) {',
      'var SL = 716, SH = 707, RESERVE = 64;',
      'var ECART_LOGO_PRAXIS = 64, ECART_PIED = 24, MARGE = 24;',
      'var BOITE_HAUT = 1.12, BOITE_BAS = 0.02;',
      'var ecart = ECART_LOGO_PRAXIS;',
      'var fixe = lh + ecart + ECART_PIED + reserve;',
      'var libre = h - 2 * MARGE - fixe;',
      'if (libre < 0) libre = h - fixe;',
      'if (libre < 0) { ecart = Math.max(0, ecart + libre); fixe = lh + ecart + ECART_PIED + reserve; }',
      'tP = Math.max(0, Math.min(tP, libre / (BOITE_HAUT + BOITE_BAS)));',
      'var bloc = fixe + tP * (BOITE_HAUT + BOITE_BAS);',
      'var ly = Math.max(0, (h - bloc) / 2);',
      'var yP = ly + lh + ecart + tP * BOITE_HAUT;',
      'var piedHaut = yP + tP * BOITE_BAS + ECART_PIED;',
      "'translateY(' + (g.piedHaut + pied.offsetHeight - (h - bord)).toFixed(2) + 'px)';",
      'var lh = Math.max(56, Math.min(Math.min(w * 0.55, 256) * 489 / 680, h * 0.18));',
      'var ll = lh * 680 / 489, lx = w / 2 - ll / 2;',
      'var reserve = Math.max(RESERVE, pied.offsetHeight + bord);',
      'var g = geo(w, h, reserve);',
      'var y0 = g.hz - 0.9 * g.H, y1 = g.hz + 1.5 * g.H, d = y1 - y0;',
      "logo.style.left = g.lx.toFixed(2) + 'px';",
      "logo.style.top = g.ly.toFixed(2) + 'px';",
      'return { tP: tP, yP: yP, lh: lh, ll: ll, lx: lx, ly: ly, hz: hz, H: H, piedHaut: piedHaut };',
    ]) {
      expect(page.contains(ligne), isTrue, reason: ligne);
    }
    // Plus rien de l'ordre d'avant (Praxis pose sur le logo).
    expect(page, isNot(contains('ECART_PRAXIS = 32')));
    expect(page, isNot(contains('solCentre')));
  });

  // ECRAN-CHARGEMENT-LOGO (directeur, 16/12/2026 : « j'ai bien dit RIEN SUR
  // LE LOGO ») : le logo seul en haut du bloc, Praxis et sa lumiere
  // entierement dessous, 64 points au moins, la barre 24 points sous Praxis ;
  // la page et Flutter au meme endroit ; le logo garde sa taille.
  for (final (Size taille, double reserve) cas in const <(Size, double)>[
    (Size(320, 568), 64),
    (Size(360, 640), 64),
    (Size(390, 844), 64),
    (Size(412, 915), 64),
    (Size(839, 1000), 64),
    (Size(840, 700), 64),
    (Size(915, 412), 64),
    (Size(1024, 600), 64),
    (Size(1280, 600), 64),
    (Size(1280, 800), 64),
    (Size(1440, 900), 64),
    (Size(2560, 1440), 64),
    // Le pied qui grandit : attente longue, echec, texte agrandi.
    (Size(915, 412), 200),
    (Size(740, 360), 220),
    (Size(740, 360), 280),
    (Size(1280, 600), 240),
    (Size(412, 915), 260),
    (Size(320, 568), 300),
    (Size(360, 640), 160),
  ]) {
    final Size taille = cas.$1;
    final double reserve = cas.$2;
    test(
      'rien sur le logo, meme place que Flutter : $taille, pied $reserve',
      () {
        for (final bool rtl in <bool>[false, true]) {
          final ({
            Offset pied,
            Rect logo,
            double largeur,
            double cielHaut,
            double cielBas,
          })
          f = mesuresOuverture(taille, reserve: reserve, rtl: rtl);
          final ({
            Offset pied,
            Rect logo,
            double largeur,
            double cielHaut,
            double cielBas,
            double piedHaut,
          })
          p = _page(taille.width, taille.height, reserve: reserve);
          expect(p.pied.dx, closeTo(f.pied.dx, 0.5));
          expect(p.pied.dy, closeTo(f.pied.dy, 0.5));
          expect(p.largeur, closeTo(f.largeur, 0.5));
          expect(p.cielHaut, closeTo(f.cielHaut, 0.5));
          expect(p.cielBas, closeTo(f.cielBas, 0.5));
          expect(p.logo.left, closeTo(f.logo.left, 0.5));
          expect(p.logo.top, closeTo(f.logo.top, 0.5));
          expect(p.logo.width, closeTo(f.logo.width, 0.5));
          expect(p.logo.height, closeTo(f.logo.height, 0.5));
          final double? piedHaut = piedHautOuverture(taille, reserve, rtl: rtl);
          expect(piedHaut, isNotNull);
          expect(p.piedHaut, closeTo(piedHaut!, 0.5));
          // Le logo garde sa taille d'avant, centre.
          final double lh = math.max(
            56,
            math.min(
              math.min(taille.width * 0.55, 256) * 489 / 680,
              taille.height * 0.18,
            ),
          );
          expect(f.logo.height, closeTo(lh, 0.01));
          expect(f.logo.center.dx, closeTo(taille.width / 2, 0.01));
          expect(f.logo.top, greaterThanOrEqualTo(-0.01));
          // Praxis et sa lumiere (la boite du SVG, et celle de son souffle)
          // entierement sous le logo, 64 points au moins. Seule exception :
          // fenetre tres basse et long pied, ou Praxis n'a plus de place
          // (largeur 0, rien sous le logo).
          final Rect svg = _boiteSvg(f.pied, f.largeur);
          expect(svg.top, greaterThanOrEqualTo(f.logo.bottom - 0.01));
          if (f.largeur > 0) {
            expect(svg.top - f.logo.bottom, greaterThanOrEqualTo(64 - 0.01));
            expect(
              f.pied.dy - 1.12 * f.largeur - f.logo.bottom,
              closeTo(64, 0.01),
            );
          }
          // La barre 24 points sous Praxis ; le pied dans l'ecran.
          expect(piedHaut - svg.bottom, closeTo(24, 0.01));
          if (lh + 24 + reserve <= taille.height) {
            expect(piedHaut + reserve, lessThanOrEqualTo(taille.height + 0.01));
          } else {
            // Le pied seul depasse l'ecran (740 x 360, pied de 280) : le logo
            // en haut, le pied mange son bord ; rien ne chevauche le logo.
            expect(f.logo.top, closeTo(0, 0.01));
            expect(piedHaut, greaterThanOrEqualTo(f.logo.bottom));
          }
          // Bloc centre quand il tient avec ses marges.
          final double haut = f.logo.top;
          final double bas = taille.height - (piedHaut + reserve);
          if (haut > 24 + 0.01) expect(haut, closeTo(bas, 0.5));
        }
      },
    );
  }

  // Le logo ne rapetisse jamais pour Praxis : a 360 x 640, Praxis garde sa
  // taille d'aujourd'hui.
  test('360 x 640 : Praxis garde sa taille, le logo aussi', () {
    final ({
      Offset pied,
      Rect logo,
      double largeur,
      double cielHaut,
      double cielBas,
    })
    f = mesuresOuverture(const Size(360, 640));
    expect(f.largeur, closeTo(math.min(360 * 0.50, 640 * 0.235), 0.01));
  });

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

  // Revue finale du 04/12/2026 : la reserve de la page part de la hauteur
  // reelle du pied (barre 4, ecart 12, phrase en rem a interligne 1,5) ; la
  // scene Flutter garde la meme hauteur (PiedScenePraxis.placeBarre). Le
  // test qui compare la reserve REELLE du widget a celle-ci est dans
  // test/widgets/logo_coquilles_test.dart.
  test('le pied de la page : barre 4, ecart 12, phrase en rem', () {
    final String page = File('web/index.html').readAsStringSync();
    expect(page, contains('width: 160px; height: 4px;'));
    expect(
      page,
      contains(
        'display: flex; flex-direction: column; align-items: center; gap: 12px;',
      ),
    );
    expect(
      page,
      contains(
        'margin: 0; min-height: 1.5rem; font-size: 1rem; line-height: 1.5; '
        'font-weight: 600;',
      ),
    );
    expect(
      page,
      contains('var reserve = Math.max(RESERVE, pied.offsetHeight + bord);'),
    );
    expect(PiedScenePraxis.placeBarre, 4 + 12);
  });

  // Revue finale du 04/12/2026, points 3 et 4 : une phrase vraie par cause
  // d'echec ; une erreur du code n'est un echec que sans premiere image 8 s
  // apres ; un fichier refuse l'est tout de suite.
  test('echec du demarrage : une phrase par cause, la connexion seulement '
      'hors ligne, 8 s de grace pour une erreur du code', () {
    final String page = File('web/index.html').readAsStringSync();
    final String amorce = File('web/flutter_bootstrap.js').readAsStringSync();
    expect(
      page,
      contains("fichier: 'L\\'application n\\'a pas pu être chargée.'"),
    );
    expect(page, contains("fichierSuite: 'Réessayez dans un instant.'"));
    expect(
      page,
      contains("code: 'L\\'application a rencontré une erreur au démarrage.'"),
    );
    expect(page, contains("codeSuite: 'Réessayez.'"));
    expect(page, contains('var horsLigne = navigator.onLine === false;'));
    expect(page, contains('var ATTENTE_ERREUR_CODE = 8000;'));
    expect(page, contains("if (script) { etat.echouer('fichier'); return; }"));
    expect(
      page,
      contains("s.onerror = function () { etat.echouer('fichier'); };"),
    );
    expect(amorce, contains("window.__ouverture.echouer('fichier')"));
    // L'ancienne phrase, qui citait la connexion pour toute cause, est partie.
    expect(page, isNot(contains('vérifiez votre connexion.')));
  });

  // Revue finale du 04/12/2026, point 6 : la marque « mise a jour demandee »,
  // posee par Flutter avant le rechargement, lue par la page des sa premiere
  // ligne, effacee a la premiere image.
  test('mise a jour demandee : la meme cle des deux cotes, lue tot, effacee '
      'a la premiere image', () {
    final String page = File('web/index.html').readAsStringSync();
    final String web = File('lib/core/version/marque_mise_a_jour_web.dart')
        .readAsStringSync();
    expect(web, contains("const String _cle = 'rewayah.ouverture.miseAJour';"));
    expect(
      page,
      contains("var CLE_MISE_A_JOUR = 'rewayah.ouverture.miseAJour';"),
    );
    expect(
      page,
      contains(
        "return { cle: etat.codeFini ? 'recue' : 'maj', phrases: [T.miseAJour] };",
      ),
    );
    expect(
      page,
      contains('window.sessionStorage.removeItem(CLE_MISE_A_JOUR);'),
    );
    // Lue avant toute phrase : dans le premier script qui decrit l'etat.
    expect(
      page.indexOf('etat.miseAJourDemandee = window.sessionStorage'),
      lessThan(page.indexOf('function liste()')),
    );
  });
}
