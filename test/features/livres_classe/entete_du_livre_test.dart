// L'en-tete d'un livre (pilote, 25/12/2026 : « « Les lettres · Lecon 1, lignes 1
// a 8 » passe sur deux lignes ; la page du livre descend d'un rien quand on la
// tourne »). Au petit telephone, il prenait jusqu'a sept lignes, et la page
// retrecissait d'autant.
//
// Toutes les pages de tous les livres, telles qu'elles se tournent : l'endroit
// tient sur une ligne, entier, et la page ne bouge pas. Telephone couche, aucune
// rangee ne dit la page : son numero se lit la.
//
// Captures seulement avec CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/libelles_livre_classe.dart'
    show titreLivreClasse;
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';

import '../../capture/outil_capture.dart';
import '../../support/captures_livres.dart';
import '../../support/livres_du_site.dart';

/// L'endroit, dans l'en-tete : ce qui suit le titre.
RenderParagraph _endroit(WidgetTester tester, LivreClasse livre) => tester
    .renderObjectList<RenderParagraph>(
      find.descendant(
        of: find.byKey(LecteurLivrePage.enteteKey),
        matching: find.byType(RichText),
      ),
    )
    .skipWhile(
      (RenderParagraph p) => p.text.toPlainText() != titreLivreClasse(livre),
    )
    .elementAt(1);

int _lignes(RenderParagraph p) {
  final TextPainter seul = TextPainter(
    text: TextSpan(text: 'A', style: p.text.style),
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
  )..layout();
  final int lignes = (p.size.height / seul.height).round();
  seul.dispose();
  return lignes;
}

/// L'endroit de la page ouverte : une ligne, sans « … ».
void _tientSurUneLigne(WidgetTester tester, LivreClasse livre, int page) {
  final RenderParagraph endroit = _endroit(tester, livre);
  final String dit = endroit.text.toPlainText();
  final String raison = '${livre.name}, page $page : $dit';
  expect(_lignes(endroit), 1, reason: raison);
  expect(dit, isNot(contains('\u2026')), reason: raison);
  expect(dit.trim(), isNotEmpty, reason: raison);
}

void main() {
  setUpAll(() async {
    servirLeTexteDuCoran();
    await chargerPolicesDuDepot();
  });

  Future<void> ouvrir(
    WidgetTester tester,
    LivreClasse livre,
    Size taille, {
    double echelle = 1,
  }) async {
    fixerVueCapture(tester, taille, 1);
    await tester.pumpWidget(
      hoteCapture(
        LecteurLivrePage(livre: livre, onRetour: () {}),
        echelleTexte: echelle,
        surcharges: <Override>[
          feuilleEnseignantPermiseProvider.overrideWithValue(false),
          memoireLivresClasseProvider.overrideWithValue(
            MemoireLivresClasse(StockagePreferencesMemoire(), 'moi'),
          ),
          accesLivreClasseProvider.overrideWith(
            (Ref _, LivreClasse _) async => true,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (AppLocale langue, Size ecran) in const <(AppLocale, Size)>[
    (AppLocale.fr, Size(320, 844)),
    (AppLocale.fr, Size(390, 844)),
    (AppLocale.en, Size(360, 844)),
    (AppLocale.ar, Size(320, 844)),
    (AppLocale.ar, Size(390, 844)),
    (AppLocale.fr, Size(568, 320)),
    (AppLocale.en, Size(568, 320)),
    (AppLocale.ar, Size(568, 320)),
  ]) {
    final bool couche = ecran.width > ecran.height;
    testWidgets('${langue.languageCode}, telephone '
        '${couche ? 'couche ' : ''}de ${ecran.width.round()} : l endroit tient '
        'sur une ligne, et la page ne bouge pas quand on la tourne', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      for (final LivreClasse livre in LivreClasse.values) {
        await ouvrir(tester, livre, ecran);
        final Finder pages = find.byType(PageView);
        final double haut = tester.getRect(pages).top;
        final PageView vue = tester.widget<PageView>(pages);
        final int combien = vue.childrenDelegate.estimatedChildCount!;
        for (int page = 1; page < combien; page++) {
          vue.controller!.jumpToPage(page);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 20));
          _tientSurUneLigne(tester, livre, page + 1);
          if (couche) {
            expect(
              _endroit(tester, livre).text.toPlainText(),
              startsWith(
                t.commun.formats.pageSur(page: page + 1, total: combien),
              ),
            );
          }
          expect(tester.getRect(pages).top, haut, reason: 'page ${page + 1}');
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }

  for (final Size ecran in const <Size>[Size(768, 1024), Size(1280, 800)]) {
    testWidgets(
      '${ecran.width.round()} de large : « Apprendre a lire » ne bouge '
      'pas non plus',
      (WidgetTester tester) async {
        await ouvrir(tester, LivreClasse.apprendre, ecran);
        final Finder page = find.byType(PageLivreClasse).hitTestable();
        final double haut = tester.getRect(page.first).top;
        final int fin = const ReglageLivre()
            .plan(LivreClasse.apprendre)
            .dernier;
        int numero() => tester
            .widgetList<PageLivreClasse>(page)
            .map((p) => p.numero)
            .reduce((int a, int b) => a > b ? a : b);
        while (numero() < fin) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          await tester.pumpAndSettle();
          _tientSurUneLigne(tester, LivreClasse.apprendre, numero());
          expect(tester.getRect(page.first).top, haut, reason: '${numero()}');
        }
      },
    );
  }

  // Pilote, 25/12/2026 : « A 320 en francais, le titre de l'en-tete prend encore
  // deux lignes. »
  testWidgets('au plus petit telephone, « Apprendre a lire » tient sur une '
      'ligne, dans chaque langue', (WidgetTester tester) async {
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.en,
      AppLocale.ar,
    ]) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      await ouvrir(tester, LivreClasse.apprendre, const Size(320, 844));
      final RenderParagraph titre = tester
          .renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byKey(LecteurLivrePage.enteteKey),
              matching: find.byType(RichText),
            ),
          )
          .firstWhere(
            (RenderParagraph p) =>
                p.text.toPlainText() == titreLivreClasse(LivreClasse.apprendre),
          );
      expect(_lignes(titre), 1, reason: langue.languageCode);
      if (langue == AppLocale.fr) {
        await capturerLivre(tester, 'entete-320');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('en texte deux fois plus grand, la page ne bouge pas non plus', (
    WidgetTester tester,
  ) async {
    await ouvrir(
      tester,
      LivreClasse.apprendre,
      const Size(390, 844),
      echelle: 2,
    );
    final Finder pages = find.byType(PageView);
    final double haut = tester.getRect(pages).top;
    final PageView vue = tester.widget<PageView>(pages);
    for (final int page in <int>[1, 2, 40, 90, 134, 153, 160]) {
      vue.controller!.jumpToPage(page);
      await tester.pumpAndSettle();
      _tientSurUneLigne(tester, LivreClasse.apprendre, page + 1);
      expect(tester.getRect(pages).top, haut, reason: 'page ${page + 1}');
    }
    await capturerLivre(tester, 'entete-texte-agrandi-390');
    expect(tester.takeException(), isNull);
  });
}
