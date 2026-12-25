// Ce que partagent les essais des deux pieces qui montrent un passage : un ecran
// qui garde le passage donne, le doigt, et ce qu'on lit a l'ecran.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/features/passage/cadre_passage.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';

import '../../capture/outil_capture.dart';

/// Une piece, comme les cartes de l'enseignant la posent.
typedef Piece = Widget Function(Passage p, ValueChanged<Passage>? onPassage);

/// Un ecran qui garde le passage donne, comme la carte de l'enseignant.
class CarteDEssai extends StatefulWidget {
  const CarteDEssai(this.passage, this.piece, {this.marque = true, super.key});

  final Passage passage;
  final Piece piece;
  final bool marque;

  @override
  State<CarteDEssai> createState() => EtatCarte();
}

class EtatCarte extends State<CarteDEssai> {
  late Passage garde = widget.passage;
  final List<Passage> donnes = <Passage>[];
  final ScrollController defilement = ScrollController();
  final PageController cartes = PageController();

  void donner(Passage p) => setState(() => garde = p);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PageView(
      controller: cartes,
      children: <Widget>[
        SingleChildScrollView(
          controller: defilement,
          padding: const EdgeInsets.all(12),
          child: widget.piece(
            garde,
            widget.marque
                ? (Passage p) => setState(() {
                    donnes.add(p);
                    garde = p;
                  })
                : null,
          ),
        ),
        const Text('la carte suivante'),
      ],
    ),
  );
}

Future<EtatCarte> ouvrirCarte(
  WidgetTester tester,
  CarteDEssai carte, {
  required List<Override> surcharges,
  Size taille = const Size(390, 1100),
  ThemeMode theme = ThemeMode.light,
  double echelleTexte = 1,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      carte,
      themeMode: theme,
      echelleTexte: echelleTexte,
      surcharges: surcharges,
    ),
  );
  await stabiliser(tester);
  return tester.state(find.byType(CarteDEssai));
}

/// Les endroits de la page ouverte, a l'ecran.
List<ZoneDePage> zones(WidgetTester tester) => tester
    .widget<SurfaceDuPassage>(find.byType(SurfaceDuPassage))
    .zones(tester.renderObject(find.byType(Scaffold)));

/// Ou est l'endroit [b] sur la page ouverte, a l'ecran.
List<Rect> bandes(WidgetTester tester, Borne b) =>
    zones(tester).singleWhere((ZoneDePage z) => z.borne == b).bandes;

Finder rondDe(Bout bout) => find.byKey(SurfaceDuPassage.cleRond(bout));

Offset rond(WidgetTester tester, Bout bout) => tester.getCenter(rondDe(bout));

/// Tire [bout] jusqu'a [la], par petits pas, et garde le doigt pose.
Future<TestGesture> tirer(WidgetTester tester, Bout bout, Offset la) async {
  final Offset depart = rond(tester, bout);
  final TestGesture doigt = await tester.startGesture(depart);
  await tester.pump();
  for (int i = 1; i <= 12; i++) {
    await doigt.moveTo(Offset.lerp(depart, la, i / 12)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  return doigt;
}

/// Le doigt qui montre [b] : il est sous la ligne, pas dessus.
Offset dessous(WidgetTester tester, Bout bout, Borne b) {
  final List<Rect> la = bandes(tester, b);
  final Rect r = bout == Bout.debut ? la.first : la.last;
  return Offset(r.center.dx, r.bottom + 18);
}

String texteDe(WidgetTester tester, Key cle) => <String>[
  for (final Element e
      in find
          .descendant(of: find.byKey(cle), matching: find.byType(Text))
          .evaluate())
    // L'espace insecable d'avant les deux-points.
    (e.widget as Text).data?.replaceAll('\u00A0', ' ') ?? '',
].join(' | ');

String bout(WidgetTester tester, Bout b) =>
    texteDe(tester, CadreDuPassage.cleBout(b));

/// Ce que la lecture dit d'un bout, au-dessus de la page.
String legende(WidgetTester tester, Bout b) => tester
    .widget<Text>(find.byKey(CadreDuPassage.cleBout(b)))
    .data!
    .replaceAll('\u00A0', ' ');

/// Ce que dit la bulle.
String bulle(WidgetTester tester) => texteDe(tester, SurfaceDuPassage.cleBulle);

/// La couleur de l'ecran en [points].
Future<List<Color>> couleurs(WidgetTester tester, List<Offset> points) async =>
    (await tester.runAsync(() async {
      final OffsetLayer couche =
          tester.binding.renderViews.first.debugLayer! as OffsetLayer;
      final ui.Image image = await couche.toImage(
        Offset.zero & tester.view.physicalSize,
      );
      final ByteData octets = (await image.toByteData())!;
      final int largeur = image.width;
      image.dispose();
      Color lire(Offset p) {
        final int i = (p.dy.round() * largeur + p.dx.round()) * 4;
        return Color.fromARGB(
          octets.getUint8(i + 3),
          octets.getUint8(i),
          octets.getUint8(i + 1),
          octets.getUint8(i + 2),
        );
      }

      return points.map(lire).toList();
    }))!;
