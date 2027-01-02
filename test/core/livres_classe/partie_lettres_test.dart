// Les deux autres jeux du chapitre 1 : ce qu'ils demandent est ecrit sur les
// pages de la lecon, et une partie se deroule comme on le dit.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_lettres.dart';

/// Tout ce qui est ecrit dans chaque lecon des lettres et des voyelles.
Map<String, Set<String>> _pages() {
  final List<Object?> unites = <Object?>[
    for (final String partie in <String>['lettres', 'voyelles'])
      ...(jsonDecode(
            File('outils/supports-classe/$partie.json').readAsStringSync(),
          ) as Map<String, Object?>)['unites']!
          as List<Object?>,
  ];
  return <String, Set<String>>{
    for (final Object? u in unites)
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

/// Le meme mot, que la chadda s'ecrive avant ou apres sa voyelle.
String _rangee(String mot) => mot.replaceAllMapped(
  RegExp('[\u064b-\u0652\u06e1]{2,}'),
  (Match m) => (m[0]!.split('')..sort()).join(),
);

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
        'L4': JeuDuChapitre.signe,
        'L5': JeuDuChapitre.assembler,
        'L6': JeuDuChapitre.assembler,
        'L7': JeuDuChapitre.signe,
        'L8': JeuDuChapitre.assembler,
        'L9': JeuDuChapitre.assembler,
        'L10': JeuDuChapitre.signe,
        'L11': JeuDuChapitre.assembler,
        'R1': JeuDuChapitre.assembler,
      },
    );
  });

  test('tout ce qu on y joue est ecrit sur les pages de la lecon', () {
    final Map<String, Set<String>> pages = _pages();
    final Set<String> alphabet = etapesDeLAlphabet.join().split('').toSet();
    for (final MapEntry<String, String> e in contenuDuJeu.entries) {
      final bool ecoute = jeuDeLaLecon(e.key) == JeuDuChapitre.ecouter;
      for (final String m in e.value.split(ecoute ? ' ' : '|')) {
        // La lecon 2 montre une lettre par dessin ; ses soeurs s'y ajoutent.
        if (e.key == leconDesFormes) {
          expect(alphabet, contains(sansVoyelle(m.split(' ').first)));
          continue;
        }
        expect(
          pages[e.key]!.map(_rangee),
          contains(_rangee(m)),
          reason: '${e.key} : $m',
        );
      }
    }
  });

  test('ni le nom d Allah, ni une invocation', () {
    final String tout = contenuDuJeu.values.join(' ');
    expect(
      tout.replaceAll(RegExp('[\u064b-\u0652]'), ''),
      isNot(matches(RegExp('الله|لله|(^|[ |])رب |بسم|سبح|حمد'))),
    );
  });

  for (final String lecon in contenuDuJeu.keys) {
    test('$lecon : une partie sans faute, cent fois', () {
      for (int graine = 0; graine < 100; graine++) {
        final PartieLettres p = PartieLettres(
          lecon,
          hasard: math.Random(graine),
        );
        expect(p.total, switch (p.jeu) {
          JeuDuChapitre.ecouter || JeuDuChapitre.signe => 9,
          // Une question par fenetre du phare, au moins.
          _ => inInclusiveRange(manchesDuJeu, 2 * manchesDuJeu),
        });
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

  test('les vingt-huit lettres, quatre par quatre, dans l ordre du livre', () {
    final List<String> tout = etapesDeLAlphabet.join().split('');
    expect(tout, hasLength(28));
    expect(tout.toSet(), hasLength(28));
    final List<Object?> lignes =
        ((jsonDecode(
                      File('outils/supports-classe/lettres.json')
                          .readAsStringSync(),
                    ) as Map<String, Object?>)['unites']!
                    as List<Object?>)
                .cast<Map<String, Object?>>()
                .firstWhere(
                  (Map<String, Object?> u) => u['code'] == 'L1',
                )['lignes']!
            as List<Object?>;
    expect(
      lignes.take(7).map((Object? l) => (l! as String).replaceAll(' ', '')),
      etapesDeLAlphabet,
    );
  });

  for (final String lecon in <String>['L1', 'L2', 'L4', 'L7', 'L10']) {
    test(
      '$lecon : chaque etape demande toutes ses lettres, et rien qui ne soit '
      'deja appris',
      () {
        final List<String> etapes = etapesDuJeu(lecon);
        final Set<String> demandees = <String>{};
        final Set<String> connues = <String>{};
        for (final (int e, String lettres) in etapes.indexed) {
          connues.addAll(lettres.split(''));
          // Une lettre seule a son jeu a elle.
          if (lettres.length == 1) continue;
          for (int graine = 0; graine < 40; graine++) {
            final PartieLettres p = PartieLettres(
              lecon,
              hasard: math.Random(graine),
              etape: e,
              aRevoir: e == 0 ? const <String>[] : const <String>['ب'],
            );
            final Set<String> ici = <String>{
              for (final QuestionLettres q in p.questions) q.lettre,
            };
            expect(p.total, inInclusiveRange(5, 10), reason: '$lecon $e');
            if (lettres.isNotEmpty) {
              expect(ici, containsAll(lettres.split('')), reason: '$lecon $e');
            }
            if (e > 0) expect(ici, contains('ب'), reason: '$lecon $e');
            if (lecon == 'L1' || lecon == 'L2') {
              for (final QuestionLettres q in p.questions) {
                expect(
                  connues,
                  containsAll(q.choix.map(sansVoyelle).toSet()),
                  reason: '$lecon $e',
                );
              }
            }
            demandees.addAll(ici);
            while (p.question != null) {
              for (final String m in p.question!.morceaux) {
                expect(p.question!.choix, contains(m));
                p.toucher(m);
              }
              p.suivante();
            }
            expect(p.bilan, hasLength(manchesDuJeu));
            expect(p.lettresARevoir, isEmpty);
          }
        }
        expect(demandees, hasLength(28));
      },
    );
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
