// PE-F8 (defaut vu en production le 21/11/2026 : « pendant l'ecriture de sa
// phrase, un mot passe sur la toque de Praxis ») : aucun mot, a aucune image,
// ne recouvre la toque ni le haut du visage, ni ne sort des bornes de sa
// ligne. Le test rejoue la vraie parole : `Theatre.dire` (les vrais `MotVol`,
// leur place dans la phrase), le temps du theatre image par image, puis le
// calcul de `ScenePeintre` pour chaque mot (`Theatre.motPeint`), dans ses deux
// phases (le vol de la bouche a sa place, puis l'envol vers la porte). La
// toque se souleve et retombe, le corps monte et descend, penche, et le
// pompon balance pendant ce temps. En francais (une ligne, puis deux) et en
// arabe ; page d'entree au telephone (320 et 390), ecran plein (412, paysage
// 915 x 412, 1440), et a cote de la carte a 1280 (aussi en arabe, carte a
// gauche).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_entree.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';

typedef _Cas = (String, Size, CadreScene, double, Rect);

const String _court = 'Votre adresse, et je vous ouvre';
const String _long =
    'Encore un instant, ça arrive, je prépare votre espace de travail';

/// Le plus grand pas permis d'une image a l'autre, a 240 images par seconde
/// (`Theatre.longueurVive` : 2 400 points par seconde au plus, 10 par image,
/// plus ce que la toque bouge), et le plus grand ecart a la bouche a la
/// premiere image ou le mot se voit.
const double _pasMax = 16, _naissanceMax = 12;

const String _arabe = 'لحظة من فضلك، اقتربنا';

List<_Cas> _cas(bool rtl) => <_Cas>[
  (
    'telephone 320',
    const Size(320, 568),
    CadreScene.tel,
    568 * 0.42,
    Rect.zero,
  ),
  (
    'telephone 390',
    const Size(390, 844),
    CadreScene.tel,
    844 * 0.42,
    Rect.zero,
  ),
  (
    'plein 412',
    const Size(412, 915),
    CadreScene.telPlein,
    solOuverture(const Size(412, 915), reservePiedOuverture),
    Rect.zero,
  ),
  (
    'plein 915 x 412',
    const Size(915, 412),
    CadreScene.largePlein,
    solOuverture(const Size(915, 412), reservePiedOuverture),
    Rect.zero,
  ),
  (
    'plein 1440',
    const Size(1440, 900),
    CadreScene.largePlein,
    solOuverture(const Size(1440, 900), reservePiedOuverture),
    Rect.zero,
  ),
  (
    'carte 1280',
    const Size(1280, 800),
    CadreScene.large,
    800,
    rtl
        ? const Rect.fromLTWH(64, 0, 448, 800)
        : const Rect.fromLTWH(1280 - 448 - 64, 0, 448, 800),
  ),
];

void main() {
  for (final (String langue, String phrase, bool arabe)
      in <(String, String, bool)>[
        ('francais court', _court, false),
        ('francais deux lignes', _long, false),
        ('arabe', _arabe, true),
      ]) {
    for (final (
          String nom,
          Size taille,
          CadreScene cadre,
          double haut,
          Rect carte,
        )
        in _cas(arabe)) {
      testWidgets('$nom, $langue : aucun mot sur la toque, ni hors de sa ligne', (
        WidgetTester tester,
      ) async {
        final Theatre th = Theatre()
          ..arabe = arabe
          ..styleBase = const TextStyle(fontSize: 24)
          ..geo = Geo(taille, cadre, arabe, haut, carte, cam: 1);
        addTearDown(th.dispose);
        th.px
          ..lnZ = th.geo.lnZ
          ..hc = th.geo.hc
          ..placer(1);
        expect(
          th.bouchePraxis.dy,
          greaterThan(th.zoneSansMots.bottom),
          reason: 'la bouche est sous la toque et les yeux',
        );
        final Future<void> dit = th.dire(phrase, tenir: 0.6);
        final Parole pa = th.parole!;
        final List<MotVol> mots = List<MotVol>.of(pa.mots);
        expect(mots, isNotEmpty);
        if (phrase == _long) {
          final Set<int> lignes = mots
              .map((MotVol m) => m.fin.dy.round())
              .toSet();
          expect(lignes.length, 2, reason: 'la phrase tient sur deux lignes');
        }
        final ({double gauche, double droite}) bornes = th.bornesMots;
        final List<String> fautes = <String>[];
        int vols = 0, envols = 0;
        // La continuite : ou chaque mot etait a l'image d'avant, le plus
        // grand pas d'une image a l'autre, et l'ecart a la bouche a sa
        // premiere image.
        final Map<MotVol, Offset> avant = <MotVol, Offset>{};
        double pasMax = 0, naissanceMax = 0;
        String detailPas = '';
        // Le ressort ralenti des longs chemins : chaque mot arrive a sa place
        // avant de s'envoler.
        final Set<MotVol> arrives = <MotVol>{}, partisTot = <MotVol>{};
        double temps = 0;
        // Douze secondes au plus, a 240 images par seconde : un vrai
        // mouvement fait des pas quatre fois plus courts qu'a 60, un saut
        // garde sa taille.
        for (int i = 0; i < 2880 && th.parole != null; i++) {
          th.avancer(1 / 240);
          temps += 1 / 240;
          // Ce que le corps fait pendant la phrase : la toque se souleve et
          // retombe, le corps monte et descend, penche, le pompon balance.
          th.px.chapeau.x = -18 * (0.5 + 0.5 * math.sin(temps * 5.1));
          th.px.bob.x = 6 * math.sin(temps * 3.3);
          th.px.penche.x = 0.08 * math.sin(temps * 2.3);
          th.px.roulis.x = 0.05 * math.sin(temps * 4.1);
          th.px.pend = 0.6 * math.sin(temps * 3.7);
          final Rect zone = th.zoneSansMots;
          for (final MotVol m in mots) {
            final ({Offset pos, double sc, double o})? v = th.motPeint(m);
            if (v == null) {
              avant.remove(m);
              continue;
            }
            final Offset? precedent = avant[m];
            if (precedent == null) {
              naissanceMax = math.max(
                naissanceMax,
                (v.pos - m.naissance).distance,
              );
            } else {
              final double pas = (v.pos - precedent).distance;
              if (pas > pasMax) {
                pasMax = pas;
                detailPas =
                    'i=$i t=${m.t.x.toStringAsFixed(3)} e=${m.s.x.toStringAsFixed(3)} '
                    '$precedent -> ${v.pos} zone $zone fin ${m.fin} nais ${m.naissance}';
              }
            }
            avant[m] = v.pos;
            final Rect r = Rect.fromCenter(
              center: v.pos,
              width: m.taille.width * v.sc,
              height: m.taille.height * v.sc,
            );
            final bool envol = m.s.x > 0.001;
            if (m.t.x >= 0.9) arrives.add(m);
            if (envol && !arrives.contains(m)) partisTot.add(m);
            if (envol) {
              envols++;
            } else {
              vols++;
            }
            if (r.overlaps(zone)) {
              fautes.add(
                '${envol ? 'envol' : 'vol'} t=${m.t.x.toStringAsFixed(2)} '
                'e=${m.s.x.toStringAsFixed(2)} : $r sur $zone',
              );
            }
            // Les bornes valent pour le texte du mot (son image a 6 points de
            // halo de chaque cote), a sa taille posee : le rebond du ressort
            // (jusqu'a 1,18) deborde un instant autour de son centre, comme
            // la ligne posee elle-meme.
            final double demi = (m.taille.width - 12) * math.min(v.sc, 1) / 2;
            if (!envol &&
                (v.pos.dx - demi < bornes.gauche - 0.5 ||
                    v.pos.dx + demi > bornes.droite + 0.5)) {
              fautes.add(
                'hors de la ligne : ${v.pos} demi $demi sc ${v.sc}, '
                'bornes $bornes',
              );
            }
          }
        }
        expect(vols, greaterThan(0), reason: 'des mots en vol');
        expect(envols, greaterThan(0), reason: 'des mots en envol');
        expect(pa.fini.isCompleted, isTrue, reason: 'la phrase finit');
        // Le mot nait a la bouche et avance sans saut (revue du 04/12 : il
        // sautait de 100 a 280 points en une image).
        expect(
          naissanceMax,
          lessThan(_naissanceMax),
          reason: 'le mot nait a la bouche',
        );
        expect(partisTot, isEmpty, reason: 'un mot part avant d arriver');
        expect(
          pasMax,
          lessThan(_pasMax),
          reason: 'aucun saut d une image : $detailPas',
        );
        await dit;
        expect(fautes.take(5).toList(), isEmpty, reason: '${fautes.length}');
      });
    }
  }

  test('couloir : dans l ecran, de l autre cote s il le faut, '
      'et le mot tient s il ne tient d aucun cote', () {
    // La toque pres du bord droit : la place du mot est a droite, mais le
    // couloir de droite est trop etroit ; le mot passe a gauche.
    const Rect toque = Rect.fromLTRB(250, 100, 370, 180);
    const Size mot = Size(90, 30);
    for (int i = 0; i <= 60; i++) {
      final double tt = i / 50;
      final ({Offset pos, double echelle, double cote}) v = trajetMot(
        const Offset(310, 230),
        const Offset(330, 60),
        tt,
        toque,
        mot,
        gauche: 16,
        droite: 384,
      );
      final Rect r = Rect.fromCenter(
        center: v.pos,
        width: mot.width * v.echelle,
        height: mot.height * v.echelle,
      );
      expect(r.overlaps(toque), isFalse, reason: 't=$tt : $r');
      expect(r.left, greaterThanOrEqualTo(16 - 0.01), reason: 't=$tt : $r');
      if (i > 5 && i < 40) {
        expect(v.pos.dx, lessThan(toque.center.dx), reason: 'a gauche');
      }
    }
    // Aucun cote assez large : le mot reste assez petit pour passer.
    const Rect large = Rect.fromLTRB(60, 100, 260, 180);
    for (int i = 0; i <= 60; i++) {
      final double tt = i / 50;
      final ({Offset pos, double echelle, double cote}) v = trajetMot(
        const Offset(160, 230),
        const Offset(200, 60),
        tt,
        large,
        const Size(140, 30),
        gauche: 16,
        droite: 304,
      );
      final Rect r = Rect.fromCenter(
        center: v.pos,
        width: 140 * v.echelle,
        height: 30 * v.echelle,
      );
      expect(r.overlaps(large), isFalse, reason: 't=$tt : $r');
      expect(r.left, greaterThanOrEqualTo(16 - 0.01));
      expect(r.right, lessThanOrEqualTo(304 + 0.01));
    }
  });
}
