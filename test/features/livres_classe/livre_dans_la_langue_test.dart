// Les supports suivent la langue de l'application (directeur, 01/01/2027 :
// « actuellement tout est en français, et rien ne suit la langue de l'app »).
//
// Le vrai lecteur, les pages servies : un livre ouvert en francais, puis
// l'application passee en anglais et en arabe. La page garde son numero et
// change de langue. Images seulement avec CAPTURE_DIR.

import 'dart:convert' show jsonDecode, utf8;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/livres_classe_providers.dart'
    show ressourceDuLivre;
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/theme/app_typography.dart'
    show AppFontFamily;
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/libelles_livre_classe.dart'
    show proposeLectureEtSens;
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';

import '../../capture/outil_capture.dart';
import '../../support/captures_livres.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';

const Map<String, Size> _ecrans = <String, Size>{
  '390': Size(390, 844),
  '820': Size(820, 1180),
  '1280': Size(1280, 800),
};

/// Un livre, son reglage, et la page ou on l'ouvre.
const List<(LivreClasse, ReglageLivre, int)> _pages =
    <(LivreClasse, ReglageLivre, int)>[
      (LivreClasse.ablutions, ReglageLivre(), 4),
      (
        LivreClasse.priere,
        ReglageLivre(age: AgeLivre.adultes, lecture: true),
        5,
      ),
      (LivreClasse.apprendre, ReglageLivre(), 3),
      (LivreClasse.coran, ReglageLivre(), 0),
    ];

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    servirLeTexteDuCoran();
  });

  Future<void> ouvrir(
    WidgetTester tester,
    LivreClasse livre,
    ReglageLivre r,
    Size taille,
  ) async {
    final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
    await carnetSurAppareil(appareil, LectureDe(mode: r.garde));
    fixerVueCapture(tester, taille, 1);
    await tester.pumpWidget(
      hoteCapture(
        LecteurLivrePage(livre: livre, onRetour: () {}),
        surcharges: <Override>[
          memoireLivresClasseProvider.overrideWithValue(
            MemoireLivresClasse(appareil, 'moi'),
          ),
          ...lecteurConnecte(appareil: appareil),
          feuilleEnseignantPermiseProvider.overrideWithValue(true),
          accesLivreClasseProvider.overrideWith(
            (Ref _, LivreClasse _) async => true,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  PagePeinte peinte(WidgetTester tester) =>
      tester.widget<PagePeinte>(find.byType(PagePeinte).hitTestable().first);

  /// Le fichier de cette langue, tel que le site le sert.
  LivreLu servi(LivreClasse livre, ReglageLivre r, int page, AppLocale l) =>
      LivreLu.depuisJson(
        jsonDecode(
          utf8.decode(
            fichiersDuSite[(ressourceDuLivre(
                      r.plan(livre).voletDe(page + 1).fichier,
                      l.languageCode,
                    ).source
                    as SourceWeb)
                .chemin]!,
          ),
        ) as Map<String, Object?>,
      );

  List<String> titres(LivreClasse livre, LivreLu lu, ReglageLivre r) =>
      <String>[
        for (final ChapitreLivre c in lu.chapitres(r.version(livre))) c.titre,
      ];

  Future<void> passerEn(WidgetTester tester, AppLocale langue) async {
    await tester.runAsync(() async {
      await LocaleSettings.setLocale(langue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pumpAndSettle();
  }

  for (final (LivreClasse livre, ReglageLivre r, int page) in _pages) {
    testWidgets('${livre.name} : la page ouverte change de langue avec '
        'l application, et garde son numero', (WidgetTester tester) async {
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      for (final MapEntry<String, Size> e in _ecrans.entries) {
        await passerEn(tester, AppLocale.fr);
        await ouvrir(tester, livre, r, e.value);
        tester
            .widget<PageView>(find.byType(PageView))
            .controller!
            .jumpToPage(page ~/ (e.value.width > e.value.height ? 2 : 1));
        await tester.pumpAndSettle();
        final int numero = tester
            .widget<PageLivreClasse>(
              find.byType(PageLivreClasse).hitTestable().first,
            )
            .numero;
        for (final AppLocale langue in AppLocale.values) {
          await passerEn(tester, langue);
          expect(
            titres(livre, peinte(tester).livre, r),
            titres(livre, servi(livre, r, page, langue), r),
          );
          expect(
            tester
                .widget<PageLivreClasse>(
                  find.byType(PageLivreClasse).hitTestable().first,
                )
                .numero,
            numero,
          );
          expect(tester.takeException(), isNull);
          if (langue != AppLocale.fr) {
            await capturerLivre(
              tester,
              '${livre.name}-${langue.languageCode}-${e.key}',
            );
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }

  testWidgets('« Lecture et sens » ne se propose pas en arabe, et s enleve '
      'quand il est mis', (WidgetTester tester) async {
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final AppLocale langue in AppLocale.values) {
      LocaleSettings.setLocaleSync(langue);
      expect(
        proposeLectureEtSens(const ReglageLivre()),
        langue != AppLocale.ar,
      );
      expect(proposeLectureEtSens(const ReglageLivre(lecture: true)), isTrue);
    }
  });

  for (final AppLocale langue in <AppLocale>[AppLocale.en, AppLocale.ar]) {
    testWidgets('« A dire » en ${langue.languageCode}', (
      WidgetTester tester,
    ) async {
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      await passerEn(tester, langue);
      fixerVueCapture(tester, _ecrans['390']!, 1);
      await tester.pumpWidget(
        hoteCapture(
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: FeuilleADire(
                livre: LivreClasse.apprendre,
                reglage: ReglageLivre(),
                numero: 4,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(FeuilleADire.toutKey));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // La police du Mushaf ne prend que ce qui vient du livre : jamais une
      // phrase, dont elle casserait les virgules.
      for (final RichText r in tester.widgetList<RichText>(
        find.descendant(
          of: find.byType(FeuilleADire),
          matching: find.byType(RichText),
        ),
      )) {
        r.text.visitChildren((InlineSpan s) {
          final String texte = s is TextSpan ? s.text ?? '' : '';
          expect(texte, isNot(contains(RegExp('[\u2068\u2069]'))));
          if (s.style?.fontFamily == AppFontFamily.arabeMushaf) {
            expect(texte, isNot(contains(RegExp('[،.:؛]'))));
          }
          return true;
        });
      }
      await capturerLivre(tester, 'a-dire-${langue.languageCode}-390');
    });
  }
}
