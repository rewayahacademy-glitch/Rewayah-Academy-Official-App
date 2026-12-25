// Le passage d'un eleve sur les pages de nos livres : les lignes d'une lecon, les
// versets d'une sourate en grands mots, les gestes d'un livre dessine (cahier par
// eleve, maquette validee par le directeur le 25/12/2026). Les gestes du doigt
// communs aux deux pieces sont essayes sur la page du Coran.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/reperes_livres.g.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/passage/cadre_passage.dart';
import 'package:rewayah_academy/features/passage/passage_livre.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';

import '../../capture/outil_capture.dart';
import '../../support/livres_du_site.dart';
import 'carte_d_essai.dart';

Passage passage(LivreClasse livre, (String, int) debut, (String, int)? fin) =>
    Passage(
      support: livre.ressourceId,
      edition: editionDuJour(livre),
      debut: Borne(debut.$2, ou: debut.$1),
      fin: fin == null ? null : Borne(fin.$2, ou: fin.$1),
    );

Passage lire((String, int) debut, (String, int)? fin) =>
    passage(LivreClasse.apprendre, debut, fin);

Borne l(String ou, int rang) => Borne(rang, ou: ou);

Future<EtatCarte> ouvrir(
  WidgetTester tester,
  Passage p, {
  bool marque = true,
  ReglageLivre? reglage = const ReglageLivre(),
  Size taille = const Size(390, 1100),
  ThemeMode theme = ThemeMode.light,
  double echelleTexte = 1,
  List<Override> surcharges = const <Override>[],
}) => ouvrirCarte(
  tester,
  CarteDEssai(
    p,
    (Passage p, ValueChanged<Passage>? onPassage) =>
        PassageLivre(passage: p, onPassage: onPassage, reglage: reglage),
    marque: marque,
  ),
  taille: taille,
  theme: theme,
  echelleTexte: echelleTexte,
  surcharges: surcharges,
);

Future<void> lever(WidgetTester tester, TestGesture doigt) async {
  await doigt.up();
  await tester.pump();
}

/// Tient le doigt sous la derniere ligne ([sens] 1), ou au-dessus de la premiere,
/// le temps que la page tourne.
Future<TestGesture> tournerAuBord(
  WidgetTester tester,
  Bout bout, {
  int sens = 1,
}) async {
  final List<ZoneDePage> z = zones(tester);
  final Offset bord = sens > 0
      ? z.last.bandes.last.bottomCenter + const Offset(0, 60)
      : z.first.bandes.first.topCenter - const Offset(0, 20);
  final TestGesture doigt = await tirer(tester, bout, bord);
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pump(const Duration(milliseconds: 300));
  return doigt;
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    servirLesLivresParDefaut();
  });
  tearDown(servirLesLivresParDefaut);

  final Passage lecon = lire(('L12', 3), ('L12', 8));

  group('une lecon, ligne par ligne', () {
    testWidgets('la page ou il s\'arrete, ses deux bouts', (
      WidgetTester tester,
    ) async {
      await ouvrir(tester, lecon);
      expect(find.text('Page 35, Leçon 12'), findsOneWidget);
      expect(bout(tester, Bout.debut), 'A commencé à | Ligne 3');
      expect(bout(tester, Bout.fin), 'S\'est arrêté à | Ligne 8');
      // Chaque case montre sa ligne, telle que le livre la dessine.
      expect(
        find.descendant(
          of: find.byKey(CadreDuPassage.cleBout(Bout.debut)),
          matching: find.byType(PagePeinte),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Glissez un des deux ronds, ou touchez une ligne.'),
        findsOneWidget,
      );
      final Rect ligne = bandes(tester, l('L12', 8)).single;
      expect(
        rond(tester, Bout.fin).dx,
        closeTo(bordDuTexte(tester, Bout.fin) - 10, 0.5),
      );
      expect(rond(tester, Bout.fin).dy, closeTo(ligne.bottom + 18, 0.5));
      // Le debut est sur la page d'avant.
      expect(zones(tester).map((ZoneDePage z) => z.borne.rang), <int>[
        6,
        7,
        8,
        9,
        10,
        11,
      ]);
    });

    testWidgets('tire la fin, un seul passage donne', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, lecon);
      final Rect page = tester.getRect(find.byType(PageLivreClasse));
      final TestGesture doigt = await tirer(
        tester,
        Bout.fin,
        dessous(tester, Bout.fin, l('L12', 10)),
      );
      expect(bulle(tester), 'Fin : ligne 10');
      expect(carte.donnes, isEmpty, reason: 'le doigt est encore pose');
      expect(tester.getRect(find.byType(PageLivreClasse)), page);
      await lever(tester, doigt);
      expect(carte.donnes, <Passage>[lire(('L12', 3), ('L12', 10))]);
    });

    testWidgets('un toucher deplace le bout le plus proche ; le numero de la '
        'ligne se touche aussi', (WidgetTester tester) async {
      final EtatCarte carte = await ouvrir(tester, lecon);
      await tester.tapAt(bandes(tester, l('L12', 11)).single.center);
      await tester.pump();
      expect(carte.garde, lire(('L12', 3), ('L12', 11)));
      await tester.tapAt(
        bandes(tester, l('L12', 9)).single.centerRight - const Offset(8, 0),
      );
      await tester.pump();
      expect(carte.garde, lire(('L12', 3), ('L12', 9)));
      await tester.tap(find.bySemanticsLabel('Page précédente'));
      await stabiliser(tester);
      await tester.tapAt(bandes(tester, l('L12', 1)).single.center);
      await tester.pump();
      expect(carte.garde, lire(('L12', 1), ('L12', 9)));
    });

    testWidgets('tenu sous la derniere ligne, la lecon suivante s\'ouvre', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, lecon);
      final TestGesture doigt = await tournerAuBord(tester, Bout.fin);
      expect(find.text('Page 36, Leçon 13'), findsOneWidget);
      expect(bout(tester, Bout.fin), contains('Leçon 13, ligne 1'));
      await lever(tester, doigt);
      expect(carte.donnes, <Passage>[lire(('L12', 3), ('L13', 1))]);
    });

    testWidgets('la fin d\'un chapitre et l\'annonce du suivant se passent', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, lire(('T2', 1), ('T2', 1)));
      final TestGesture doigt = await tournerAuBord(tester, Bout.fin);
      expect(bout(tester, Bout.fin), contains('Leçon 24, ligne 1'));
      await lever(tester, doigt);
      expect(carte.garde, lire(('T2', 1), ('L24', 1)));
      // Par les fleches, elles se voient ; rien ne s'y marque.
      await tester.tap(find.bySemanticsLabel('Page précédente'));
      await stabiliser(tester);
      expect(zones(tester), isEmpty);
      await tester.tapAt(tester.getCenter(find.byType(PageLivreClasse)));
      await tester.pump();
      expect(carte.garde, lire(('T2', 1), ('L24', 1)));
      expect(rondDe(Bout.fin), findsOneWidget);
    });

    testWidgets('d\'une partie du livre a l\'autre, sans attendre', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, lire(('R1', 8), ('R1', 10)));
      final TestGesture doigt = await tournerAuBord(tester, Bout.fin);
      expect(bout(tester, Bout.fin), contains('Leçon 12, ligne 1'));
      await lever(tester, doigt);
      expect(carte.garde, lire(('R1', 8), ('L12', 1)));
    });

    testWidgets('la partie d\'a cote arrive tard : le doigt attend, la page '
        'tourne quand elle est lue', (WidgetTester tester) async {
      final Completer<void> reseau = Completer<void>();
      ChargeurLivres.lectureWebDesTests = (String chemin) async {
        if (chemin.contains('voyelles')) await reseau.future;
        return lectureDuSite()(chemin);
      };
      final EtatCarte carte = await ouvrir(tester, lire(('R1', 8), ('R1', 10)));
      final TestGesture doigt = await tournerAuBord(tester, Bout.fin);
      expect(bout(tester, Bout.fin), contains('Ligne 10'));
      reseau.complete();
      await stabiliser(tester);
      expect(bout(tester, Bout.fin), contains('Leçon 12, ligne 1'));
      await lever(tester, doigt);
      expect(carte.garde, lire(('R1', 8), ('L12', 1)));
    });

    testWidgets('sans fin : un seul rond, le toucher la pose', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, lire(('L12', 3), null));
      expect(find.text('Page 34, Leçon 12'), findsOneWidget);
      expect(
        find.text('Touchez la ligne où l\'élève s\'est arrêté.'),
        findsOneWidget,
      );
      expect(rondDe(Bout.fin), findsNothing);
      await tester.tapAt(bandes(tester, l('L12', 5)).single.center);
      await tester.pump();
      expect(carte.garde, lire(('L12', 3), ('L12', 5)));
    });

    testWidgets('une autre lecon : le passage y recommence', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, lecon);
      await tester.tap(find.byKey(CadreDuPassage.cleTitre));
      await stabiliser(tester);
      expect(find.text('Où l\'élève a-t-il commencé\u00A0?'), findsOneWidget);
      // La premiere entree d'une partie est son annonce : le passage commence a
      // sa premiere lecon.
      await tester.tap(find.byKey(FeuilleAllerALivre.cleEntree(33)));
      await stabiliser(tester);
      expect(find.text('Page 34, Leçon 12'), findsOneWidget);
      expect(bout(tester, Bout.debut), contains('Ligne 1'));
      expect(
        carte.donnes,
        isEmpty,
        reason: 'un passage donne a ses deux bouts',
      );
      await tester.tapAt(bandes(tester, l('L12', 4)).single.center);
      await tester.pump();
      expect(carte.donnes, <Passage>[lire(('L12', 1), ('L12', 4))]);
    });

    testWidgets('dans une autre taille, la meme ligne', (
      WidgetTester tester,
    ) async {
      for (final AgeLivre age in AgeLivre.values) {
        await ouvrir(tester, lecon, reglage: ReglageLivre(age: age));
        expect(find.textContaining('Leçon 12'), findsWidgets);
        expect(
          zones(tester).map((ZoneDePage z) => z.borne),
          contains(l('L12', 8)),
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('sans reglage, celui que la personne garde pour ses livres', (
      WidgetTester tester,
    ) async {
      final MemoireLivresClasse memoire = MemoireLivresClasse(
        StockagePreferencesMemoire(),
        'moi',
      );
      await memoire.garderReglage(const ReglageLivre(age: AgeLivre.adultes));
      await ouvrir(
        tester,
        lecon,
        reglage: null,
        surcharges: <Override>[
          memoireLivresClasseProvider.overrideWithValue(memoire),
        ],
      );
      expect(
        tester.widget<PageLivreClasse>(find.byType(PageLivreClasse)).reglage,
        const ReglageLivre(age: AgeLivre.adultes),
      );
    });
  });

  group('une sourate, verset par verset', () {
    testWidgets('la deuxieme lecon d\'une sourate dit ses vrais versets', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(
        tester,
        lire(('L60', 1), ('L60', 2)),
      );
      expect(bout(tester, Bout.debut), contains('Verset 7'));
      expect(bout(tester, Bout.fin), contains('Verset 8'));
      expect(
        find.text('Glissez un des deux ronds, ou touchez un verset.'),
        findsOneWidget,
      );
      await tester.tapAt(bandes(tester, l('L60', 3)).first.center);
      await tester.pump();
      expect(carte.garde, lire(('L60', 1), ('L60', 3)));
      expect(bout(tester, Bout.fin), contains('Verset 9'));
    });

    testWidgets('en grands mots, un verset sur deux pages : un rond de chaque '
        'cote', (WidgetTester tester) async {
      // Le premier verset qui commence sur une page et finit sur la suivante.
      final Passage p = passage(LivreClasse.coran, ('78', 38), ('78', 38));
      await ouvrir(tester, p);
      expect(find.textContaining('An-Naba\''), findsWidgets);
      final ZoneDePage fin = zones(tester)
          .firstWhere((ZoneDePage z) => z.borne == l('78', 38));
      expect(fin.commence, isFalse);
      expect(fin.finit, isTrue);
      expect(
        rond(tester, Bout.fin).dx,
        closeTo(bordDuTexte(tester, Bout.fin) - 10, 0.5),
      );
      await tester.tap(find.bySemanticsLabel('Page précédente'));
      await stabiliser(tester);
      final ZoneDePage debut = zones(tester)
          .firstWhere((ZoneDePage z) => z.borne == l('78', 38));
      expect(debut.commence, isTrue);
      expect(debut.finit, isFalse);
      expect(
        rond(tester, Bout.debut).dx,
        closeTo(bordDuTexte(tester, Bout.debut) + 10, 0.5),
      );
    });

    testWidgets('au clavier, An-Naba\' suit Al-Fatiha', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(
        tester,
        passage(LivreClasse.coran, ('1', 5), ('1', 7)),
      );
      Focus.of(
        tester.element(
          find.descendant(
            of: rondDe(Bout.fin),
            matching: find.byType(MouseRegion),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await stabiliser(tester);
      expect(carte.garde.fin, l('78', 1));
      expect(bout(tester, Bout.fin), contains('Sourate An-Naba\', verset 1'));
      expect(rondDe(Bout.fin), findsOneWidget);
    });

    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      testWidgets('la meme couleur sur chaque bande, $theme', (
        WidgetTester tester,
      ) async {
        await ouvrir(
          tester,
          passage(LivreClasse.coran, ('78', 6), ('78', 9)),
          theme: theme,
        );
        // Au ras du haut de la bande, au milieu de sa premiere ligne : du
        // papier, sans encre.
        Offset papier(int verset) =>
            bandes(tester, l('78', verset)).first.topCenter +
            const Offset(0, 1.5);
        final List<Color> c = await couleurs(tester, <Offset>[
          papier(6),
          papier(7),
          papier(8),
          papier(9),
          papier(10),
        ]);
        final bool clair = theme == ThemeMode.light;
        final Color bord = clair
            ? const Color(0xFFB790FF)
            : const Color(0xFF6A53AB);
        final Color milieu = clair
            ? const Color(0xFFD5BEFF)
            : const Color(0xFF453A6B);
        // Un verset sur fond creme, un verset sur fond lavande : la meme.
        expect(c.sublist(0, 4), <Color>[bord, milieu, milieu, bord]);
        expect(c[4], clair ? const Color(0xFFFBF4E4) : const Color(0xFF433259));
        if (!clair) return;
        // L'encre ne bouge pas : la plus foncee d'un verset colorie n'est ni plus
        // claire ni plus bleue que celle d'un verset qui ne l'est pas.
        Future<Color> encre(int verset) async {
          final Rect r = bandes(tester, l('78', verset)).first;
          final List<Color> tout = await couleurs(tester, <Offset>[
            for (double y = r.top; y < r.bottom; y++)
              for (double x = r.left; x < r.right; x++) Offset(x, y),
          ]);
          return tout.reduce(
            (Color a, Color b) =>
                a.computeLuminance() <= b.computeLuminance() ? a : b,
          );
        }

        final Color dehors = await encre(10);
        for (final int verset in <int>[6, 7, 8, 9]) {
          final Color dedans = await encre(verset);
          expect(dedans.r, lessThanOrEqualTo(dehors.r + 0.02));
          expect(dedans.g, lessThanOrEqualTo(dehors.g + 0.02));
          expect(dedans.b, lessThanOrEqualTo(dehors.b + 0.02));
        }
      });
    }
  });

  group('un livre dessine, geste par geste', () {
    final Passage gestes = passage(
      LivreClasse.ablutions,
      ('mains', 1),
      ('visage', 1),
    );

    testWidgets('l\'enseignant choisit dans la liste', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, gestes);
      expect(bout(tester, Bout.debut), 'A commencé à | Les mains');
      expect(bout(tester, Bout.fin), 'S\'est arrêté à | Le visage');
      expect(find.byType(PageLivreClasse), findsNothing);
      expect(find.bySemanticsLabel('Page suivante'), findsNothing);
      // Les deux bras se distinguent.
      await tester.tap(find.text('Puis le bras gauche, de la même façon.'));
      await tester.pump();
      expect(carte.garde.fin, l('bras-gauche', 1));
      final TestGesture doigt = await tirer(
        tester,
        Bout.fin,
        dessous(tester, Bout.fin, l('bras-droit', 1)),
      );
      expect(
        bulle(tester),
        'On se lave le bras droit, du bout des doigts au coude compris. | '
        'Fin : Les bras',
      );
      await lever(tester, doigt);
      expect(carte.garde.fin, l('bras-droit', 1));
    });

    for (final LivreClasse livre in <LivreClasse>[
      LivreClasse.ablutions,
      LivreClasse.priere,
      LivreClasse.invocations,
    ]) {
      test('${livre.name} : aucun geste ne se dit comme un autre', () {
        final PartieLivre partie = livre.parties.single;
        final List<String> noms = <String>[
          for (final (int i, String moment) in momentsDesPages[partie]!.indexed)
            '$moment : ${detailsDesPages[partie]![i]}',
        ];
        expect(noms, hasLength(codesDesPages[partie]!.length));
        expect(noms.toSet(), hasLength(noms.length));
      });
    }

    testWidgets('l\'eleve tourne les pages de la lecon, pas les autres', (
      WidgetTester tester,
    ) async {
      await ouvrir(tester, gestes, marque: false);
      expect(legende(tester, Bout.debut), 'Début : Les mains');
      expect(legende(tester, Bout.fin), 'Fin : Le visage');
      expect(find.text('Page 2, Les mains'), findsOneWidget);
      expect(find.bySemanticsLabel('Page précédente'), findsNothing);
      for (int i = 0; i < 2; i++) {
        await tester.tap(find.bySemanticsLabel('Page suivante'));
        await stabiliser(tester);
      }
      expect(find.text('Page 4, Le visage'), findsOneWidget);
      expect(find.bySemanticsLabel('Page suivante'), findsNothing);
    });
  });

  testWidgets('en lecture : la lecon en couleur, aucun rond, ses pages', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(tester, lecon, marque: false);
    expect(legende(tester, Bout.debut), 'Début : ligne 3');
    expect(legende(tester, Bout.fin), 'Fin : ligne 8');
    expect(find.text('Page 34, Leçon 12'), findsOneWidget);
    expect(rondDe(Bout.debut), findsNothing);
    expect(find.bySemanticsLabel('Page précédente'), findsNothing);
    await tester.tapAt(bandes(tester, l('L12', 5)).single.center);
    await tester.pump();
    expect(carte.garde, lecon);
    await tester.tap(find.bySemanticsLabel('Page suivante'));
    await stabiliser(tester);
    expect(find.text('Page 35, Leçon 12'), findsOneWidget);
    expect(find.bySemanticsLabel('Page suivante'), findsNothing);
  });

  testWidgets('un livre qui n\'arrive pas le dit, et « Reessayer » le rend', (
    WidgetTester tester,
  ) async {
    bool coupe = true;
    // La partie de la fin manque ; celle du debut est la.
    ChargeurLivres.lectureWebDesTests = (String chemin) =>
        coupe && chemin.contains('voyelles')
        ? Future<Uint8List>.error(StateError('coupe'))
        : lectureDuSite()(chemin);
    await ouvrir(tester, lire(('R1', 8), ('L12', 8)));
    expect(find.byKey(PageLivreClasse.erreurKey), findsOneWidget);
    coupe = false;
    await tester.tap(
      find.byKey(const ValueKey<String>('page-livre-reessayer')),
    );
    await stabiliser(tester);
    expect(find.text('Page 35, Leçon 12'), findsOneWidget);
    expect(rondDe(Bout.fin), findsOneWidget);
  });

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
      for (final Passage p in <Passage>[
        lire(('L12', 3), ('L13', 2)),
        passage(LivreClasse.priere, ('debout', 1), ('cinq-prieres', 1)),
      ]) {
        for (final double echelle in <double>[1, 2]) {
          for (final bool marque in <bool>[true, false]) {
            await ouvrir(
              tester,
              p,
              taille: taille,
              marque: marque,
              echelleTexte: echelle,
            );
            expect(tester.takeException(), isNull);
            if (marque) motsEntiers(tester);
            await tester.pumpWidget(const SizedBox());
          }
        }
      }
    });
  }
}
