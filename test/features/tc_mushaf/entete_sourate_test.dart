// L'en-tete de sourate (directeur, 24/12/2026 : « le conteneur du nom doit avoir
// la même largeur pour toutes les sourates avec n'importe quel nom »), avec les
// vraies polices et les 114 noms de l'edition.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/coran/vue_lecteur.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/theme/app_typography.dart';
import 'package:rewayah_academy/core/widgets/rosace_verset.dart';
import 'package:rewayah_academy/features/tc_mushaf/cadre_ornement.dart';
import 'package:rewayah_academy/features/tc_mushaf/texte_continu_mushaf.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart';

double _largeur(String texte, TextStyle style) {
  final TextPainter p = TextPainter(
    text: TextSpan(text: texte, style: style),
    textDirection: TextDirection.rtl,
  )..layout();
  final double l = p.width;
  p.dispose();
  return l;
}

void main() {
  late List<String> noms;
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    noms = (await layoutMadina15DesTests().sommaire()).noms;
  });

  test(
    'le nom le plus long des 114 donne la largeur, dans les deux polices',
    () {
      expect(noms, hasLength(114));
      for (final (TextStyle style, double prevu) in <(TextStyle, double)>[
        (
          AppTypography.mushaf15L(taille: 100, interligne: 1.2),
          EnteteSourateOrnee.nomLePlusLongMushaf,
        ),
        (
          AppTypography.document(taille: 100, interligne: 1.2),
          EnteteSourateOrnee.nomLePlusLongDocument,
        ),
      ]) {
        final double mesure = noms
            .map(
              (String n) => _largeur(ReperesMadina15.sourate(n), style) / 100,
            )
            .reduce((double a, double b) => a > b ? a : b);
        expect(prevu, greaterThanOrEqualTo(mesure));
        expect(prevu, lessThan(mesure * 1.02));
      }
    },
  );

  // Du telephone etroit a la page la plus grande, sur les hauteurs de ligne
  // d'une page ordinaire et des deux premieres.
  for (final Size ligne in const <Size>[
    Size(298, 26),
    Size(298, 35),
    Size(298, 84),
    Size(368, 41),
    Size(526, 66),
    Size(1200, 130),
  ]) {
    testWidgets('$ligne : les 114 noms, un seul medaillon, aucun nom reduit ni '
        'debordant', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(1280, 900), 1);
      final Set<Size> medaillons = <Size>{};
      final Set<double> tailles = <double>{};
      for (final String nom in noms) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SizedBox.fromSize(
                size: ligne,
                child: EnteteSourateOrnee(
                  titre: ReperesMadina15.sourate(nom),
                  style: AppTypography.mushaf15L(taille: 20, interligne: 1.2),
                  couleur: Colors.black,
                  fond: Colors.white,
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final Rect m = tester.getRect(
          find.byKey(EnteteSourateOrnee.medaillonKey),
        );
        final Rect texte = tester.getRect(find.byType(Text));
        final TextStyle style = tester.widget<Text>(find.byType(Text)).style!;
        medaillons.add(m.size);
        tailles.add(style.fontSize!);
        // Le nom entier, a sa largeur naturelle, dans le medaillon.
        expect(
          texte.width,
          closeTo(_largeur(ReperesMadina15.sourate(nom), style), 1),
          reason: nom,
        );
        expect(texte.left - m.left, greaterThan(style.fontSize! * 0.5));
        expect(m.right - texte.right, greaterThan(style.fontSize! * 0.5));
        expect(texte.height, lessThanOrEqualTo(m.height + 0.5), reason: nom);
        // La place des filets et des portes.
        expect((ligne.width - m.width) / 2, greaterThan(style.fontSize! * 2));
      }
      expect(medaillons, hasLength(1));
      expect(tailles, hasLength(1));
    });
  }

  testWidgets('sur les pages, telephone de 320 et de 390 : le meme medaillon '
      'pour toutes les sourates', (WidgetTester tester) async {
    for (final double largeur in <double>[320, 390]) {
      final List<double> larges = <double>[];
      // Des pages ordinaires et les deux premieres ; noms courts et longs.
      for (final int page in <int>[1, 2, 50, 396, 518, 580, 604]) {
        await monterPageMadina15(
          tester,
          page: page,
          taille: Size(largeur, 844),
        );
        expect(tester.takeException(), isNull);
        larges.addAll(<double>[
          for (final Element e
              in find.byKey(EnteteSourateOrnee.medaillonKey).evaluate())
            e.size!.width,
        ]);
      }
      expect(larges.length, greaterThanOrEqualTo(7));
      larges.sort();
      // Les marges de page varient d'un ou deux points, le medaillon de moins
      // d'un.
      expect(larges.last - larges.first, lessThan(3));
    }
  });

  testWidgets('le numero de verset : une marque de taille fixe, 286 comme 7'
      ' : le meme encombrement', (WidgetTester tester) async {
    for (final int numero in <int>[7, 30, 286]) {
      await tester.pumpWidget(
        hoteCapture(Center(child: RosaceVerset(numero: numero))),
      );
      final Rect marque = tester.getRect(
        find.descendant(
          of: find.byType(RosaceVerset),
          matching: find.byType(CustomPaint),
        ),
      );
      final Rect chiffre = tester.getRect(find.byType(Text));
      expect(marque.size, const Size.square(20));
      expect(chiffre.width, lessThan(marque.width * 0.86));
      expect(chiffre.center.dx, closeTo(marque.center.dx, 0.5));
    }
  });

  testWidgets('sur la page, sept versets dans leur marque et le numero de page '
      'dans son rond', (WidgetTester tester) async {
    await monterPageMadina15(tester, page: 1, taille: const Size(390, 844));
    final List<FormeNumero> formes = <FormeNumero>[
      for (final RosaceVerset r in tester.widgetList<RosaceVerset>(
        find.byType(RosaceVerset),
      ))
        r.forme,
    ];
    expect(
      formes.where((FormeNumero f) => f == formeNumeroVerset),
      hasLength(7),
    );
    expect(
      formes.where((FormeNumero f) => f == FormeNumero.rond),
      hasLength(1),
    );
  });

  for (final double echelleTexte in <double>[1, 1.5]) {
    testWidgets(
      'lecture agrandie, texte x$echelleTexte : chaque numero suit son '
      'verset, meme a deux par ligne',
      (WidgetTester tester) async {
        await monterPageMadina15(
          tester,
          page: 604,
          taille: const Size(390, 844),
          mode: ModeRenduCoran.versetAgrandi,
          echelleTexte: echelleTexte,
          ecranComplet: true,
        );
        final Finder colonne = find.byType(ColonneContinueMushaf);
        expect(colonne, findsOneWidget);
        expect(
          find.descendant(of: colonne, matching: find.byType(RosaceVerset)),
          findsNWidgets(15),
        );
        final RenderParagraph p = tester
            .renderObjectList<RenderParagraph>(
              find.descendant(of: colonne, matching: find.byType(RichText)),
            )
            .firstWhere((RenderParagraph p) => p.childCount > 1);
        // La place attendue, lue sur les lettres qui precedent la marque : le
        // moteur se trompe aussi quand on lui demande la boite d'une marque.
        final String texte = p.text.toPlainText();
        final List<int> rangs = <int>[
          for (int i = 0; i < texte.length; i++)
            if (texte[i] == '\uFFFC') i,
        ];
        final List<Element> marques = find
            .descendant(of: colonne, matching: find.byType(RosaceVerset))
            .evaluate()
            .toList();
        int memeLigne = 0;
        for (int n = 0; n < marques.length; n++) {
          final RenderBox b = marques[n].renderObject! as RenderBox;
          final Rect marque = Rect.fromPoints(
            p.globalToLocal(b.localToGlobal(Offset.zero)),
            p.globalToLocal(b.localToGlobal(b.size.bottomRight(Offset.zero))),
          );
          // La fin du verset (avant l'espace insecable) : le bout gauche du
          // dernier mot.
          final Rect lettre = p
              .getBoxesForSelection(
                TextSelection(
                  baseOffset: rangs[n] - 6,
                  extentOffset: rangs[n] - 1,
                ),
              )
              .map((TextBox b) => b.toRect())
              .reduce(
                (Rect a, Rect b) =>
                    b.center.dy > a.center.dy + 4 ||
                        (b.center.dy - a.center.dy).abs() <= 4 &&
                            b.left < a.left
                    ? b
                    : a,
              );
          if ((lettre.center.dy - marque.center.dy).abs() < marque.height) {
            memeLigne++;
            expect(marque.right, lessThan(lettre.left + 2), reason: 'n $n');
            expect(marque.right, greaterThan(lettre.left - 30), reason: 'n $n');
          } else {
            // Passee a la ligne : en tete, a droite.
            expect(marque.right, closeTo(p.size.width, 4), reason: 'n $n');
          }
        }
        expect(memeLigne, greaterThan(10));
      },
    );
  }

  // Sans la mise en page de l'edition : 24 points au moins, puis le reglage du
  // texte, jusqu'a remplir la ligne.
  testWidgets('affichage de secours : le nom suit le reglage du texte', (
    WidgetTester tester,
  ) async {
    final Map<double, double> tailles = <double, double>{};
    for (final double echelle in <double>[1, 1.3, 2]) {
      final Set<Size> medaillons = <Size>{};
      for (final String nom in noms) {
        await tester.pumpWidget(
          hoteCapture(
            MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(echelle)),
              child: Center(
                child: SizedBox(
                  width: 288,
                  child: SingleChildScrollView(
                    child: EnteteSourate(
                      section: SectionSourate(
                        sourateNumero: 1,
                        versets: const <VersetCoran>[],
                        commenceLaSourate: true,
                        sourate: Sourate(
                          numero: 1,
                          nomArabe: ReperesMadina15.sourate(nom),
                          nomTranslittere: 'Al-Fatiha',
                          lieuRevelation: 'mecquoise',
                          nombreVersets: 7,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final Finder texte = find.descendant(
          of: find.byKey(EnteteSourateOrnee.medaillonKey),
          matching: find.byType(Text),
        );
        final Rect m = tester.getRect(
          find.byKey(EnteteSourateOrnee.medaillonKey),
        );
        medaillons.add(m.size);
        expect(tester.getSize(texte).width, lessThan(m.width), reason: nom);
        expect(m.width, lessThanOrEqualTo(288.01));
        tailles[echelle] = tester.widget<Text>(texte).style!.fontSize!;
      }
      expect(medaillons, hasLength(1));
    }
    expect(tailles[1], 24);
    expect(tailles[1.3], closeTo(31.2, 0.01));
    expect(tailles[2], greaterThan(40));
  });
}
