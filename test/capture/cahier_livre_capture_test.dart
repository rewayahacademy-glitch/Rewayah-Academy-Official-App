// Captures du passage d'un eleve sur les pages de nos livres (cahier par eleve).
// Aucune sans `CAPTURE_DIR`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/features/passage/passage_livre.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';

import '../support/livres_du_site.dart';
import 'outil_capture.dart';

Passage _p(LivreClasse livre, (String, int) debut, (String, int)? fin) =>
    Passage(
      support: livre.ressourceId,
      edition: editionDuJour(livre),
      debut: Borne(debut.$2, ou: debut.$1),
      fin: fin == null ? null : Borne(fin.$2, ou: fin.$1),
    );

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    servirLesLivresParDefaut();
  });

  Future<void> ouvrir(
    WidgetTester tester,
    Passage p, {
    Size taille = const Size(390, 930),
    bool marque = true,
    AgeLivre age = AgeLivre.enfants,
    bool femme = false,
    ThemeMode theme = ThemeMode.light,
    AppLocale langue = AppLocale.fr,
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
                  child: PassageLivre(
                    passage: p,
                    reglage: ReglageLivre(age: age, femme: femme),
                    onPassage: marque ? (Passage _) {} : null,
                  ),
                ),
              ),
            ),
          ),
        ),
        themeMode: theme,
      ),
    );
    await stabiliser(tester);
  }

  final bool capture = dossierCapture != null;
  final Passage lecon = _p(LivreClasse.apprendre, ('L12', 3), ('L12', 6));

  testWidgets('une lecon, au telephone', (WidgetTester tester) async {
    await ouvrir(tester, lecon);
    await capturer(tester, 'lecon-marque-fr');
    final TestGesture doigt = await tester.startGesture(
      tester.getCenter(find.byKey(SurfaceDuPassage.cleRond(Bout.fin))),
    );
    await tester.pump();
    await doigt.moveBy(const Offset(120, 90));
    await tester.pump();
    await capturer(tester, 'lecon-tire-fr');
    await doigt.up();
    await tester.pump();
    await ouvrir(tester, lecon, marque: false);
    await capturer(tester, 'lecon-lecture-fr');
    await ouvrir(tester, lecon, theme: ThemeMode.dark);
    await capturer(tester, 'lecon-marque-sombre');
    await ouvrir(tester, lecon, theme: ThemeMode.dark, marque: false);
    await capturer(tester, 'lecon-lecture-sombre');
    await ouvrir(tester, lecon, langue: AppLocale.ar, age: AgeLivre.adultes);
    await capturer(tester, 'lecon-marque-ar');
  }, skip: !capture);

  testWidgets('une sourate, un petit texte, un livre dessine', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, _p(LivreClasse.apprendre, ('L61', 2), ('L61', 5)));
    await capturer(tester, 'sourate-marque');
    final Passage juz = _p(LivreClasse.coran, ('78', 6), ('78', 9));
    await ouvrir(tester, juz);
    await capturer(tester, 'juz-marque');
    await ouvrir(tester, juz, theme: ThemeMode.dark);
    await capturer(tester, 'juz-sombre');
    await ouvrir(tester, juz, marque: false);
    await capturer(tester, 'juz-lecture');
    await ouvrir(tester, _p(LivreClasse.apprendre, ('L61', 5), ('L61', 7)));
    await capturer(tester, 'sourate-marques');
    await ouvrir(tester, _p(LivreClasse.apprendre, ('T1', 1), ('T1', 1)));
    await capturer(tester, 'texte-marque');
    await ouvrir(tester, _p(LivreClasse.apprendre, ('L12', 3), null));
    await capturer(tester, 'sans-fin');
    final Passage gestes = _p(
      LivreClasse.ablutions,
      ('mains', 1),
      ('visage', 1),
    );
    await ouvrir(tester, gestes);
    await capturer(tester, 'gestes-marque');
    await ouvrir(tester, gestes, marque: false, femme: true);
    await capturer(tester, 'gestes-lecture');
    await ouvrir(tester, gestes, theme: ThemeMode.dark);
    await capturer(tester, 'gestes-sombre');
    await ouvrir(
      tester,
      _p(LivreClasse.priere, ('ouverture-1', 1), ('fatiha', 1)),
    );
    final TestGesture doigt = await tester.startGesture(
      tester.getCenter(find.byKey(SurfaceDuPassage.cleRond(Bout.fin))),
    );
    await tester.pump();
    await doigt.moveBy(const Offset(120, 60));
    await tester.pump();
    await capturer(tester, 'priere-tire');
    await doigt.up();
    await tester.pump();
  }, skip: !capture);

  testWidgets('en grand', (WidgetTester tester) async {
    await ouvrir(tester, lecon, taille: const Size(768, 1024));
    await capturer(tester, 'lecon-tablette');
    await ouvrir(tester, lecon, taille: const Size(1280, 800));
    await capturer(tester, 'lecon-ordinateur');
  }, skip: !capture);
}
