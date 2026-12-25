// La barre de defilement est au bord de la fenetre, jamais sur les cartes
// (relecture du lot 1 et pilote, 24/12/2026 : « la barre de defilement qui
// passe sur le bord des cartes ») ; une seule barre par ecran, celle de la page
// (DECISION-DEFILEMENT-2026-11-01).
//
// Avant : une page qui defile avait sa barre au bord de sa colonne, 360 points
// avant le bord d'une fenetre de 1920 ; une page dont la liste defile l'avait au
// bord de la liste, sur ses cartes, 32 points avant.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';

import '../../support/hote_theme.dart';

const Key _bloc = Key('bloc');
const Key _volet = Key('volet');

Widget _table({bool avecLaTete = true}) => DataCollection<int>(
  prendTeteDePage: avecLaTete,
  cle: (int i) => ValueKey<String>('ligne-$i'),
  lignes: List<int>.generate(80, (int i) => i),
  colonnes: <ColonneDonnees<int>>[
    ColonneDonnees<int>(
      titre: 'Nom',
      texte: (int i) => 'Personne $i',
      role: RoleColonne.identifiante,
      flex: 2,
    ),
    ColonneDonnees<int>(titre: 'Classe', texte: (int i) => 'Classe $i'),
  ],
);

/// Les trois facons d'avoir une page qui defile.
final Map<String, Widget> _pages = <String, Widget>{
  'la page defile': const PageShell(
    titre: 'Page',
    child: SizedBox(key: _bloc, height: 4000),
  ),
  'la liste defile avec la tete': PageShell(
    titre: 'Page',
    defilante: false,
    teteAvecLaListe: true,
    child: _table(),
  ),
  'la liste defile sous la tete fixe': PageShell(
    titre: 'Page',
    defilante: false,
    child: _table(avecLaTete: false),
  ),
  'un etat de la page defile': const PageShell(
    titre: 'Page',
    defilante: false,
    child: SingleChildScrollView(child: SizedBox(height: 4000)),
  ),
};

/// Les barres qui se voient : la place de leur poignee.
List<Rect> _barres(WidgetTester tester) {
  final List<Rect> vues = <Rect>[];
  for (final RenderCustomPaint rendu
      in tester.renderObjectList<RenderCustomPaint>(
        find.byWidgetPredicate(
          (Widget w) =>
              w is CustomPaint && w.foregroundPainter is ScrollbarPainter,
        ),
      )) {
    final ScrollbarPainter peintre =
        rendu.foregroundPainter! as ScrollbarPainter;
    if (peintre.fadeoutOpacityAnimation.value == 0) continue;
    final TestRecordingCanvas toile = TestRecordingCanvas();
    peintre.paint(toile, rendu.size);
    for (final RecordedInvocation trait in toile.invocations) {
      if (trait.invocation.memberName != #drawRRect) continue;
      final RRect poignee = trait.invocation.positionalArguments.first as RRect;
      vues.add(poignee.outerRect.shift(rendu.localToGlobal(Offset.zero)));
    }
  }
  return vues;
}

double _position(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .where(
      (ScrollableState s) =>
          s.axisDirection == AxisDirection.down &&
          s.position.maxScrollExtent > 0,
    )
    .single
    .position
    .pixels;

Future<void> _molette(WidgetTester tester, Offset ou, double combien) async {
  final TestPointer souris = TestPointer(1, PointerDeviceKind.mouse)..hover(ou);
  await tester.sendEventToBinding(souris.scroll(Offset(0, combien)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Le geste est-il rendu au navigateur ? Deux doigts de cote sur un pave tactile
/// y reviennent en arriere : une page qui garde le geste retire ce retour.
Future<bool> _renduAuNavigateur(
  WidgetTester tester,
  Offset ou,
  Offset geste,
) async {
  bool rendu = false;
  final TestPointer souris = TestPointer(1, PointerDeviceKind.mouse)..hover(ou);
  await tester.sendEventToBinding(
    souris.scroll(
      geste,
      onRespond: ({required bool allowPlatformDefault}) =>
          rendu |= allowPlatformDefault,
    ),
  );
  await tester.pump();
  return rendu;
}

Future<void> _monter(
  WidgetTester tester,
  Widget page,
  Size taille, {
  TextDirection sens = TextDirection.ltr,
}) async {
  fixerVue(tester, taille);
  await tester.pumpWidget(
    hoteTheme(
      Directionality(textDirection: sens, child: page),
      defilant: false,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final TargetPlatformVariant ordinateurs = TargetPlatformVariant.desktop();
  const TargetPlatformVariant tactiles = TargetPlatformVariant(<TargetPlatform>{
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  for (final MapEntry<String, Widget> cas in _pages.entries) {
    group(cas.key, () {
      for (final double largeur in <double>[1200, 1440, 1920]) {
        testWidgets(
          '$largeur : une seule barre, au bord de la fenetre, et elle '
          'se tire',
          (WidgetTester tester) async {
            await _monter(tester, cas.value, Size(largeur, 900));
            await _molette(tester, Offset(largeur / 2, 500), 40);
            final Rect barre = _barres(tester).single;
            expect(barre.right, inInclusiveRange(largeur - 4, largeur));

            final double avant = _position(tester);
            expect(avant, greaterThan(0));
            final TestGesture main = await tester.startGesture(
              barre.center,
              kind: PointerDeviceKind.mouse,
            );
            await tester.pump();
            await main.moveBy(const Offset(0, 120));
            await tester.pump();
            await main.up();
            await tester.pumpAndSettle();
            expect(_position(tester), greaterThan(avant + 120));
          },
          variant: ordinateurs,
        );
      }

      testWidgets('1920 : la molette defile aussi au-dessus des marges', (
        WidgetTester tester,
      ) async {
        await _monter(tester, cas.value, const Size(1920, 900));
        for (final double x in <double>[20, 1900]) {
          final double avant = _position(tester);
          await _molette(tester, Offset(x, 500), 60);
          expect(_position(tester), avant + 60, reason: 'a $x');
        }
      }, variant: ordinateurs);

      testWidgets('1920 : un geste qui ne fait pas defiler la page reste au '
          'navigateur', (WidgetTester tester) async {
        await _monter(tester, cas.value, const Size(1920, 900));
        for (final double x in <double>[20, 960, 1900]) {
          final Offset ou = Offset(x, 500);
          for (final Offset geste in const <Offset>[
            Offset(60, 0),
            Offset(-60, 0),
            // Deja en haut.
            Offset(0, -60),
          ]) {
            expect(
              await _renduAuNavigateur(tester, ou, geste),
              isTrue,
              reason: '$geste a $x',
            );
          }
          expect(_position(tester), 0, reason: 'a $x');
          expect(
            await _renduAuNavigateur(tester, ou, const Offset(0, 60)),
            isFalse,
            reason: 'a $x',
          );
          expect(_position(tester), 60, reason: 'a $x');
          await _molette(tester, ou, -60);
        }
      }, variant: ordinateurs);

      testWidgets('1920 : la molette avec Maj reste aux rangees', (
        WidgetTester tester,
      ) async {
        await _monter(tester, cas.value, const Size(1920, 900));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        for (final double x in <double>[20, 960, 1900]) {
          await _molette(tester, Offset(x, 500), 60);
          expect(_position(tester), 0, reason: 'a $x');
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      }, variant: ordinateurs);

      testWidgets('la souris au bord la montre avant tout defilement', (
        WidgetTester tester,
      ) async {
        await _monter(tester, cas.value, const Size(1440, 900));
        expect(_barres(tester), isEmpty);
        final TestGesture souris = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await souris.addPointer(location: const Offset(600, 500));
        addTearDown(souris.removePointer);
        await souris.moveTo(const Offset(1434, 300));
        await tester.pumpAndSettle();
        expect(_barres(tester).single.right, greaterThan(1435));
      }, variant: ordinateurs);

      testWidgets('en arabe, au bord gauche', (WidgetTester tester) async {
        await _monter(
          tester,
          cas.value,
          const Size(1440, 900),
          sens: TextDirection.rtl,
        );
        await _molette(tester, const Offset(700, 500), 40);
        expect(_barres(tester).single.left, inInclusiveRange(0, 4));
      }, variant: ordinateurs);

      testWidgets('un ecran tactile n a pas de barre', (
        WidgetTester tester,
      ) async {
        await _monter(tester, cas.value, const Size(1024, 768));
        expect(find.byType(Scrollbar), findsNothing);
      }, variant: tactiles);
    });
  }

  testWidgets('le contenu garde sa place et sa largeur', (
    WidgetTester tester,
  ) async {
    // Gouttieres de 32 dans une colonne de 1200 au plus, centree.
    for (final (double largeur, double debut, double fin)
        in const <(double, double, double)>[
          (1200, 32, 1168),
          (1440, 152, 1288),
          (1920, 392, 1528),
        ]) {
      await _monter(tester, _pages['la page defile']!, Size(largeur, 900));
      final Rect bloc = tester.getRect(find.byKey(_bloc));
      expect((bloc.left, bloc.right), (debut, fin), reason: '$largeur');
      for (final String page in _pages.keys.skip(1).take(2)) {
        await _monter(tester, _pages[page]!, Size(largeur, 900));
        final Rect liste = tester.getRect(find.byType(DataCollection<int>));
        expect((liste.left, liste.right), (debut, fin), reason: page);
      }
    }
  }, variant: ordinateurs);

  testWidgets('un volet s ouvre a cote de la liste : la barre revient a son '
      'bord ; il se ferme : au bord de la fenetre', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<bool> ouvert = ValueNotifier<bool>(true);
    addTearDown(ouvert.dispose);
    await _monter(
      tester,
      PageShell(
        defilante: false,
        child: ValueListenableBuilder<bool>(
          valueListenable: ouvert,
          builder: (BuildContext _, bool volet, Widget? liste) => Row(
            children: <Widget>[
              Expanded(child: liste!),
              if (volet) const SizedBox(key: _volet, width: 360),
            ],
          ),
          child: _table(avecLaTete: false),
        ),
      ),
      const Size(1200, 900),
    );
    Future<double> bord() async {
      await _molette(tester, const Offset(300, 500), 40);
      final double droite = _barres(tester).single.right;
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      return droite;
    }

    final double volet = tester.getRect(find.byKey(_volet)).left;
    expect(await bord(), inInclusiveRange(volet - 8, volet));
    ouvert.value = false;
    await tester.pumpAndSettle();
    expect(await bord(), greaterThan(1195));
    ouvert.value = true;
    await tester.pumpAndSettle();
    expect(await bord(), inInclusiveRange(volet - 8, volet));
  }, variant: ordinateurs);

  testWidgets('dans des onglets qui glissent, chaque liste garde la sienne', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      PageShell(
        defilante: false,
        child: PageView(
          children: <Widget>[_table(avecLaTete: false), const SizedBox()],
        ),
      ),
      const Size(1200, 900),
    );
    await _molette(tester, const Offset(300, 500), 40);
    // Le bord du contenu : la gouttiere de 32 reste.
    expect(_barres(tester).single.right, inInclusiveRange(1160, 1168));
  }, variant: ordinateurs);

  testWidgets('un champ de plusieurs lignes au-dessus de la liste ne prend pas '
      'la barre de la page', (WidgetTester tester) async {
    final TextEditingController champ = TextEditingController(
      text: List<String>.filled(30, 'ligne').join('\n'),
    );
    addTearDown(champ.dispose);
    await _monter(
      tester,
      PageShell(
        defilante: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: TextField(controller: champ, maxLines: 3),
            ),
            Expanded(child: _table(avecLaTete: false)),
          ],
        ),
      ),
      const Size(1200, 900),
    );
    expect(tester.takeException(), isNull);
    await _molette(tester, const Offset(300, 600), 40);
    expect(_barres(tester).single.right, greaterThan(1195));
  }, variant: ordinateurs);

  testWidgets('la liste s en va : la barre aussi, et elle revient avec la '
      'suivante', (WidgetTester tester) async {
    Widget page(Widget corps) => PageShell(defilante: false, child: corps);
    await _monter(
      tester,
      page(_table(avecLaTete: false)),
      const Size(1440, 900),
    );
    await _molette(tester, const Offset(700, 500), 40);
    expect(_barres(tester), hasLength(1));

    await tester.pumpWidget(
      hoteTheme(
        Directionality(
          textDirection: TextDirection.ltr,
          child: page(const Text('Aucun resultat')),
        ),
        defilant: false,
      ),
    );
    // L'image suivante, puis le temps que l'ancienne barre s'efface.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final TestGesture souris = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await souris.addPointer(location: const Offset(1434, 300));
    addTearDown(souris.removePointer);
    await souris.moveTo(const Offset(1435, 320));
    await tester.pumpAndSettle();
    expect(_barres(tester), isEmpty);

    await _monter(
      tester,
      page(_table(avecLaTete: false)),
      const Size(1440, 900),
    );
    await _molette(tester, const Offset(700, 500), 40);
    expect(_barres(tester).single.right, greaterThan(1435));
    expect(tester.takeException(), isNull);
  }, variant: ordinateurs);

  test('les ordinateurs sont bien ceux que Flutter dote d une barre', () {
    expect(ordinateurs.values, <TargetPlatform>{
      TargetPlatform.linux,
      TargetPlatform.macOS,
      TargetPlatform.windows,
    });
  });
}
