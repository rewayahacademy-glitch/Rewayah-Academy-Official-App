// Rendu hors écran de Praxis pour les vidéos (compétence video-rewayah).
// Le dessin vient du code de référence de la compétence praxis-rewayah (lib/entree_*.dart) :
// ce fichier ne dessine rien, il règle une pose et enregistre des PNG RGBA 1024 x 1028 à 30 i/s.
//
//   SORTIE=/chemin/elements/praxis CLIPS=bouche,sourire flutter test test/rendu_praxis_test.dart
//
// CLIPS absent : tous les clips. Sol entre les pieds en (512, 1002) dans toutes les images.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rendu_praxis/entree_lumiere.dart';
import 'package:rendu_praxis/entree_praxis.dart';
import 'package:rendu_praxis/entree_textes.dart';

const int W = 1024, H = 1028;
final String out = Platform.environment['SORTIE']!;
final Set<String> voulus = (Platform.environment['CLIPS'] ?? '').split(',').where((String s) => s.isNotEmpty).toSet();
bool veut(String nom) => voulus.isEmpty || voulus.contains(nom);

Corps neuf(Expr e) {
  final Corps c = Corps()..placer(1)..poser(e);
  c.fondu.x = 1;
  c.prochainClin = 1e9; // les clignements sont commandés, jamais au hasard : rendu reproductible
  c.prochainMicro = 1e9;
  return c;
}

void avance(Corps c, double s, {double echelle = 1}) {
  final int n = (s * 120).round();
  for (int i = 0; i < n; i++) {
    c.pas(echelle / 120);
  }
}

Future<void> image(Corps c, String chemin) async {
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas canvas = Canvas(rec, Rect.fromLTWH(0, 0, W.toDouble(), H.toDouble()));
  peindrePraxis(canvas, c, Offset(W / 2, 1002), 820, Eclairage(couleur: Teinte.coeur, dir: const Offset(0, -1), contre: 0.7));
  final ui.Image img = await rec.endRecording().toImage(W, H);
  final ByteData? b = await img.toByteData(format: ui.ImageByteFormat.png);
  File(chemin).writeAsBytesSync(b!.buffer.asUint8List());
  img.dispose();
}

/// Rend [duree] secondes à 30 i/s ; [evt] est appelé à chaque image avec son temps.
Future<void> clip(String nom, Corps c, double duree, void Function(Corps, double) evt, {double echelle = 1}) async {
  if (!veut(nom)) return;
  final Directory d = Directory('$out/$nom')..createSync(recursive: true);
  avance(c, 2.0, echelle: echelle);
  final int n = (duree * 30).round();
  for (int i = 0; i < n; i++) {
    evt(c, i / 30);
    await image(c, '${d.path}/${(i + 1).toString().padLeft(4, '0')}.png');
    avance(c, 1 / 30, echelle: echelle);
  }
}

/// Expression qui part du neutre : la transition est dans le clip, on fige la dernière image.
Future<void> expression(String nom, Expr e, {bool sursaut = false}) => clip(nom, neuf(Expr.neutre), 1.5, (Corps c, double t) {
      if ((t - 0.1).abs() < 0.017) {
        c.poser(e);
        if (sursaut) c.sursaut();
      }
    });

void main() {
  testWidgets('rendu', (WidgetTester tester) async {
    await tester.runAsync(() async {
      // Boucle exacte de 2 s : la respiration (sin(temps * 2,1)) fait un tour en 2 s à cette échelle.
      await clip('neutre_respire', neuf(Expr.neutre)..reduit = true, 2.0, (Corps c, double t) {}, echelle: 1.4959965);
      await clip('clignement', neuf(Expr.neutre), 1.0, (Corps c, double t) {
        if ((t - 0.25).abs() < 0.017) c.clin = 1;
      });
      await expression('sourire', Expr.sourire);
      await expression('joie', Expr.joie);
      await expression('etonne', Expr.etonne, sursaut: true);
      await expression('reflexion', Expr.reflexion);
      await expression('gene', Expr.gene);
      await clip('regard_droite', neuf(Expr.neutre), 1.5, (Corps c, double t) {
        if ((t - 0.15).abs() < 0.017) c.regarder(1, 0);
      });
      await clip('regard_gauche', neuf(Expr.neutre), 1.5, (Corps c, double t) {
        if ((t - 0.15).abs() < 0.017) c.regarder(-1, 0);
      });

      // « bouche » : 9 ouvertures x 3 paupières, corps immobile. Le gabarit choisit l'image d'après
      // l'amplitude de la voix (o0 fermée ... o8 grande ouverte ; c0 yeux ouverts, c1 mi-clos, c2 fermés)
      // et ajoute lui-même la respiration. Fichiers : bouche/o<0-8>_c<0-2>.png.
      if (veut('bouche')) {
        final Directory d = Directory('$out/bouche')..createSync(recursive: true);
        for (int o = 0; o <= 8; o++) {
          final Corps c = neuf(Expr.sourire)..reduit = true;
          avance(c, 2.0);
          c.ouvre.cible = o == 0 ? 0 : 0.14 + 0.66 * o / 8;
          c.rond.cible = o == 0 ? 0 : 0.12 + 0.16 * (o % 3) / 2;
          for (int i = 0; i < 240; i++) {
            c.ouvre.cible = o == 0 ? 0 : 0.14 + 0.66 * o / 8;
            c.rond.cible = o == 0 ? 0 : 0.12 + 0.16 * (o % 3) / 2;
            c.pas(1 / 120);
          }
          for (int k = 0; k <= 2; k++) {
            c.clin = k / 4; // le clignement est une phase : 0 ouvert, 0,5 fermé
            await image(c, '${d.path}/o${o}_c$k.png');
          }
          c.clin = 0;
        }
      }
    });
  }, timeout: const Timeout(Duration(minutes: 30)));
}
