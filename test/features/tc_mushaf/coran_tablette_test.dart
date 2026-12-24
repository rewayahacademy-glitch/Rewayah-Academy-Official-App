// Le Coran sur une tablette et un ordinateur (directeur, 24/12/2026 : « pour
// chaque appareil, les elements doivent etre dessines pour cet appareil, pas
// adaptes… surtout pour les tablettes »).
//
// Le lecteur est monte par le VRAI routeur dans la vraie coquille de l'eleve (la
// navigation prend sa place), avec les vraies polices.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/features/tc_mushaf/cadre_ornement.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../../capture/outil_capture.dart'
    show chargerPolicesDuDepot, fixerVueCapture, hoteCapture;
import '../../router/support_routeur.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/ecrans_larges.dart';
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;

Future<void> _ouvrir(
  WidgetTester tester,
  Size taille, {
  ModeRenduCoran? mode,
  int page = 293,
  double texte = 1,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = texte;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final SessionState session = sessionActive(AppRole.student);
  await monterRouteur(
    tester,
    Routes.eleveCoran,
    source: FausseSourceSession(session),
    taille: taille,
    planFil: planFilPour(session),
    surcharges: <Override>[
      ...mode == null
          ? surchargesMadina15(page: page)
          : surchargesMadina15(page: page, mode: mode),
      portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
    ],
  );
}

/// Les pages du Coran sous les yeux.
List<int> _pages(WidgetTester tester) => <int>[
  for (final PageMadina15 p in tester.widgetList<PageMadina15>(
    find.byType(PageMadina15).hitTestable(),
  ))
    p.vue.numero,
]..sort();

void main() {
  servirLeTexteDuCoran();
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });

  for (final (Size taille, bool deux) in const <(Size, bool)>[
    (tabletteDebout, false),
    (tabletteCouchee, true),
    (ordinateur, true),
    (grandOrdinateur, true),
  ]) {
    testWidgets('$taille : « Deux pages » n est offert que si deux pages se '
        'montrent vraiment', (WidgetTester tester) async {
      await _ouvrir(tester, taille);
      expect(
        find.text(t.tc.coran.modes.deuxPages),
        deux ? findsOneWidget : findsNothing,
      );
      expect(_pages(tester), deux ? <int>[293, 294] : <int>[293]);
      expect(tester.takeException(), isNull);
    });
  }

  // La demonstration d'accessibilite montre la meme page : elle garde sa regle.
  testWidgets('hors du lecteur, deux pages ne s ouvrent que si aucune ne '
      'rapetisse', (WidgetTester tester) async {
    for (final (bool lecteur, Size place, List<int> pages)
        in const <(bool, Size, List<int>)>[
          (false, Size(860, 768), <int>[293]),
          (true, Size(860, 768), <int>[293, 294]),
          (false, Size(1024, 688), <int>[293, 294]),
        ]) {
      fixerVueCapture(tester, place, 1);
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(body: VuePageMushaf(lecteur: lecteur)),
          surcharges: surchargesMadina15(page: 293),
        ),
      );
      await tester.pumpAndSettle();
      expect(_pages(tester), pages, reason: '$place, lecteur $lecteur');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  // Les lignes du mushaf n'ont pas la meme longueur naturelle d'une page a
  // l'autre : 93 et 94 different de 37 %, et l'ouverture montrait deux cadres
  // inegaux. Le texte, lui, ne s'etire pas : il garde sa largeur, au milieu.
  for (final Size taille in const <Size>[
    tabletteCouchee,
    ordinateur,
    grandOrdinateur,
  ]) {
    for (final int page in const <int>[1, 93, 293, 603]) {
      testWidgets('$taille, pages $page et ${page + 1} : deux cadres egaux, le '
          'texte au milieu du sien', (WidgetTester tester) async {
        await _ouvrir(tester, taille, page: page);
        expect(_pages(tester), <int>[page, page + 1]);
        final List<Rect> cadres = <Rect>[
          for (final Element e in find.byType(CadreMushaf).evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        expect(cadres, hasLength(2));
        expect(
          cadres.first.width,
          moreOrLessEquals(cadres.last.width, epsilon: 0.01),
        );
        expect(
          cadres.first.height,
          moreOrLessEquals(cadres.last.height, epsilon: 0.01),
        );
        for (final Element ligne
            in find.byKey(cleLigneMadina15(4)).evaluate()) {
          final Rect texte = tester.getRect(find.byWidget(ligne.widget));
          final Rect cadre = cadres.singleWhere(
            (Rect c) => c.contains(texte.center),
          );
          expect(
            texte.center.dx,
            moreOrLessEquals(cadre.center.dx, epsilon: 0.01),
          );
          expect(texte.width, lessThan(cadre.width));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (Size taille, double texte, bool enMots)
      in const <(Size, double, bool)>[
        (Size(600, 960), 1, false),
        (Size(600, 960), 1.25, false),
        (Size(744, 1133), 1, false),
        (Size(744, 1133), 1.25, false),
        (tabletteDebout, 1, false),
        (tabletteDebout, 1.25, false),
        (tabletteCouchee, 1, false),
        (ordinateur, 1, false),
        (grandOrdinateur, 1, true),
      ]) {
    testWidgets('$taille, texte $texte, lecture agrandie : chaque choix tient '
        'sur une ligne, le reglage de taille lui laisse la place', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        taille,
        mode: ModeRenduCoran.versetAgrandi,
        texte: texte,
      );
      final Finder choix = find.byKey(MushafPage.choixModeKey);
      verifierAucunMotCoupe(tester, choix);
      // Une rangee de cibles : jamais un libelle sur deux lignes.
      expect(tester.getSize(choix).height, lessThan(64));
      expect(
        find.byKey(MushafPage.agrandirKey),
        enMots ? findsNothing : findsOneWidget,
      );
      if (!enMots) {
        for (final Key cle in <Key>[
          MushafPage.reduireKey,
          MushafPage.agrandirKey,
        ]) {
          final Size bouton = tester.getSize(find.byKey(cle));
          expect(bouton.width, greaterThanOrEqualTo(48));
          expect(bouton.height, greaterThanOrEqualTo(48));
          expect(
            tester.widget<BoutonIcone>(find.byKey(cle)).libelle,
            isNotEmpty,
          );
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final Size taille in const <Size>[tabletteDebout, tabletteCouchee]) {
    testWidgets('$taille, lecture agrandie : la page se tourne au doigt, la '
        'suivante vient de la gauche', (WidgetTester tester) async {
      await _ouvrir(tester, taille, mode: ModeRenduCoran.versetAgrandi);
      String entete() => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(MushafPage.enteteKey),
              matching: find.byType(Text),
            ),
          )
          .map((Text x) => x.data ?? '')
          .join(' | ');
      expect(entete(), contains('293'));
      await tester.fling(
        find.byType(FeuilletageDesModes),
        const Offset(300, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(entete(), contains('294'));
      await tester.tap(find.bySemanticsLabel(t.eleve.coran.pagePrecedente));
      await tester.pumpAndSettle();
      expect(entete(), contains('293'));
      expect(tester.takeException(), isNull);
    });
  }

  // Relu le 24/12/2026 dans les livres de classe : deux touchers rapproches ne
  // tournaient qu'une page. Le Coran, lui, suit chaque toucher.
  for (final (Size taille, ModeRenduCoran mode, int pas)
      in const <(Size, ModeRenduCoran, int)>[
        (tabletteDebout, ModeRenduCoran.mushaf, 1),
        (tabletteCouchee, ModeRenduCoran.mushaf, 2),
        (tabletteDebout, ModeRenduCoran.versetAgrandi, 1),
        (tabletteCouchee, ModeRenduCoran.versetAgrandi, 1),
      ]) {
    testWidgets('$taille, ${mode.name} : chaque toucher rapproche tourne sa '
        'page', (WidgetTester tester) async {
      for (final int ecart in const <int>[16, 30, 60, 100, 150, 200, 300]) {
        await _ouvrir(tester, taille, mode: mode);
        Future<void> toucher(String libelle) async {
          await tester.tap(find.bySemanticsLabel(libelle));
          await tester.pump();
          await tester.pump(Duration(milliseconds: ecart));
        }

        int page() =>
            ProviderScope.containerOf(tester.element(find.byType(MushafPage)))
                .read(lectureCoranProvider)
                .page;
        final int depart = page();
        await toucher(t.eleve.coran.pageSuivante);
        await toucher(t.eleve.coran.pageSuivante);
        await tester.pumpAndSettle();
        expect(page(), depart + 2 * pas, reason: '$ecart ms');
        await toucher(t.eleve.coran.pageSuivante);
        await toucher(t.eleve.coran.pagePrecedente);
        await tester.pumpAndSettle();
        expect(page(), depart + 2 * pas, reason: '$ecart ms, retour');
        await tester.pumpWidget(const SizedBox.shrink());
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'ordinateur, lecture agrandie : la souris garde la selection du texte',
    (WidgetTester tester) async {
      await _ouvrir(tester, ordinateur, mode: ModeRenduCoran.versetAgrandi);
      expect(find.byType(FeuilletageDesModes), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
