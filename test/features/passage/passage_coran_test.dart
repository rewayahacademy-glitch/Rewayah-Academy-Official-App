// Le passage d'un eleve sur les pages du Mushaf : la couleur, les deux ronds, la
// bulle, le toucher, le clavier, le lecteur d'ecran, et la page qui tourne au
// bord (cahier par eleve, maquette validee par le directeur le 25/12/2026).
//
// Le vrai service, les vrais fichiers du site : la page d'un verset, le texte et
// la mise en page viennent d'ou ils viennent dans l'application.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/texte_sans_coupure.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show pagesMushafMedine;
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/passage/cadre_passage.dart';
import 'package:rewayah_academy/features/passage/passage_coran.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';
import 'package:rewayah_academy/features/tc_mushaf/navigation_coran_feuille.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';
import '../../teaching_core/a/faux/faux_reseau.dart';
import 'carte_d_essai.dart';

Borne v(int sourate, int verset) => Borne(verset, ou: '$sourate');

Passage passage(Borne debut, Borne? fin) =>
    Passage(support: supportCoran, debut: debut, fin: fin);

/// La page de chaque verset, et ses mots, lus dans la mise en page : le texte du
/// Coran ne se recopie pas a la main.
final Map<Borne, int> pages = <Borne, int>{};
final Map<Borne, List<String>> mots = <Borne, List<String>>{};

Future<EtatCarte> ouvrir(
  WidgetTester tester,
  Passage p, {
  bool marque = true,
  Size taille = const Size(390, 1100),
  ThemeMode theme = ThemeMode.light,
  double echelleTexte = 1,
  Future<bool>? police,
}) => ouvrirCarte(
  tester,
  CarteDEssai(
    p,
    (Passage p, ValueChanged<Passage>? onPassage) =>
        PassageCoran(passage: p, onPassage: onPassage),
    marque: marque,
  ),
  taille: taille,
  theme: theme,
  echelleTexte: echelleTexte,
  surcharges: <Override>[
    serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
    policeMushafDisponibleProvider.overrideWith(
      (Ref ref) => police ?? Future<bool>.value(true),
    ),
  ],
);

/// Les deux premiers mots du verset [b].
String debutDe(Borne b) => mots[b]!.take(2).join(' ');

void main() {
  servirLeTexteDuCoran();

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
    // Chaque rond est dans la marge, au bout de sa ligne : le debut a droite, la
    // fin a gauche. Aucun mot n'est cache.
    final Rect premier = bandes(tester, v(78, 6)).first;
    final Rect dernier = bandes(tester, v(78, 16)).last;
    expect(
      rond(tester, Bout.debut).dx,
      closeTo(bordDuTexte(tester, Bout.debut) + 10, 0.5),
    );
    expect(rond(tester, Bout.debut).dy, closeTo(premier.bottom + 18, 0.5));
    expect(
      rond(tester, Bout.fin).dx,
      closeTo(bordDuTexte(tester, Bout.fin) - 10, 0.5),
    );
    expect(rond(tester, Bout.fin).dy, closeTo(dernier.bottom + 18, 0.5));
  });

  testWidgets('la police arrive apres : aucun mot du Coran avant elle, et rien '
      'ne bouge quand elle arrive', (WidgetTester tester) async {
    final Completer<bool> police = Completer<bool>();
    await ouvrir(tester, lecon, police: police.future);
    final List<Rect> places = <Rect>[
      for (final Bout b in Bout.values)
        tester.getRect(find.byKey(CadreDuPassage.cleBout(b))),
    ];
    expect(bout(tester, Bout.debut), 'A commencé à | Verset 6');
    expect(bout(tester, Bout.fin), 'S\'est arrêté à | Verset 16');
    expect(rondDe(Bout.fin), findsNothing);
    police.complete(true);
    await stabiliser(tester);
    expect(<Rect>[
      for (final Bout b in Bout.values)
        tester.getRect(find.byKey(CadreDuPassage.cleBout(b))),
    ], places);
    expect(bout(tester, Bout.debut), contains(debutDe(v(78, 6))));
    expect(rondDe(Bout.fin), findsOneWidget);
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

  testWidgets(
    'un defilement qui part d\'a cote d\'un rond ne deplace rien ; de '
    'cote, il prend le rond',
    (WidgetTester tester) async {
      final EtatCarte carte = await ouvrir(
        tester,
        lecon,
        taille: const Size(390, 700),
      );
      for (final Bout b in Bout.values) {
        await tester.ensureVisible(rondDe(b));
        carte.defilement.jumpTo(0);
        await tester.pumpAndSettle();
        final double avant = carte.defilement.offset;
        final Rect cible = tester.getRect(rondDe(b));
        // Dans la cible, sous le rond qui se voit.
        final Offset bord = cible.topCenter + const Offset(0, 42);
        await tester.dragFrom(bord, const Offset(4, -90));
        await tester.pumpAndSettle();
        expect(carte.defilement.offset, greaterThan(avant + 40), reason: '$b');
        expect(carte.garde, lecon, reason: '$b');
        expect(carte.donnes, isEmpty, reason: '$b');
        expect(find.byKey(SurfaceDuPassage.cleBulle), findsNothing);
      }
      carte.defilement.jumpTo(0);
      await tester.pumpAndSettle();
      final TestGesture doigt = await tester.startGesture(
        tester.getRect(rondDe(Bout.debut)).topCenter + const Offset(0, 42),
      );
      for (int i = 0; i < 6; i++) {
        await doigt.moveBy(const Offset(-14, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(SurfaceDuPassage.cleBulle), findsOneWidget);
      await doigt.up();
      await tester.pumpAndSettle();
      expect(carte.cartes.page, 0);
    },
  );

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
    // Toucher un rond, ou le verset de la fin, ne change rien.
    final int combien = carte.donnes.length;
    await tester.tapAt(rond(tester, Bout.fin));
    await tester.pump();
    await tester.tapAt(bandes(tester, v(78, 22)).last.center);
    await tester.pump();
    expect(carte.donnes, hasLength(combien));
  });

  testWidgets('un doigt qui part puis revient n\'a rien choisi', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    for (final Offset pas in const <Offset>[Offset(0, 20), Offset(20, 0)]) {
      final TestGesture doigt = await tester.startGesture(
        bandes(tester, v(78, 12)).first.center,
      );
      for (final double sens in const <double>[1, 1, 1, 1, -1, -1, -1, -1]) {
        await doigt.moveBy(pas * sens);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await doigt.up();
      await tester.pumpAndSettle();
      expect(carte.donnes, isEmpty, reason: '$pas');
    }
  });

  testWidgets('toucher le verset du debut n\'en garde qu\'un', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    await tester.tapAt(bandes(tester, v(78, 6)).first.center);
    await tester.pump();
    expect(carte.donnes, <Passage>[passage(v(78, 6), v(78, 6))]);
  });

  testWidgets('un toucher a cote du rond choisit le verset qui s\'y lit', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(
      tester,
      lecon,
      taille: const Size(320, 1100),
    );
    // Dans la cible du rond de la fin, a cote du rond qui se voit.
    final Offset la = rond(tester, Bout.fin) + const Offset(18, -8);
    expect(tester.getRect(rondDe(Bout.fin)).contains(la), isTrue);
    final Borne dessous = zones(tester)
        .singleWhere((ZoneDePage z) => z.bandes.any((Rect b) => b.contains(la)))
        .borne;
    expect(dessous, isNot(lecon.fin));
    await tester.tapAt(la);
    await tester.pump();
    expect(carte.donnes, <Passage>[passage(v(78, 6), dessous)]);
  });

  testWidgets('un geste repris par l\'appareil n\'a pas eu lieu', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    // Une page plus loin, deja : l'appareil reprend le doigt.
    final Rect derniere = bandes(tester, v(78, 30)).last;
    final TestGesture doigt = await tirer(
      tester,
      Bout.fin,
      Offset(derniere.center.dx, derniere.bottom + 60),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 300));
    expect(bout(tester, Bout.fin), contains('Verset 31'));
    await doigt.cancel();
    await tester.pump();
    expect(carte.donnes, isEmpty);
    expect(bout(tester, Bout.fin), contains('Verset 16'));
    expect(find.text('Page 582, An-Naba\''), findsOneWidget);
    expect(find.byKey(SurfaceDuPassage.cleBulle), findsNothing);
    // Le geste suivant repart de la.
    final TestGesture autre = await tirer(
      tester,
      Bout.fin,
      dessous(tester, Bout.fin, v(78, 18)),
    );
    await autre.up();
    await tester.pump();
    expect(carte.donnes, <Passage>[passage(v(78, 6), v(78, 18))]);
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

  testWidgets('d\'une sourate a l\'autre, la page ne bouge pas', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, passage(v(112, 1), v(112, 4)));
    final Rect avant = tester.getRect(find.byType(PageMadina15));
    // « Verset 4 » devient « Sourate An-Nas, verset 5 » : sa place attendait.
    await tester.tapAt(bandes(tester, v(114, 5)).first.center);
    await tester.pump();
    expect(bout(tester, Bout.fin), contains('Sourate An-Nâs, verset 5'));
    expect(tester.getRect(find.byType(PageMadina15)), avant);
  });

  // De chaque verset de la page a chaque autre : le rond suit le doigt, meme quand
  // les noms des deux cases s'allongent.
  for (final double largeur in <double>[320, 390]) {
    testWidgets('chaque verset de la page se prend en glissant, $largeur', (
      WidgetTester tester,
    ) async {
      final Passage p = passage(v(113, 2), v(113, 3));
      final EtatCarte carte = await ouvrir(
        tester,
        p,
        taille: Size(largeur, 1100),
      );
      final List<Borne> versets = <Borne>[
        for (final ZoneDePage z in zones(tester)) z.borne,
      ];
      expect(versets, hasLength(15));
      for (final (int i, Borne b) in versets.indexed) {
        final bool avant = i <= versets.indexOf(p.debut);
        final Bout bout = avant ? Bout.debut : Bout.fin;
        carte.donner(p);
        await tester.pump();
        final Rect page = tester.getRect(find.byType(PageMadina15));
        final TestGesture doigt = await tirer(
          tester,
          bout,
          dessous(tester, bout, b),
        );
        expect(tester.getRect(find.byType(PageMadina15)), page, reason: '$b');
        await doigt.up();
        await tester.pump();
        expect(
          carte.garde,
          avant ? passage(b, p.fin) : passage(p.debut, b),
          reason: 'le doigt etait sous $b',
        );
      }
    });
  }

  testWidgets('un nom long ne pousse pas la page sous le doigt', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(
      tester,
      passage(v(82, 1), v(82, 19)),
      taille: const Size(320, 1100),
    );
    final Rect avant = tester.getRect(find.byType(PageMadina15));
    final Offset la = dessous(tester, Bout.fin, v(83, 4));
    final TestGesture doigt = await tirer(tester, Bout.fin, la);
    expect(tester.getRect(find.byType(PageMadina15)), avant);
    for (int i = 0; i < 4; i++) {
      await doigt.moveBy(Offset(i.isEven ? 1 : -1, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        bout(tester, Bout.fin),
        contains('Sourate Al-Mutaffifîn, verset 4'),
      );
    }
    await doigt.up();
    await tester.pump();
    expect(carte.donnes, <Passage>[passage(v(82, 1), v(83, 4))]);
    // Le doigt leve, les mots prennent leur place.
    expect(
      tester.getRect(find.byType(PageMadina15)).top,
      greaterThan(avant.top),
    );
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

  // La place de la carte sur un telephone de 320.
  testWidgets('le nom de la sourate ne se coupe pas', (
    WidgetTester tester,
  ) async {
    await ouvrir(
      tester,
      passage(v(2, 17), v(2, 22)),
      taille: const Size(280, 1100),
    );
    final String titre = tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(CadreDuPassage.cleTitre),
            matching: find.byType(Text),
          ),
        )
        .data!;
    expect(titre, contains('Al-\u2060Baqara'));
  });

  testWidgets('une autre sourate : le passage y recommence, il reste a toucher '
      'la fin', (WidgetTester tester) async {
    final EtatCarte carte = await ouvrir(tester, lecon);
    await tester.tap(find.byKey(CadreDuPassage.cleTitre));
    await stabiliser(tester);
    expect(find.text('Où l\'élève a-t-il commencé\u00A0?'), findsOneWidget);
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

  // Une autre edition met 94:3 a la page 596 et 100:8 a la page 599.
  for (final (Passage p, int debut, int fin, String nomDebut, String nomFin)
      in <(Passage, int, int, String, String)>[
        (passage(v(94, 3), v(94, 8)), 597, 597, 'Page 597', 'Page 597'),
        (passage(v(100, 1), v(100, 8)), 599, 600, 'Page 599', 'Page 600'),
      ]) {
    testWidgets('${p.debut.ou}, ${p.debut.rang} a ${p.fin!.rang} : chaque bout '
        'est sur la page ouverte', (WidgetTester tester) async {
      expect((pages[p.debut], pages[p.fin]), (debut, fin));
      // On marque : la page de la fin, son rond dessous, ses mots dans la case.
      await ouvrir(tester, p);
      expect(
        tester
            .widget<TexteSansCoupure>(find.byKey(CadreDuPassage.cleTitre))
            .texte,
        startsWith(nomFin),
      );
      expect(
        rond(tester, Bout.fin).dy,
        closeTo(bandes(tester, p.fin!).last.bottom + 18, 0.5),
      );
      expect(bout(tester, Bout.fin), contains(debutDe(p.fin!)));
      expect(bout(tester, Bout.debut), contains(debutDe(p.debut)));
      await tester.pumpWidget(const SizedBox());
      // On lit : la page du debut, et on va jusqu'a la fin, pas plus loin.
      await ouvrir(tester, p, marque: false);
      expect(bandes(tester, p.debut), isNotEmpty);
      if (debut != fin) {
        expect(
          tester
              .widget<TexteSansCoupure>(find.byKey(CadreDuPassage.cleTitre))
              .texte,
          startsWith(nomDebut),
        );
        await tester.tap(find.bySemanticsLabel('Page suivante'));
        await stabiliser(tester);
      }
      expect(bandes(tester, p.fin!), isNotEmpty);
      expect(find.bySemanticsLabel('Page suivante'), findsNothing);
    });
  }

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
          if (marque) motsEntiers(tester);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  }
}
