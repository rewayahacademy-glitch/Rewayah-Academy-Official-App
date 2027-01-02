// Un livre dessine change a chaque page d'un age a l'autre, des la premiere
// (directeur, 24/12/2026 : « quand tu cliques entre les différents types
// d'affichage, rien ne change sur l'écran ») : les plus petits lisent les plus
// grands mots. Et aucun mot ne change : tous les ages disent la meme chose. Le
// lecteur garde le numero de la page quand on change d'age : a chaque age, les
// memes pages, dans le meme ordre.
//
// Les pages que le plan d'un livre ajoute (ouverture, annonces, revisions,
// pratique) disent « tu » a l'enfant et « vous » aux autres : la, chaque phrase
// « tu » est d'abord remplacee par sa phrase « vous », lue dans le plan.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';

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

final RegExp _espaces = RegExp(r'[\s\u00A0]+');

/// Ce qu'une page dit, dans l'ordre ou elle le peint.
String _texte(LivreLu lu, PageLue page) => <String>[
  for (final OrdreDessin o in page.ordres)
    if (o is OrdreTexte) o.texte,
].join(' ').replaceAll(_espaces, ' ');

/// Les mots d'une page, sans leur ordre : une phrase coupee ailleurs garde les
/// memes.
List<String> _mots(String texte) => texte.split(_espaces)..sort();

/// Les phrases que le plan d'un livre dit en « tu » a l'enfant, et en « vous »
/// aux autres.
List<({String tu, String vous})> _phrases(PartieLivre partie) {
  final List<({String tu, String vous})> P = <({String tu, String vous})>[
    // Le titre qui revient dans l'annonce de chaque partie.
    (tu: 'Ce que tu apprends', vous: 'Ce que vous apprenez'),
  ];
  void lire(Object? x) {
    if (x is Map<String, Object?>) {
      final Object? tu = x['tu'];
      final Object? vous = x['vous'];
      if (tu is String && vous is String) {
        P.add((tu: tu, vous: vous));
      } else if (tu is List<Object?> && vous is List<Object?>) {
        expect(tu, hasLength(vous.length));
        for (int i = 0; i < tu.length; i++) {
          P.add((tu: tu[i]! as String, vous: vous[i]! as String));
        }
      } else {
        x.values.forEach(lire);
      }
    } else if (x is List<Object?>) {
      x.forEach(lire);
    }
  }

  final Object? plan = jsonDecode(
    File('outils/supports-classe/structure-${partie.name}.json')
        .readAsStringSync(),
  );
  lire((plan! as Map<String, Object?>)['fr']);
  return P;
}

void main() {
  for (final LivreClasse livre in LivreClasse.values) {
    if (!livre.dessine) continue;
    final PartieLivre partie = livre.parties.single;
    // Un livre sans table des pages d'avant n'est pas encore refait : ses pages
    // sont celles du 23/12, presque les memes a tout age. La demande qui le
    // refait apporte sa table, et les deux essais le prennent alors.
    final ({Set<String> empreintes, List<int> pages})? table =
        pagesDAvant[partie]?.first;
    for (final bool femme in <bool>[false, true]) {
      final String nom = '${livre.name}${femme ? ', dessins de femme' : ''}';
      List<LivreLu> lire() => <LivreLu>[
        for (final AgeLivre a in AgeLivre.values)
          _lire(ReglageLivre(age: a, femme: femme).fichier(livre, partie)),
      ];

      test('$nom : a chaque age, les memes pages, dans le meme ordre', () {
        final List<LivreLu> ages = lire();
        for (final String version in <String>['fr', 'fr-lecture']) {
          List<String> moments(LivreLu lu) {
            final List<ChapitreLivre> C = lu.chapitres(version);
            return <String>[
              for (final PageLue p in lu.pages(version))
                '${C[p.lieu.chapitre].titre} ${p.lieu.debut} ${p.lieu.fin}',
            ];
          }

          for (final LivreLu lu in ages) {
            expect(moments(lu), moments(ages.first), reason: '$nom $version');
          }
        }
      });

      if (table == null) continue;
      test('$nom : chaque page a ses propres tailles a chaque age, et les '
          'memes mots', () {
        final List<LivreLu> ages = lire();
        final List<({String tu, String vous})> phrases = _phrases(partie);
        for (final String version in <String>['fr', 'fr-lecture']) {
          final int pages = ages.first.pages(version).length;
          for (int p = 1; p <= pages; p++) {
            final String ou = '${livre.name} $version page $p';
            // Une page d'avant : les memes mots, exactement. Une page ajoutee :
            // les memes, une fois l'enfant vouvoye.
            String enfant = _texte(ages.first, ages.first.page(version, p));
            if (!table.pages.contains(p)) {
              for (final ({String tu, String vous}) x in phrases) {
                enfant = enfant.replaceAll(x.tu, x.vous);
              }
            }
            ({double arabe, double titre, double phrase})? avant;
            bool reduite = false;
            for (final LivreLu lu in ages) {
              final PageLue page = lu.page(version, p);
              if (lu != ages.first) {
                expect(
                  _mots(_texte(lu, page)),
                  _mots(enfant),
                  reason: '$ou : un mot a change',
                );
              }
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
                // L'ouverture porte son titre plus bas, sous l'arche : c'est
                // alors la plus grande phrase.
                if (avant.titre > 0 || table.pages.contains(p)) {
                  // Une consigne sur deux lignes est deja reduite pour tenir :
                  // elle peut garder la meme taille, jamais grandir.
                  expect(
                    ici.titre,
                    reduite
                        ? lessThanOrEqualTo(avant.titre)
                        : lessThan(avant.titre),
                    reason: '$ou, titre',
                  );
                }
                if (avant.arabe > 0) {
                  expect(
                    ici.arabe,
                    lessThan(avant.arabe),
                    reason: '$ou, parole',
                  );
                }
                if (avant.phrase > 0) {
                  // Le nom du livre, en tete de sa premiere page, est deja aussi
                  // large qu'elle quand il est long.
                  expect(
                    ici.phrase,
                    p == 1
                        ? lessThanOrEqualTo(avant.phrase)
                        : lessThan(avant.phrase),
                    reason: '$ou, phrase',
                  );
                }
              }
              avant = ici;
              reduite =
                  T
                      .where(
                        (x) => !x.arabe && x.y < 160 && x.taille == ici.titre,
                      )
                      .length >
                  1;
            }
          }
        }
      });
    }
  }
}
