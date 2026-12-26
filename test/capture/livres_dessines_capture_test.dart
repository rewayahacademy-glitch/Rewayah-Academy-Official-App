// Les livres dessines qui ont recu leur structure (24/12/2026) : la page qui
// ouvre le livre, l'annonce d'une partie, deux revisions, la pratique complete et
// la table, telles que l'application les montre : le vrai lecteur, les pages
// servies, les vraies polices.
//
// Captures seulement avec CAPTURE_DIR ; un dossier par livre.

import 'dart:convert' show jsonDecode, utf8;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart'
    show pagesDAvant;
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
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

const ReglageLivre _garcon = ReglageLivre();
const ReglageLivre _fille = ReglageLivre(femme: true);
const ReglageLivre _adolescente = ReglageLivre(
  age: AgeLivre.adolescents,
  femme: true,
);

/// Un adulte lit la parole en lettres latines, et son sens, sous l'arabe.
const ReglageLivre _homme = ReglageLivre(age: AgeLivre.adultes, lecture: true);
const ReglageLivre _femme = ReglageLivre(
  age: AgeLivre.adultes,
  femme: true,
  lecture: true,
);

/// Le nom de l'image, a qui est le livre, et le debut du titre de la page. La
/// partie annoncee et les deux revisions, celle des dessins puis celle des
/// paroles, dependent du livre.
List<(String, ReglageLivre, String)> _pagesACapturer(LivreClasse livre) {
  final (int partie, int dessins, int paroles) = switch (livre) {
    LivreClasse.priere => (2, 2, 1),
    LivreClasse.invocations => (3, 3, 2),
    _ => (2, 2, 3),
  };
  return <(String, ReglageLivre, String)>[
    ('01-ouverture-enfants', _garcon, 'Avant de commencer'),
    ('02-annonce-partie-$partie-adolescents', _adolescente, 'Partie $partie'),
    ('03-revision-$dessins-enfants', _garcon, 'Révision $dessins'),
    ('04-revision-$paroles-adultes', _homme, 'Révision $paroles'),
    ('05-pratique-enfants', _fille, 'La pratique complète'),
    ('06-ouverture-adultes', _femme, 'Avant de commencer'),
  ];
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    servirLesLivresParDefaut();
  });

  /// La place de la page qui porte ce titre : la meme que le lecteur garde quand
  /// on lit.
  PlaceLivre placeDe(LivreClasse livre, ReglageLivre r, String titre) {
    final VoletLivre volet = r.plan(livre).volets.single;
    final LivreLu lu = LivreLu.depuisJson(
      jsonDecode(
        utf8.decode(
          fichiersDuSite[(volet.etat.ressource!.source as SourceWeb).chemin]!,
        ),
      ) as Map<String, Object?>,
    );
    final int page = lu
        .chapitres(r.version(livre))
        .firstWhere((ChapitreLivre c) => c.titre.startsWith(titre))
        .page;
    return PlaceLivre(
      partie: volet.partie,
      pages: PlaceLivre.pagesDe(livre, volet),
      page: page,
      lieu: lu.pages(r.version(livre))[page - 1].lieu,
    );
  }

  /// Le livre ouvert a cette page.
  Future<void> ouvrirA(
    WidgetTester tester,
    LivreClasse livre,
    ReglageLivre r,
    String titre,
    Size taille,
    ThemeMode theme,
  ) async {
    final PlaceLivre place = placeDe(livre, r, titre);
    final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
    await carnetSurAppareil(
      appareil,
      LectureDe(
        mode: r.garde,
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: livre.ressourceId,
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
        LecteurLivrePage(livre: livre, onRetour: () {}),
        surcharges: <Override>[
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

  for (final PartieLivre partie in pagesDAvant.keys) {
    final LivreClasse livre = LivreClasse.values.byName(partie.name);
    group(livre.name, skip: sautSansCapture, () {
      for (final MapEntry<String, Size> l in _largeurs.entries) {
        for (final (String nom, ReglageLivre r, String titre)
            in _pagesACapturer(livre)) {
          testWidgets('$nom, ${l.key} de large', (WidgetTester tester) async {
            await ouvrirA(tester, livre, r, titre, l.value, ThemeMode.light);
            await capturerLivre(tester, '${livre.name}/$nom-${l.key}');
          });
        }
      }

      testWidgets('en sombre, sur un telephone', (WidgetTester tester) async {
        for (final (String nom, ReglageLivre r, String titre)
            in _pagesACapturer(livre)) {
          final Size taille = _largeurs['390']!;
          await ouvrirA(tester, livre, r, titre, taille, ThemeMode.dark);
          await capturerLivre(tester, '${livre.name}/$nom-390-sombre');
        }
      });

      testWidgets('la table du livre', (WidgetTester tester) async {
        final (_, ReglageLivre r, String titre) = _pagesACapturer(livre)[1];
        final Size taille = _largeurs['390']!;
        await ouvrirA(tester, livre, r, titre, taille, ThemeMode.light);
        await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
        await tester.pumpAndSettle();
        await capturerLivre(tester, '${livre.name}/07-la-table-390');
      });
    });
  }
}
