// Les passages de « Juz 'Amma en grands mots » qu'une page ne coupe pas, et le
// rappel en gris qui suit les seules coupes permises (pilote, 24/12/2026 :
// « jamais un serment, une condition ou une question separes de ce qu'ils
// portent »).
//
// La liste est un fichier du livre, `outils/supports-classe/passages.json`, que
// le directeur relit. Le programme qui compose les pages la lit ; ici, on relit
// les FICHIERS que l'application sert : une liste corrigee sans refaire les
// pages echoue.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';

import '../../support/mushaf_15l.dart' show layoutMadina15DesTests;

LivreLu _lire(AgeLivre age) {
  final RessourceLivre ressource =
      fichiersLivresClasse['coran-${age.name}']!.ressource!;
  return LivreLu.depuisJson(
    jsonDecode(
      File('web/${(ressource.source as SourceWeb).chemin}').readAsStringSync(),
    ) as Map<String, Object?>,
  );
}

/// Sous la premiere page d'une coupe, puis sous la seconde.
const String _continue = 'La phrase continue à la page suivante.';
const String _pourLesYeux = 'Un rappel pour les yeux : on ne le récite pas.';

void main() {
  final Map<String, Object?> passages = jsonDecode(
    File('outils/supports-classe/passages.json').readAsStringSync(),
  ) as Map<String, Object?>;
  List<Map<String, Object?>> liste(String nom) =>
      (passages[nom]! as List<Object?>).cast<Map<String, Object?>>();

  /// Les passages qui ne se coupent pas : la sourate, du verset, au verset.
  final List<(int, int, int)> jamais = <(int, int, int)>[
    for (final Map<String, Object?> x in liste('jamais'))
      (x['s']! as int, x['de']! as int, x['a']! as int),
  ];

  /// Les seules coupes permises : la sourate, le verset ou la page tourne ; puis
  /// le verset que la page d'apres rappelle.
  final Map<(int, int), int> permises = <(int, int), int>{
    for (final Map<String, Object?> x in liste('deux_pages'))
      (x['s']! as int, x['apres']! as int): x['de']! as int,
  };

  /// La premiere page d'une sourate, laissee ou elle finit en ligne, a un seul
  /// age (pilote, 26/12/2026) : l'age, la sourate, le verset.
  final List<(String, int, int)> enLigne = <(String, int, int)>[
    for (final Map<String, Object?> x in liste('en_ligne'))
      (x['age']! as String, x['s']! as int, x['apres']! as int),
  ];

  /// La ou finit chaque page, quand la suivante continue la sourate : le verset,
  /// s'il est entier, la page et la suivante.
  Iterable<(int, int, bool, PageLue, PageLue)> fins(List<PageLue> pages) sync* {
    for (int p = 0; p + 1 < pages.length; p++) {
      final LieuLivre ici = pages[p].lieu;
      final LieuLivre la = pages[p + 1].lieu;
      if (ici.chapitre == 0 || ici.chapitre != la.chapitre) continue;
      yield (ici.chapitre, ici.fin, la.debut > ici.fin, pages[p], pages[p + 1]);
    }
  }

  late final Map<(int, int), List<String>> mushaf;

  setUpAll(() async {
    final LayoutMadina15 source = layoutMadina15DesTests();
    mushaf = <(int, int), List<String>>{};
    for (int n = 582; n <= 604; n++) {
      for (final SectionLigne ligne in (await source.layoutDe(n))!.lignes) {
        for (final SegmentVersetLigne s in ligne.segments) {
          mushaf
              .putIfAbsent((s.sourate, s.ayah), () => <String>[])
              .addAll(
                s.texte
                    .split(RegExp(r'[\s\u00A0]+'))
                    .where(RegExp('[\u0621-\u064A\u0671]').hasMatch),
              );
        }
      }
    }
    expect(mushaf, hasLength(564));
  });

  test('chaque passage est un vrai passage, avec sa raison en une phrase', () {
    for (final String nom in <String>[
      'jamais',
      'deux_pages',
      'plutot',
      'tel_quel',
      'en_ligne',
    ]) {
      for (final Map<String, Object?> x in liste(nom)) {
        final int s = x['s']! as int;
        final int de = (x['de'] ?? x['apres'])! as int;
        final int a = (x['a'] ?? de + 1) as int;
        expect(de, lessThan(a), reason: '$x');
        expect(mushaf, contains((s, de)), reason: '$x');
        expect(mushaf, contains((s, a)), reason: '$x');
        expect((x['pourquoi']! as String).length, greaterThan(10));
      }
    }
    // Une coupe permise est au milieu d'un passage qui ne se coupe pas.
    for (final (int s, int v) in permises.keys) {
      expect(
        jamais.any(((int, int, int) x) => x.$1 == s && x.$2 <= v && v < x.$3),
        isTrue,
        reason: '$s:$v',
      );
    }
  });

  for (final AgeLivre age in AgeLivre.values) {
    test('${age.name} : aucune page ne finit dans un passage qui ne se coupe '
        'pas', () {
      final List<String> fautes = <String>[];
      final List<(String, int, int)> laissees = <(String, int, int)>[];
      int vues = 0;
      for (final (int s, int v, bool entier, PageLue _, PageLue _) in fins(
        _lire(age).pages(''),
      )) {
        vues++;
        if (entier && permises.containsKey((s, v))) continue;
        if (entier && enLigne.contains((age.name, s, v))) {
          laissees.add((age.name, s, v));
          continue;
        }
        // Au milieu d'un verset, meme le dernier du passage est en chemin.
        if (jamais.any(
          ((int, int, int) x) =>
              x.$1 == s && x.$2 <= v && (entier ? v < x.$3 : v <= x.$3),
        )) {
          fautes.add('$s:$v${entier ? '' : ' (au milieu)'}');
        }
      }
      expect(fautes, isEmpty);
      expect(vues, greaterThan(30));
      // Celles qu'on laisse finissent bien la.
      expect(
        laissees,
        enLigne.where(((String, int, int) x) => x.$1 == age.name),
      );
    });

    test('${age.name} : sous la page qui finit a une coupe, et sous elle '
        'seule, la phrase continue', () {
      final LivreLu lu = _lire(age);
      final List<PageLue> pages = lu.pages('');
      final Map<PageLue, (int, int)> coupes = <PageLue, (int, int)>{
        for (final (int s, int v, bool entier, PageLue page, PageLue _) in fins(
          pages,
        ))
          if (entier && permises.containsKey((s, v))) page: (s, v),
      };
      for (final PageLue page in pages) {
        final String dit = lu.texteDe(page);
        expect(
          _continue.allMatches(dit),
          hasLength(coupes.containsKey(page) ? 1 : 0),
          reason: '${page.lieu}',
        );
        // Apres les versets, hors du cadre du Coran.
        if (coupes.containsKey(page)) expect(dit, endsWith(_continue));
      }
      expect(coupes.values, switch (age) {
        AgeLivre.enfants => <(int, int)>[(81, 6), (91, 6)],
        AgeLivre.adolescents => <(int, int)>[(81, 6)],
        AgeLivre.adultes => isEmpty,
      });
    });

    test(
      '${age.name} : le verset montre une seconde fois est un dessin, jamais '
      'lu comme un verset de la page',
      () {
        final LivreLu lu = _lire(age);
        final List<PageLue> pages = lu.pages('');
        final Map<PageLue, (int, int)> rappels = <PageLue, (int, int)>{
          if (passages['rappel']! as bool)
            for (final (int s, int v, bool entier, PageLue _, PageLue suite)
                in fins(pages))
              if (entier && permises.containsKey((s, v)))
                suite: (s, permises[(s, v)]!),
        };
        for (final PageLue page in pages) {
          final String dit = lu.texteDe(page);
          final (int, int)? rappel = rappels[page];
          expect(
            _pourLesYeux.allMatches(dit),
            hasLength(rappel == null ? 0 : 1),
            reason: '${page.lieu}',
          );
          if (rappel == null) continue;
          // La phrase vient apres les versets de la page, et rien n'annonce le
          // verset rappele.
          expect(dit, endsWith(_pourLesYeux));
          expect(dit, isNot(contains(mushaf[rappel]!.join(' '))));
          expect(
            dit,
            contains(mushaf[(rappel.$1, page.lieu.debut)]!.join(' ')),
          );
        }
        expect(
          <int>[for (final (int s, int _) in rappels.values) s],
          passages['rappel']! as bool
              ? switch (age) {
                  AgeLivre.enfants => <int>[81, 91],
                  AgeLivre.adolescents => <int>[81],
                  AgeLivre.adultes => isEmpty,
                }
              : isEmpty,
        );
      },
    );
  }
}
