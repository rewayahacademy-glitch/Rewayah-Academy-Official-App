// Les deux autres jeux du chapitre 1 : ce qu'ils demandent est ecrit sur les
// pages de la lecon, et une partie se deroule comme on le dit.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_lettres.dart';

/// Tout ce qui est ecrit dans chaque lecon du chapitre 1.
Map<String, Set<String>> _pages() {
  final Map<String, Object?> livre = jsonDecode(
    File('outils/supports-classe/lettres.json').readAsStringSync(),
  ) as Map<String, Object?>;
  return <String, Set<String>>{
    for (final Object? u in livre['unites']! as List<Object?>)
      if (u case <String, Object?>{
        'code': final String code,
        'lignes': final List<Object?> lignes,
      })
        code: <String>{
          for (final Object? l in lignes) ...<String>[
            l! as String,
            for (final String m in (l as String).split(' '))
              m.replaceAll('=', '').replaceAll('~', '').replaceAll('_', ' '),
          ],
        },
  };
}

void main() {
  test('chaque lecon a le jeu qui sert ce qu elle apprend', () {
    expect(
      <String, JeuDuChapitre>{
        for (final String l in lettresDuJeu.keys) l: jeuDeLaLecon(l),
      },
      <String, JeuDuChapitre>{
        'L1': JeuDuChapitre.ecouter,
        'L2': JeuDuChapitre.assembler,
        'L3': JeuDuChapitre.points,
        'A': JeuDuChapitre.points,
        'L4': JeuDuChapitre.ecouter,
        'L5': JeuDuChapitre.assembler,
        'L6': JeuDuChapitre.assembler,
        'L7': JeuDuChapitre.ecouter,
        'L8': JeuDuChapitre.assembler,
        'L9': JeuDuChapitre.assembler,
        'L10': JeuDuChapitre.ecouter,
        'L11': JeuDuChapitre.assembler,
        'R1': JeuDuChapitre.assembler,
      },
    );
  });

  test('tout ce qu on y joue est ecrit sur les pages de la lecon', () {
    final Map<String, Set<String>> pages = _pages();
    for (final MapEntry<String, String> e in contenuDuJeu.entries) {
      final bool ecoute = jeuDeLaLecon(e.key) == JeuDuChapitre.ecouter;
      for (final String m in e.value.split(ecoute ? ' ' : '|')) {
        expect(pages[e.key], contains(m), reason: '${e.key} : $m');
      }
    }
  });

  test('ni le nom d Allah, ni une invocation', () {
    final String tout = contenuDuJeu.values.join(' ');
    expect(
      tout.replaceAll(RegExp('[\u064b-\u0652]'), ''),
      isNot(matches(RegExp('الله|لله|رب |بسم|سبح|حمد'))),
    );
  });

  for (final String lecon in contenuDuJeu.keys) {
    test('$lecon : une partie sans faute, cent fois', () {
      for (int graine = 0; graine < 100; graine++) {
        final PartieLettres p = PartieLettres(
          lecon,
          hasard: math.Random(graine),
        );
        expect(
          p.total,
          p.jeu == JeuDuChapitre.ecouter ? 9 : inInclusiveRange(5, 6),
        );
        while (p.question != null) {
          final QuestionLettres q = p.question!;
          expect(q.choix, containsAll(q.morceaux));
          expect(q.choix.toSet().length, greaterThan(1), reason: q.entier);
          if (p.jeu == JeuDuChapitre.ecouter) {
            expect(q.choix.toSet(), hasLength(3));
            expect(q.morceaux, hasLength(1));
          }
          for (final String m in q.morceaux) {
            expect(p.toucher(m), isTrue);
          }
          expect(p.entiere, isTrue);
          p.suivante();
        }
        expect(p.bilan, hasLength(manchesDuJeu));
        expect(p.bilan.every((b) => b.sue), isTrue);
        expect(p.aRenforcer, isEmpty);
      }
    });
  }

  test('une question manquee revient une fois, et se dit a renforcer', () {
    final PartieLettres p = PartieLettres('L1', hasard: math.Random(3));
    final QuestionLettres q = p.question!;
    expect(
      p.toucher(q.choix.firstWhere((String c) => c != q.morceaux.first)),
      isFalse,
    );
    expect(p.erreurs, 1);
    int vues = 0;
    while (p.question != null) {
      if (p.question!.entier == q.entier) vues++;
      p
        ..toucher(p.question!.morceaux.first)
        ..suivante();
    }
    expect(vues, 2);
    expect(p.aRenforcer, <String>[q.entier]);
    expect(p.bilan.first, (montre: q.entier, sue: false));
    expect(p.bilan.where((b) => b.sue), hasLength(2));
  });

  test('un mot se coupe lettre par lettre, chacune avec sa voyelle', () {
    expect(lettresDuMot('كُتِبَ'), <String>['كُ', 'تِ', 'بَ']);
    expect(lettresDuMot('سَأَلَ'), <String>['سَ', 'أَ', 'لَ']);
    expect(sansVoyelle('إِ'), 'ا');
  });
}
