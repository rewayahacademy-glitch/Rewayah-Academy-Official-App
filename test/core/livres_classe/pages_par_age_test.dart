// Un livre dessine change a chaque page d'un age a l'autre, des la premiere
// (directeur, 24/12/2026 : « quand tu cliques entre les différents types
// d'affichage, rien ne change sur l'écran ») : les plus petits lisent les plus
// grands mots. Et aucun mot ne change : tous les ages disent la meme chose.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/signes_age.g.dart';

LivreLu _lire(String nom) => LivreLu.depuisJson(
  jsonDecode(
    File(
      'web/${(fichiersLivresClasse[nom]!.ressource!.source as SourceWeb).chemin}',
    ).readAsStringSync(),
  ) as Map<String, Object?>,
);

/// Tous les textes d'une page, ceux de ses dessins compris, avec leur taille a
/// l'ecran et leur police.
Iterable<({String texte, double taille, bool arabe, double y})> _textes(
  LivreLu lu,
  List<OrdreDessin> suite,
) sync* {
  for (final OrdreDessin o in suite) {
    if (o is OrdreTexte) {
      final StyleTexteLivre s = lu.styles[o.style];
      yield (
        texte: o.texte,
        taille: s.taille,
        arabe: const <String>{
          'UthmanicHafs',
          'Taha',
        }.contains(lu.polices[s.police]),
        y: o.ancre.dy,
      );
    }
  }
}

double _plusGrand(Iterable<double> tailles) =>
    tailles.fold<double>(0, math.max);

/// Les mots d'une page, sans leur ordre : une phrase coupee ailleurs garde les
/// memes.
List<String> _mots(LivreLu lu, PageLue page) => <String>[
  for (final OrdreDessin o in page.ordres)
    if (o is OrdreTexte) ...o.texte.split(RegExp(r'[\s\u00A0]+')),
]..sort();

void main() {
  for (final LivreClasse livre in LivreClasse.values) {
    if (!livre.dessine) continue;
    for (final bool femme in <bool>[false, true]) {
      test('${livre.name}${femme ? ', dessins de femme' : ''} : chaque page a '
          'ses propres tailles a chaque age, et les memes mots', () {
        final List<LivreLu> ages = <LivreLu>[
          for (final AgeLivre a in AgeLivre.values)
            _lire(
              ReglageLivre(
                age: a,
                femme: femme,
              ).fichier(livre, livre.parties.single),
            ),
        ];
        for (final String version in <String>['fr', 'fr-lecture']) {
          final int pages = ages.first.pages(version).length;
          for (int p = 1; p <= pages; p++) {
            final String ou = '${livre.name} $version page $p';
            ({double arabe, double titre, double phrase})? avant;
            for (final LivreLu lu in ages) {
              final PageLue page = lu.page(version, p);
              expect(
                _mots(lu, page),
                _mots(ages.first, ages.first.page(version, p)),
                reason: '$ou : un mot a change',
              );
              final List<({String texte, double taille, bool arabe, double y})>
              T = _textes(lu, page.ordres)
                  .where(
                    (({String texte, double taille, bool arabe, double y}) x) =>
                        x.y < 1600,
                  )
                  .toList();
              final ({double arabe, double titre, double phrase}) ici = (
                arabe: _plusGrand(<double>[
                  for (final x in T)
                    if (x.arabe) x.taille,
                ]),
                titre: _plusGrand(<double>[
                  for (final x in T)
                    if (!x.arabe && x.y < 160) x.taille,
                ]),
                phrase: _plusGrand(<double>[
                  for (final x in T)
                    if (!x.arabe && x.y >= 160) x.taille,
                ]),
              );
              if (avant != null) {
                expect(ici.titre, lessThan(avant.titre), reason: '$ou, titre');
                if (avant.arabe > 0) {
                  expect(
                    ici.arabe,
                    lessThan(avant.arabe),
                    reason: '$ou, parole',
                  );
                }
                if (avant.phrase > 0) {
                  expect(
                    ici.phrase,
                    lessThan(avant.phrase),
                    reason: '$ou, phrase',
                  );
                }
              }
              avant = ici;
            }
          }
        }
      });
    }
  }

  test('le petit signe de chaque age, pour chaque personne', () {
    final LivreLu signes = LivreLu.depuisJson(
      jsonDecode(signesDeLAge) as Map<String, Object?>,
    );
    final Set<int> dessins = <int>{};
    for (final AgeLivre a in AgeLivre.values) {
      for (final String qui in <String>['h', 'f']) {
        final Map<String, Object?> brut =
            (jsonDecode(signesDeLAge) as Map<String, Object?>)['versions']!
                as Map<String, Object?>;
        expect(brut.keys, contains('${a.name}-$qui'));
        expect(signes.page('${a.name}-$qui', 1).ordres, isNotEmpty);
        dessins.add(jsonEncode(brut['${a.name}-$qui']).hashCode);
      }
    }
    expect(dessins, hasLength(6), reason: 'six personnes differentes');
  });
}
