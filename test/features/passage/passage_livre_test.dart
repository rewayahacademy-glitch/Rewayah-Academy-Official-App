// Le passage d'un eleve sur les pages de nos livres : les lignes d'une lecon, les
// versets d'une sourate en grands mots, les gestes d'un livre dessine (cahier par
// eleve, maquette validee par le directeur le 25/12/2026). Les gestes du doigt
// communs aux deux pieces sont essayes sur la page du Coran.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/reperes_livres.g.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/passage/cadre_passage.dart';
import 'package:rewayah_academy/features/passage/passage_livre.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_ma_lecture.dart';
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

/// Les gestes d'un livre dessine, dans l'ordre : ni son ouverture, ni l'annonce
/// d'une partie, ni une revision.
List<String> _gestesDe(LivreClasse livre) => <String>[
  for (final (String ou, _) in reperesDesLivres[livre]!.values.last) ou,
];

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

/// Le passage a l'ecran, le doigt peut-etre encore pose.
Passage passageDe(WidgetTester tester) =>
    tester.widget<SurfaceDuPassage>(find.byType(SurfaceDuPassage)).passage;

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
      final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
      final FauxMaLecture compte = FauxMaLecture();
      await carnetSurAppareil(
        appareil,
        LectureDe(mode: const ReglageLivre(age: AgeLivre.adultes).garde),
      );
      await ouvrir(
        tester,
        lecon,
        reglage: null,
        surcharges: lecteurConnecte(compte: compte, appareil: appareil),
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
      // Les deux bras se distinguent, dans la liste et dans leur case.
      await tester.tapAt(bandes(tester, l('bras-gauche', 1)).single.center);
      await tester.pump();
      expect(carte.garde.fin, l('bras-gauche', 1));
      expect(
        bout(tester, Bout.fin),
        'S\'est arrêté à | Les bras | Puis le bras gauche, de la même façon.',
      );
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

    // Tout ce qu'une case peut dire, au telephone puis en texte double.
    for (final (Size taille, double echelle) in const <(Size, double)>[
      (Size(390, 844), 1),
      (Size(320, 568), 2),
      (Size(1280, 800), 1),
    ]) {
      for (final LivreClasse livre in const <LivreClasse>[
        LivreClasse.ablutions,
        LivreClasse.priere,
        LivreClasse.invocations,
      ]) {
        testWidgets('${livre.name}, $taille : aucune case ne se lit comme une '
            'autre, et la liste ne bouge pas', (WidgetTester tester) async {
          final List<String> codes = _gestesDe(livre);
          Passage seul(String ou) => passage(livre, (ou, 1), (ou, 1));
          final EtatCarte carte = await ouvrir(
            tester,
            seul(codes.first),
            taille: taille,
            echelleTexte: echelle,
          );
          final Rect liste = tester.getRect(find.byType(SurfaceDuPassage));
          final Set<String> vues = <String>{};
          for (final String ou in codes) {
            carte.donner(seul(ou));
            await tester.pump();
            final String dite = bout(tester, Bout.fin);
            expect(vues.add(dite), isTrue, reason: '$ou : « $dite »');
            expect(
              tester.getRect(find.byType(SurfaceDuPassage)),
              liste,
              reason: ou,
            );
          }
          motsEntiers(tester);
        });
      }
    }

    testWidgets('la consigne nomme ce qui se touche', (
      WidgetTester tester,
    ) async {
      for (final (Passage p, String phrase) in <(Passage, String)>[
        (gestes, 'Glissez un des deux ronds, ou touchez un geste.'),
        (
          passage(LivreClasse.priere, ('takbir', 1), null),
          'Touchez le geste où l\'élève s\'est arrêté.',
        ),
        (
          passage(LivreClasse.invocations, ('table', 1), ('table-finie', 1)),
          'Glissez un des deux ronds, ou touchez une invocation.',
        ),
        (
          passage(LivreClasse.invocations, ('table', 1), null),
          'Touchez l\'invocation où l\'élève s\'est arrêté.',
        ),
      ]) {
        await ouvrir(tester, p);
        expect(find.text(phrase), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('au lecteur d\'ecran, chaque geste se lit seul, et un rond dit '
        'lequel il montre', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await ouvrir(
        tester,
        passage(LivreClasse.priere, ('takbir', 1), ('ouverture-2', 1)),
      );
      expect(
        tester.getSemantics(rondDe(Bout.fin)),
        matchesSemantics(
          isSlider: true,
          isFocusable: true,
          hasFocusAction: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
          label: 'Fin',
          value: 'Debout, Wa ta\'âlâ jadduk, wa lâ ilâha ghayruk',
          increasedValue: 'Debout, A\'ûdhu billâhi mina-sh-shaytâni-r-rajîm',
          decreasedValue:
              'Debout, Subhânaka-llâhumma wa bihamdik, wa tabâraka-smuk',
        ),
      );
      expect(find.bySemanticsLabel('Debout\nAllâhu akbar'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('le doigt au bord de l\'ecran, la liste avance sous lui, et '
        's\'arrete avec elle', (WidgetTester tester) async {
      for (final double echelle in const <double>[1, 2]) {
        final EtatCarte carte = await ouvrir(
          tester,
          passage(LivreClasse.priere, ('debout', 1), ('takbir', 1)),
          taille: const Size(320, 568),
          echelleTexte: echelle,
        );
        // Les deux premiers gestes, au milieu de l'ecran.
        carte.defilement.jumpTo(
          carte.defilement.offset +
              bandes(tester, l('takbir', 1)).single.center.dy -
              284,
        );
        await tester.pump();
        final double depart = carte.defilement.offset;
        final TestGesture doigt = await tirer(
          tester,
          Bout.fin,
          const Offset(160, 480),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(
          carte.defilement.offset,
          depart,
          reason: 'loin du bord, rien ne defile',
        );
        await doigt.moveTo(const Offset(160, 556));
        for (int i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 34));
        }
        final double avance = carte.defilement.offset;
        expect(avance, greaterThan(depart + 200));
        expect(
          bandes(tester, passageDe(tester).fin!).single.top,
          inInclusiveRange(0, 556),
          reason: 'le geste montre est sous le doigt',
        );
        expect(carte.donnes, isEmpty, reason: 'le doigt est encore pose');
        // Tenu la, il va jusqu'au dernier geste ; rien ne defile au-dela.
        for (int i = 0; i < 1500; i++) {
          await tester.pump(const Duration(milliseconds: 34));
        }
        expect(passageDe(tester).fin, l('cinq-prieres', 1));
        final double bout = carte.defilement.offset;
        await tester.pump(const Duration(seconds: 1));
        expect(carte.defilement.offset, bout);
        // Vers le haut, elle revient, sans depasser le premier geste.
        await doigt.moveTo(const Offset(160, 12));
        for (int i = 0; i < 1500; i++) {
          await tester.pump(const Duration(milliseconds: 34));
        }
        expect(passageDe(tester).fin, l('debout', 1));
        expect(
          tester.getRect(find.byType(SurfaceDuPassage)).top,
          inInclusiveRange(0, 60),
        );
        final double fin = carte.defilement.offset;
        expect(fin, isNot(closeTo(depart, 20)));
        await lever(tester, doigt);
        expect(carte.donnes, <Passage>[
          passage(LivreClasse.priere, ('debout', 1), ('debout', 1)),
        ]);
        await tester.pump(const Duration(seconds: 1));
        expect(
          carte.defilement.offset,
          closeTo(fin, 20),
          reason: 'le doigt leve, la liste reste ou il l\'a menee',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final LivreClasse livre in const <LivreClasse>[
      LivreClasse.ablutions,
      LivreClasse.priere,
      LivreClasse.invocations,
    ]) {
      testWidgets(
        '${livre.name} : le rond du dernier geste se reprend, celui du '
        'premier aussi',
        (WidgetTester tester) async {
          final List<String> codes = _gestesDe(livre);
          final Passage entier = passage(
            livre,
            (codes.first, 1),
            (codes.last, 1),
          );
          final EtatCarte carte = await ouvrir(
            tester,
            entier,
            taille: const Size(320, 900),
          );
          // Le doigt se pose partout sur le rond, et sous lui, puis va a la ligne
          // d'a cote.
          for (final (Bout bout, String ici, String la, int sens)
              in <(Bout, String, String, int)>[
                (Bout.fin, codes.last, codes[codes.length - 2], -1),
                (Bout.debut, codes.first, codes[1], 1),
              ]) {
            for (final Offset prise in const <Offset>[
              Offset(0, 2),
              Offset(0, 16),
              Offset(-11, 16),
              Offset(11, 16),
              Offset(0, 30),
              Offset(0, 46),
            ]) {
              carte.donner(entier);
              await tester.pump();
              final ScrollPosition liste = carte.defilement.position;
              liste.jumpTo(
                bout == Bout.fin
                    ? liste.maxScrollExtent
                    : liste.minScrollExtent,
              );
              await tester.pump();
              final double depart = liste.pixels;
              final double pas = bandes(tester, l(ici, 1)).single.height;
              final TestGesture doigt = await tester.startGesture(
                tester.getRect(rondDe(bout)).topCenter + prise,
              );
              await tester.pump();
              for (int i = 0; i < 12; i++) {
                await doigt.moveBy(Offset(0, sens * pas / 12));
                await tester.pump(const Duration(milliseconds: 16));
              }
              expect(liste.pixels, depart, reason: 'la page ne defile pas');
              await lever(tester, doigt);
              final Passage p = carte.garde;
              expect(
                bout == Bout.fin ? p.fin : p.debut,
                l(la, 1),
                reason: '${bout.name}, pris a $prise',
              );
            }
          }
        },
      );
    }

    testWidgets('le geste annule pendant que la liste avance : elle revient ou '
        'elle etait', (WidgetTester tester) async {
      final EtatCarte carte = await ouvrir(
        tester,
        passage(LivreClasse.priere, ('debout', 1), ('takbir', 1)),
        taille: const Size(320, 568),
      );
      carte.defilement.jumpTo(
        carte.defilement.offset +
            bandes(tester, l('takbir', 1)).single.center.dy -
            284,
      );
      await tester.pump();
      final double depart = carte.defilement.offset;
      final TestGesture doigt = await tirer(
        tester,
        Bout.fin,
        const Offset(160, 556),
      );
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 34));
      }
      expect(carte.defilement.offset, greaterThan(depart + 200));
      await doigt.cancel();
      await tester.pump();
      expect(carte.defilement.offset, depart);
      expect(passageDe(tester).fin, l('takbir', 1));
      await tester.pump(const Duration(seconds: 1));
      expect(carte.defilement.offset, depart, reason: 'rien ne defile encore');
      expect(carte.donnes, isEmpty);
    });

    testWidgets('l\'eleve lit lequel des gestes du meme nom', (
      WidgetTester tester,
    ) async {
      await ouvrir(
        tester,
        passage(LivreClasse.priere, ('takbir', 1), ('ouverture-2', 1)),
        marque: false,
      );
      expect(legende(tester, Bout.debut), 'Début : Debout | Allâhu akbar');
      expect(
        legende(tester, Bout.fin),
        'Fin : Debout | Wa ta\'âlâ jadduk, wa lâ ilâha ghayruk',
      );
    });

    testWidgets('l\'eleve tourne les pages de la lecon, pas les autres', (
      WidgetTester tester,
    ) async {
      await ouvrir(tester, gestes, marque: false);
      expect(legende(tester, Bout.debut), 'Début : Les mains');
      expect(legende(tester, Bout.fin), 'Fin : Le visage');
      expect(find.text('Page 4, Les mains'), findsOneWidget);
      expect(find.bySemanticsLabel('Page précédente'), findsNothing);
      for (int i = 0; i < 2; i++) {
        await tester.tap(find.bySemanticsLabel('Page suivante'));
        await stabiliser(tester);
      }
      expect(find.text('Page 6, Le visage'), findsOneWidget);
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

  testWidgets('la police arrive apres : ni lettre, ni couleur, ni rond avant '
      'elle, et rien ne bouge quand elle arrive', (WidgetTester tester) async {
    for (final Passage p in <Passage>[
      lecon,
      passage(LivreClasse.coran, ('78', 6), ('78', 9)),
    ]) {
      final Completer<bool> police = Completer<bool>();
      final EtatCarte carte = await ouvrir(
        tester,
        p,
        surcharges: <Override>[
          policeMushafDisponibleProvider.overrideWith((Ref _) => police.future),
        ],
      );
      final List<Finder> places = <Finder>[
        for (final Bout b in Bout.values) find.byKey(CadreDuPassage.cleBout(b)),
        find.byType(PageLivreClasse),
      ];
      final List<Rect> avant = places.map(tester.getRect).toList();
      expect(find.byKey(PageLivreClasse.chargementKey), findsOneWidget);
      expect(find.byType(PagePeinte), findsNothing);
      expect(find.byType(MotsDuCoran), findsNothing);
      expect(zones(tester), isEmpty);
      await tester.tapAt(avant.last.center);
      await tester.pump();
      expect(carte.donnes, isEmpty, reason: 'une page vide ne se marque pas');
      police.complete(true);
      await stabiliser(tester);
      expect(places.map(tester.getRect).toList(), avant);
      expect(
        find.descendant(
          of: places.first,
          matching: find.byType(p == lecon ? PagePeinte : MotsDuCoran),
        ),
        findsOneWidget,
      );
      expect(zones(tester), isNotEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('sans la police, « Reessayer » ne marque rien', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(
      tester,
      lecon,
      surcharges: <Override>[
        policeMushafDisponibleProvider.overrideWith((Ref _) async => false),
      ],
    );
    expect(zones(tester), isEmpty);
    await tester.tap(
      find.byKey(const ValueKey<String>('page-livre-reessayer')),
    );
    await tester.pump();
    expect(carte.donnes, isEmpty);
  });

  group('un livre d\'une autre edition que la lecon', () {
    Passage autre(Passage p, int ecart) => Passage(
      support: p.support,
      edition: p.edition! + ecart,
      debut: p.debut,
      fin: p.fin,
    );

    const String ancien = 'Ce livre a changé depuis cette leçon.';
    const String nouveau = 'Ce livre a changé.';

    testWidgets('une phrase vraie, et aucune page, dans les deux sens', (
      WidgetTester tester,
    ) async {
      for (final Passage p in <Passage>[
        lecon,
        lire(('L12', 3), null),
        passage(LivreClasse.ablutions, ('mains', 1), ('visage', 1)),
        passage(LivreClasse.priere, ('debout', 1), ('ruku', 1)),
        passage(LivreClasse.invocations, ('table', 1), ('table-finie', 1)),
      ]) {
        for (final bool marque in <bool>[true, false]) {
          for (final int ecart in <int>[-1, 1]) {
            final EtatCarte carte = await ouvrir(
              tester,
              autre(p, ecart),
              marque: marque,
            );
            expect(find.text(ecart < 0 ? ancien : nouveau), findsOneWidget);
            expect(
              find.text('Rechargez l\'application pour voir cette leçon.'),
              ecart < 0 ? findsNothing : findsOneWidget,
            );
            // Dans un livre plus ancien que la lecon, rien ne se marque.
            expect(
              find.text('Choisir un autre endroit'),
              marque && ecart < 0 ? findsOneWidget : findsNothing,
            );
            for (final Type t in <Type>[
              CadreDuPassage,
              SurfaceDuPassage,
              PageLivreClasse,
              PagePeinte,
            ]) {
              expect(find.byType(t), findsNothing, reason: '$t');
            }
            expect(carte.donnes, isEmpty);
            await tester.pumpWidget(const SizedBox());
          }
        }
      }
    });

    testWidgets('un endroit que ce livre n\'a pas : la meme phrase', (
      WidgetTester tester,
    ) async {
      for (final Passage p in <Passage>[
        lire(('L99', 1), ('L99', 2)),
        lire(('L12', 3), ('L12', 400)),
        passage(LivreClasse.priere, ('debout', 1), ('jamais-ecrit', 1)),
      ]) {
        await ouvrir(tester, p, marque: false);
        expect(find.text(ancien), findsOneWidget, reason: '$p');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('l\'enseignant choisit dans le livre d\'aujourd\'hui', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(tester, autre(lecon, -1));
      await tester.tap(find.text('Choisir un autre endroit'));
      await stabiliser(tester);
      final Finder entree = find.byKey(FeuilleAllerALivre.cleEntree(33));
      await tester.ensureVisible(entree);
      await stabiliser(tester);
      await tester.tap(entree);
      await stabiliser(tester);
      expect(find.text('Page 34, Leçon 12'), findsOneWidget);
      await tester.tapAt(bandes(tester, l('L12', 4)).single.center);
      await tester.pump();
      expect(carte.donnes, <Passage>[lire(('L12', 1), ('L12', 4))]);
    });

    testWidgets('l\'enseignant choisit un geste d\'aujourd\'hui', (
      WidgetTester tester,
    ) async {
      final EtatCarte carte = await ouvrir(
        tester,
        autre(passage(LivreClasse.priere, ('debout', 1), null), -1),
      );
      await tester.tap(find.text('Choisir un autre endroit'));
      await stabiliser(tester);
      final int ruku = codesDesPages[PartieLivre.priere]!.indexOf('ruku') + 1;
      await tester.tap(find.byKey(FeuilleAllerALivre.cleEntree(ruku)));
      await stabiliser(tester);
      expect(bout(tester, Bout.debut), 'A commencé à | L\'inclinaison');
      await tester.tapAt(bandes(tester, l('leve', 1)).single.center);
      await tester.pump();
      expect(carte.donnes, <Passage>[
        passage(LivreClasse.priere, ('ruku', 1), ('leve', 1)),
      ]);
    });

    testWidgets('le juz \'Amma garde les versets du Coran : il ne change pas', (
      WidgetTester tester,
    ) async {
      await ouvrir(
        tester,
        Passage(
          support: LivreClasse.coran.ressourceId,
          edition: 7,
          debut: l('78', 6),
          fin: l('78', 9),
        ),
      );
      expect(rondDe(Bout.fin), findsOneWidget);
    });
  });

  testWidgets('la carte change de livre : ses pages, puis ses gestes', (
    WidgetTester tester,
  ) async {
    final EtatCarte carte = await ouvrir(
      tester,
      passage(LivreClasse.ablutions, ('mains', 1), ('visage', 1)),
    );
    for (final (Passage p, String nom) in <(Passage, String)>[
      (
        passage(LivreClasse.priere, ('takbir', 1), ('ruku', 1)),
        'L\'inclinaison',
      ),
      (lecon, 'Ligne 8'),
      (
        passage(LivreClasse.invocations, ('table', 1), ('saluer', 1)),
        'Avec les autres',
      ),
    ]) {
      carte.donner(p);
      await stabiliser(tester);
      expect(bout(tester, Bout.fin), contains(nom));
      expect(bandes(tester, p.fin!), hasLength(1));
    }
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
