// Le phare de la fin : chaque lettre entiere dans sa fenetre, ses points
// compris, allumee ou « A renforcer ». Vu par le pilote le 26/12/2026 : ghayn et
// kha depassaient, leur point se perdait sur le mur ou se collait a la lettre du
// dessus, et l'enfant lisait une autre lettre que la sienne.
//
// L'image est mesuree, fenetre par fenetre : la lettre d'un seul trait, ses
// points ronds, rien contre le bord.

import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/features/livres_classe/histoire_points.dart';
import 'package:rewayah_academy/features/livres_classe/phare_points.dart';
import 'package:rewayah_academy/features/livres_classe/plan_points.dart';

import '../../capture/outil_capture.dart';
import '../../theme/support/contraste.dart';

/// Des pixels par point d'ecran.
const double _densite = 5;

/// Toutes les lettres, trois par trois ; puis les treize jeux, ou une lettre
/// donne sa taille aux deux autres.
final List<List<String>> _phares = <List<String>>[
  for (int i = 0; i < formesDesLettres.length; i += 3)
    <String>[
      for (int k = i; k < i + 3; k++)
        formesDesLettres.keys.elementAt(k % formesDesLettres.length),
    ],
  for (final String code in lettresDuJeu.keys) lettresDeLaLecon(code),
];

/// La fenetre de la lettre de rang [i], telle qu'elle est dessinee.
RRect _fenetre(PlanPoints plan, int i) {
  final double u = plan.phare.height / PlanPoints.phareHaut;
  final double bas = plan.phare.bottom - (2 - i) * 84 * u;
  return RRect.fromRectAndCorners(
    Rect.fromLTRB(plan.tour - 58 * u, bas - 77 * u, plan.tour + 58 * u, bas),
    topLeft: Radius.circular(40 * u),
    topRight: Radius.circular(40 * u),
  );
}

/// Une tache d'encre : son aire, et la boite qui la contient, en pixels.
class _Tache {
  int aire = 0;
  int gauche = 1 << 30, haut = 1 << 30, droite = -1, bas = -1;

  int get large => droite - gauche + 1;
  int get grand => bas - haut + 1;

  /// Un disque entier remplit pi/4 de son carre.
  bool get ronde {
    final double plein = aire / (large * grand);
    return (large - grand).abs() <= 2 && plein > 0.7 && plein < 0.87;
  }

  @override
  String toString() => '$aire ($large x $grand)';
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final bool sue in <bool>[true, false]) {
    testWidgets('une fenetre ${sue ? 'allumee' : 'eteinte'} : la lettre '
        'entiere, tous ses points', (WidgetTester tester) async {
      final Color fond = AppPaletteJeu.phare[sue ? 6 : 0];
      final Color trait = sue
          ? AppPaletteJeu.lavande.onBackground
          : AppPaletteJeu.phare[4];
      expect(contraste(trait, fond), greaterThan(4.5));
      const Size ecran = Size(390, 844);
      fixerVueCapture(tester, ecran, 1);
      final List<String> defauts = <String>[];
      for (final List<String> lettres in _phares) {
        final PlanPoints plan = PlanPoints(
          ecran,
          formes: PartiePoints(lettres).formes,
          bas: 0,
        );
        await tester.pumpWidget(
          hoteCapture(
            PharePoints(
              key: ValueKey<String>(lettres.join()),
              plan: plan,
              marges: EdgeInsets.zero,
              resultat: <ResultatLettre>[
                for (final String l in lettres) (lettre: l, sue: sue),
              ],
              nom: nomDe,
              aRenforcer: '',
              titreADroite: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final Rect tour = Rect.fromLTRB(
          _fenetre(plan, 0).left - 4,
          _fenetre(plan, 0).top - 4,
          _fenetre(plan, 0).right + 4,
          _fenetre(plan, 2).bottom + 4,
        );
        final OffsetLayer couche =
            tester
                    .renderObject(
                      find
                          .descendant(
                            of: find.byType(PharePoints),
                            matching: find.byType(RepaintBoundary),
                          )
                          .first,
                    )
                    .debugLayer!
                as OffsetLayer;
        late final int large;
        final Uint8List octets = (await tester.runAsync(() async {
          final ui.Image image = await couche.toImage(
            tour,
            pixelRatio: _densite,
          );
          large = image.width;
          final ByteData lu = (await image.toByteData())!;
          image.dispose();
          return lu.buffer.asUint8List();
        }))!;
        Color couleur(int x, int y) {
          final int i = (y * large + x) * 4;
          return Color.fromARGB(255, octets[i], octets[i + 1], octets[i + 2]);
        }

        double loin(Color a, Color b) =>
            (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
        for (int i = 0; i < 3; i++) {
          final RRect f = _fenetre(plan, i);
          final double u = f.width / 116;
          final RRect dedans = f.deflate(1.5 / _densite);
          final RRect libre = f.deflate(3.5 * u);
          final String quoi = '${lettres.join()}, ${lettres[i]}';
          Offset ou(int x, int y) =>
              tour.topLeft + Offset(x + 0.5, y + 0.5) / _densite;
          (int, int) pixel(Offset p) => (
            ((p.dx - tour.left) * _densite).floor(),
            ((p.dy - tour.top) * _densite).floor(),
          );
          // La fenetre est bien la : son fond dedans, le mur dehors.
          for (final (Offset bord, double vers) in <(Offset, double)>[
            (f.outerRect.centerLeft, 1),
            (f.outerRect.centerRight, -1),
          ]) {
            final (int x, int y) = pixel(bord + Offset(vers, 0));
            final (int a, int b) = pixel(bord - Offset(vers, 0));
            if (loin(couleur(x, y), fond) > 0.02 ||
                loin(couleur(a, b), fond) < 0.2) {
              defauts.add('$quoi : la fenetre n\'est pas ou on la mesure');
            }
          }
          final (int x0, int y0) = pixel(f.outerRect.topLeft);
          final (int x1, int y1) = pixel(f.outerRect.bottomRight);
          bool encre(int x, int y) =>
              x >= x0 &&
              x <= x1 &&
              y >= y0 &&
              y <= y1 &&
              dedans.contains(ou(x, y)) &&
              loin(couleur(x, y), trait) < loin(couleur(x, y), fond);
          final Set<int> vues = <int>{};
          final List<_Tache> taches = <_Tache>[];
          bool auBord = false;
          for (int y = y0; y <= y1; y++) {
            for (int x = x0; x <= x1; x++) {
              if (!encre(x, y) || !vues.add(y * large + x)) continue;
              final _Tache t = _Tache();
              final Queue<(int, int)> file = Queue<(int, int)>()..add((x, y));
              while (file.isNotEmpty) {
                final (int a, int b) = file.removeLast();
                t
                  ..aire += 1
                  ..gauche = a < t.gauche ? a : t.gauche
                  ..droite = a > t.droite ? a : t.droite
                  ..haut = b < t.haut ? b : t.haut
                  ..bas = b > t.bas ? b : t.bas;
                if (!libre.contains(ou(a, b))) auBord = true;
                for (final (int c, int d) in <(int, int)>[
                  (a - 1, b),
                  (a + 1, b),
                  (a, b - 1),
                  (a, b + 1),
                ]) {
                  if (encre(c, d) && vues.add(d * large + c)) file.add((c, d));
                }
              }
              taches.add(t);
            }
          }
          taches.sort((_Tache a, _Tache b) => a.aire - b.aire);
          final int points = formesDesLettres[lettres[i]]!.nombre;
          // Le kaf porte un petit kaf dans son creux.
          final int traits = lettres[i] == 'ك' ? 2 : 1;
          if (taches.length != points + traits ||
              !taches.take(points).every((_Tache t) => t.ronde)) {
            defauts.add('$quoi : $points point(s) attendu(s), $taches');
          }
          if (auBord) defauts.add('$quoi : contre le bord de la fenetre');
        }
      }
      expect(defauts, isEmpty, reason: defauts.join('\n'));
    });
  }
}
