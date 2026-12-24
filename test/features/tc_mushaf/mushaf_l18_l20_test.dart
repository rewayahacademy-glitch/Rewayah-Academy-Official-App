// MUSHAF-L18-L20 (lots des maquettes du 04/12/2026, reprise du 11/12) :
//
// L18 : la page 2 centree (correctif 3.1 du diagnostic D4) ; le papier clair
//       du lecteur ; la salle garde sa page sans papier.
// L19 : le marque-page de l'en-tete, garde sur l'appareil ; la feuille
//       « Aller a » a trois onglets ; la table des juz confrontee aux tetes de
//       page de l'edition ; le menu d'un verset et la copie de la reference.
// L20 : « Une page · Deux pages · Lecture agrandie », le choix garde ; le
//       telephone couche (defaut 1 du parcours 1, 844 x 390) : la page a la
//       largeur de l'ecran, qui defile, et jamais deux pages de 150 points.
//
// Ce que #849 (MUSHAF-FLUIDE) garantit, rejoue au telephone couche, la ou ce
// lot change la composition : le glisser suit le doigt 1:1 (aucun
// elastique), une pichenette tourne une page et une seule, la page n'est
// jamais figee a mi-glisser, et le defilement vertical ne tourne aucune page.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';
import 'package:rewayah_academy/core/theme/app_defilement.dart';
import 'package:rewayah_academy/features/tc_mushaf/menu_verset_mushaf.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/navigation_coran_feuille.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/preferences_mushaf.dart';
import 'package:rewayah_academy/features/tc_mushaf/vue_page_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart';

const Size _couche = Size(844, 390);
const Size _telephone = Size(390, 844);
const Size _bureau = Size(1440, 900);

ProviderContainer _conteneur(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MushafPage)));

int _page(WidgetTester tester) =>
    _conteneur(tester).read(lectureCoranProvider).page;

/// Le defilement du feuilletage (le premier `Scrollable` sous la vue : celui
/// du `PageView`, les pages a la largeur defilent sous lui).
ScrollPosition _feuilletage(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(VuePageMushaf),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

Future<void> _monter(WidgetTester tester, Size taille, {int page = 10}) async {
  await monterPageMadina15(
    tester,
    page: page,
    taille: taille,
    ecranComplet: true,
  );
  // La languette de reprise s'efface seule.
  await tester.pump(const Duration(seconds: 6));
  await stabiliser(tester);
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  setUp(() {
    masquerRubanDebug();
    MesuresMadina15.vider();
  });

  group('L18 : composition', () {
    test('la page 2 a toutes ses lignes de texte centrees (correctif 3.1)', () {
      final Map<String, Object?> tranche = jsonDecode(
        File(
          Directory('web/livres')
              .listSync()
              .map((FileSystemEntity f) => f.path)
              .firstWhere((String p) => p.contains('madina15-p001')),
        ).readAsStringSync(),
      ) as Map<String, Object?>;
      final List<Object?> donnees = tranche['donnees']! as List<Object?>;
      final LayoutPage page2 = analyserPageMadina15(2, donnees[1]! as String);
      final List<SectionLigne> texte = page2.lignes
          .where((SectionLigne l) => l.type == TypeLigneMushaf.texte)
          .toList();
      expect(texte, isNotEmpty);
      expect(texte.every((SectionLigne l) => l.centree), isTrue);
      // La page 3 reste justifiee.
      final LayoutPage page3 = analyserPageMadina15(3, donnees[2]! as String);
      expect(
        page3.lignes
            .where((SectionLigne l) => l.type == TypeLigneMushaf.texte)
            .any((SectionLigne l) => l.centree),
        isFalse,
      );
    });

    testWidgets('le lecteur pose la page sur son papier ; la salle non', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _telephone);
      expect(
        tester
            .widgetList<PageMadina15>(find.byType(PageMadina15))
            .every((PageMadina15 p) => p.papier),
        isTrue,
      );
    });

    testWidgets('la vue seule (salle, accueil accessible) : aucun papier', (
      WidgetTester tester,
    ) async {
      await monterPageMadina15(tester, page: 10, taille: _telephone);
      expect(
        tester
            .widgetList<PageMadina15>(find.byType(PageMadina15))
            .any((PageMadina15 p) => p.papier || p.onVerset != null),
        isFalse,
      );
    });
  });

  group('L20 : telephone couche (defaut 1 du parcours 1)', () {
    testWidgets('une page a la largeur de l ecran, qui defile ; jamais deux', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _couche);
      expect(
        find.byKey(const ValueKey<String>('mushaf-page-a-la-largeur')),
        findsOneWidget,
      );
      final Iterable<PageMadina15> pages = tester.widgetList<PageMadina15>(
        find.byType(PageMadina15),
      );
      expect(pages, hasLength(1), reason: 'une page, jamais une ouverture');
      final double largeur = tester.getSize(find.byType(PageMadina15)).width;
      expect(largeur, greaterThan(_couche.width * 0.9));
      // Avant ce lot : 227 points de large (27 %).
      expect(
        find.byKey(MushafPage.choixModeKey),
        findsNothing,
        reason: 'le choix est replie sous les reglages au telephone',
      );
    });

    testWidgets('le glisser suit le doigt 1:1, sans elastique', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _couche);
      final ScrollPosition position = _feuilletage(tester);
      expect(position.physics.maxFlingVelocity, isPositive);
      final TestGesture doigt = await tester.startGesture(
        tester.getCenter(find.byType(VuePageMushaf)),
      );
      // Au-dela du seuil de glisser, chaque point du doigt deplace la page
      // d'autant.
      await doigt.moveBy(const Offset(40, 0));
      await tester.pump();
      final double apresSeuil = position.pixels;
      for (int i = 0; i < 5; i++) {
        await doigt.moveBy(const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect((position.pixels - apresSeuil).abs(), moreOrLessEquals(150));
      await doigt.up();
      await tester.pumpAndSettle();
      expect(
        position.pixels % position.viewportDimension,
        moreOrLessEquals(0, epsilon: 0.5),
        reason: 'la page est posee, jamais figee a mi-glisser',
      );
    });

    testWidgets('une pichenette tourne une page, une seule', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _couche);
      final int avant = _page(tester);
      await tester.flingFrom(
        tester.getCenter(find.byType(VuePageMushaf)),
        const Offset(150, 0),
        8000,
      );
      await tester.pumpAndSettle();
      expect((_page(tester) - avant).abs(), 1);
    });

    testWidgets('le defilement vertical lit la page sans la tourner', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _couche);
      final int avant = _page(tester);
      final ScrollPosition position = _feuilletage(tester);
      final double x = position.pixels;
      await tester.drag(find.byType(VuePageMushaf), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(_page(tester), avant);
      expect(position.pixels, x);
      final ScrollableState vertical = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(
                const ValueKey<String>('mushaf-page-a-la-largeur'),
              ),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(vertical.position.pixels, greaterThan(0));
    });

    testWidgets('la physique du feuilletage est celle de MUSHAF-FLUIDE', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _couche);
      ScrollPhysics? p = _feuilletage(tester).physics;
      bool plafonnee = false;
      for (; p != null; p = p.parent) {
        if (p is PhysiqueLancerPlafonne) plafonnee = true;
      }
      expect(plafonnee, isFalse);
    });
  });

  group('L20 : une page, deux pages', () {
    testWidgets('bureau : deux pages par defaut ; « Une page » est garde', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _bureau, page: 467);
      expect(find.byType(PageMadina15), findsNWidgets(2));
      final Finder choix = find.byKey(MushafPage.choixModeKey);
      expect(
        find.descendant(
          of: choix,
          matching: find.text(t.tc.coran.modes.deuxPages),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: choix,
          matching: find.text(t.tc.coran.modes.unePage),
        ),
      );
      await stabiliser(tester);
      expect(find.byType(PageMadina15), findsOneWidget);
      expect(
        _conteneur(tester).read(preferencesMushafProvider).affichage,
        AffichagePagesMushaf.unePage,
      );
      final StockagePreferences stockage = _conteneur(tester)
          .read(stockageMushafProvider);
      expect(
        await tester.runAsync(() => stockage.lire('mushaf.affichage.anonyme')),
        'unePage',
      );
    });

    testWidgets('telephone : « Deux pages » n est pas offert', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _telephone);
      await tester.tap(find.byKey(MushafPage.optionsKey));
      await tester.pump();
      expect(find.text(t.tc.coran.modes.deuxPages), findsNothing);
      expect(find.text(t.tc.coran.modes.unePage), findsOneWidget);
    });
  });

  group('L19 : marque-pages, « Aller a », verset', () {
    test('la table des juz suit les tetes de page de l edition', () {
      final Map<int, String> pages = <int, String>{};
      for (final FileSystemEntity f in Directory('web/livres').listSync()) {
        if (!f.path.contains('madina15-p')) continue;
        final Map<String, Object?> j =
            jsonDecode(File(f.path).readAsStringSync()) as Map<String, Object?>;
        final int premiere = (j['pages']! as List<Object?>).first! as int;
        final List<Object?> donnees = j['donnees']! as List<Object?>;
        for (int i = 0; i < donnees.length; i++) {
          pages[premiere + i] = donnees[i]! as String;
        }
      }
      int juz(int page) => int.parse(pages[page]!.split(';').first);
      expect(pagesDebutJuzMedine, hasLength(30));
      for (int j = 2; j <= 30; j++) {
        final int p = pagesDebutJuzMedine[j - 1];
        // Le juz commence sur cette page : sa tete porte ce juz, ou le
        // precedent quand il commence au milieu ; la suivante porte ce juz.
        expect(<int>[j - 1, j], contains(juz(p)), reason: 'juz $j, page $p');
        expect(juz(p + 1), j, reason: 'juz $j, page ${p + 1}');
      }
    });

    testWidgets('le marque-page de l en-tete se pose et se retire', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _telephone, page: 50);
      expect(find.byTooltip(t.tc.coran.marquePages.poser), findsOneWidget);
      await tester.tap(find.byKey(MushafPage.marquePageKey));
      await tester.pump();
      expect(
        _conteneur(tester).read(preferencesMushafProvider).pageMarquee(50),
        isTrue,
      );
      expect(find.byTooltip(t.tc.coran.marquePages.retirer), findsOneWidget);
      // MOUSHAF-2312 : un ruban pend sur la page, au-dessus de la premiere
      // ligne, et l'icone est pleine.
      final Finder ruban = find.byKey(PageMadina15.cleSignet);
      expect(ruban, findsOneWidget);
      expect(
        tester.getRect(ruban).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(cleLigneMadina15(1)).first).top,
        ),
      );
      expect(find.byIcon(AppIcons.signet.actif), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.byKey(MushafPage.marquePageKey));
      await tester.pump();
      expect(ruban, findsNothing);
      expect(
        _conteneur(tester).read(preferencesMushafProvider).marquePages,
        isEmpty,
      );
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('« Aller a » : trois onglets ; un juz mene a sa page', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _telephone);
      await tester.tap(find.byKey(MushafPage.menuKey));
      await stabiliser(tester);
      expect(find.byKey(FeuilleNavigationCoran.ongletsKey), findsOneWidget);
      await tester.tap(find.text(t.tc.coran.navigation.onglets.juz).last);
      await stabiliser(tester);
      expect(find.byKey(FeuilleNavigationCoran.grilleJuzKey), findsOneWidget);
      await tester.tap(find.text('15').last);
      await stabiliser(tester);
      expect(_page(tester), 282);
      expect(find.byKey(FeuilleNavigationCoran.grilleJuzKey), findsNothing);
    });

    testWidgets('« Aller a » : les marque-pages menent a leur page', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _telephone);
      _conteneur(tester)
          .read(preferencesMushafProvider.notifier)
          .basculer(const MarquePageMushaf(page: 300));
      await tester.tap(find.byKey(MushafPage.menuKey));
      await stabiliser(tester);
      await tester.tap(
        find.text(t.tc.coran.navigation.onglets.marquePages).last,
      );
      await stabiliser(tester);
      expect(find.byKey(FeuilleNavigationCoran.marquePagesKey), findsOneWidget);
      expect(find.text(t.tc.coran.marquePages.surAppareil), findsOneWidget);
      await tester.tap(
        find.text(t.tc.coran.navigation.pageNumero(page: '300')),
      );
      await stabiliser(tester);
      expect(_page(tester), 300);
    });

    testWidgets('un verset touche ouvre son menu ; la reference se copie', (
      WidgetTester tester,
    ) async {
      String? copie;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall appel) async {
          if (appel.method == 'Clipboard.setData') {
            copie =
                (appel.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _monter(tester, _telephone, page: 467);
      final Finder mot = find
          .descendant(
            of: find.byKey(cleLigneMadina15(10)).first,
            matching: find.byType(MetaData),
          )
          .at(1);
      await tester.tap(mot);
      await stabiliser(tester);
      expect(find.byKey(cleMenuVerset), findsOneWidget);
      expect(_conteneur(tester).read(versetChoisiMushafProvider), '40:5');
      await tester.tap(
        find.text(t.tc.coran.menuVerset.copier(reference: '40:5')),
      );
      await stabiliser(tester);
      expect(copie, '40:5');
      expect(find.byKey(cleMenuVerset), findsNothing);
      expect(_conteneur(tester).read(versetChoisiMushafProvider), isNull);
    });
  });
}
