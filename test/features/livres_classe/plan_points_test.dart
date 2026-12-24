// Chaque chose a sa place dans le jeu « Les points », sur chaque appareil et
// pour chaque lecon (directeur, 24/12/2026 : « les elements doivent etre
// dessines pour cet appareil, pas adaptes […] rien ne doit deborder »).

import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/features/livres_classe/plan_points.dart';

/// Des ecrans de tous les jours : la largeur et la hauteur, marges du systeme
/// retirees, puis la marge du bas.
const List<(double, double, double)> _ecrans = <(double, double, double)>[
  // Telephones debout.
  (320, 548, 0),
  (360, 616, 0),
  (375, 647, 0),
  (390, 763, 34),
  (412, 891, 24),
  (430, 839, 34),
  // Telephones couches.
  (568, 320, 0),
  (667, 375, 0),
  (740, 336, 24),
  (844, 369, 21),
  (932, 409, 21),
  // Tablettes debout.
  (600, 936, 24),
  (744, 1089, 20),
  (768, 1000, 0),
  (800, 1232, 24),
  (820, 1136, 20),
  (1024, 1322, 20),
  // Tablettes couchees.
  (960, 576, 24),
  (1024, 744, 0),
  (1133, 700, 20),
  (1180, 776, 20),
  (1280, 752, 24),
  (1366, 980, 20),
  // Ordinateurs, barre du navigateur retiree.
  (1280, 620, 0),
  (1280, 800, 0),
  (1366, 650, 0),
  (1440, 900, 0),
  (1920, 960, 0),
  (2560, 1300, 0),
];

List<FormeLettre> _formes(String lecon) =>
    PartiePoints(lettresDeLaLecon(lecon)).formes;

void main() {
  for (final (double l, double h, double bas) in _ecrans) {
    final Size taille = Size(l, h);
    final Rect ecran = Offset.zero & taille;
    PlanPoints planDe(String lecon, {bool mention = false}) =>
        PlanPoints(taille, formes: _formes(lecon), bas: bas, mention: mention);
    final PlanPoints premier = planDe('A');

    group('${l.toInt()} x ${h.toInt()} (${premier.forme.name})', () {
      void dedans(Rect r, Rect ou, String quoi) {
        expect(r.left, greaterThanOrEqualTo(ou.left - 0.5), reason: quoi);
        expect(r.top, greaterThanOrEqualTo(ou.top - 0.5), reason: quoi);
        expect(r.right, lessThanOrEqualTo(ou.right + 0.5), reason: quoi);
        expect(r.bottom, lessThanOrEqualTo(ou.bottom + 0.5), reason: quoi);
      }

      void separes(Rect a, Rect b, String quoi) => expect(
        a.deflate(0.5).overlaps(b.deflate(0.5)),
        isFalse,
        reason: quoi,
      );

      test('Khadija et Bilal : entiers, debout au bord de l\'ecran', () {
        final PlanPoints plan = premier;
        for (final Rect arche in <Rect>[plan.khadija, plan.bilal]) {
          final Rect r = PlanPoints.cadreDe(arche);
          dedans(r, Rect.fromLTRB(0, 0, l, h + bas), 'son cadre');
          expect(r.bottom, moreOrLessEquals(h + bas));
          expect(r.width, greaterThan(90));
          separes(plan.texte, arche, 'ce qu\'on lit, et lui');
        }
        expect(plan.khadija.right, lessThan(plan.bilal.left));
        dedans(plan.texte, ecran, 'ce qu\'on lit');
        for (final (Rect? bulle, Rect lui) in <(Rect?, Rect)>[
          (plan.bulleKhadija, plan.khadija),
          (plan.bulleBilal, plan.bilal),
        ]) {
          if (bulle == null) continue;
          dedans(bulle, ecran, 'la bulle');
          expect(bulle.bottom, lessThanOrEqualTo(lui.top));
          expect(bulle.width, greaterThan(170));
          expect(bulle.height, greaterThan(90));
          separes(bulle, plan.zone, 'la bulle, et les lettres');
        }
      });

      for (final bool mention in <bool>[false, true]) {
        final String qui = mention ? 'ado, adulte' : 'enfant';
        test('les lettres et leurs noms : entiers, separes ($qui)', () {
          for (final String lecon in lettresDuJeu.keys) {
            final PlanPoints plan = planDe(lecon, mention: mention);
            final List<FormeLettre> f = _formes(lecon);
            final EtenduePoints e = plan.lettres;
            // La reserve pendant le jeu, les boutons a la fin.
            final double reserve = plan.reserve.dy - plan.rayon;
            final double boutons = plan.boutons.top;
            Rect? avant;
            for (int i = 0; i < f.length; i++) {
              final String quoi = '$lecon, lettre $i';
              final Offset m = plan.lettre(i, f.length);
              final Rect r = plan.cadre(f[i], m, plan.em);
              dedans(r, plan.zone, quoi);
              separes(r, plan.khadija, '$quoi, et Khadija');
              separes(r, plan.bilal, '$quoi, et Bilal');
              if (avant != null) separes(r, avant, '$quoi, et sa voisine');
              avant = r;
              final double nom = m.dy + e.nom * plan.em;
              expect(r.bottom, lessThanOrEqualTo(nom + 0.5), reason: quoi);
              final double dessous = nom + EtenduePoints.hauteurNom * plan.em;
              expect(dessous, lessThanOrEqualTo(reserve), reason: quoi);
              if (!mention) continue;
              expect(
                dessous + EtenduePoints.hauteurMention * plan.em,
                lessThanOrEqualTo(boutons + 8),
                reason: '$quoi : « A renforcer », et les boutons',
              );
            }
          }
        });
      }

      test('les points de la reserve se prennent un par un', () {
        for (final String lecon in lettresDuJeu.keys) {
          final PlanPoints plan = planDe(lecon);
          final int n = PartiePoints(lettresDeLaLecon(lecon)).total;
          for (int i = 0; i < n; i++) {
            final Offset p = plan.maison(i, n);
            final Rect r = Rect.fromCircle(center: p, radius: plan.rayon);
            dedans(r, ecran, '$lecon, point $i');
            separes(r, plan.khadija, '$lecon, point $i, et Khadija');
            separes(r, plan.bilal, '$lecon, point $i, et Bilal');
            if (i == 0) continue;
            expect(
              (p - plan.maison(i - 1, n)).distance,
              greaterThanOrEqualTo(math.max(40, 2 * plan.rayon + 8)),
              reason: '$lecon, points $i et ${i - 1}',
            );
          }
        }
      });

      test('une lettre seule : plus grande, rien par-dessus', () {
        for (final String lecon in lettresDuJeu.keys) {
          final PlanPoints plan = planDe(lecon);
          final List<FormeLettre> f = _formes(lecon);
          // Un petit telephone n'a pas la hauteur : au moins aussi grande.
          final bool petit = plan.forme == FormePoints.telephone && h < 700;
          expect(
            plan.emSeule,
            greaterThan(plan.em * (petit ? 0.99 : 1.1)),
            reason: lecon,
          );
          for (int i = 0; i < f.length; i++) {
            final Rect r = plan.cadre(f[i], plan.seule, plan.emSeule);
            dedans(r, plan.zone, '$lecon, lettre $i seule');
            expect(r.bottom, lessThanOrEqualTo(plan.reserve.dy - plan.rayon));
            // Son nom, a sa droite : de quoi le lire.
            final double nom =
                plan.zone.right -
                4 -
                plan.seule.dx -
                (plan.lettres.cote + 0.1) * plan.emSeule;
            expect(
              nom,
              greaterThan(0.45 * plan.emSeule),
              reason: '$lecon, le nom de la lettre $i',
            );
            for (int j = 0; j < f.length; j++) {
              if (j == i) continue;
              final Rect loin = plan.cadre(
                f[j],
                plan.auLarge(j, f.length, i),
                plan.emLoin,
                juste: true,
              );
              dedans(loin, plan.zone, '$lecon, lettre $j au large');
              separes(loin, r, '$lecon, lettre $j au large, et la $i');
              for (int k = 0; k < j; k++) {
                if (k == i) continue;
                separes(
                  loin,
                  plan.cadre(
                    f[k],
                    plan.auLarge(k, f.length, i),
                    plan.emLoin,
                    juste: true,
                  ),
                  '$lecon, lettres $j et $k au large',
                );
              }
            }
          }
        }
      });

      test('les boutons ont leur place, le phare au-dessus', () {
        for (final String lecon in lettresDuJeu.keys) {
          final PlanPoints plan = planDe(lecon);
          final Rect p = plan.phare, b = plan.boutons;
          dedans(b, ecran, 'les boutons');
          expect(b.width, greaterThan(270));
          expect(b.height, greaterThanOrEqualTo(48));
          separes(b, plan.khadija, 'les boutons, et Khadija');
          separes(b, plan.bilal, 'les boutons, et Bilal');
          dedans(p, ecran, 'le phare');
          expect(p.height, greaterThan(170));
          // Sa tour, et les noms de ses etages a gauche.
          expect(p.width, greaterThan(300 * p.height / 400));
          separes(p, b, 'le phare, et les boutons');
          if (plan.phareAuCentre) continue;
          separes(p, plan.texte, 'le phare, et ce qu\'on lit');
          // Un doigt de recouvrement au plus : le bouton est arrondi.
          expect(b.bottom, lessThanOrEqualTo(plan.texte.top + 6));
        }
      });
    });
  }

  test('un ecran, une composition : quatre formes, choisies par la place', () {
    FormePoints de(double l, double h) =>
        PlanPoints(Size(l, h), formes: _formes('A')).forme;
    expect(de(390, 763), FormePoints.telephone);
    expect(de(844, 369), FormePoints.telephoneCouche);
    expect(de(820, 1136), FormePoints.tabletteDebout);
    expect(de(1180, 776), FormePoints.large);
    expect(de(1280, 800), FormePoints.large);
    expect(de(1440, 900), FormePoints.large);
  });

  test('sur un grand ecran, les lettres grandissent vraiment', () {
    for (final String lecon in lettresDuJeu.keys) {
      double em(double l, double h) =>
          PlanPoints(Size(l, h), formes: _formes(lecon)).em;
      final double telephone = em(390, 763);
      expect(em(820, 1136), greaterThan(telephone * 1.7), reason: lecon);
      expect(em(1180, 776), greaterThan(telephone * 1.3), reason: lecon);
      expect(em(1440, 900), greaterThan(telephone * 1.6), reason: lecon);
    }
  });
}
