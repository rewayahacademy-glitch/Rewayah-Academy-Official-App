// Une ligne a la fois, et « Reciter » (idees A et B, accord du pilote du
// 24/12/2026) : la ligne touchee reste claire ; les mots se cachent, et chaque
// appui montre un verset, ou une parole.
//
// Le vrai lecteur, les vraies pages, les vraies polices. Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/regard_page_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/lignes_page.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/page_peinte.dart';

import '../support/captures_livres.dart';
import '../support/faux_ma_lecture.dart';
import '../support/livres_du_site.dart';
import 'outil_capture.dart';

const Map<String, Size> _ecrans = <String, Size>{
  '320': Size(320, 568),
  '390': Size(390, 844),
  'couche': Size(844, 390),
  '768': Size(768, 1024),
  '1024': Size(1024, 768),
  '1280': Size(1280, 800),
};

Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre,
  Size ecran, {
  ReglageLivre reglage = const ReglageLivre(lecture: true),
  int page = 1,
  ThemeMode theme = ThemeMode.light,
  double texte = 1,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
  final VoletLivre volet = reglage.plan(livre).voletDe(page);
  await carnetSurAppareil(
    appareil,
    LectureDe(
      mode: reglage.garde,
      places: placesDe(<PlaceLecture>[
        PlaceLecture(
          ressource: livre.ressourceId,
          le: DateTime.now().toUtc(),
          endroit: PlaceLivre(
            partie: volet.partie,
            pages: PlaceLivre.pagesDe(livre, volet),
            page: page,
            lieu: const LieuLivre(1),
          ).garde,
        ),
      ]),
    ),
  );
  fixerVueCapture(tester, ecran, 1);
  await tester.pumpWidget(
    hoteCapture(
      LecteurLivrePage(livre: livre, onRetour: () {}),
      surcharges: <Override>[
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        ...lecteurConnecte(appareil: appareil),
      ],
      themeMode: theme,
      echelleTexte: texte,
    ),
  );
  await tester.pumpAndSettle();
}

/// Touche la page [numero] au milieu de [ou], dans les unites de la page.
Future<void> _toucher(
  WidgetTester tester,
  int numero,
  Offset Function(PageALire page) ou,
) async {
  final Finder page = find.byWidgetPredicate(
    (Widget w) =>
        w is PagePeinte && w.vue?.numero == numero && w.vue?.changer != null,
  );
  final PagePeinte peinte = tester.widget<PagePeinte>(page);
  final Rect r = tester.getRect(
    find.descendant(of: page, matching: find.byType(AspectRatio)),
  );
  await tester.tapAt(
    r.topLeft + ou(peinte.vue!.aLire) * (r.width / peinte.livre.largeur),
  );
  await tester.pumpAndSettle();
}

Future<void> _reciter(WidgetTester tester) async {
  await tester.tap(find.byKey(LecteurLivrePage.reciterKey));
  await tester.pumpAndSettle();
}

void main() {
  servirLeTexteDuCoran();

  group('Capture du regard sur une page', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    _ecrans.forEach((String nom, Size ecran) {
      // Telephone couche : la premiere ligne seule est sous les yeux.
      final int ligne = nom == 'couche' ? 0 : 2,
          verset = nom == 'couche' ? 0 : 1;
      testWidgets('le Coran en grands mots $nom', (WidgetTester tester) async {
        await _ouvrir(tester, LivreClasse.coran, ecran, page: 5);
        await capturerLivre(tester, 'coran-$nom-1');
        await _toucher(tester, 5, (PageALire a) => a.lignes[ligne].center);
        await capturerLivre(tester, 'coran-$nom-2-ligne');
        await _reciter(tester);
        await capturerLivre(tester, 'coran-$nom-3-cache');
        await _toucher(
          tester,
          5,
          (PageALire a) => a.passages[verset].zones.first.center,
        );
        await capturerLivre(tester, 'coran-$nom-4-montre');
      });

      testWidgets('un livre dessine $nom', (WidgetTester tester) async {
        await _ouvrir(tester, LivreClasse.priere, ecran, page: 9);
        await _reciter(tester);
        await capturerLivre(tester, 'priere-$nom-3-cache');
        await _toucher(
          tester,
          9,
          (PageALire a) => a.passages[1].zones.first.center,
        );
        await capturerLivre(tester, 'priere-$nom-4-montre');
      });
    });

    testWidgets('apprendre a lire', (WidgetTester tester) async {
      await _ouvrir(tester, LivreClasse.apprendre, _ecrans['390']!, page: 3);
      await _toucher(tester, 3, (PageALire a) => a.lignes[3].center);
      await capturerLivre(tester, 'apprendre-390-2-ligne');
    });

    testWidgets('sombre', (WidgetTester tester) async {
      await _ouvrir(
        tester,
        LivreClasse.coran,
        _ecrans['390']!,
        page: 5,
        theme: ThemeMode.dark,
      );
      await _toucher(tester, 5, (PageALire a) => a.lignes[2].center);
      await capturerLivre(tester, 'sombre-390-2-ligne');
      await _reciter(tester);
      await _toucher(
        tester,
        5,
        (PageALire a) => a.passages[1].zones.first.center,
      );
      await capturerLivre(tester, 'sombre-390-4-montre');
    });

    testWidgets('en arabe', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
      await _ouvrir(tester, LivreClasse.coran, _ecrans['390']!, page: 5);
      await capturerLivre(tester, 'arabe-390-1');
      await _reciter(tester);
      await capturerLivre(tester, 'arabe-390-3-cache');
      await _ouvrir(tester, LivreClasse.priere, _ecrans['1280']!, page: 9);
      await _reciter(tester);
      await capturerLivre(tester, 'arabe-1280-3-cache');
    });

    for (final double texte in <double>[1.3, 2]) {
      testWidgets('texte agrandi $texte', (WidgetTester tester) async {
        for (final String nom in <String>['320', '390', '768', '1280']) {
          await _ouvrir(
            tester,
            LivreClasse.coran,
            _ecrans[nom]!,
            page: 105,
            texte: texte,
          );
          await capturerLivre(tester, 'texte${texte.toInt()}-$nom-1');
          await _reciter(tester);
          await capturerLivre(tester, 'texte${texte.toInt()}-$nom-3-cache');
        }
      });
    }
  });
}
