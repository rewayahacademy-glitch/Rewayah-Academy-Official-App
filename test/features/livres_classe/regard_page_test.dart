// Comment on regarde une page : une ligne a la fois, les mots caches pour
// reciter, et tout revient d'un geste.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/features/livres_classe/regard_page.dart';

RangDePage _r(int page, int rang) => (page: page, rang: rang);

void main() {
  const RegardPage tel = RegardPage();

  group('une ligne a la fois', () {
    test('la ligne touchee, puis une autre ; la meme : tout revient', () {
      final RegardPage deux = tel.suivre(5, 2);
      expect(deux.suivie, _r(5, 2));
      expect(deux.suivre(5, 3).suivie, _r(5, 3));
      expect(deux.suivre(5, 2).suivie, isNull);
      // Le meme rang, sur la page d'a cote, est une autre ligne.
      expect(deux.suivre(6, 2).suivie, _r(6, 2));
      expect(deux.toutRevoir().suivie, isNull);
    });

    test('la page tournee est claire', () {
      expect(tel.suivre(5, 2).tourner().suivie, isNull);
    });

    test('au clavier : une page, puis sa voisine, puis tout revient', () {
      final List<RangDePage> ordre = <RangDePage>[_r(5, 0), _r(5, 1), _r(6, 0)];
      RegardPage ici = tel;
      final List<RangDePage?> vus = <RangDePage?>[
        for (int i = 0; i < 5; i++) (ici = ici.avancer(ordre)).suivie,
      ];
      expect(vus, <RangDePage?>[...ordre, null, _r(5, 0)]);

      ici = tel;
      expect(
        <RangDePage?>[
          for (int i = 0; i < 4; i++)
            (ici = ici.avancer(ordre, enArriere: true)).suivie,
        ],
        <RangDePage?>[...ordre.reversed, null],
      );
    });

    test('une page sans ligne a suivre ne change rien', () {
      expect(tel.avancer(const <RangDePage>[]), same(tel));
    });
  });

  group('reciter', () {
    final RegardPage cache = tel.suivre(5, 2).basculer();

    test('les mots se cachent, la ligne suivie s eteint', () {
      expect(cache.recite, isTrue);
      expect(cache.suivie, isNull);
      expect(cache.montres, isEmpty);
    });

    test('un appui montre un passage, un second le cache', () {
      final RegardPage un = cache.montrer(5, 1);
      expect(un.montre(5, 1), isTrue);
      expect(un.montre(5, 0), isFalse);
      expect(un.montre(6, 1), isFalse);
      expect(un.montrer(5, 0).montres, <RangDePage>{_r(5, 0), _r(5, 1)});
      expect(un.montrer(5, 1).montres, isEmpty);
    });

    test('la page tournee est toute couverte, et l on recite encore', () {
      final RegardPage apres = cache.montrer(5, 1).tourner();
      expect(apres.recite, isTrue);
      expect(apres.montres, isEmpty);
    });

    test('« Montrer » : la page telle quelle', () {
      final RegardPage apres = cache.montrer(5, 1).basculer();
      expect(apres.recite, isFalse);
      expect(apres.suivie, isNull);
      expect(apres.montres, isEmpty);
    });

    test('au clavier : le premier cache se montre ; en arriere, le dernier '
        'montre se cache', () {
      final List<RangDePage> ordre = <RangDePage>[_r(5, 0), _r(5, 1), _r(5, 2)];
      final RegardPage un = cache.montrer(5, 1);
      final RegardPage deux = un.avancer(ordre);
      expect(deux.montres, <RangDePage>{_r(5, 0), _r(5, 1)});
      final RegardPage trois = deux.avancer(ordre);
      expect(trois.montres, ordre.toSet());
      expect(trois.avancer(ordre), same(trois));
      expect(trois.avancer(ordre, enArriere: true).montres, <RangDePage>{
        _r(5, 0),
        _r(5, 1),
      });
      expect(cache.avancer(ordre, enArriere: true), same(cache));
    });
  });
}
