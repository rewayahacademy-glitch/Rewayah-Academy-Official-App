// Les fichiers des livres de classe : chaque ligne du catalogue dit la verite
// sur son fichier, aucun livre servi n'a de trou, chaque chapitre s'annonce, et
// le texte du Coran est celui du Mushaf de Medine, mot pour mot et signe pour
// signe.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant.dart';
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/passage/reperes_livres.g.dart'
    show codesDesLecons, momentsDesPages;
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';

import '../../support/livres_du_site.dart'
    show fichiersDAvant, livresAutresLangues;
import '../../support/mushaf_15l.dart' show layoutMadina15DesTests;

String _chemin(RessourceLivre r) => 'web/${(r.source as SourceWeb).chemin}';

LivreLu _lire(String nom) => LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      File(_chemin(fichiersLivresClasse[nom]!.ressource!)).readAsBytesSync(),
    ),
  ) as Map<String, Object?>,
);

/// Les dix-sept sourates des bases, telles que le vocabulaire de l'academie les
/// ecrit : « An-Nâs (114) 6 ».
Map<int, String> _nomsDuVocabulaire() {
  final String ligne = File('.claude/skills/programme-rewayah/SKILL.md')
      .readAsLinesSync()
      .firstWhere((String l) => l.startsWith('**Les 17 sourates des bases'));
  return <int, String>{
    for (final RegExpMatch m in RegExp(
      r'(?:: |· )([^·(]+?)(?: \((\d+)\))? \d+(?= ·|\.)',
    ).allMatches(ligne))
      int.parse(m[2] ?? '1'): m[1]!,
  };
}

/// Tous les reglages qui changent un fichier.
Iterable<(LivreClasse, ReglageLivre)> _tous() sync* {
  for (final LivreClasse l in LivreClasse.values) {
    for (final AgeLivre a in AgeLivre.values) {
      yield (l, ReglageLivre(age: a));
      if (l.dessine) yield (l, ReglageLivre(age: a, femme: true));
    }
  }
}

/// Le numero ecrit au bas de [page], en chiffres arabes ; `null` : aucun, ou
/// plusieurs.
int? _numeroEcrit(PageLue page) {
  final List<int> lus = <int>[];
  void lire(List<OrdreDessin> ordres) {
    for (final OrdreDessin o in ordres) {
      if (o is OrdreGroupe) lire(o.suite);
      if (o is! OrdreTexte || o.ancre.dy < 1600) continue;
      if (!RegExp(r'^[\u0660-\u0669]+$').hasMatch(o.texte)) continue;
      lus.add(
        o.texte.runes.fold<int>(0, (int n, int c) => 10 * n + c - 0x0660),
      );
    }
  }

  lire(page.ordres);
  return lus.length == 1 ? lus.single : null;
}

void main() {
  group('les fichiers', () {
    for (final MapEntry<String, FichierLivre> f
        in fichiersLivresClasse.entries) {
      final RessourceLivre? r = f.value.ressource;
      if (r == null) continue;
      test('${f.key} : empreinte, taille, nom, nombre de pages', () {
        final Uint8List octets = File(_chemin(r)).readAsBytesSync();
        final String empreinte = sha256.convert(octets).toString();
        expect(octets.length, r.taille);
        expect(empreinte, r.empreinte);
        expect(_chemin(r), contains(empreinte.substring(0, 8)));
        final LivreLu lu = _lire(f.key);
        final List<String> versions =
            lu.coran || !f.key.contains(RegExp('-[fh]'))
            ? const <String>['']
            : const <String>['fr', 'fr-lecture'];
        for (final String v in versions) {
          expect(lu.pages(v), hasLength(f.value.pages));
          expect(lu.chapitres(v), isNotEmpty);
          for (final PageLue p in lu.pages(v)) {
            expect(p.ordres, isNotEmpty);
          }
        }
      });
    }

    test('aucun fichier oublie dans le dossier, aucun qui manque', () {
      expect(
        <String>{
          for (final File f in Directory(
            'web/livres',
          ).listSync().whereType<File>())
            if (f.uri.pathSegments.last.startsWith('classe-'))
              'web/livres/${f.uri.pathSegments.last}',
        },
        <String>{
          for (final FichierLivre f in fichiersLivresClasse.values)
            if (f.ressource != null) _chemin(f.ressource!),
          for (final RessourceLivre r in livresAutresLangues) _chemin(r),
          for (final String f in fichiersDAvant)
            if (f.startsWith('web/livres/classe-')) f,
        },
      );
    });

    // Pilote, 25/12/2026 : une application restee ouverte ce soir-la lirait
    // sinon « Cette page n'est pas arrivee ».
    test('les fichiers d avant sont la, entiers, et l application d aujourd '
        'hui n en demande aucun', () {
      final Set<String> demandes = <String>{
        for (final FichierLivre f in fichiersLivresClasse.values)
          if (f.ressource != null) _chemin(f.ressource!),
        'web/${(feuilleEnseignantClasse.source as SourceWeb).chemin}',
      };
      expect(fichiersDAvant, isNotEmpty);
      for (final String f in fichiersDAvant) {
        final String empreinte = sha256
            .convert(File(f).readAsBytesSync())
            .toString();
        expect(f, endsWith('-${empreinte.substring(0, 8)}.json'));
        expect(demandes, isNot(contains(f)));
      }
    });

    // « Apprendre a lire » sautait de la page 29 a la page 118 : sa deuxieme
    // partie comptait dans les numeros, sans fichier pour l'ouvrir (directeur,
    // 25/12/2026). Une partie pas encore prete ne se sert pas : elle se voit ici.
    test('aucun livre servi n a de trou : chaque page s ouvre, en avancant, en '
        'reculant et par son numero, et porte ce numero', () {
      for (final (LivreClasse l, ReglageLivre r) in _tous()) {
        final PlanLivre plan = r.plan(l);
        final String ou = '${l.name}, ${r.garde}';
        for (final VoletLivre v in plan.volets) {
          expect(
            v.etat.ressource,
            isNotNull,
            reason:
                '$ou : ${v.fichier}, pages ${v.etat.premier} a '
                '${v.etat.dernier}, sans fichier',
          );
        }
        final int fin = plan.dernier;
        expect((plan.premier, plan.pages), (1, fin), reason: ou);
        expect((plan.avant(1), plan.apres(fin)), (null, null), reason: ou);
        for (int n = 1; n <= fin; n++) {
          final String page = '$ou, page $n';
          if (n < fin) expect(plan.apres(n), n + 1, reason: page);
          if (n > 1) expect(plan.avant(n), n - 1, reason: page);
          expect(plan.contient(n), isTrue, reason: page);
          expect(plan.numero(plan.rang(n)), n, reason: page);
        }
        for (final VoletLivre v in plan.volets) {
          final LivreLu lu = _lire(v.fichier);
          for (final String version
              in l.dessine ? <String>['fr', 'fr-lecture'] : <String>['']) {
            for (final (int i, PageLue p) in lu.pages(version).indexed) {
              final int n = v.etat.premier + i;
              expect(_numeroEcrit(p), n, reason: '$ou $version, page $n');
            }
          }
        }
      }
    });

    // Directeur, 25/12/2026 : « j'avais aussi demande d'annoncer chaque chapitre
    // avec une page design avant de rentrer dans le vif du sujet ».
    test('« Apprendre a lire » : chacun des huit chapitres s annonce sur une '
        'page a lui, avant sa premiere lecon', () {
      for (final AgeLivre a in AgeLivre.values) {
        final List<(String, String?, int)> table = <(String, String?, int)>[
          for (final VoletLivre v in ReglageLivre(
            age: a,
          ).plan(LivreClasse.apprendre).volets)
            for (final ChapitreLivre c in _lire(v.fichier).chapitres(''))
              (c.titre, c.code, v.etat.premier + c.page - 1),
        ];
        final List<int> annonces = <int>[
          for (final (int i, (String titre, _, _)) in table.indexed)
            if (titre.startsWith('Chapitre ')) i,
        ];
        expect(table.first.$1, 'Le livre');
        expect(annonces.first, 1, reason: 'le chapitre 1, puis sa lecon 1');
        expect(annonces, hasLength(8), reason: a.name);
        for (final (int n, int i) in annonces.indexed) {
          expect(table[i].$1, startsWith('Chapitre ${n + 1} : '));
          // Une page, et une seule ; puis ce qu'on apprend.
          expect(table[i + 1].$3, table[i].$3 + 1, reason: table[i].$1);
          expect(table[i + 1].$2, isNotNull, reason: table[i].$1);
          // Le chapitre d'avant a fini juste avant.
          if (n > 0) {
            expect(table[i - 1].$1, 'Fin du chapitre $n');
            expect(table[i - 1].$3, table[i].$3 - 1);
          }
        }
      }
    });

    // Pilote, 25/12/2026 : « Lecon 1 » et « Revision 1 » recommencaient apres la
    // lecon 47. « Ouvrez la lecon 12 » ne dit qu'un endroit du livre.
    test(
      'un numero de lecon, ou de revision, n est qu a un endroit du livre, et '
      'ils se suivent d une partie a l autre',
      () {
        for (final AgeLivre a in AgeLivre.values) {
          final List<String> codes = <String>[
            for (final VoletLivre v in ReglageLivre(
              age: a,
            ).plan(LivreClasse.apprendre).volets)
              for (final ChapitreLivre c in _lire(v.fichier).chapitres(''))
                if (c.code case final String code when code.length > 1) code,
          ];
          for (final (String lettre, int combien) in const <(String, int)>[
            ('L', 48),
            ('R', 11),
          ]) {
            expect(
              <String>[
                for (final String c in codes)
                  if (c.startsWith(lettre)) c,
              ],
              <String>[for (int n = 1; n <= combien; n++) '$lettre$n'],
              reason: a.name,
            );
          }
        }
      },
    );

    // Une place gardee avant dit un rang de l'ancien plan. La table la mene a la
    // lecon qui enseigne la meme chose ; sans elle, le lecteur rouvrirait une
    // autre lecon, celle du meme rang.
    test('une place gardee dans un ancien plan a sa lecon dans le nouveau', () {
      List<String> ou(PlanDAvant plan, String avant) => <String>[
        for (final (PartieLivre p, int rang, _) in plan.places[avant]!.values)
          codesDesLecons[p]![rang - 1],
      ];
      // Tous les rangs que l'ancien livre pouvait garder, sans un oubli.
      const List<Map<String, int>> rangs = <Map<String, int>>[
        <String, int>{'lettres': 25, 'lecture': 17, 'sourates': 24},
        <String, int>{
          'lettres': 16,
          'voyelles': 48,
          'lecture': 20,
          'sourates': 25,
        },
      ];
      expect(plansDAvant, hasLength(2));
      for (final (int i, PlanDAvant plan) in plansDAvant.indexed) {
        expect(plan.places.keys, rangs[i].keys);
        for (final MapEntry<String, int> r in rangs[i].entries) {
          expect(plan.places[r.key]!.keys, <int>[
            for (int n = 1; n <= r.value; n++) n,
          ]);
        }
        // « Les sourates courtes » ne sont plus dans ce livre : la derniere page
        // dit ou elles se lisent.
        expect(ou(plan, 'sourates').toSet(), <String>{'F8'});
      }

      // Jusqu'au 24/12/2026. Tout l'alphabet ; les lettres par leur nom ; la
      // lettre dans le mot ; celles qui se ressemblent, puis toute l'etape.
      expect(ou(plansDAvant.first, 'lettres'), <String>[
        'A',
        for (int n = 2; n <= 22; n++) 'L1',
        'L2',
        for (int n = 24; n <= 25; n++) 'L3',
      ]);
      // L'article ; les petites lettres ; les signes ; l'arret ; le lam du nom
      // d'Allah ; les phrases ; les passages ; les deux regles.
      expect(ou(plansDAvant.first, 'lecture'), <String>[
        for (int n = 1; n <= 3; n++) 'L26',
        'L15',
        for (int n = 5; n <= 6; n++) 'L45',
        for (int n = 7; n <= 9; n++) 'L38',
        for (int n = 10; n <= 12; n++) 'L43',
        'R10',
        for (int n = 14; n <= 15; n++) 'R8',
        'L38',
        'L39',
      ]);

      // Jusqu'au 01/01/2027. La lettre dans le mot est passee devant la fatha :
      // qui lisait la fatha relit d'abord cette lecon-la, jamais plus loin.
      expect(ou(plansDAvant.last, 'lettres').take(8), <String>[
        'O', 'C1', 'L1', 'L2', 'A', 'L2', 'L3', 'L5', //
      ]);
      expect(ou(plansDAvant.last, 'voyelles'), <String>[
        ...codesDesLecons[PartieLivre.voyelles]!,
      ]);

      // Une place gardee par le livre d'aujourd'hui n'est jamais deplacee.
      for (final PlanDAvant plan in plansDAvant) {
        expect(plan.empreintes, hasLength(12));
        expect(
          plan.empreintes.intersection(<String>{
            for (final FichierLivre f in fichiersLivresClasse.values)
              if (f.ressource != null) f.ressource!.empreinte.substring(0, 8),
          }),
          isEmpty,
        );
      }
    });
  });

  group('la feuille « A dire » de l enseignant', () {
    final Uint8List octets = File(_chemin(feuilleEnseignantClasse))
        .readAsBytesSync();
    final FeuilleEnseignant feuille = FeuilleEnseignant.depuisJson(
      jsonDecode(utf8.decode(octets)) as Map<String, Object?>,
    );

    test('son empreinte et sa taille', () {
      expect(octets.length, feuilleEnseignantClasse.taille);
      expect(
        sha256.convert(octets).toString(),
        feuilleEnseignantClasse.empreinte,
      );
    });

    test('chaque endroit existe dans son livre, chaque remarque dit quelque '
        'chose ; rien sur une partie pas encore ouverte', () {
      for (final PartieLivre p in PartieLivre.values) {
        expect(feuille.de(p), isNotEmpty, reason: p.name);
        final List<String>? moments = momentsDesPages[p];
        final Set<String> endroits = <String>{
          RemarqueEnseignant.partout,
          // Un chapitre, ou une partie ; la fin d'un livre dessine.
          for (final String c in codesDesLecons[p] ?? const <String>[]) c,
          for (int n = 1; n <= 8; n++)
            if (moments?.any((String m) => m.startsWith('Partie $n')) ?? false)
              'C$n',
          if (moments != null) 'E',
          if (p == PartieLivre.coran)
            for (final ChapitreLivre c in _lire(
              '${p.name}-enfants',
            ).chapitres(''))
              '${c.numero}',
        };
        for (final RemarqueEnseignant r in feuille.de(p)) {
          expect(endroits, containsAll(r.endroits), reason: r.titre);
          expect(r.notes, isNotEmpty, reason: r.titre);
          expect(r.notes.every((String n) => n.trim().length > 8), isTrue);
        }
      }
      for (final PartieLivre p in LivreClasse.apprendre.parties) {
        expect(feuille.de(p), isNotEmpty, reason: p.name);
      }
    });

    test('les remarques de la page, puis celles de tout le livre', () {
      expect(
        feuille.ici(PartieLivre.lecture, 'L39').single.titre,
        startsWith('Leçon 39'),
      );
      expect(feuille.ici(PartieLivre.lecture, 'R8'), hasLength(2));
      expect(feuille.ici(PartieLivre.lecture, null), isEmpty);
      expect(feuille.ici(PartieLivre.coran, '109'), hasLength(1));
      expect(feuille.partout(PartieLivre.lecture), hasLength(3));
    });
  });

  group('le texte du Coran', () {
    // Les mots de chaque sourate, tels que le Mushaf de Medine de l'application
    // les pose : la page 1, puis les pages 582 a 604.
    late final Map<int, List<String>> mushaf;
    late final List<String> basmala;

    setUpAll(() async {
      final LayoutMadina15 source = layoutMadina15DesTests();
      mushaf = <int, List<String>>{};
      for (final int n in <int>[1, for (int p = 582; p <= 604; p++) p]) {
        final LayoutPage page = (await source.layoutDe(n))!;
        for (final SectionLigne ligne in page.lignes) {
          for (final SegmentVersetLigne s in ligne.segments) {
            mushaf
                .putIfAbsent(s.sourate, () => <String>[])
                .addAll(s.texte.split(RegExp(r'[\s\u00A0]+')).where(_mot));
          }
        }
      }
      basmala = mushaf[1]!.take(4).toList();
    });

    for (final AgeLivre age in AgeLivre.values) {
      test('Al-Fatiha et le juz Amma, ${age.name} : mot pour mot', () {
        final LivreLu lu = _lire('coran-${age.name}');
        final Map<int, List<String>> livre = <int, List<String>>{};
        // La page qui ouvre le livre n'est dans aucune sourate, et ne porte
        // aucun mot du Coran.
        final PageLue ouverture = lu.pages('').first;
        expect(ouverture.lieu.chapitre, 0);
        expect(_mots(lu, ouverture), isEmpty);
        for (final PageLue p in lu.pages('').skip(1)) {
          livre
              .putIfAbsent(p.lieu.chapitre, () => <String>[])
              .addAll(_mots(lu, p));
        }
        expect(livre.keys, <int>[1, for (int s = 78; s <= 114; s++) s]);
        for (final int s in livre.keys) {
          expect(livre[s], <String>[
            if (s != 1) ...basmala,
            ...mushaf[s]!,
          ], reason: 'sourate $s');
        }
      });

      // Une seule ecriture (pilote, 24/12/2026) : celle du vocabulaire de
      // l'academie, « Al-Fatiha », « An-Nâs », jamais « Al-Faatiha ».
      test('la page d ouverture ecrit les sourates comme le vocabulaire de '
          'l academie, ${age.name}', () {
        final Map<int, String> noms = _nomsDuVocabulaire();
        expect(noms, hasLength(17));
        final LivreLu lu = _lire('coran-${age.name}');
        final String dit = <String>[
          for (final OrdreDessin o in lu.pages('').first.ordres)
            if (o is OrdreTexte) o.texte,
        ].join('\n');
        // Des dix-sept, elle nomme la premiere, celle que la derniere part
        // coupe, et la derniere ; les autres noms sont ceux des livres.
        for (final int s in <int>[1, 100, 114]) {
          expect(dit, contains(noms[s]), reason: 'sourate $s');
        }
        final List<String> ecrits = <String>[
          for (final RegExpMatch m in RegExp(
            r'A[a-z]{1,2}-\S+',
          ).allMatches(dit))
            m[0]!,
        ];
        expect(ecrits.length, greaterThan(17));
        for (final String nom in ecrits) {
          expect(nom, isNot(matches(RegExp('aa|ee|oo'))));
        }
      });

      test('les versets se suivent sans trou, ${age.name}', () {
        final LivreLu lu = _lire('coran-${age.name}');
        LieuLivre? avant;
        for (final PageLue p in lu.pages('').skip(1)) {
          final LieuLivre l = p.lieu;
          expect(l.fin, greaterThanOrEqualTo(l.debut));
          if (avant == null || avant.chapitre != l.chapitre) {
            expect(l.debut, 1, reason: 'sourate ${l.chapitre}');
          } else {
            expect(l.debut, inInclusiveRange(avant.fin, avant.fin + 1));
          }
          avant = l;
        }
        expect(avant!.chapitre, 114);
        expect(avant.fin, 6);
      });
    }
  });
}

/// Un mot du Coran : ni un numero de verset, ni un signe seul.
bool _mot(String m) => RegExp('[\u0621-\u064A\u0671]').hasMatch(m);

/// Les mots du Coran d'une page, dans l'ordre : l'arabe du corps, sans
/// l'en-tete, le cartouche de la sourate, les numeros.
List<String> _mots(LivreLu lu, PageLue page) => <String>[
  for (final OrdreDessin o in page.ordres)
    if (o is OrdreTexte &&
        lu.polices[lu.styles[o.style].police] == 'UthmanicHafs' &&
        lu.styles[o.style].taille > 45 &&
        !o.texte.startsWith('سُورَةُ '))
      ...o.texte.split(' ').where(_mot),
];
