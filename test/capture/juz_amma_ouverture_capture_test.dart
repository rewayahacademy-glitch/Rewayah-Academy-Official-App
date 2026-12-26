// « Juz 'Amma en grands mots » (24/12/2026) : la page qui ouvre le livre, et les
// deux pages d'une coupe, telles que l'application les montre : le vrai lecteur,
// les pages servies, les vraies polices.
//
// Captures seulement avec CAPTURE_DIR.

import 'dart:convert' show jsonDecode, utf8;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';

import '../support/captures_livres.dart';
import '../support/faux_ma_lecture.dart';
import '../support/livres_du_site.dart';
import 'outil_capture.dart';

const Map<String, Size> _largeurs = <String, Size>{
  '390': Size(390, 844),
  '768': Size(768, 1024),
  '1280': Size(1280, 800),
};

/// Le nom de l'image, l'age, et le verset ou la page commence ; `(0, 0)`, la page
/// qui ouvre le livre.
const List<(String, AgeLivre, (int, int))> _pagesACapturer =
    <(String, AgeLivre, (int, int))>[
      ('01-ouverture-enfants', AgeLivre.enfants, (0, 0)),
      ('02-ouverture-adolescents', AgeLivre.adolescents, (0, 0)),
      ('03-ouverture-adultes', AgeLivre.adultes, (0, 0)),
      ('04-ash-shams-premiere-page', AgeLivre.enfants, (91, 1)),
      ('05-ash-shams-seconde-page', AgeLivre.enfants, (91, 7)),
      ('06-at-takwir-seconde-page', AgeLivre.enfants, (81, 7)),
      ('07-at-takwir-adultes', AgeLivre.adultes, (81, 1)),
    ];

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    servirLesLivresParDefaut();
  });

  /// La place ou commence cette page : la meme que le lecteur garde quand on
  /// lit.
  PlaceLivre placeDe(AgeLivre age, (int, int) verset) {
    final VoletLivre volet = ReglageLivre(age: age)
        .plan(LivreClasse.coran)
        .volets
        .single;
    final LivreLu lu = LivreLu.depuisJson(
      jsonDecode(
        utf8.decode(
          fichiersDuSite[(volet.etat.ressource!.source as SourceWeb).chemin]!,
        ),
      ) as Map<String, Object?>,
    );
    final List<PageLue> pages = lu.pages('');
    final int page = pages.indexWhere(
      (PageLue p) => (p.lieu.chapitre, p.lieu.debut) == verset,
    );
    expect(page, isNonNegative, reason: '$verset ne commence aucune page');
    return PlaceLivre(
      partie: PartieLivre.coran,
      pages: PlaceLivre.pagesDe(LivreClasse.coran, volet),
      page: page + 1,
      lieu: pages[page].lieu,
    );
  }

  /// Le livre ouvert a cette page, par une personne qui enseigne.
  Future<void> ouvrirA(
    WidgetTester tester,
    AgeLivre age,
    (int, int) verset,
    Size taille,
    ThemeMode theme,
  ) async {
    final PlaceLivre place = placeDe(age, verset);
    final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
    await carnetSurAppareil(
      appareil,
      LectureDe(
        mode: ReglageLivre(age: age).garde,
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: LivreClasse.coran.ressourceId,
            le: DateTime.now(),
            endroit: place.garde,
          ),
        ]),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    fixerVueCapture(tester, taille, 1);
    await tester.pumpWidget(
      hoteCapture(
        LecteurLivrePage(livre: LivreClasse.coran, onRetour: () {}),
        surcharges: <Override>[
          feuilleEnseignantPermiseProvider.overrideWithValue(true),
          memoireLivresClasseProvider.overrideWithValue(
            MemoireLivresClasse(appareil, 'moi'),
          ),
          ...lecteurConnecte(appareil: appareil),
          accesLivreClasseProvider.overrideWith(
            (Ref _, LivreClasse livre) async => true,
          ),
        ],
        themeMode: theme,
      ),
    );
    await tester.pumpAndSettle();
    // Sur un ordinateur, deux pages a la fois : celle qu'on veut en est une.
    expect(<int>[
      for (final PageLivreClasse p in tester.widgetList<PageLivreClasse>(
        find.byType(PageLivreClasse).hitTestable(),
      ))
        p.numero,
    ], contains(place.page));
    expect(tester.takeException(), isNull);
  }

  group("« Juz 'Amma en grands mots »", skip: sautSansCapture, () {
    for (final MapEntry<String, Size> l in _largeurs.entries) {
      for (final (String nom, AgeLivre age, (int, int) verset)
          in _pagesACapturer) {
        testWidgets('$nom, ${l.key} de large', (WidgetTester tester) async {
          await ouvrirA(tester, age, verset, l.value, ThemeMode.light);
          await capturerLivre(tester, '$nom-${l.key}');
        });
      }
    }

    testWidgets('en sombre, sur un telephone', (WidgetTester tester) async {
      for (final (String nom, AgeLivre age, (int, int) verset)
          in _pagesACapturer.where(
            ((String, AgeLivre, (int, int)) x) =>
                x.$1.startsWith('01') || x.$1.startsWith('05'),
          )) {
        await ouvrirA(tester, age, verset, _largeurs['390']!, ThemeMode.dark);
        await capturerLivre(tester, '$nom-390-sombre');
      }
    });
  });
}
