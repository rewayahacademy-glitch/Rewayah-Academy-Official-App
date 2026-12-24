// La grille de cartes des tablettes et des ordinateurs (directeur, 21/11/2026 :
// « sur ordinateur, jamais une carte ou une colonne de telephone etiree sur
// toute la largeur » ; 24/12/2026 : « dessines pour cet appareil, pas
// adaptes ») : le nombre de colonnes vient de la place recue, une carte seule
// ne s'etire pas, et aucun telephone ne change.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_gabarit.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/pile_cartes.dart';

Key _cle(int i) => ValueKey<int>(i);

/// Des cartes de hauteurs differentes : 40, 80, 120, 40, 80…
List<Widget> _cartes(int nombre) => <Widget>[
  for (int i = 0; i < nombre; i++)
    SizedBox(key: _cle(i), height: 40.0 + 40 * (i % 3)),
];

Future<void> _monter(
  WidgetTester tester,
  Widget grille, {
  required double largeur,
  TextDirection sens = TextDirection.ltr,
  double texte = 1,
}) => tester.pumpWidget(
  Directionality(
    textDirection: sens,
    child: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(texte)),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: largeur, child: grille),
      ),
    ),
  ),
);

Rect _place(WidgetTester tester, int i) => tester.getRect(find.byKey(_cle(i)));

/// Une carte dont le texte grandit apres coup (une lecture qui arrive).
class _CarteQuiGrandit extends StatefulWidget {
  const _CarteQuiGrandit({super.key});

  @override
  State<_CarteQuiGrandit> createState() => _CarteQuiGranditEtat();
}

class _CarteQuiGranditEtat extends State<_CarteQuiGrandit> {
  double hauteur = 40;

  void grandir() => setState(() => hauteur = 200);

  @override
  Widget build(BuildContext context) =>
      Column(children: <Widget>[SizedBox(height: hauteur)]);
}

void main() {
  group('AppGabarit.colonnes', () {
    int colonnes(double largeur, {double texte = 1}) =>
        AppGabarit.colonnes(largeur, TextScaler.linear(texte));

    test('la place recue dans la coquille, de la tablette a l ordinateur', () {
      // L'ecran moins la navigation et les marges.
      expect(colonnes(640), 2, reason: 'tablette debout, 768');
      expect(colonnes(896), 2, reason: 'tablette couchee, 1024');
      expect(colonnes(960), 3, reason: 'ordinateur, 1280');
      expect(colonnes(1120), 3, reason: 'ordinateur, 1440');
      expect(colonnes(3000), 3, reason: 'jamais plus de trois');
    });

    test('aucun telephone ne change : une seule colonne', () {
      for (double l = 200; l < AppGabarit.seuilTablette; l += 1) {
        expect(colonnes(l), 1, reason: '$l');
      }
    });

    test('un texte agrandi garde des cartes lisibles, quitte a en ranger '
        'moins ; un texte reduit n en ajoute pas', () {
      expect(colonnes(640, texte: 1.5), 1);
      expect(colonnes(1120, texte: 1.3), 2);
      expect(colonnes(640, texte: 0.8), colonnes(640));
    });
  });

  group('GrilleCartes', () {
    testWidgets('deux colonnes egales ; une rangee a la hauteur de sa plus '
        'haute carte ; une carte seule ne s etire pas', (
      WidgetTester tester,
    ) async {
      await _monter(tester, GrilleCartes(children: _cartes(5)), largeur: 640);
      final List<Rect> r = <Rect>[
        for (int i = 0; i < 5; i++) _place(tester, i),
      ];
      const double carte = (640 - AppSpacing.lg) / 2;
      expect(r.map((Rect x) => x.width), everyElement(carte));
      expect(r[0].left, 0);
      expect(r[1].left, carte + AppSpacing.lg);
      expect(r[1].right, 640);
      // 40 et 80 : la rangee fait 80 ; 120 et 40 : elle fait 120.
      expect(<double>[r[0].height, r[1].height], <double>[80, 80]);
      expect(<double>[r[2].height, r[3].height], <double>[120, 120]);
      expect(r[2].top - r[0].bottom, AppSpacing.lg);
      expect(r[4].height, 80);
      expect(
        tester.getSize(find.byType(GrilleCartes)).height,
        80 + 16 + 120 + 16 + 80,
      );
    });

    testWidgets('au telephone, une pile : une carte par rangee, a sa hauteur', (
      WidgetTester tester,
    ) async {
      await _monter(tester, GrilleCartes(children: _cartes(3)), largeur: 358);
      expect(_place(tester, 0), const Rect.fromLTWH(0, 0, 358, 40));
      expect(_place(tester, 1), const Rect.fromLTWH(0, 56, 358, 80));
      expect(_place(tester, 2), const Rect.fromLTWH(0, 152, 358, 120));
    });

    testWidgets('en arabe, la premiere carte est a droite', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        GrilleCartes(children: _cartes(3)),
        largeur: 640,
        sens: TextDirection.rtl,
      );
      expect(_place(tester, 0).right, 640);
      expect(_place(tester, 1).left, 0);
      expect(_place(tester, 2).right, 640);
    });

    testWidgets('une carte qui grandit apres coup agrandit sa rangee, sans '
        'deborder', (WidgetTester tester) async {
      final GlobalKey<_CarteQuiGranditEtat> cle =
          GlobalKey<_CarteQuiGranditEtat>();
      await _monter(
        tester,
        GrilleCartes(
          children: <Widget>[
            _CarteQuiGrandit(key: cle),
            SizedBox(key: _cle(1), height: 80),
            SizedBox(key: _cle(2), height: 40),
          ],
        ),
        largeur: 640,
      );
      expect(tester.getSize(find.byKey(cle)).height, 80);
      cle.currentState!.grandir();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(cle)).height, 200);
      expect(_place(tester, 1).height, 200);
      expect(_place(tester, 2).top, 216);
    });

    testWidgets('chaque carte se touche a sa place', (
      WidgetTester tester,
    ) async {
      final List<int> touchees = <int>[];
      await _monter(
        tester,
        GrilleCartes(
          children: <Widget>[
            for (int i = 0; i < 4; i++)
              GestureDetector(
                key: _cle(i),
                behavior: HitTestBehavior.opaque,
                onTap: () => touchees.add(i),
                child: const SizedBox(height: 60),
              ),
          ],
        ),
        largeur: 640,
      );
      for (int i = 0; i < 4; i++) {
        await tester.tap(find.byKey(_cle(i)));
      }
      expect(touchees, <int>[0, 1, 2, 3]);
    });
  });

  testWidgets('SliverGrilleCartes : les memes colonnes, et une longue liste ne '
      'construit que ses rangees visibles', (WidgetTester tester) async {
    final Set<int> construites = <int>{};
    await _monter(
      tester,
      CustomScrollView(
        slivers: <Widget>[
          SliverGrilleCartes(
            nombre: 301,
            constructeur: (BuildContext _, int i) {
              construites.add(i);
              return SizedBox(key: _cle(i), height: 100);
            },
          ),
        ],
      ),
      largeur: 640,
    );
    expect(_place(tester, 1).left, (640 + AppSpacing.lg) / 2);
    expect(_place(tester, 2).top, 100 + AppSpacing.lg);
    expect(construites.length, lessThan(30));
    await tester.scrollUntilVisible(
      find.byKey(_cle(300)),
      2000,
      scrollable: find.byType(Scrollable),
    );
    expect(_place(tester, 300).width, (640 - AppSpacing.lg) / 2);
  });
}
