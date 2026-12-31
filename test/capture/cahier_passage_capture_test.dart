// Captures du passage d'un eleve sur les pages du Coran (cahier par eleve), avec
// le vrai service. Aucune sans `CAPTURE_DIR`.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/features/passage/passage_coran.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart';
import 'package:rewayah_academy/features/tc_mushaf/police_mushaf.dart';

import '../support/livres_du_site.dart';
import '../support/mushaf_15l.dart';
import '../teaching_core/a/faux/faux_reseau.dart';
import 'outil_capture.dart';

Borne _v(int sourate, int verset) => Borne(verset, ou: '$sourate');

Passage _p(Borne debut, Borne? fin) =>
    Passage(support: supportCoran, debut: debut, fin: fin);

void main() {
  servirLeTexteDuCoran();

  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });

  Future<void> ouvrir(
    WidgetTester tester,
    Passage p, {
    required Size taille,
    bool marque = true,
    ThemeMode theme = ThemeMode.light,
    AppLocale langue = AppLocale.fr,
    double echelleTexte = 1,
  }) async {
    await tester.runAsync(() => LocaleSettings.setLocale(langue));
    fixerVueCapture(tester, taille, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      hoteCapture(
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: AppCard(
                  child: PassageCoran(
                    passage: p,
                    onPassage: marque ? (Passage _) {} : null,
                  ),
                ),
              ),
            ),
          ),
        ),
        themeMode: theme,
        echelleTexte: echelleTexte,
        surcharges: <Override>[
          serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
          policeMushafDisponibleProvider.overrideWith((Ref ref) async => true),
        ],
      ),
    );
    await stabiliser(tester);
  }

  final bool capture = dossierCapture != null;
  final Passage lecon = _p(_v(78, 6), _v(78, 16));

  testWidgets('le passage, au telephone', (WidgetTester tester) async {
    const Size telephone = Size(390, 930);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      final String l = langue.languageCode;
      await ouvrir(tester, lecon, taille: telephone, langue: langue);
      await capturer(tester, 'marque-$l');
      final Finder rond = find.byKey(SurfaceDuPassage.cleRond(Bout.fin));
      final List<Rect> la = bandesDesVersets(
        tester.element(find.byType(PageMadina15)),
        repere: tester.renderObject(find.byType(Scaffold)),
      )['78:20']!;
      final TestGesture doigt = await tester.startGesture(
        tester.getCenter(rond),
      );
      await tester.pump();
      await doigt.moveTo(Offset(la.last.center.dx, la.last.bottom + 18));
      await tester.pump();
      await capturer(tester, 'tire-$l');
      await doigt.up();
      await tester.pump();
      await ouvrir(
        tester,
        lecon,
        taille: telephone,
        langue: langue,
        marque: false,
      );
      await capturer(tester, 'lecture-$l');
    }
    await ouvrir(tester, lecon, taille: telephone, theme: ThemeMode.dark);
    await capturer(tester, 'marque-sombre');
    await ouvrir(
      tester,
      lecon,
      taille: telephone,
      theme: ThemeMode.dark,
      marque: false,
    );
    await capturer(tester, 'lecture-sombre');
    await ouvrir(tester, _p(_v(78, 17), null), taille: telephone);
    await capturer(tester, 'sans-fin');
    await ouvrir(tester, _p(_v(112, 1), _v(114, 6)), taille: telephone);
    await capturer(tester, 'trois-sourates');
  }, skip: !capture);

  testWidgets('le passage, sur un petit telephone', (
    WidgetTester tester,
  ) async {
    const Size petit = Size(320, 760);
    await ouvrir(tester, lecon, taille: petit);
    await capturer(tester, 'petit-lecon');
    await ouvrir(tester, _p(_v(94, 3), _v(96, 2)), taille: petit);
    await capturer(tester, 'petit-sourates');
    await ouvrir(tester, lecon, taille: petit, echelleTexte: 2);
    await capturer(tester, 'petit-double');
  }, skip: !capture);

  testWidgets('le passage, en grand', (WidgetTester tester) async {
    await ouvrir(tester, lecon, taille: const Size(768, 1024));
    await capturer(tester, 'marque-tablette');
    await ouvrir(tester, lecon, taille: const Size(1280, 800));
    await capturer(tester, 'marque-ordinateur');
  }, skip: !capture);
}
