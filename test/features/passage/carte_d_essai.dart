// Ce que partagent les essais des deux pieces qui montrent un passage : un ecran
// qui garde le passage donne, le doigt, et ce qu'on lit a l'ecran.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RenderParagraph;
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

/// Le bord du texte de la page ouverte, du cote du rond de [bout].
double bordDuTexte(WidgetTester tester, Bout bout) {
  final Iterable<Rect> b = zones(tester).expand((ZoneDePage z) => z.bandes);
  return bout == Bout.debut
      ? b.map((Rect r) => r.right).reduce(math.max)
      : b.map((Rect r) => r.left).reduce(math.min);
}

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
    if ((e.widget as Text).data?.replaceAll('\u00A0', ' ') case final String s
        when s.trim().isNotEmpty)
      s,
].join(' | ');

String bout(WidgetTester tester, Bout b) =>
    texteDe(tester, CadreDuPassage.cleBout(b));

/// Dans les deux cases, aucun mot n'est coupe ni cache, leurs titres tiennent sur
/// une ligne et leurs noms sur trois.
void motsEntiers(WidgetTester tester) {
  for (final Bout b in Bout.values) {
    final Finder boite = find.byKey(CadreDuPassage.cleBout(b));
    final Rect la = tester.getRect(boite);
    final Finder mots = find.descendant(
      of: boite,
      matching: find.byType(RichText),
    );
    for (int i = 0; i < mots.evaluate().length; i++) {
      final RenderParagraph r = tester.renderObject(mots.at(i));
      final Rect ou = tester.getRect(mots.at(i));
      expect(ou.left, greaterThanOrEqualTo(la.left), reason: '$b, mots $i');
      expect(ou.right, lessThanOrEqualTo(la.right), reason: '$b, mots $i');
      expect(
        r.getMinIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(r.size.width + 0.01),
        reason: '$b : un mot plus long que sa ligne, « ${r.text} »',
      );
    }
    // Une ligne fait 20 points.
    final TextScaler echelle = MediaQuery.textScalerOf(tester.element(boite));
    expect(
      tester.getSize(mots.first).height,
      lessThanOrEqualTo(echelle.scale(20)),
      reason: '$b : le titre de la case',
    );
    expect(
      tester.getSize(mots.last).height,
      lessThanOrEqualTo(echelle.scale(60)),
      reason: '$b : son nom, sur trois lignes au plus',
    );
  }
}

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
