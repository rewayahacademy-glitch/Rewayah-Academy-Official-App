// La performance de Praxis pour une vidéo entière (compétence video-rewayah).
// Ce fichier ne dessine rien et ne simule rien lui-même : il PILOTE la simulation de référence de
// praxis-rewayah (classe Corps : marche à pieds posés, demi-tour, saut, gestes, ressorts, clignements,
// micro-regards, pompon) d'après la piste d'actions écrite par rendu.cjs, et enregistre une image
// PNG transparente de 1080 x 1920 par image de la vidéo, Praxis déjà à sa place à l'écran, avec son
// halo et son ombre au sol.
//
//   PERF=<projet>/sortie/performance.json SORTIE=<dossier> [IMAGES=0,12,300] flutter test test/performance_praxis_test.dart
//
// Les seules retouches du code de référence sont des prises ajoutées par rendre_praxis.sh (inclinaison
// tenue, mains placées, doigt orienté) ; le dessin (yeux, toque, couleurs) n'est pas touché.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rendu_praxis/entree_lumiere.dart';
import 'package:rendu_praxis/entree_praxis.dart';
import 'package:rendu_praxis/entree_textes.dart';

const double pasSim = 1 / 120;
const double echelleBoite = 820 / 1024;
const Color lavandeHalo = Color(0xFFDCCAFD), ombreSol = Color(0xFF3A1F63);

double num_(dynamic v, [double d = 0]) => v is num ? v.toDouble() : d;

/// Praxis pendant un plan : un Corps de référence, et ce que la piste lui demande de tenir.
class Acteur {
  Acteur(this.plan, int rang) {
    // « largeur » du scénario = la boîte de l'image (comme les anciens clips de 1024 px, où Praxis était peint à 820).
    L = L0 = num_(plan['largeur'], 500) * echelleBoite;
    sol = num_(plan['sol'], 1360);
    final double x0 = num_(plan['depart_x'], num_(plan['x'], 250));
    c.placer(1, travers: x0 / L0);
    c.fondu.x = 1;
    cibleX = x0 / L0;
    c.poser(Expr.values.byName(repos));
    _base();
    // Mise en place : les ressorts se posent ; chaque plan part d'un instant différent (clignements variés).
    for (int i = 0; i < ((1.5 + rang * 0.83) / pasSim).round(); i++) {
      c.pas(pasSim);
    }
  }

  final Map<String, dynamic> plan;
  final Corps c = Corps();
  late double L, L0, sol;
  String repos = 'sourire';
  double cibleX = 0, rampe = 0, vRampe = 0, vMaxX = 0.9; // la marche : cible en largeurs de Praxis
  bool rampeActive = false;
  double orient = 0; // orientation tenue : -1 dos par la gauche ... 0 face ... +1 dos par la droite
  double? regardX, regardY; // point regardé à l'écran ; null : la caméra
  double? pointeX, pointeY; // point montré à l'écran
  String pointeMain = 'auto';
  List<double>? mainsTenues;
  double baseOuvre = 0, baseRond = 0, enveloppe = 0, ampAvant = 0;
  int tourParole = 0;
  double tailleDe = 0, tailleA = 0, tailleT0 = 0, tailleD = 0;
  final List<(double, void Function())> fins = <(double, void Function())>[];
  int jeton = 0, jetonIncl = 0, jetonTour = 0;

  void _base() {
    baseOuvre = c.ouvre.cible;
    baseRond = c.rond.cible;
  }

  double get xEcran => c.lat.x * L0;
  Offset get centre => Offset(xEcran, sol - (98 - c.hauteurCorps) * L / 200);

  void fin(double t, void Function() f) => fins.add((t, f));

  void action(Map<String, dynamic> a, double t) {
    final double? d = a['duree'] is num ? (a['duree'] as num).toDouble() : null;
    switch (a['type'] as String) {
      case 'aller':
        cibleX = num_(a['x']) / L0;
        vMaxX = num_(a['vitesse'], 0.9);
        if (!rampeActive) {
          rampe = c.lat.cible;
          vRampe = 0;
          rampeActive = true;
          c.anticipe();
        }
      case 'tourner':
        final String v = (a['vers'] ?? 'face') as String;
        final double avant = orient;
        orient = switch (v) { 'dos' => (orient < 0 ? -1 : 1), 'gauche' => -num_(a['angle'], 0.5), 'droite' => num_(a['angle'], 0.5), _ => 0 };
        if (d != null) fin(t + d, () => orient = avant);
      case 'pirouette':
        if (c.tourne.x.abs() < 0.1) {
          c.cote = num_(a['sens'], 1) >= 0 ? 1 : -1;
          c.tourne.cible = 2;
          c.anticipe();
          final int j = ++jetonTour;
          fin(t + (d ?? 1.5), () {
            if (j == jetonTour && c.tourne.cible == 2) {
              c.tourne.x -= 2;
              c.tourne.cible = 0;
            }
          });
        }
      case 'incliner':
        c.pencheEn = num_(a['angle'], 0.1);
        c.hocheEn = num_(a['avant']);
        final int j = ++jetonIncl;
        if (d != null) {
          fin(t + d, () {
            if (j == jetonIncl) {
              c.pencheEn = 0;
              c.hocheEn = 0;
            }
          });
        }
      case 'sauter':
        c.sauter(num_(a['force'], 320));
      case 'sursaut':
        c.sursaut();
      case 'anticipe':
        c.anticipe();
      case 'pietine':
        c.pietine = num_(a['n'], 4).round();
      case 'geste':
        final Geste g = Geste.values.byName(a['geste'] as String);
        c.faire(g);
        fin(t + (d ?? 2.0), () {
          if (c.geste == g) c.faire(Geste.aucun);
        });
      case 'pointer':
        pointeX = num_(a['x']);
        pointeY = num_(a['y']);
        pointeMain = (a['main'] ?? 'auto') as String;
        if (c.geste != Geste.aucun) c.faire(Geste.aucun);
        if (a['regard'] != false) {
          regardX = pointeX;
          regardY = pointeY;
        }
        c.ecrase.v -= 0.9; // il se grandit vers ce qu'il montre
        final double px = pointeX!, py = pointeY!;
        fin(t + (d ?? 1.6), () {
          if (pointeX == px && pointeY == py) {
            pointeX = pointeY = null;
            c.doigtD = c.doigtG = null;
            c.mainsEn = null;
            if (a['regard'] != false && regardX == px) regardX = regardY = null;
          }
        });
      case 'regarder':
        if (a['cible'] == 'camera' || a['x'] == null) {
          regardX = regardY = null;
        } else {
          regardX = num_(a['x']);
          regardY = num_(a['y']);
          final double rx = regardX!;
          if (d != null) {
            fin(t + d, () {
              if (regardX == rx) regardX = regardY = null;
            });
          }
        }
      case 'expression':
        final String e = a['expression'] as String;
        c.poser(Expr.values.byName(e));
        _base();
        if (a['tenir'] == true) {
          repos = e;
        } else if (d != null) {
          final int j = ++jeton;
          fin(t + d, () {
            if (j == jeton) {
              c.poser(Expr.values.byName(repos));
              _base();
            }
          });
        }
      case 'fier':
        // NOUVEAU (à montrer au directeur) : mains sur les hanches, il se grandit, yeux fermés de contentement.
        mainsTenues = <double>[-78, 62, 34, 78, 62, 34];
        c.etire.cible = 1;
        c.chapeau.v -= 120;
        c.poser(Expr.paisible);
        _base();
        final int j = ++jeton;
        fin(t + (d ?? 1.4), () {
          mainsTenues = null;
          c.mainsEn = null;
          c.etire.cible = 0;
          if (j == jeton) {
            c.poser(Expr.values.byName(repos));
            _base();
          }
        });
      case 'bras_ouverts':
        // NOUVEAU (à montrer au directeur) : les deux mains s'écartent en grand, un peu levées.
        mainsTenues = <double>[-120, -46, 24, 120, -46, 24];
        c.ecrase.v -= 1.2;
        fin(t + (d ?? 1.2), () {
          mainsTenues = null;
          c.mainsEn = null;
        });
      case 'mains':
        final List<dynamic> g = (a['gauche'] ?? <dynamic>[]) as List<dynamic>, dr = (a['droite'] ?? <dynamic>[]) as List<dynamic>;
        double v(List<dynamic> l, int i) => i < l.length ? num_(l[i]) : double.nan;
        final List<double> m = <double>[v(g, 0), v(g, 1), v(g, 2), v(dr, 0), v(dr, 1), v(dr, 2)];
        mainsTenues = m;
        fin(t + (d ?? 1.2), () {
          if (identical(mainsTenues, m)) {
            mainsTenues = null;
            c.mainsEn = null;
          }
        });
      case 'taille':
        tailleDe = L;
        tailleA = a['largeur'] is num ? num_(a['largeur']) * echelleBoite : L;
        tailleT0 = t;
        tailleD = d ?? 1.0;
        c.pietine = math.max(c.pietine, (tailleD / 0.2).round());
      default:
        throw StateError('action de Praxis inconnue : ${a['type']}');
    }
  }

  /// Un pas de simulation. [amp] : volume de la voix à cet instant (0 à 1).
  void pas(double t, double amp) {
    fins.removeWhere(((double, void Function()) e) {
      if (e.$1 <= t) {
        e.$2();
        return true;
      }
      return false;
    });
    // La marche : la cible avance à vitesse bornée, départ et arrêt progressifs ; le ressort et les pieds
    // de la référence font le reste (un pied posé ne glisse pas).
    bool marche = false;
    if (rampeActive) {
      final double vC = cl((cibleX - rampe) * 3.4, -vMaxX, vMaxX);
      vRampe += (vC - vRampe) * math.min(1, pasSim * 6.5);
      rampe += vRampe * pasSim;
      c.lat.cible = rampe;
      marche = (cibleX - c.lat.x).abs() > 0.06;
      if ((cibleX - rampe).abs() < 0.003 && vRampe.abs() < 0.02) {
        c.lat.cible = rampe = cibleX;
        rampeActive = false;
      }
    }
    // Il se tourne de trois quarts vers où il marche, puis revient à l'orientation tenue.
    final double voulu = marche ? (cibleX > c.lat.x ? 0.2 : -0.2) : orient;
    if (c.tourne.cible < 1.5) {
      final double sens = voulu == 0 ? c.cote : (voulu > 0 ? 1 : -1);
      if (sens != c.cote && c.tourne.x.abs() > 0.03) {
        c.tourne.cible = 0; // repasser de face avant de changer de côté
      } else {
        c.cote = sens;
        c.tourne.cible = voulu.abs();
      }
    }
    if (tailleD > 0) {
      final double k = cl((t - tailleT0) / tailleD);
      L = tailleDe + (tailleA - tailleDe) * lisse(k);
      if (k >= 1) tailleD = 0;
    }
    // Le regard.
    final Offset o = centre;
    if (regardX != null) {
      c.regarder((regardX! - o.dx) / 320, (regardY! - o.dy) / 320);
    } else {
      c.regarder(0, 0);
    }
    // Les mains : un point montré, une pose tenue, ou les mains qui accompagnent la parole.
    enveloppe += ((amp > 0.05 ? 1.0 : 0.0) - enveloppe) * math.min(1, pasSim * (amp > 0.05 ? 7 : 2.2));
    if (amp > 0.05 && ampAvant <= 0.05 && enveloppe < 0.25) {
      tourParole++;
      c.ecrase.v -= 0.5;
    }
    ampAvant = amp;
    if (pointeX != null) {
      final double u = L / 200;
      final double ex = (pointeX! - o.dx) / u, ey = (pointeY! - o.dy) / u, n = math.max(1, math.sqrt(ex * ex + ey * ey));
      final double dx = ex / n, dy = ey / n;
      final bool droite = pointeMain == 'droite' || (pointeMain == 'auto' && dx >= 0);
      final double r = 110 + 20 * math.max(0, -dy), z = 30;
      final double th = c.lacet, ct = math.cos(th), st = math.sin(th);
      final double mx = ct.abs() > 0.35 ? (dx * r - z * st) / ct : dx * r, my = dy * r;
      final double sec = math.sin(c.tGeste * 7).abs() * 3; // il insiste un peu du doigt
      c.mainsEn = droite ? <double>[double.nan, double.nan, double.nan, mx + dx * sec, my + dy * sec, z] : <double>[mx + dx * sec, my + dy * sec, z, double.nan, double.nan, double.nan];
      c.doigtD = droite ? Offset(dx * 28, dy * 28) : null;
      c.doigtG = droite ? null : Offset(dx * 28, dy * 28);
    } else if (mainsTenues != null) {
      c.mainsEn = mainsTenues;
    } else if (enveloppe > 0.02 && c.geste == Geste.aucun && !marche) {
      // Parole : une main se lève et accompagne la phrase, l'autre suit à peine ; on change de main à chaque phrase.
      final double e = enveloppe, s = math.sin(t * 3.1) * 7 * e, h = 46 * e + 10 * amp * e;
      final bool dr = tourParole.isEven;
      c.mainsEn = dr ? <double>[double.nan, 54 - h * 0.25, double.nan, 92 - 10 * e + s, 54 - h, 14 + 30 * e] : <double>[-92 + 10 * e - s, 54 - h, 14 + 30 * e, double.nan, 54 - h * 0.25, double.nan];
    } else {
      c.mainsEn = null;
    }
    // La bouche suit le volume de la voix.
    if (amp > 0.05) {
      c.ouvre.cible = math.max(baseOuvre, 0.16 + 0.62 * amp);
      c.rond.cible = math.max(baseRond * 0.4, 0.10 + 0.22 * math.sin(t * 6.3).abs());
    } else {
      c.ouvre.cible = baseOuvre;
      c.rond.cible = baseRond;
    }
    c.pas(pasSim);
  }

  void peindre(Canvas canvas) {
    final double x = xEcran, l = L;
    if (plan['halo'] != false) {
      // Sa lumière : un seul dégradé continu, lavande, arrêté au sol.
      final double d = l * 1.5;
      final Offset o = Offset(x, sol - l * 0.43);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, 1080, sol - 16));
      canvas.drawCircle(
          o,
          d / 2,
          Paint()
            ..shader = ui.Gradient.radial(o, d / 2, <Color>[lavandeHalo.withValues(alpha: 0.55), lavandeHalo.withValues(alpha: 0.22), lavandeHalo.withValues(alpha: 0)], <double>[0, 0.55, 1]));
      canvas.restore();
    }
    final double k = 1 - cl(-c.y / 260, 0, 0.45); // l'ombre rétrécit quand il saute
    canvas.drawOval(Rect.fromCenter(center: Offset(x, sol + l * 0.005), width: l * 0.54 * k, height: l * 0.05 * k), Paint()..color = ombreSol.withValues(alpha: 0.55 + 0.45 * k));
    peindrePraxis(canvas, c, Offset(x, sol), l, Eclairage(couleur: Teinte.coeur, dir: const Offset(0, -1), contre: 0.7));
  }
}

void main() {
  testWidgets('performance', (WidgetTester tester) async {
    await tester.runAsync(() async {
      final Map<String, dynamic> perf = jsonDecode(File(Platform.environment['PERF']!).readAsStringSync()) as Map<String, dynamic>;
      final String out = Platform.environment['SORTIE']!;
      Directory(out).createSync(recursive: true);
      final int fps = perf['fps'] as int, nb = perf['nb'] as int;
      final List<double> bouche = (perf['bouche'] as List<dynamic>).map((dynamic v) => (v as num).toDouble()).toList();
      final List<Map<String, dynamic>> plans = (perf['plans'] as List<dynamic>).cast<Map<String, dynamic>>();
      final List<Map<String, dynamic>> actions = (perf['actions'] as List<dynamic>).cast<Map<String, dynamic>>()..sort((Map<String, dynamic> a, Map<String, dynamic> b) => (a['t'] as num).compareTo(b['t'] as num));
      final String img = Platform.environment['IMAGES'] ?? '';
      final Set<int>? voulues = img.isEmpty ? null : img.split(',').map(int.parse).toSet();
      const double avance = 1.0; // chaque plan commence à jouer une seconde avant d'être vu (il arrive déjà en mouvement)
      int rendues = 0;
      for (int ip = 0; ip < plans.length; ip++) {
        final Map<String, dynamic> p = plans[ip];
        final double debut = num_(p['debut']), fin = num_(p['fin']);
        final int f0 = (debut * fps).round(), f1 = math.min(nb, (fin * fps).round());
        if (voulues != null && !voulues.any((int f) => f >= f0 && f < f1)) continue;
        final Acteur a = Acteur(p, ip);
        final List<Map<String, dynamic>> miennes = actions.where((Map<String, dynamic> x) => x['plan'] == p['n']).toList();
        int ia = 0;
        final int sub = (1 / fps / pasSim).round();
        double t = debut - avance;
        for (int f = f0 - (avance * fps).round(); f < f1; f++) {
          if (f >= f0 && (voulues == null || voulues.contains(f))) {
            final ui.PictureRecorder rec = ui.PictureRecorder();
            a.peindre(Canvas(rec, const Rect.fromLTWH(0, 0, 1080, 1920)));
            final ui.Image im = await rec.endRecording().toImage(1080, 1920);
            final ByteData? b = await im.toByteData(format: ui.ImageByteFormat.png);
            File('$out/${f.toString().padLeft(5, '0')}.png').writeAsBytesSync(b!.buffer.asUint8List());
            im.dispose();
            rendues++;
          }
          final double amp = f >= 0 && f < bouche.length ? bouche[f] : 0;
          for (int s = 0; s < sub; s++) {
            while (ia < miennes.length && num_(miennes[ia]['t']) <= t + 1e-9) {
              a.action(miennes[ia], t);
              ia++;
            }
            a.pas(t, amp);
            t += pasSim;
          }
        }
      }
      // ignore: avoid_print
      print('performance : $rendues images dans $out');
    });
  }, timeout: const Timeout(Duration(minutes: 60)));
}
