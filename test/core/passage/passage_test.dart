// Le passage d'un eleve : comment il s'ecrit, comment ses bouts bougent.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';

Borne _v(int sourate, int verset) => Borne(verset, ou: '$sourate');

void main() {
  group('la forme ecrite, la meme pour l application et pour la base', () {
    test('un passage du Coran, tel que les deux sessions l ont ecrit', () {
      const String brut =
          '{"support":"c0a4a000-0000-4000-8000-0000000c0a4a","edition":null,'
          '"debut":{"ou":"2","rang":6},"fin":{"ou":"2","rang":16}}';
      final Passage p = Passage.depuis(jsonDecode(brut))!;
      expect(p.debut, _v(2, 6));
      expect(p.fin, _v(2, 16));
      expect(p.edition, isNull);
      expect(jsonEncode(p.enJson()), brut);
    });

    test(
      'un champ vide manque, ou vaut null, ou est vide : le meme passage',
      () {
        Passage lu(String s) => Passage.depuis(jsonDecode(s))!;
        final Passage document = lu(
          '{"support":"A1","edition":null,"debut":{"ou":null,"rang":2},'
          '"fin":{"ou":null,"rang":5}}',
        );
        expect(
          lu('{"support":"a1","debut":{"rang":2},"fin":{"rang":5}}'),
          document,
        );
        expect(
          lu(
            '{"support":"a1","debut":{"ou":"","rang":2},'
            '"fin":{"ou":"","rang":5}}',
          ),
          document,
        );
      },
    );

    test('un passage propose n a pas encore de fin', () {
      final Passage p = Passage.depuis(<String, Object?>{
        'support': supportCoran,
        'debut': <String, Object?>{'ou': '78', 'rang': 6},
      })!;
      expect(p.complet, isFalse);
      expect(p.enJson()['fin'], isNull);
      expect(p.avec(fin: _v(78, 16)).complet, isTrue);
    });

    test('ce qui est illisible ne devient pas un passage', () {
      for (final Object? brut in <Object?>[
        null,
        'texte',
        <String, Object?>{},
        <String, Object?>{'support': 'a'},
        <String, Object?>{
          'support': 'a',
          'debut': <String, Object?>{'rang': '6'},
        },
        <String, Object?>{
          'support': 'a',
          'debut': <String, Object?>{'rang': -1},
        },
        <String, Object?>{
          'support': 'a',
          'debut': <String, Object?>{'rang': 1},
          'fin': <String, Object?>{'ou': '2'},
        },
        <String, Object?>{
          'support': 'a',
          'edition': 'un',
          'debut': <String, Object?>{'rang': 1},
        },
      ]) {
        expect(Passage.depuis(brut), isNull, reason: '$brut');
      }
    });
  });

  group('l ordre du Coran', () {
    final SuiteDeReperes coran = SuiteDeReperes.de(supportCoran)!;

    test('6236 versets, chacun a sa place', () {
      expect(coran.longueur, 6236);
      expect(coran.place(_v(1, 1)), 0);
      expect(coran.place(_v(2, 1)), 7);
      expect(coran.place(_v(114, 6)), 6235);
      for (int i = 0; i < coran.longueur; i++) {
        expect(coran.place(coran.a(i)!), i);
      }
      expect(coran.a(6236), isNull);
      expect(coran.a(-1), isNull);
      expect(coran.place(_v(1, 8)), isNull);
      expect(coran.place(_v(1, 0)), isNull);
      expect(coran.place(_v(115, 1)), isNull);
      expect(coran.place(const Borne(3)), isNull);
    });

    test(
      'le juz Amma en grands mots a les memes reperes, pour ses sourates',
      () {
        final SuiteDeReperes juz = SuiteDeReperes.de(
          LivreClasse.coran.ressourceId,
        )!;
        expect(
          <String?>[for (final (String? ou, int _) in juz.reperes) ou],
          <String>['1', for (int s = 78; s <= 114; s++) '$s'],
        );
        expect(juz.longueur, 7 + 564);
        expect(coran.reperes, containsAllInOrder(juz.reperes));
        // Avant An-Naba', son dernier verset est celui d'Al-Fatiha.
        expect(juz.a(juz.place(_v(78, 1))! - 1), _v(1, 7));
        expect(juz.place(_v(77, 50)), isNull);
        expect(editionDuJour(LivreClasse.coran), isNull);
      },
    );

    test('un passage va d une sourate a l autre, jamais a rebours', () {
      Passage p(Borne a, Borne b) =>
          Passage(support: supportCoran, debut: a, fin: b);
      expect(coran.accepte(p(_v(78, 38), _v(79, 5))), isTrue);
      expect(coran.accepte(p(_v(78, 6), _v(78, 6))), isTrue);
      expect(coran.accepte(p(_v(79, 5), _v(78, 38))), isFalse);
      expect(coran.accepte(p(_v(78, 6), _v(78, 41))), isFalse);
      final Passage deux = p(_v(78, 38), _v(79, 5));
      expect(coran.dedans(deux, _v(78, 40)), isTrue);
      expect(coran.dedans(deux, _v(79, 1)), isTrue);
      expect(coran.dedans(deux, _v(78, 37)), isFalse);
      expect(coran.dedans(deux, _v(79, 6)), isFalse);
    });
  });

  group('les bouts', () {
    final SuiteDeReperes coran = SuiteDeReperes.coran;
    final Passage p = Passage(
      support: supportCoran,
      debut: _v(78, 6),
      fin: _v(78, 16),
    );

    test('un bout ne traverse jamais l autre : il s arrete sur lui', () {
      expect(
        coran.glisser(p, Bout.debut, _v(78, 20)),
        p.avec(debut: _v(78, 16)),
      );
      expect(coran.glisser(p, Bout.fin, _v(78, 2)), p.avec(fin: _v(78, 6)));
      expect(coran.glisser(p, Bout.debut, _v(78, 1)).debut, _v(78, 1));
      expect(coran.glisser(p, Bout.fin, _v(79, 3)).fin, _v(79, 3));
      // Un endroit qui n'existe pas ne change rien.
      expect(coran.glisser(p, Bout.fin, _v(78, 90)), p);
    });

    test('un toucher deplace le bout le plus proche', () {
      expect(coran.toucher(p, _v(78, 3)).debut, _v(78, 3));
      expect(coran.toucher(p, _v(78, 8)), p.avec(debut: _v(78, 8)));
      expect(coran.toucher(p, _v(78, 14)), p.avec(fin: _v(78, 14)));
      expect(coran.toucher(p, _v(78, 30)), p.avec(fin: _v(78, 30)));
      // A mi-chemin : la fin, comme sur la maquette.
      expect(coran.toucher(p, _v(78, 11)), p.avec(fin: _v(78, 11)));
    });

    test(
      'touche sur son debut, un seul verset ; sur sa fin, rien ne change',
      () {
        expect(coran.toucher(p, _v(78, 6)), p.avec(fin: _v(78, 6)));
        expect(coran.toucher(p, _v(78, 16)), p);
      },
    );

    test('un passage propose prend sa fin au premier toucher', () {
      final Passage propose = Passage(support: supportCoran, debut: _v(78, 6));
      expect(coran.toucher(propose, _v(78, 16)), p);
      expect(
        coran.toucher(propose, _v(78, 2)),
        Passage(support: supportCoran, debut: _v(78, 2), fin: _v(78, 6)),
      );
    });
  });

  group('nos livres', () {
    final String livre = LivreClasse.apprendre.ressourceId;

    test('une lecon apres l autre ; une annonce de chapitre n en est pas', () {
      final SuiteDeReperes s = SuiteDeReperes.de(livre)!;
      expect(s.place(const Borne(1, ou: 'L1')), 0);
      expect(s.place(const Borne(1, ou: 'L2')), 15);
      expect(s.place(const Borne(1, ou: 'C2')), isNull);
      expect(s.place(const Borne(1, ou: 'T1')), isNotNull);
      expect(s.place(const Borne(2, ou: 'T1')), isNull);
      expect(
        s.accepte(
          Passage(
            support: livre,
            edition: editionDuJour(LivreClasse.apprendre),
            debut: const Borne(8, ou: 'L12'),
            fin: const Borne(2, ou: 'L13'),
          ),
        ),
        isTrue,
      );
    });

    test('une edition inconnue ne se devine pas', () {
      expect(SuiteDeReperes.de(livre, edition: 99), isNull);
      expect(SuiteDeReperes.de(livre, edition: 1), isNotNull);
      expect(SuiteDeReperes.de('un-document'), isNull);
    });

    test('un document : ses pages', () {
      const SuiteDeReperes s = SuiteDeReperes(<(String?, int)>[(null, 12)]);
      expect(s.place(const Borne(12)), 11);
      expect(s.place(const Borne(13)), isNull);
      expect(SuiteDeReperes.pages(12).longueur, 12);
    });
  });
}
