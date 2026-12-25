// Ce qu'une page donne a lire, lu dans son dessin : toutes les pages des livres
// en service, dans toutes les tailles. Une edition nouvelle repasse ici.

import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/lignes_page.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';

import '../../support/livres_du_site.dart';

typedef _Page = ({
  String ou,
  LivreClasse livre,
  LivreLu lu,
  String version,
  PageLue page,
  PageALire aLire,
  PartieLivre partie,
});

final Map<String, LivreLu> _lus = <String, LivreLu>{};

LivreLu _lu(VoletLivre volet) => _lus[volet.fichier] ??= LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      fichiersDuSite[(volet.etat.ressource!.source as SourceWeb).chemin]!,
    ),
  ) as Map<String, Object?>,
);

/// Toutes les pages de [livre], dans tous ses reglages.
Iterable<_Page> _pages(LivreClasse livre) sync* {
  for (final AgeLivre age in AgeLivre.values) {
    for (final bool femme in <bool>[false, if (livre.dessine) true]) {
      for (final bool lecture in <bool>[false, if (livre.dessine) true]) {
        final ReglageLivre reglage = ReglageLivre(
          age: age,
          femme: femme,
          lecture: lecture,
        );
        final String version = reglage.version(livre);
        for (final VoletLivre volet in reglage.plan(livre).ouverts) {
          final LivreLu lu = _lu(volet);
          for (int n = 1; n <= volet.etat.pages; n++) {
            final PageLue page = lu.page(version, n);
            yield (
              ou: '${volet.fichier} $version page $n',
              livre: livre,
              lu: lu,
              version: version,
              page: page,
              aLire: PageALire.de(livre, lu, version, page),
              partie: volet.partie,
            );
          }
        }
      }
    }
  }
}

/// Ce que dit la page, tout entiere ou les mots caches.
String _dit(_Page p, {bool cache = false}) =>
    p.lu.texteDe(p.page, sans: cache ? p.aLire.recites : const <OrdreDessin>{});

void main() {
  const List<LivreClasse> lectures = <LivreClasse>[
    LivreClasse.coran,
    LivreClasse.apprendre,
  ];
  final List<LivreClasse> dessines = LivreClasse.values
      .where((LivreClasse l) => l.dessine)
      .toList();

  test('les lignes se suivent sans se toucher, d un bord a l autre', () {
    for (final LivreClasse livre in lectures) {
      int avec = 0;
      for (final _Page p in _pages(livre)) {
        final List<RRect> lignes = p.aLire.lignes;
        if (lignes.isNotEmpty) avec++;
        double bas = 0;
        for (final RRect l in lignes) {
          expect(l.top, greaterThanOrEqualTo(bas - 1), reason: p.ou);
          expect(l.width, greaterThan(p.lu.largeur * 0.8), reason: p.ou);
          // Une ligne du livre s'ecrit parfois sur trois rangs.
          expect(
            l.height,
            inInclusiveRange(40, p.lu.hauteur / 2),
            reason: p.ou,
          );
          expect(l.bottom, lessThan(p.lu.hauteur), reason: p.ou);
          bas = l.bottom;
        }
        // Une ou deux lignes : on ne s'y perd pas, rien ne se suit.
        expect(lignes.length, isNot(anyOf(1, 2)), reason: p.ou);
      }
      expect(avec, greaterThan(50), reason: livre.name);
    }
  });

  test('« Lire dans le Coran » : autant de lignes que la page en numerote', () {
    int vues = 0;
    for (final _Page p in _pages(LivreClasse.apprendre)) {
      if (p.partie != PartieLivre.lecture) continue;
      final int lignes = p.page.lieu.fin - p.page.lieu.debut + 1;
      if (p.aLire.lignes.isEmpty) {
        // Une page de phrases, sans ligne a suivre, ou trop courte.
        continue;
      }
      vues++;
      expect(p.aLire.lignes, hasLength(lignes), reason: p.ou);
    }
    expect(vues, greaterThan(20));
  });

  test('le Coran se recite verset par verset, aucun ne manque', () {
    int versets = 0;
    for (final LivreClasse livre in lectures) {
      for (final _Page p in _pages(livre)) {
        final int? premier = p.lu.coran
            ? 1
            : p.lu
                  .chapitres(p.version)[p.page.lieu.chapitre - 1]
                  .versets
                  ?.premier;
        if (premier == null) {
          expect(p.aLire.passages, isEmpty, reason: p.ou);
          continue;
        }
        final LieuLivre lieu = p.page.lieu;
        expect(p.aLire.passages.map((PassageLu v) => v.verset), <int>[
          for (int n = lieu.debut; n <= lieu.fin; n++) n + premier - 1,
        ], reason: p.ou);
        versets += p.aLire.passages.length;
      }
    }
    expect(versets, greaterThan(1500));
  });

  test('un verset se touche sur chacune de ses lignes, et la seulement', () {
    for (final LivreClasse livre in lectures) {
      for (final _Page p in _pages(livre)) {
        final List<(int, Rect)> zones = <(int, Rect)>[
          for (final PassageLu v in p.aLire.passages)
            for (final Rect z in v.zones) (v.verset!, z),
        ];
        for (final PassageLu v in p.aLire.passages) {
          expect(v.zones, isNotEmpty, reason: p.ou);
          expect(v.mots, isNotEmpty, reason: p.ou);
          for (final OrdreTexte mot in v.mots) {
            expect(
              zones
                  .where(((int, Rect) z) => z.$2.contains(mot.ancre))
                  .map(((int, Rect) z) => z.$1),
              <int>[v.verset!],
              reason: '${p.ou}, ${mot.texte}',
            );
          }
        }
      }
    }
  });

  test('ce qui se recite se cache en entier ; la basmala reste', () {
    final RegExp basmala = RegExp('بِسۡمِ');
    int ouvertures = 0;
    for (final _Page p in _pages(LivreClasse.coran)) {
      final String reste = _dit(p, cache: true);
      for (final PassageLu v in p.aLire.passages) {
        expect(v.mots.every(p.aLire.recites.contains), isTrue, reason: p.ou);
        if (v.mots.length > 2) {
          expect(reste.contains(v.texte), isFalse, reason: p.ou);
        }
      }
      // Al-Fatiha compte la sienne : c'est son premier verset.
      if (p.page.lieu.debut == 1 &&
          p.page.lieu.chapitre != 1 &&
          basmala.hasMatch(_dit(p))) {
        ouvertures++;
        expect(basmala.hasMatch(reste), isTrue, reason: p.ou);
      }
    }
    expect(ouvertures, greaterThan(100));
  });

  test('une parole est la meme avec ou sans sa lecture, qui s efface avec', () {
    for (final LivreClasse livre in dessines) {
      final Map<String, List<List<String>>> sans =
          <String, List<List<String>>>{};
      int paroles = 0, lues = 0;
      for (final _Page p in _pages(livre)) {
        expect(p.aLire.lignes, isEmpty, reason: p.ou);
        final bool lecture = p.version.endsWith('-lecture');
        final String cle = p.ou.replaceFirst('-lecture', '');
        final List<List<String>> ici = <List<String>>[
          for (final PassageLu v in p.aLire.passages)
            <String>[for (final OrdreTexte m in v.mots) m.texte],
        ];
        paroles += ici.length;
        for (final PassageLu v in p.aLire.passages) {
          expect(v.mots, isNotEmpty, reason: p.ou);
          expect(v.verset, isNull);
        }
        // Rien de la lecture en lettres latines ne reste ecrit.
        final List<OrdreTexte> latines = <OrdreTexte>[
          for (final OrdreTexte o in p.page.ordres.whereType<OrdreTexte>())
            if (p.lu.couleurs[p.lu.styles[o.style].couleur] case final Color c
                when c.b > 0.8 && c.g < 0.4)
              o,
        ];
        expect(
          <OrdreTexte>{
            for (final PassageLu v in p.aLire.passages) ...v.lecture,
          },
          latines.toSet(),
          reason: p.ou,
        );
        if (lecture) {
          lues += latines.length;
          expect(ici, sans[cle], reason: p.ou);
        } else {
          expect(latines, isEmpty, reason: p.ou);
          sans[cle] = ici;
        }
      }
      expect(paroles, greaterThan(40), reason: livre.name);
      expect(lues, greaterThan(20), reason: livre.name);
    }
  });
}
