// Chaque chose a sa place dans le jeu « Les points », sur chaque appareil et
// pour chaque lecon (directeur, 24/12/2026 : « les elements doivent etre
// dessines pour cet appareil, pas adaptes […] rien ne doit deborder » ; pilote,
// le meme jour : « la lettre et les points sont le jeu, donc les plus grands »).

import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/features/livres_classe/moteur_points.dart';
import 'package:rewayah_academy/features/livres_classe/plan_points.dart';

/// Des ecrans de tous les jours : la largeur et la hauteur, marges du systeme
/// retirees, puis la marge du bas.
const List<(double, double, double)> _ecrans = <(double, double, double)>[
  // Telephones debout ; le premier et le cinquieme, dans un navigateur.
  (320, 460, 0),
  (320, 548, 0),
  (360, 616, 0),
  (375, 647, 0),
  (390, 664, 0),
  (390, 763, 34),
  (412, 891, 24),
  (430, 839, 34),
  // Telephones couches ; le deuxieme, dans un navigateur.
  (568, 320, 0),
  (640, 280, 0),
  (640, 360, 0),
  (667, 375, 0),
  (740, 336, 24),
  (844, 369, 21),
  (932, 409, 21),
  // Tablettes debout ; la premiere, de sept pouces, dans un navigateur aussi.
  (600, 936, 24),
  (600, 1024, 0),
  (712, 712, 0),
  (744, 1089, 20),
  (768, 1000, 0),
  (800, 1232, 24),
  (810, 1010, 0),
  (820, 1136, 20),
  (1024, 1322, 20),
  // Tablettes couchees, et une fenetre presque carree.
  (900, 700, 0),
  (960, 576, 24),
  (1024, 744, 0),
  (1080, 740, 0),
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

/// La place d'un doigt d'enfant, ecrite ici aussi : le code peut se tromper.
const double _doigt = 48;

List<FormeLettre> _formes(String lecon) =>
    PartiePoints(lettresDeLaLecon(lecon)).formes;

void main() {
  for (final (double l, double h, double bas) in _ecrans) {
    _surUnEcran(l, h, bas, texte: 1);
    // Texte agrandi, une tablette donne plus de place a ce qu'on lit : tout le
    // reste garde la sienne.
    if (math.min(l, h) >= 560) _surUnEcran(l, h, bas, texte: 2);
  }

  test('un texte agrandi : plus de place pour lire, sur une tablette', () {
    for (final (double l, double h) in <(double, double)>[
      (600, 936),
      (673, 769),
      (712, 712),
      (820, 1136),
      (1000, 980),
      (1024, 744),
    ]) {
      double lire(double texte) => PlanPoints(
        Size(l, h),
        formes: _formes('L1'),
        texte: texte,
      ).texte.height;
      expect(lire(1.4), greaterThan(lire(1) * 1.35), reason: '$l x $h');
      expect(lire(2), lire(1.4), reason: '$l x $h');
      expect(lire(0.8), lire(1), reason: '$l x $h');
    }
    // Un telephone n'en a pas a donner : les lettres passent d'abord. Un ecran
    // large n'en a pas besoin : une phrase y tient d'un trait.
    for (final (double l, double h) in <(double, double)>[
      (390, 763),
      (844, 369),
      (1280, 800),
    ]) {
      PlanPoints plan(double texte) =>
          PlanPoints(Size(l, h), formes: _formes('L1'), texte: texte);
      expect(plan(2).texte, plan(1).texte, reason: '$l x $h');
      expect(plan(2).em, plan(1).em, reason: '$l x $h');
    }
  });
  test('un ecran, une composition : quatre formes, choisies par la place', () {
    FormePoints de(double l, double h) =>
        PlanPoints(Size(l, h), formes: _formes('A')).forme;
    expect(de(390, 763), FormePoints.telephone);
    expect(de(844, 369), FormePoints.telephoneCouche);
    expect(de(820, 1136), FormePoints.tabletteDebout);
    expect(de(744, 1089), FormePoints.tabletteDebout);
    // Une petite tablette se tient comme un telephone, en plus grand : entre
    // Khadija et Bilal, on y lisait en colonne.
    expect(de(600, 960), FormePoints.telephone);
    expect(de(1180, 776), FormePoints.large);
    expect(de(1280, 800), FormePoints.large);
    expect(de(1440, 900), FormePoints.large);
  });

  test('sur un grand ecran, les lettres grandissent vraiment', () {
    for (final String lecon in lettresDuJeu.keys) {
      double em(double l, double h) =>
          PlanPoints(Size(l, h), formes: _formes(lecon)).em;
      final double telephone = em(390, 763);
      expect(em(820, 1136), greaterThan(telephone * 1.6), reason: lecon);
      expect(em(1180, 776), greaterThan(telephone * 1.15), reason: lecon);
      expect(em(1440, 900), greaterThan(telephone * 1.5), reason: lecon);
    }
  });

  test('un telephone haut : la troisieme lettre sous les deux premieres', () {
    PlanPoints de(double l, double h, String lecon) =>
        PlanPoints(Size(l, h), formes: _formes(lecon), bas: 24);
    for (final (double l, double h) in <(double, double)>[
      (390, 763),
      (412, 891),
      (430, 839),
    ]) {
      for (final String lecon in <String>['L1', 'L7', 'L8']) {
        final PlanPoints plan = de(l, h, lecon);
        final String quoi = '$lecon, $l x $h';
        expect(plan.rangs, 2, reason: quoi);
        final List<Offset> ou = <Offset>[
          for (int i = 0; i < 3; i++) plan.lettre(i, 3),
        ];
        // De droite a gauche, puis dessous, au milieu.
        expect(ou[0].dx, greaterThan(l / 2), reason: quoi);
        expect(ou[1].dx, lessThan(l / 2), reason: quoi);
        expect(ou[1].dy, ou[0].dy, reason: quoi);
        expect(ou[2].dx, moreOrLessEquals(l / 2), reason: quoi);
        expect(ou[2].dy, greaterThan(ou[0].dy + plan.em), reason: quoi);
        // Elles y gagnent vraiment.
        expect(
          plan.em,
          greaterThan(1.1 * plan.zone.width / plan.lettres.largeur),
          reason: quoi,
        );
      }
      // Des lettres hautes n'y gagnent rien : cote a cote.
      expect(de(l, h, 'L10').rangs, 1, reason: '$l x $h');
    }
    for (final (double l, double h) in <(double, double)>[
      (320, 548),
      (360, 616),
      (390, 664),
      (820, 1136),
      (1024, 744),
      (1440, 900),
    ]) {
      expect(de(l, h, 'L1').rangs, 1, reason: '$l x $h');
    }
  });

  test('la reserve : sept points se rangent, meme dans peu de place', () {
    for (final (double largeur, int rangs) in <(double, int)>[
      (400, 1),
      (190, 2),
      (140, 3),
    ]) {
      final ReservePoints r = ReservePoints(7, largeur: largeur, rayon: 17);
      expect(r.rangs, rangs, reason: '$largeur');
      final Set<Offset> places = <Offset>{
        for (int i = 0; i < 7; i++) r.place(i),
      };
      expect(places, hasLength(7));
      for (final Offset p in places) {
        expect(p.dx.abs() + r.rayon, lessThanOrEqualTo(largeur / 2 + 0.01));
        expect(p.dy.abs() + r.rayon, lessThanOrEqualTo(r.hauteur / 2 + 0.01));
      }
      // Le premier est en haut, a droite.
      expect(r.place(0).dx, greaterThan(r.place(1).dx));
      expect(r.place(0).dy, lessThanOrEqualTo(r.place(6).dy));
    }
  });
}

/// Chaque chose a sa place sur un ecran, pour chaque lecon.
void _surUnEcran(double l, double h, double bas, {required double texte}) {
  final Size taille = Size(l, h);
  final Rect ecran = Offset.zero & taille;
  PlanPoints planDe(String lecon) =>
      PlanPoints(taille, formes: _formes(lecon), bas: bas, texte: texte);
  final PlanPoints premier = planDe('A');
  final bool debout = h >= l;
  // Un tout petit telephone, dans un navigateur : tout s'y voit et rien ne s'y
  // chevauche, mais une lettre seule n'y grandit plus.
  final bool exigu = debout && h < 500;
  final bool telephone = premier.forme == FormePoints.telephone;

  group('${l.toInt()} x ${h.toInt()} (${premier.forme.name})'
      '${texte > 1 ? ', texte agrandi' : ''}', () {
    void dedans(Rect r, Rect ou, String quoi) {
      expect(r.left, greaterThanOrEqualTo(ou.left - 0.5), reason: quoi);
      expect(r.top, greaterThanOrEqualTo(ou.top - 0.5), reason: quoi);
      expect(r.right, lessThanOrEqualTo(ou.right + 0.5), reason: quoi);
      expect(r.bottom, lessThanOrEqualTo(ou.bottom + 0.5), reason: quoi);
    }

    void separes(Rect a, Rect b, String quoi) =>
        expect(a.deflate(0.5).overlaps(b.deflate(0.5)), isFalse, reason: quoi);

    test('Khadija et Bilal : entiers, dans les coins du bas', () {
      final PlanPoints plan = premier;
      for (final Rect arche in <Rect>[plan.khadija, plan.bilal]) {
        final Rect r = PlanPoints.cadreDe(arche);
        dedans(r, Rect.fromLTRB(0, 0, l, h + bas), 'son cadre');
        expect(r.bottom, moreOrLessEquals(h + bas));
        expect(r.width, greaterThan(80));
        separes(plan.texte, arche, 'ce qu\'on lit, et lui');
        separes(plan.zone, arche, 'les lettres, et lui');
      }
      expect(plan.khadija.right, lessThan(plan.bilal.left));
      dedans(plan.texte, ecran, 'ce qu\'on lit');
      separes(plan.texte, plan.zone, 'ce qu\'on lit, et les lettres');
      for (final (Rect? bulle, Rect lui) in <(Rect?, Rect)>[
        (plan.bulleKhadija, plan.khadija),
        (plan.bulleBilal, plan.bilal),
      ]) {
        if (bulle == null) continue;
        dedans(bulle, ecran, 'la bulle');
        expect(bulle.bottom, lessThanOrEqualTo(lui.top));
        expect(bulle.width, greaterThan(150));
        expect(bulle.height, greaterThan(150));
        separes(bulle, plan.zone, 'la bulle, et les lettres');
        separes(bulle, plan.texte, 'la bulle, et la consigne');
      }
    });

    test('les lettres et les points passent d\'abord', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final double lui = plan.khadija.height - bas;
        if (debout) {
          // Les personnages tiennent dans le quart du bas ; la scene des
          // lettres prend plus de la moitie de l'ecran.
          expect(lui, lessThan(h * 0.24), reason: lecon);
          expect(
            plan.zone.height,
            greaterThan(
              h *
                  (exigu
                      ? 0.35
                      : h < 600 || texte > 1
                      ? 0.45
                      : 0.55),
            ),
            reason: lecon,
          );
        } else {
          expect(lui, lessThan(h * 0.45), reason: lecon);
          expect(plan.zone.height, greaterThan(h * 0.55), reason: lecon);
        }
        // Les trois lettres vont d'un bord a l'autre de leur place, ou du
        // haut en bas.
        expect(
          math.max(
            plan.lettres.largeurSur(plan.rangs) * plan.em / plan.zone.width,
            plan.lettres.hauteurSur(plan.rangs) * plan.em / plan.zone.height,
          ),
          greaterThan(
            plan.em > 599
                ? 0.7
                // Sur deux rangs, un peu d'air sous la barre.
                : plan.rangs == 2
                ? 0.97
                : 0.99,
          ),
          reason: lecon,
        );
        if (telephone) {
          expect(
            plan.sol,
            greaterThan(
              h *
                  (exigu
                      ? 0.49
                      : h < 600
                      ? 0.55
                      : 0.6),
            ),
          );
        }
      }
    });

    test('les lettres et leurs noms : entiers, separes', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final List<FormeLettre> f = _formes(lecon);
        final List<(Rect, Rect)> avant = <(Rect, Rect)>[];
        for (int i = 0; i < f.length; i++) {
          final String quoi = '$lecon, lettre $i';
          final Offset m = plan.lettre(i, f.length);
          final Rect r = plan.cadre(f[i], m, plan.em);
          dedans(r, plan.zone, quoi);
          final PlaceNom nom = plan.nom(f[i], m, plan.em, seule: false);
          expect(nom.centre, isTrue);
          expect(r.bottom, lessThanOrEqualTo(nom.ancre.dy + 0.5), reason: quoi);
          final Rect ecrit = Rect.fromLTRB(
            nom.ancre.dx - nom.permis / 2,
            nom.ancre.dy,
            nom.ancre.dx + nom.permis / 2,
            nom.ancre.dy + nom.hauteur,
          );
          dedans(ecrit, plan.zone.inflate(6), '$quoi : son nom');
          // « A renforcer », a la fin : dans la place du nom, ou dessous.
          if (!plan.nomsSerres) {
            expect(
              ecrit.bottom + EtenduePoints.hauteurMention * plan.em,
              lessThanOrEqualTo(plan.zone.bottom + 1),
              reason: quoi,
            );
          }
          // Ni sur une autre lettre, ni sur son nom : cote a cote, ou l'une
          // sous l'autre.
          for (final (Rect lettre, Rect mot) in avant) {
            separes(r, lettre, '$quoi, et une autre');
            separes(r, mot, '$quoi, et le nom d\'une autre');
            separes(ecrit, lettre, '$quoi : son nom, et une autre');
            separes(ecrit, mot, '$quoi : son nom, et celui d\'une autre');
          }
          avant.add((r, ecrit));
        }
      }
    });

    test('chaque place, au-dessus et au-dessous, est celle de sa lettre', () {
      for (final String lecon in lettresDuJeu.keys) {
        final MoteurPoints m =
            MoteurPoints(
                lettresDeLaLecon(lecon),
                planDe(lecon),
                berce: false,
                calme: true,
              )
              ..envoler(vent: false)
              ..ranger(ArrangementPoints.rangee);
        for (final LettrePoints lettre in m.lettres) {
          final FormeLettre f = m.partie.formes[lettre.rang];
          for (final ZonePoints z in ZonePoints.values) {
            final (double x, double y) = f.place(z, 1, 0);
            expect(m.zoneSous(lettre.point(x, y)), (
              lettre: lettre.rang,
              zone: z,
            ), reason: '$lecon, lettre ${lettre.rang}, ${z.name}');
          }
        }
        m.dispose();
      }
    });

    test('les points a poser se prennent un par un, sous la consigne', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final int n = PartiePoints(lettresDeLaLecon(lecon)).total;
        expect(plan.points.nombre, n);
        expect(plan.rayon, greaterThanOrEqualTo(16));
        for (int i = 0; i < n; i++) {
          final Offset p = plan.maison(i);
          final Rect r = Rect.fromCircle(center: p, radius: plan.rayon);
          dedans(r, ecran, '$lecon, point $i');
          separes(r, plan.khadija, '$lecon, point $i, et Khadija');
          separes(r, plan.bilal, '$lecon, point $i, et Bilal');
          separes(r, plan.texte, '$lecon, point $i, et ce qu\'on lit');
          separes(r, plan.zone, '$lecon, point $i, et les lettres');
          if (debout) {
            expect(r.top, greaterThanOrEqualTo(plan.texte.bottom));
          }
          // La place d'un doigt, quarante-huit points, a chacun.
          for (int j = 0; j < i; j++) {
            expect(
              (p - plan.maison(j)).distance,
              greaterThanOrEqualTo(_doigt - 0.01),
              reason: '$lecon, points $i et $j',
            );
          }
        }
        if (!debout || l > 740 && n < 7) {
          expect(plan.points.rangs, 1, reason: '$lecon : sur une ligne');
        }
      }
    });

    test('une lettre seule : bien plus grande, rien par-dessus', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final List<FormeLettre> f = _formes(lecon);
        expect(
          plan.emSeule,
          // Dans une fenetre carree, elle est seule, pas plus grande.
          greaterThan(
            plan.em *
                (exigu
                    ? 0.9
                    : l == h
                    ? 1
                    : 1.15),
          ),
          reason: lecon,
        );
        // Un point y garde, au plus, la taille qu'il a sous le doigt.
        expect(
          FormeLettre.rayon * plan.emSeule,
          lessThanOrEqualTo(plan.rayon * MoteurPoints.grossi * 0.9),
          reason: lecon,
        );
        for (int i = 0; i < f.length; i++) {
          final Rect r = plan.cadre(f[i], plan.seule, plan.emSeule);
          dedans(r, plan.zone, '$lecon, lettre $i seule');
          if (debout) {
            // Jamais collee au bord de l'ecran.
            expect(
              math.min(r.left, l - r.right),
              greaterThan(20),
              reason: '$lecon, lettre $i seule',
            );
          }
          final PlaceNom nom = plan.nom(
            f[i],
            plan.seule,
            plan.emSeule,
            seule: true,
          );
          expect(nom.centre, plan.nomDessous);
          // Son nom : de quoi le lire, et jamais sur elle.
          expect(nom.permis, greaterThan(0.45 * plan.emSeule));
          if (nom.centre) {
            expect(nom.ancre.dy, greaterThanOrEqualTo(r.bottom));
            expect(
              nom.ancre.dy + nom.hauteur,
              lessThanOrEqualTo(plan.zone.bottom + 0.5),
              reason: '$lecon, le nom de la lettre $i',
            );
          } else {
            expect(nom.ancre.dx, greaterThan(r.right));
            expect(
              nom.ancre.dx + nom.permis,
              lessThanOrEqualTo(plan.zone.right),
            );
          }
          for (int j = 0; j < f.length; j++) {
            if (j == i) continue;
            final Rect loin = plan.cadre(
              f[j],
              plan.auLarge(j, f.length, i),
              plan.emLoin,
              juste: true,
            );
            dedans(loin, plan.zone, '$lecon, lettre $j au large');
            // Loin d'elle : deux lettres arabes trop proches se lisent comme
            // une seule.
            separes(
              loin.inflate(math.max(12, plan.emLoin * (debout ? 0.14 : 0.25))),
              plan.cadre(f[i], plan.seule, plan.emSeule, juste: true),
              '$lecon, lettre $j au large, et la $i',
            );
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

    test('le soleil descend, jamais derriere une lettre ni un mot', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final double r = plan.rayonSoleil;
        final List<FormeLettre> f = _formes(lecon);
        for (final bool arabe in <bool>[false, true]) {
          Offset ou(double k) => plan.soleil(k, titreADroite: arabe);
          expect(ou(0).dy, lessThanOrEqualTo(ou(1).dy), reason: lecon);
          for (double k = 0; k <= 1; k += 0.1) {
            final Rect soleil = Rect.fromCircle(center: ou(k), radius: r);
            if (r <= 0) continue;
            for (int i = 0; i < f.length; i++) {
              separes(
                soleil,
                plan.cadre(f[i], plan.lettre(i, f.length), plan.em),
                '$lecon, a $k : le soleil, et la lettre $i',
              );
            }
            // Le titre est de l'autre cote, ou au-dessus.
            final Rect titre = arabe
                ? Rect.fromLTRB(l - math.min(l / 2, plan.titre), 0, l, 56)
                : Rect.fromLTRB(0, 0, math.min(l / 2, plan.titre), 56);
            separes(soleil, titre, '$lecon, a $k : le soleil, et le titre');
            // Sur un ecran couche, la consigne se lit dans le ciel.
            if (!debout) {
              separes(soleil, plan.texte, '$lecon, a $k : et la consigne');
            }
          }
          if (debout) continue;
          // Le soir venu, il est derriere la mer.
          expect(ou(1).dy, greaterThan(plan.horizon), reason: lecon);
        }
      }
    });

    test('les nuages passent a cote des lettres, jamais derriere', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final List<FormeLettre> f = _formes(lecon);
        final double derive = PlanPoints.deriveNuage * plan.em / 330;
        for (final NuagePoints n in plan.nuages(gauche: 0, large: l)) {
          const Rect c = PlanPoints.cadreNuage;
          // Tout ce qu'il parcourt.
          final Rect r = Rect.fromLTRB(
            n.place.dx + c.left * n.echelle - derive,
            n.place.dy + c.top * n.echelle,
            n.place.dx + c.right * n.echelle + derive,
            n.place.dy + c.bottom * n.echelle,
          );
          for (int i = 0; i < f.length; i++) {
            separes(
              r,
              plan.cadre(f[i], plan.lettre(i, f.length), plan.em),
              '$lecon : un nuage, et la lettre $i',
            );
          }
        }
      }
    });

    test('ce qu\'ils racontent en haut ne couvre ni lettre ni titre', () {
      if (premier.forme != FormePoints.large) return;
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final List<FormeLettre> f = _formes(lecon);
        final Rect haut = plan.paroleEnHaut(seule: false);
        final Rect seule = plan.paroleEnHaut(seule: true);
        for (final Rect r in <Rect>[haut, seule]) {
          dedans(r, ecran, '$lecon : en haut');
          expect(r.left, greaterThan(plan.titre));
          expect(r.right, lessThan(l - plan.titre));
          separes(r, plan.khadija, '$lecon : en haut, et Khadija');
          separes(r, plan.bilal, '$lecon : en haut, et Bilal');
        }
        for (int i = 0; i < f.length; i++) {
          separes(
            haut,
            plan.cadre(f[i], plan.lettre(i, f.length), plan.em),
            '$lecon : en haut, et la lettre $i',
          );
          separes(
            seule,
            plan.cadre(f[i], plan.seule, plan.emSeule),
            '$lecon : en haut, et la lettre $i seule',
          );
        }
        // A la fin, a cote de la tour ; jamais sur elle.
        final Rect fin = plan.jusquAuPhare(plan.bulleBilal!);
        final Rect tour = Rect.fromLTRB(
          plan.phare.left,
          plan.phare.top,
          plan.phare.left + plan.phare.width * 377 / 414,
          plan.phare.bottom,
        );
        dedans(fin, ecran, '$lecon : la fin');
        separes(fin.inflate(8), tour, '$lecon : la fin, et le phare');
        expect(fin.width, greaterThanOrEqualTo(plan.bulleBilal!.width));
      }
    });

    test('la main qui montre, une fois posee, laisse lire la consigne', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        // Une ligne, au milieu de sa place : la pastille « A toi », le mot.
        final double haut =
            plan.texte.center.dy -
            math.max(0.47 * plan.corpsTexte + 4, 0.65 * plan.corpsTexte);
        for (final FormeLettre f in _formes(lecon)) {
          if (f.nombre == 0) continue;
          final double bout =
              plan.seule.dy + f.place(f.zone, f.nombre, 0).$2 * plan.emSeule;
          final double angle = plan.coucher(bout);
          expect(angle, inInclusiveRange(0, math.pi / 4 + 0.02));
          if (bout > plan.texte.bottom) {
            expect(angle, 0, reason: '$lecon : rien a couvrir');
            continue;
          }
          expect(
            bout + PlanPoints.profondeurMain(angle) * plan.main,
            lessThanOrEqualTo(haut),
            reason: '$lecon, ${f.zone.name}',
          );
        }
      }
    });

    test('les boutons ont leur place, le phare au-dessus', () {
      for (final String lecon in lettresDuJeu.keys) {
        final PlanPoints plan = planDe(lecon);
        final Rect p = plan.phare, b = plan.boutons;
        dedans(b, ecran, 'les boutons');
        separes(b, plan.khadija, 'les boutons, et Khadija');
        separes(b, plan.bilal, 'les boutons, et Bilal');
        if (plan.boutonsEnColonne) {
          // Deux boutons de cinquante-deux, l'un sur l'autre.
          expect(b.width, greaterThan(140));
          expect(b.height, greaterThanOrEqualTo(112));
          expect(b.top, greaterThanOrEqualTo(plan.texte.bottom - 0.5));
        } else {
          expect(b.width, greaterThan(250));
          expect(b.height, greaterThanOrEqualTo(48));
        }
        dedans(p, ecran, 'le phare');
        expect(p.bottom, lessThanOrEqualTo(plan.sol));
        expect(p.width / p.height, moreOrLessEquals(414 / 400));
        separes(p, b, 'le phare, et les boutons');
        separes(p, plan.khadija, 'le phare, et Khadija');
        separes(p, plan.bilal, 'le phare, et Bilal');
        // Aussi grand que la place le permet : il touche ses bords, ou va du
        // sol au haut de l'ecran.
        expect(
          p.width >= plan.zone.width - 1 ||
              p.top <= (l < 600 || h < 500 ? plan.barre + 5 : 13),
          isTrue,
          reason: '$lecon : $p dans ${plan.zone}',
        );
        if (debout) separes(p, plan.texte, 'le phare, et ce qu\'on lit');
        expect(plan.tour, inInclusiveRange(p.left, p.right));
      }
    });

    test('le titre et la consigne ne se touchent jamais', () {
      expect(premier.titre, greaterThan(l < 600 ? l - 1 : 170));
      if (premier.forme != FormePoints.large) return;
      expect(premier.titre, lessThan(premier.texte.left));
      expect(l - premier.titre, greaterThan(premier.texte.right));
      // De loin, on lit gros.
      expect(premier.corpsTexte, greaterThanOrEqualTo(26));
      expect(premier.texte.height, greaterThan(premier.corpsTexte * 2));
    });
  });
}
