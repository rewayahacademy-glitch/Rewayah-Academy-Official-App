// H7 (17/12/2026, directeur : « les scrolls glitch ») : ce qui bouge a sa
// propre couche, et la page qui defile se deplace sans etre repeinte.
// Mesure en navigateur dans docs/current/HARMONISATION-2026-12-17/
// H7-DIAGNOSTIC.md ; ici, les couches et les ilots ([IlotVivant]).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/core/widgets/halo_lumiere.dart';
import 'package:rewayah_academy/core/widgets/ilot_vivant.dart';
import 'package:rewayah_academy/core/widgets/lumiere_autour.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../../support/harnais.dart';

void main() {
  testWidgets('la page qui defile a sa propre couche', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hote(
        const PageShell(
          titre: 'Accueil',
          child: SizedBox(height: 2000, child: Text('Contenu')),
        ),
      ),
    );
    final SingleChildScrollView defilement = tester.widget(
      find.byType(SingleChildScrollView).first,
    );
    expect(defilement.child, isA<RepaintBoundary>());
  });

  testWidgets('la lumiere qui tourne a sa propre couche', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hote(
        const PageShell(
          titre: 'Accueil',
          child: LumiereAutour(
            nature: NatureHalo.urgent,
            child: AppCard(child: Text('Carte')),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final Finder lumiere = find.byKey(HaloLumiere.lumiereKey);
    expect(lumiere, findsOneWidget);
    // Son ilot : sa propre portee de construction et sa propre couche.
    expect(
      find.ancestor(of: lumiere, matching: find.byType(IlotVivant)),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
  });

  group('IlotVivant', () {
    // Ce qui se reconstruit a chaque image, comme Praxis eveille.
    Widget page({required bool ilot}) => Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints _) => Column(
          children: <Widget>[
            const Text('Au-dessus'),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ilot
                  ? const IlotVivant(taille: Size(40, 30), child: _Bat())
                  : const SizedBox(width: 40, height: 30, child: _Bat()),
            ),
            const Text('Au-dessous'),
          ],
        ),
      ),
    );

    Future<int> peintsEnDixImages(WidgetTester tester) async {
      int peints = 0;
      debugProfilePaintsEnabled = true;
      debugOnProfilePaint = (RenderObject _) => peints++;
      try {
        for (int i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      } finally {
        debugProfilePaintsEnabled = false;
        debugOnProfilePaint = null;
      }
      return peints;
    }

    testWidgets('sans ilot, toute la page se repeint a chaque image', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(page(ilot: false));
      await tester.pump();
      final int peints = await peintsEnDixImages(tester);
      // Les deux textes sur le chemin de la mise en page, a chaque image.
      expect(peints, greaterThanOrEqualTo(10 * 3));
    });

    testWidgets("avec l'ilot, seul l'enfant se repeint, a la meme place", (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(page(ilot: false));
      final Rect avant = tester.getRect(find.byType(_Bat));
      await tester.pumpWidget(page(ilot: true));
      await tester.pump();
      expect(tester.getRect(find.byType(_Bat)), avant);
      final List<String> peints = <String>[];
      debugProfilePaintsEnabled = true;
      debugOnProfilePaint = (RenderObject r) => peints.add('${r.runtimeType}');
      try {
        for (int i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      } finally {
        debugProfilePaintsEnabled = false;
        debugOnProfilePaint = null;
      }
      expect(peints, isNot(contains('RenderParagraph')));
      expect(
        peints.where((String r) => r == 'RenderCustomPaint'),
        hasLength(10),
      );
    });

    testWidgets("l'ilot qui remplit garde la place recue", (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 120,
              height: 48,
              child: IlotVivant.remplit(child: _Bat()),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(_Bat)), const Size(120, 48));
    });

    testWidgets("l'ilot repond aux mesures comme l'enfant qu'il remplace", (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Taille fixe : ses mesures sont sa taille.
                const IntrinsicWidth(
                  child: IlotVivant(taille: Size(40, 30), child: _Bat()),
                ),
                // Qui remplit : il ne demande rien, comme l'eau avant lui.
                SizedBox(
                  width: 100,
                  child: IntrinsicHeight(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 10),
                      child: const IlotVivant.remplit(child: _Bat()),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(_Bat).first), const Size(40, 30));
      expect(tester.getSize(find.byType(_Bat).last), const Size(100, 10));
      final RenderBox fixe = tester.renderObject<RenderBox>(
        find.byType(IlotVivant).first,
      );
      expect(
        fixe.getDryLayout(BoxConstraints.loose(const Size(200, 200))),
        const Size(40, 30),
      );
    });
  });
}

/// Un dessin qui se reconstruit a chaque image, tant qu'il est a l'ecran.
class _Bat extends StatefulWidget {
  const _Bat();

  @override
  State<_Bat> createState() => _EtatBat();
}

class _EtatBat extends State<_Bat> with SingleTickerProviderStateMixin<_Bat> {
  late final Ticker _horloge = createTicker((Duration d) {
    setState(() => _t = d.inMicroseconds / 1e6);
  });
  double _t = 0;

  @override
  void initState() {
    super.initState();
    // ignore: discarded_futures
    _horloge.start();
  }

  @override
  void dispose() {
    _horloge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _Peintre(_t), child: const SizedBox.expand());
}

class _Peintre extends CustomPainter {
  _Peintre(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(_Peintre ancien) => ancien.t != t;
}
