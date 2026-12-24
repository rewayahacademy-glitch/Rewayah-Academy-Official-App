// MOUSHAF-2312 : le lecteur du telephone en sombre, avant et apres. Page 293
// (Al-Isra finit, Al-Kahf commence) et page 400 : l'en-tete marque, la feuille
// « Aller a », la recherche dans le texte, la lecture agrandie. N'emploie que ce
// qui existait avant le lot : le meme fichier rend les images « avant ».
//
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

import '../support/livres_du_site.dart';
import '../support/mushaf_15l.dart';
import '../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;
import 'outil_capture.dart';

final ServiceCoran _service = ServiceCoranLivres(
  corpus: CorpusTanzil(chargeur: ChargeurLivres(depot: DepotLivresMemoire())),
  client: () => throw StateError('aucune requete en base'),
);
final PortCorpusCoran _corpus = CorpusDepuisServiceCoran(_service);

class _Navigation extends FauxNavigationCoran {
  @override
  Future<List<ResultatRechercheCoran>> rechercheRapide(String requete) =>
      _corpus.rechercher(requete);
}

Future<void> _monter(
  WidgetTester tester, {
  int page = 400,
  Size taille = const Size(390, 844),
  ModeRenduCoran mode = ModeRenduCoran.mushaf,
}) async {
  fixerVueCapture(tester, taille, 2);
  await tester.runAsync(() => _corpus.rechercher('قل هو الله أحد'));
  await tester.pumpWidget(
    hoteCapture(
      const CoucheAvis(
        avis: <Widget>[BandeauAvisEphemere()],
        child: MushafPage(),
      ),
      surcharges: <Override>[
        ...surchargesMadina15(page: page, mode: mode),
        serviceCoranProvider.overrideWithValue(_service),
        portNavigationCoranProvider.overrideWithValue(_Navigation()),
      ],
      themeMode: ThemeMode.dark,
      interfaceMode: InterfaceMode.standard,
    ),
  );
  await stabiliser(tester);
  await tester.pump(const Duration(seconds: 6));
  await stabiliser(tester);
}

void main() {
  servirLeTexteDuCoran();
  group('Capture : MOUSHAF-2312', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    setUp(masquerRubanDebug);

    testWidgets('page marquee', (WidgetTester tester) async {
      await _monter(tester);
      await tester.tap(find.byKey(MushafPage.marquePageKey));
      await stabiliser(tester);
      await capturer(tester, '1-page-marquee');
    });

    testWidgets('aller a', (WidgetTester tester) async {
      await _monter(tester);
      await tester.tap(find.byKey(MushafPage.menuKey));
      await stabiliser(tester);
      await capturer(tester, '2-aller-a');
    });

    for (final (String nom, String tape) in <(String, String)>[
      ('3-recherche-verset', 'قل هو الله أحد'),
      ('4-recherche-mot', 'الصلاة'),
      ('5-recherche-sourate', 'yassine'),
    ]) {
      testWidgets(nom, (WidgetTester tester) async {
        await _monter(tester);
        await tester.tap(find.byKey(MushafPage.menuKey));
        await stabiliser(tester);
        await tester.enterText(find.byType(TextField), tape);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await stabiliser(tester);
        await capturer(tester, nom);
      });
    }

    testWidgets('lecture agrandie', (WidgetTester tester) async {
      await _monter(tester, mode: ModeRenduCoran.versetAgrandi);
      await capturer(tester, '6-lecture-agrandie');
    });

    testWidgets('une page, options ouvertes', (WidgetTester tester) async {
      await _monter(tester);
      await tester.tap(find.byKey(MushafPage.optionsKey));
      await stabiliser(tester);
      await capturer(tester, '7-options');
    });

    testWidgets('aller a, ordinateur, arabe', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      await _monter(tester, taille: const Size(1280, 800));
      await tester.tap(find.byKey(MushafPage.menuKey));
      await stabiliser(tester);
      await capturer(tester, '8-aller-a-ordinateur-ar');
    });
  });
}
