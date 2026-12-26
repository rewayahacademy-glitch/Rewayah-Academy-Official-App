// « "Reprendre la lecture" s'affiche en haut (surtout chez l'eleve), ne
// disparait jamais et est laid. Il devrait s'effacer seul apres quelques
// secondes. »
//
// Le lecteur de l'eleve (`/eleve/coran`, `MushafPage`) : la bande de reprise se
// pose par-dessus le haut de la page (elle ne la pousse plus), s'efface seule
// apres `AppMouvement.ilePassage`, et le signet de l'en-tete la rappelle d'un
// appui.
//
// Depuis le 24/12/2026 (pilote) : « le Coran s'ouvre a la derniere page lue,
// mais « page 1 » et « Aller a » restent a un geste, et en seance rien ne
// change ». La bande propose donc le debut, puis la page quittee par « Aller
// a » ; en seance, elle propose la derniere page lue, comme avant.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show PositionLecture;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_navigation_coran.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/navigation_coran_feuille.dart';

import '../../capture/outil_capture.dart'
    show chargerPolicesDuDepot, fixerVueCapture, hoteCapture, stabiliser;
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';
import 'faux/faux_corpus_coran.dart';
import 'goldens/corpus_reference.dart';
import 'support/hote_tc_c.dart';

void main() {
  late CorpusReference reference;
  late FauxNavigationCoran navigation;

  servirLeTexteDuCoran();
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    reference = CorpusReference.charger();
  });
  setUp(() {
    navigation = FauxNavigationCoran(
      personnelle: const PositionLecture(page: 3, sourate: 2, verset: 6),
    );
  });

  Widget ecran({String? seance}) => hoteCoran(
    MushafPage(sessionId: seance),
    surcharges: <Override>[
      portCorpusCoranProvider.overrideWithValue(FauxCorpusCoran(reference)),
      portLayoutMushafProvider.overrideWithValue(
        const LayoutLignesIndisponible(),
      ),
      portNavigationCoranProvider.overrideWithValue(navigation),
    ],
  );

  Future<void> poser(WidgetTester tester) async {
    for (int i = 0; i < 6; i++) {
      await tester.pump();
    }
  }

  EtatLectureCoran lecture(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MushafPage)))
          .read(lectureCoranProvider);

  testWidgets('le Coran s ouvre a la derniere page lue ; un geste rend la page '
      '1', (WidgetTester tester) async {
    await poserFenetre(tester, const Size(390, 844));
    await tester.pumpWidget(ecran());
    await poser(tester);

    expect(lecture(tester).page, 3);
    expect(lecture(tester).origine, OrigineNavigation.ouverture);
    expect(find.text(t.salle.coranEleve.revenirPage(page: 1)), findsOneWidget);

    await tester.tap(find.byKey(MushafPage.languettePersonnelleKey));
    await poser(tester);
    expect(lecture(tester).page, 1);
    await tester.pump(AppMouvement.plafond);
    expect(find.byKey(MushafPage.repriseKey), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ouvrir et regarder n ecrit rien', (WidgetTester tester) async {
    await poserFenetre(tester, const Size(390, 844));
    await tester.pumpWidget(ecran());
    await poser(tester);
    await tester.pump(const Duration(seconds: 10));
    expect(navigation.ecritures, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  // Trouve le 24/12/2026 : sur un telephone, tourner les pages au doigt ne
  // gardait jamais la place ; seules les fleches et « Aller a » le faisaient.
  testWidgets('une page tournee au doigt se garde ; celles qu on ne fait que '
      'passer, non', (WidgetTester tester) async {
    navigation.personnelle = null;
    fixerVueCapture(tester, const Size(390, 844), 1);
    await tester.pumpWidget(
      hoteCapture(
        const MushafPage(),
        surcharges: <Override>[
          ...surchargesMadina15(page: 293),
          portNavigationCoranProvider.overrideWithValue(navigation),
        ],
      ),
    );
    await stabiliser(tester);
    // Un mushaf : la suite vient de la gauche, sous le doigt.
    for (int i = 0; i < 2; i++) {
      await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
      await tester.pumpAndSettle();
    }
    expect(lecture(tester).page, 295);
    expect(lecture(tester).origine, OrigineNavigation.personnelle);
    expect(navigation.ecritures, isEmpty);
    await tester.pump(const Duration(seconds: 3));
    expect(navigation.ecritures.single.position.page, 295);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('une page posee par la classe n est pas une page lue', (
    WidgetTester tester,
  ) async {
    await poserFenetre(tester, const Size(390, 844));
    await tester.pumpWidget(ecran(seance: 'seance-1'));
    await poser(tester);
    ProviderScope.containerOf(tester.element(find.byType(MushafPage)))
        .read(lectureCoranProvider.notifier)
        .allerA(4, origine: OrigineNavigation.groupe);
    await tester.pumpAndSettle();
    expect(lecture(tester).page, 4);
    expect(lecture(tester).origine, OrigineNavigation.groupe);
    await tester.pump(const Duration(seconds: 10));
    expect(navigation.ecritures, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('rien de lu : le Coran s ouvre au debut, sans rien proposer', (
    WidgetTester tester,
  ) async {
    navigation.personnelle = null;
    await poserFenetre(tester, const Size(390, 844));
    await tester.pumpWidget(ecran());
    await poser(tester);
    expect(lecture(tester).page, 1);
    expect(find.byKey(MushafPage.repriseKey), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('« Aller a » : la page quittee reste a un geste', (
    WidgetTester tester,
  ) async {
    await poserFenetre(tester, const Size(390, 844));
    await tester.pumpWidget(ecran());
    await poser(tester);
    await tester.pump(AppMouvement.ilePassage);
    await tester.pump(AppMouvement.plafond);
    expect(find.byKey(MushafPage.repriseKey), findsNothing);

    // La feuille s'ouvre du lecteur et rend la page choisie.
    await tester.tap(
      find.bySemanticsLabel(RegExp(t.tc.coran.navigation.ouvrir)).first,
    );
    await tester.pumpAndSettle();
    tester
        .widget<FeuilleNavigationCoran>(find.byType(FeuilleNavigationCoran))
        .onAller(5);
    Navigator.of(tester.element(find.byType(FeuilleNavigationCoran))).pop();
    await tester.pumpAndSettle();

    expect(lecture(tester).page, 5);
    expect(find.text(t.salle.coranEleve.revenirPage(page: 3)), findsOneWidget);
    await tester.tap(find.byKey(MushafPage.languettePersonnelleKey));
    await poser(tester);
    expect(lecture(tester).page, 3);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('en seance, rien ne change : la page ne bouge pas seule, et la '
      'bande propose la derniere page lue', (WidgetTester tester) async {
    await poserFenetre(tester, const Size(390, 844));
    await tester.pumpWidget(ecran(seance: 'seance-1'));
    await poser(tester);

    expect(lecture(tester).page, 1);
    expect(find.text(t.salle.coranEleve.revenirPage(page: 3)), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final Size taille in <Size>[
    const Size(390, 844),
    const Size(1400, 900),
  ]) {
    testWidgets('${taille.width.toInt()} : la reprise passe par-dessus la '
        'page, s efface seule, et revient d un appui', (
      WidgetTester tester,
    ) async {
      await poserFenetre(tester, taille);
      await tester.pumpWidget(ecran());
      await poser(tester);

      final Finder bande = find.byKey(MushafPage.repriseKey);
      final Finder signet = find.byKey(MushafPage.signetRepriseKey);
      expect(bande, findsOneWidget);
      expect(signet, findsNothing);

      final Finder languette = find.byKey(MushafPage.languettePersonnelleKey);
      expect(languette, findsOneWidget);
      final Size cadre = tester.getSize(bande);
      expect(cadre.height, lessThanOrEqualTo(72));
      expect(
        tester.getSize(languette).width,
        lessThan(taille.width * 0.7),
        reason: 'la languette a la largeur de son texte',
      );

      // Elle ne pousse pas la page : la zone de lecture commence au meme
      // endroit avec ou sans elle.
      final double hautAvecBande = tester
          .getTopLeft(find.byKey(MushafPage.enteteKey))
          .dy;

      await tester.pump(AppMouvement.ilePassage);
      await tester.pump(AppMouvement.plafond);
      await tester.pump(AppMouvement.plafond);
      expect(bande, findsNothing);
      expect(signet, findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(MushafPage.enteteKey)).dy,
        hautAvecBande,
      );

      await tester.tap(signet);
      await tester.pump();
      await tester.pump(AppMouvement.plafond);
      expect(bande, findsOneWidget);
      expect(signet, findsNothing);

      // Et elle repart seule.
      await tester.pump(AppMouvement.ilePassage);
      await tester.pump(AppMouvement.plafond);
      expect(bande, findsNothing);

      // La croix la ferme tout de suite, sans attendre le delai.
      await tester.tap(signet);
      await tester.pump();
      await tester.pump(AppMouvement.plafond);
      expect(bande, findsOneWidget);
      await tester.tap(
        find.descendant(of: bande, matching: find.byType(BoutonIcone)),
      );
      await tester.pump();
      await tester.pump(AppMouvement.plafond);
      expect(bande, findsNothing);
      expect(signet, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
