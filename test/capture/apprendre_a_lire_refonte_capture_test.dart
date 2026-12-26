// Les pages nouvelles d'« Apprendre a lire » (24/12/2026), telles que
// l'application les montre : le vrai lecteur, les pages servies, les vraies
// polices. Une image par sorte de page, a trois largeurs ; et la table du livre.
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
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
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

/// Le nom de l'image, la partie, et la ligne de la table ou la page commence :
/// le code d'une lecon, ou le titre d'une page qui n'est pas une lecon.
const List<(String, PartieLivre, String)> _pagesACapturer =
    <(String, PartieLivre, String)>[
      ('01-ouverture-du-livre', PartieLivre.lettres, 'Avant de commencer'),
      (
        '02-annonce-du-chapitre-2',
        PartieLivre.voyelles,
        'Chapitre 2 : Les allongements',
      ),
      ('03-lecon-les-lettres', PartieLivre.lettres, 'L1'),
      ('04-lecon-une-voyelle', PartieLivre.lettres, 'L2'),
      ('05-lecon-des-mots', PartieLivre.lettres, 'L5'),
      ('06-lecon-des-phrases', PartieLivre.lettres, 'L6'),
      ('07-lecon-ecriture-de-tous-les-jours', PartieLivre.voyelles, 'L14'),
      ('08-lecon-la-chadda', PartieLivre.voyelles, 'L32'),
      ('09-lecon-une-regle', PartieLivre.lecture, 'L39'),
      ('10-lecon-les-signes-d-arret', PartieLivre.lecture, 'L44'),
      ('11-revision', PartieLivre.lettres, 'R1'),
      ('12-petit-texte', PartieLivre.voyelles, 'Texte à lire : Notre maison'),
      ('13-fin-du-chapitre-1', PartieLivre.lettres, 'Fin du chapitre 1'),
      (
        '18-annonce-du-chapitre-8',
        PartieLivre.sourates,
        'Chapitre 8 : Les sourates courtes',
      ),
      ('21-lecon-48-la-suite', PartieLivre.sourates, 'L48'),
    ];

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    servirLesLivresParDefaut();
  });

  /// La place, dans le livre, ou commence cette ligne de la table : la meme que
  /// le lecteur garde quand on lit. [numero] : la page de la lecon qui porte
  /// cette ligne numerotee.
  PlaceLivre placeDe(PartieLivre partie, String ligne, {int? numero}) {
    final VoletLivre volet = const ReglageLivre()
        .plan(LivreClasse.apprendre)
        .volets
        .firstWhere((VoletLivre v) => v.partie == partie);
    final SourceWeb source = volet.etat.ressource!.source as SourceWeb;
    final LivreLu lu = LivreLu.depuisJson(
      jsonDecode(utf8.decode(fichiersDuSite[source.chemin]!))
          as Map<String, Object?>,
    );
    int page = lu
        .chapitres('')
        .firstWhere(
          (ChapitreLivre c) =>
              c.code == ligne || c.code == null && c.titre == ligne,
        )
        .page;
    while (numero != null && lu.page('', page).lieu.fin < numero) {
      page++;
    }
    return PlaceLivre(
      partie: partie,
      pages: PlaceLivre.pagesDe(LivreClasse.apprendre, volet),
      page: volet.etat.premier + page - 1,
      lieu: lu.page('', page).lieu,
    );
  }

  /// Le livre ouvert a [place] par une personne qui enseigne.
  Future<void> ouvrirA(
    WidgetTester tester,
    PlaceLivre place,
    Size taille,
    ThemeMode theme,
  ) async {
    final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
    await carnetSurAppareil(
      appareil,
      LectureDe(
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: LivreClasse.apprendre.ressourceId,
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
        LecteurLivrePage(livre: LivreClasse.apprendre, onRetour: () {}),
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

  group('« Apprendre a lire »', skip: sautSansCapture, () {
    for (final MapEntry<String, Size> l in _largeurs.entries) {
      for (final (String nom, PartieLivre partie, String ligne)
          in _pagesACapturer) {
        testWidgets('$nom, ${l.key} de large', (WidgetTester tester) async {
          await ouvrirA(
            tester,
            placeDe(partie, ligne),
            l.value,
            ThemeMode.light,
          );
          await capturerLivre(tester, '$nom-${l.key}');
        });
      }
    }

    testWidgets('en sombre, sur un telephone', (WidgetTester tester) async {
      for (final (String nom, PartieLivre partie, String ligne)
          in _pagesACapturer.where(
            ((String, PartieLivre, String) x) =>
                x.$1.startsWith('01') || x.$1.startsWith('12'),
          )) {
        await ouvrirA(
          tester,
          placeDe(partie, ligne),
          _largeurs['390']!,
          ThemeMode.dark,
        );
        await capturerLivre(tester, '$nom-390-sombre');
      }
    });

    // L'en-tete tient sur une ligne : au petit telephone, il en prenait sept.
    testWidgets('au petit telephone', (WidgetTester tester) async {
      for (final (String nom, PartieLivre partie, String ligne)
          in const <(String, PartieLivre, String)>[
            ('19-petit-telephone-lecon', PartieLivre.lecture, 'L39'),
            (
              '20-petit-telephone-annonce',
              PartieLivre.lecture,
              "Chapitre 7 : L'écriture du Mushaf et l'écriture de tous les "
                  'jours',
            ),
          ]) {
        await ouvrirA(
          tester,
          placeDe(partie, ligne),
          const Size(320, 568),
          ThemeMode.light,
        );
        await capturerLivre(tester, '$nom-320');
      }
    });

    // Les noms arabes des regles, a cote de leur titre francais ; et les memes
    // dans la feuille de l'enseignant.
    testWidgets('les noms arabes des regles', (WidgetTester tester) async {
      for (final (String nom, PartieLivre partie, String lecon, int ligne)
          in const <(String, PartieLivre, String, int)>[
            ('15-lecon-4-le-premier-nom', PartieLivre.lettres, 'L4', 8),
            ('16-lecon-43-deux-noms', PartieLivre.lecture, 'L43', 8),
            ('23-la-fin-du-verset', PartieLivre.sourates, 'N8', 9),
          ]) {
        await ouvrirA(
          tester,
          placeDe(partie, lecon, numero: ligne),
          _largeurs['390']!,
          ThemeMode.light,
        );
        await capturerLivre(tester, '$nom-390');
      }
      await ouvrirA(
        tester,
        placeDe(PartieLivre.lecture, 'L38'),
        _largeurs['390']!,
        ThemeMode.light,
      );
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(FeuilleAllerALivre.aDireKey));
      await tester.pumpAndSettle();
      await capturerLivre(tester, '17-a-dire-les-noms-de-la-lecon-38-390');
    });

    testWidgets('la table du livre', (WidgetTester tester) async {
      await ouvrirA(
        tester,
        placeDe(PartieLivre.lettres, 'L5'),
        _largeurs['390']!,
        ThemeMode.light,
      );
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await tester.pumpAndSettle();
      await capturerLivre(tester, '14-la-table-du-livre-390');
    });
  });
}
