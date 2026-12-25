// Le passage d'un eleve sur les pages du Mushaf : la couleur, les deux ronds, la
// bulle, le toucher, le clavier, le lecteur d'ecran, et la page qui tourne au
// bord (cahier par eleve, maquette validee par le directeur le 25/12/2026).
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/features/passage/cadre_passage.dart';
import 'package:rewayah_academy/features/passage/passage_coran.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';
import 'package:rewayah_academy/features/tc_mushaf/navigation_coran_feuille.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;

Borne v(int sourate, int verset) => Borne(verset, ou: '$sourate');

Passage passage(Borne debut, Borne? fin) =>
    Passage(support: supportCoran, debut: debut, fin: fin);

/// La page de chaque verset, et ses mots, lus dans la mise en page : le texte du
/// Coran ne se recopie pas a la main.
final Map<Borne, int> pages = <Borne, int>{};
final Map<Borne, List<String>> mots = <Borne, List<String>>{};

/// La recherche de « Aller a » : une sourate, par son numero.
class _Recherche extends FauxNavigationCoran {
  @override
  Future<List<ResultatRechercheCoran>> rechercheRapide(String requete) async =>
      <ResultatRechercheCoran>[
        ResultatRechercheCoran(
          type: TypeResultatRecherche.sourate,
          page: pages[v(int.parse(requete), 1)]!,
          libelle: requete,
          sourate: int.parse(requete),
        ),
      ];
}

/// Un ecran qui garde le passage donne, comme la carte de l'enseignant.
class CarteDEssai extends StatefulWidget {
  const CarteDEssai(this.passage, {this.marque = true, super.key});

  final Passage passage;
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
          child: PassageCoran(
            passage: garde,
            onPassage: widget.marque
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

Future<EtatCarte> ouvrir(
  WidgetTester tester,
  Passage p, {
  bool marque = true,
  Size taille = const Size(390, 1100),
  ThemeMode theme = ThemeMode.light,
  double echelleTexte = 1,
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      CarteDEssai(p, marque: marque),
      themeMode: theme,
      echelleTexte: echelleTexte,
      surcharges: <Override>[
        ...surchargesMadina15(page: 1),
        pageDuVersetProvider.overrideWith(
          (ref, r) async => pages[v(r.sourate, r.verset)],
        ),
        portNavigationCoranProvider.overrideWithValue(_Recherche()),
      ],
    ),
  );
  await stabiliser(tester);
  return tester.state(find.byType(CarteDEssai));
}

/// Ou est le verset [b] sur la page ouverte, a l'ecran.
List<Rect> bandes(WidgetTester tester, Borne b) {
  final RenderBox ecran = tester.renderObject(find.byType(Scaffold));
  return bandesDesVersets(
    tester.element(find.byType(PageMadina15)),
    repere: ecran,
  )['${b.ou}:${b.rang}']!;
}

Offset rond(WidgetTester tester, Bout bout) =>
    tester.getCenter(find.byKey(SurfaceDuPassage.cleRond(bout)));

/// Tire [bout] jusqu'au milieu du verset [la], par petits pas, et garde le doigt
/// pose.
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

/// Le doigt qui montre [verset] : il est sous la ligne, pas dessus.
Offset dessous(WidgetTester tester, Bout bout, Borne verset) {
  final List<Rect> la = bandes(tester, verset);
  final Rect b = bout == Bout.debut ? la.first : la.last;
  return Offset(b.center.dx, b.bottom + 18);
}

String texteDe(WidgetTester tester, Key cle) => <String>[
  for (final Element e
      in find
          .descendant(of: find.byKey(cle), matching: find.byType(Text))
          .evaluate())
    // L'espace insecable d'avant les deux-points.
    (e.widget as Text).data?.replaceAll('\u00A0', ' ') ?? '',
].join(' | ');

/// Les deux premiers mots du verset [b].
String debutDe(Borne b) => mots[b]!.take(2).join(' ');

String bout(WidgetTester tester, Bout b) =>
    texteDe(tester, CadreDuPassage.cleBout(b));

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

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    final source = layoutMadina15DesTests();
    for (int page = 1; page <= pagesMushafMedine; page++) {
      for (final ligne in (await source.layoutDe(page))!.lignes) {
        for (final s in ligne.segments) {
          final Borne b = v(s.sourate, s.ayah);
          pages.putIfAbsent(b, () => page);
          (mots[b] ??= <String>[]).addAll(s.texte.split(' '));
        }
      }
    }
  });

  final Passage lecon = passage(v(78, 6), v(78, 16));

  testWidgets('la page ou il s\'arrete, ses deux bouts, leurs mots', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, lecon);
    expect(find.text('Page 582, An-Naba\''), findsOneWidget);
    expect(
      bout(tester, Bout.debut),
      'A commencé à | ${debutDe(v(78, 6))} | Verset 6',
    );
    expect(
      bout(tester, Bout.fin),
      'S\'est arrêté à | ${debutDe(v(78, 16))} | Verset 16',
    );
    expect(
      find.text('Glissez un des deux ronds, ou touchez un verset.'),
      findsOneWidget,
    );
    // Chaque rond est sous son verset : a droite du premier, a gauche du
    // dernier.
    final Rect premier = bandes(tester, v(78, 6)).first;
    final Rect dernier = bandes(tester, v(78, 16)).last;
    expect(rond(tester, Bout.debut).dx, closeTo(premier.right, 0.5));
    expect(rond(tester, Bout.debut).dy, closeTo(premier.bottom + 18, 0.5));
    expect(rond(tester, Bout.fin).dx, closeTo(dernier.left, 0.5));
    expect(rond(tester, Bout.fin).dy, closeTo(dernier.bottom + 18, 0.5));
  });

  testWidgets('tire la fin : la bulle, les mots, un seul passage donne', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    final TestGesture doigt = await tirer(
      tester,
      Bout.fin,
      dessous(tester, Bout.fin, v(78, 20)),
    );
    expect(
      texteDe(tester, SurfaceDuPassage.cleBulle),
      contains('Fin : verset 20'),
    );
    expect(
      texteDe(tester, SurfaceDuPassage.cleBulle),
      contains(debutDe(v(78, 20))),
    );
    expect(bout(tester, Bout.fin), contains('Verset 20'));
    expect(carte.donnes, isEmpty, reason: 'le doigt est encore pose');
    await doigt.up();
    await tester.pump();
    expect(find.byKey(SurfaceDuPassage.cleBulle), findsNothing);
    expect(carte.donnes, <Passage>[passage(v(78, 6), v(78, 20))]);
  });

  testWidgets('la bulle est au-dessus du doigt, entiere a l\'ecran', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, lecon, taille: const Size(320, 1100));
    for (final Borne b in <Borne>[v(78, 1), v(78, 12), v(78, 30)]) {
      final Bout lequel = b.rang < 6 ? Bout.debut : Bout.fin;
      final Offset la = dessous(tester, lequel, b);
      final TestGesture doigt = await tirer(tester, lequel, la);
      final Rect bulle = tester.getRect(find.byKey(SurfaceDuPassage.cleBulle));
      expect(bulle.bottom, lessThan(la.dy - 40));
      expect(bulle.left, greaterThanOrEqualTo(0));
      expect(bulle.right, lessThanOrEqualTo(320));
      await doigt.up();
      await tester.pump();
    }
  });

  testWidgets('un bout ne traverse jamais l\'autre', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    TestGesture doigt = await tirer(
      tester,
      Bout.fin,
      dessous(tester, Bout.fin, v(78, 2)),
    );
    await doigt.up();
    await tester.pump();
    expect(carte.garde, passage(v(78, 6), v(78, 6)));
    carte.donner(lecon);
    await stabiliser(tester);
    doigt = await tirer(
      tester,
      Bout.debut,
      dessous(tester, Bout.debut, v(78, 28)),
    );
    await doigt.up();
    await tester.pump();
    expect(carte.garde, passage(v(78, 16), v(78, 16)));
  });

  testWidgets('la page ne defile pas pendant qu\'on tire, ni la carte', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(
      tester,
      lecon,
      taille: const Size(390, 700),
    );
    carte.defilement.jumpTo(40);
    await tester.pump();
    final Offset depart = rond(tester, Bout.fin);
    final TestGesture doigt = await tester.startGesture(depart);
    for (int i = 1; i <= 10; i++) {
      await doigt.moveBy(const Offset(12, -14));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await doigt.up();
    await tester.pumpAndSettle();
    expect(carte.defilement.offset, 40);
    expect(carte.cartes.page, 0);
    expect(carte.donnes, hasLength(1));
    // Hors des ronds, le doigt fait defiler, et ne choisit rien.
    await tester.dragFrom(
      bandes(tester, v(78, 12)).first.center,
      const Offset(0, -60),
    );
    await tester.pumpAndSettle();
    expect(carte.defilement.offset, greaterThan(40));
    expect(carte.donnes, hasLength(1));
  });

  testWidgets('un toucher deplace le bout le plus proche, meme juste apres un '
      'glissement', (WidgetTester tester) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    await tester.tapAt(bandes(tester, v(78, 3)).first.center);
    await tester.pump();
    expect(carte.garde, passage(v(78, 3), v(78, 16)));
    await tester.tapAt(bandes(tester, v(78, 25)).first.center);
    await tester.pump();
    expect(carte.garde, passage(v(78, 3), v(78, 25)));
    final TestGesture doigt = await tirer(
      tester,
      Bout.fin,
      dessous(tester, Bout.fin, v(78, 22)),
    );
    await doigt.up();
    await tester.tapAt(bandes(tester, v(78, 5)).first.center);
    await tester.pump();
    expect(carte.garde, passage(v(78, 5), v(78, 22)));
    // Toucher un rond ne change rien.
    final int combien = carte.donnes.length;
    await tester.tapAt(rond(tester, Bout.fin));
    await tester.pump();
    expect(carte.donnes, hasLength(combien));
  });

  testWidgets('tenu sous la derniere ligne, la page tourne et le bout suit', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    final Rect derniere = bandes(tester, v(78, 30)).last;
    final Offset bord = Offset(derniere.center.dx, derniere.bottom + 60);
    final TestGesture doigt = await tirer(tester, Bout.fin, bord);
    expect(texteDe(tester, SurfaceDuPassage.cleBulle), contains('Page 583'));
    expect(find.text('Page 582, An-Naba\''), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 300));
    // Le premier verset de la page 583, et rien ne bouge tant que le doigt reste.
    expect(find.textContaining('Page 583'), findsWidgets);
    expect(bout(tester, Bout.fin), contains('Verset 31'));
    await doigt.moveBy(const Offset(2, 1));
    await tester.pump();
    expect(bout(tester, Bout.fin), contains('Verset 31'));
    // Le doigt revient dans le texte : il montre de nouveau.
    await doigt.moveTo(dessous(tester, Bout.fin, v(78, 38)));
    await tester.pump();
    await doigt.up();
    await tester.pump();
    expect(carte.donnes, <Passage>[passage(v(78, 6), v(78, 38))]);
    // Le debut est sur l'autre page : ses mots restent, son rond n'est plus la.
    expect(bout(tester, Bout.debut), contains(debutDe(v(78, 6))));
  });

  testWidgets('les fleches tournent les pages, et le toucher y pose la fin', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    await tester.tap(find.bySemanticsLabel('Page suivante'));
    await stabiliser(tester);
    await tester.tapAt(bandes(tester, v(79, 5)).first.center);
    await tester.pump();
    expect(carte.garde, passage(v(78, 6), v(79, 5)));
    expect(bout(tester, Bout.fin), contains('Sourate An-Nâzi\'ât, verset 5'));
    expect(bout(tester, Bout.debut), contains('Sourate An-Naba\', verset 6'));
    await tester.tap(find.bySemanticsLabel('Page précédente'));
    await stabiliser(tester);
    expect(find.text('Page 582, An-Naba\''), findsOneWidget);
  });

  testWidgets('au clavier et au lecteur d\'ecran, verset par verset', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final EtatCarte carte = await ouvrir(tester, passage(v(78, 6), v(78, 30)));
    expect(
      tester.getSemantics(find.byKey(SurfaceDuPassage.cleRond(Bout.fin))),
      matchesSemantics(
        label: 'Fin',
        value: 'verset 30',
        increasedValue: 'verset 31',
        decreasedValue: 'verset 29',
        isSlider: true,
        isFocusable: true,
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        hasFocusAction: true,
      ),
    );
    Focus.of(
      tester.element(
        find.descendant(
          of: find.byKey(SurfaceDuPassage.cleRond(Bout.fin)),
          matching: find.byType(MouseRegion),
        ),
      ),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(carte.garde.fin, v(78, 29));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(carte.garde.fin, v(78, 30));
    // Le verset suivant est sur la page suivante : elle s'ouvre, et le clavier
    // reste sur le rond.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await stabiliser(tester);
    expect(carte.garde.fin, v(78, 31));
    expect(find.textContaining('Page 583'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(carte.garde.fin, v(78, 32));
    handle.dispose();
  });

  testWidgets('sans fin : un seul rond, la phrase le dit, le toucher la pose', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, passage(v(78, 17), null));
    expect(
      find.text('Touchez le verset où l\'élève s\'est arrêté.'),
      findsOneWidget,
    );
    expect(find.byKey(SurfaceDuPassage.cleRond(Bout.fin)), findsNothing);
    await tester.tapAt(bandes(tester, v(78, 23)).first.center);
    await tester.pump();
    expect(carte.garde, passage(v(78, 17), v(78, 23)));
    expect(find.byKey(SurfaceDuPassage.cleRond(Bout.fin)), findsOneWidget);
  });

  testWidgets('une autre sourate : le passage y recommence, il reste a toucher '
      'la fin', (WidgetTester tester) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    await tester.tap(find.byKey(CadreDuPassage.cleTitre));
    await stabiliser(tester);
    expect(find.text('Où l\'élève a-t-il commencé ?'), findsOneWidget);
    await tester.enterText(find.byKey(FeuilleNavigationCoran.champKey), '112');
    await stabiliser(tester);
    await tester.tap(find.byKey(FeuilleNavigationCoran.cleResultat('112')));
    await stabiliser(tester);
    expect(find.text('Page 604'), findsOneWidget);
    expect(bout(tester, Bout.debut), contains('Verset 1'));
    expect(
      find.text('Touchez le verset où l\'élève s\'est arrêté.'),
      findsOneWidget,
    );
    expect(carte.donnes, isEmpty, reason: 'un passage donne a ses deux bouts');
    await tester.tapAt(bandes(tester, v(112, 4)).first.center);
    await tester.pump();
    expect(carte.donnes, <Passage>[passage(v(112, 1), v(112, 4))]);
  });

  testWidgets('en grand, la page est a cote de ses commandes, entiere dans la '
      'fenetre', (WidgetTester tester) async {
    await ouvrir(tester, lecon, taille: const Size(1440, 900));
    final Rect page = tester.getRect(find.byType(PageMadina15));
    expect(page.height, lessThan(900 - 24));
    expect(
      tester.getRect(find.byKey(CadreDuPassage.cleBout(Bout.fin))).right,
      lessThan(page.left),
    );
    expect(
      tester.getCenter(find.bySemanticsLabel('Page suivante')).dx,
      lessThan(page.left),
    );
  });

  testWidgets('le passage donne par l\'ecran s\'ouvre a sa page', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    carte.donner(passage(v(2, 1), v(2, 5)));
    await stabiliser(tester);
    expect(find.text('Page 2, Al-Baqara'), findsOneWidget);
    expect(bout(tester, Bout.fin), contains('Verset 5'));
  });

  for (final ThemeMode theme in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    testWidgets('la couleur est sur les versets du passage, l\'encre reste, '
        '$theme', (WidgetTester tester) async {
      await ouvrir(tester, lecon, theme: theme);
      // Entre deux versets voisins, au ras de la ligne : du papier, sans encre.
      Offset papier(Borne b) {
        final Rect r = bandes(tester, b).first;
        return Offset(r.left + 1, r.top + 3);
      }

      final List<Color> c = await couleurs(tester, <Offset>[
        papier(v(78, 4)),
        papier(v(78, 6)),
        papier(v(78, 11)),
        papier(v(78, 13)),
        papier(v(78, 19)),
      ]);
      final bool clair = theme == ThemeMode.light;
      expect(c[0], clair ? const Color(0xFFFFFFFF) : const Color(0xFF272734));
      expect(c[1], clair ? const Color(0xFFB790FF) : const Color(0xFF6A53AB));
      expect(c[2], clair ? const Color(0xFFD5BEFF) : const Color(0xFF453A6B));
      expect(c[3], c[2]);
      expect(c[4], c[0]);
    });
  }

  testWidgets('en lecture : la lecon en couleur, le reste en retrait, aucun '
      'rond', (WidgetTester tester) async {
    final EtatCarte carte = await ouvrir(tester, lecon, marque: false);
    expect(find.textContaining('verset 6'), findsOneWidget);
    expect(find.textContaining('verset 16'), findsOneWidget);
    expect(
      tester.getCenter(find.textContaining('verset 16')).dx,
      lessThan(tester.getCenter(find.textContaining('verset 6')).dx),
    );
    expect(find.byKey(SurfaceDuPassage.cleRond(Bout.fin)), findsNothing);
    // Une seule page : aucune fleche.
    expect(find.bySemanticsLabel('Page suivante'), findsNothing);
    await tester.tapAt(bandes(tester, v(78, 3)).first.center);
    await tester.pump();
    expect(carte.garde, lecon);
  });

  testWidgets(
    'en lecture, une lecon de deux pages : ses pages, pas les autres',
    (WidgetTester tester) async {
      await ouvrir(tester, passage(v(78, 25), v(78, 35)), marque: false);
      expect(find.text('Page 582, An-Naba\''), findsOneWidget);
      expect(find.bySemanticsLabel('Page précédente'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Page suivante'));
      await stabiliser(tester);
      expect(find.textContaining('Page 583'), findsOneWidget);
      expect(find.bySemanticsLabel('Page suivante'), findsNothing);
    },
  );

  for (final Size taille in const <Size>[
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(768, 1024),
    Size(1440, 900),
  ]) {
    testWidgets('rien ne deborde, $taille, texte normal et double', (
      WidgetTester tester,
    ) async {
      for (final double echelle in <double>[1, 2]) {
        for (final bool marque in <bool>[true, false]) {
          await ouvrir(
            tester,
            passage(v(78, 25), v(79, 5)),
            taille: taille,
            marque: marque,
            echelleTexte: echelle,
          );
          expect(tester.takeException(), isNull);
          final Rect page = tester.getRect(find.byType(PageMadina15));
          expect(page.left, greaterThanOrEqualTo(0));
          expect(page.right, lessThanOrEqualTo(taille.width));
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  }
}
