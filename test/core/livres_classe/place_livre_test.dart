// La place gardee dans un livre, le jour ou le livre a change. Un livre dessine
// dont le plan a change (24/12/2026 : l'ouverture, l'annonce de chaque partie,
// ses revisions) a garde ses pages, pas leur numero : la place suit sa page.
// Le pilote, le meme jour : « une personne au milieu d'un de ces livres le
// rouvrirait quelques pages plus tot ».

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/features/livres_classe/livres_en_salle.dart';

/// Deux editions d'avant, inventees. La premiere : cinq pages, deux fichiers, la
/// page 5 se lit maintenant page 9. La seconde : six pages, un fichier.
const EditionsDAvant _editions =
    <PartieLivre, List<({Set<String> empreintes, List<int> pages})>>{
      PartieLivre.ablutions: <({Set<String> empreintes, List<int> pages})>[
        (
          empreintes: <String>{'0a1b2c3d', '4e5f6071'},
          pages: <int>[3, 4, 5, 6, 9],
        ),
        (empreintes: <String>{'8899aabb'}, pages: <int>[1, 3, 4, 8, 9, 10]),
      ],
    };

PlaceLivre _place(PartieLivre partie, String pages, int page) => PlaceLivre(
  partie: partie,
  pages: pages,
  page: page,
  lieu: const LieuLivre(4),
);

VoletLivre _volet(LivreClasse livre) =>
    const ReglageLivre().plan(livre).ouverts.first;

void main() {
  const LivreClasse livre = LivreClasse.ablutions;
  final VoletLivre volet = _volet(livre);

  int? ici(String pages, int page, {EditionsDAvant editions = _editions}) =>
      _place(
        PartieLivre.ablutions,
        pages,
        page,
      ).pageDans(livre, volet, editions: editions);

  group('un livre dessine dont le plan a change', () {
    test('une place d un ancien fichier suit sa page', () {
      expect(ici('ablutions-enfants-h@0a1b2c3d', 5), 9);
      expect(ici('ablutions-enfants-h@4e5f6071', 1), 3);
    });

    test('chaque edition a sa table', () {
      expect(ici('ablutions-enfants-h@8899aabb', 4), 8);
      expect(ici('ablutions-enfants-h@8899aabb', 6), 10);
      expect(ici('ablutions-enfants-h@8899aabb', 7), isNull);
    });

    test('une place d avant les empreintes est de la premiere edition', () {
      expect(ici('ablutions-enfants-h', 5), 9);
    });

    test('une place d aujourd hui ne bouge pas', () {
      expect(ici(PlaceLivre.pagesDe(livre, volet), 5), 5);
    });

    test('un fichier qu on ne connait pas, une page que l ancien livre n avait '
        'pas : on ne devine pas de numero', () {
      expect(ici('ablutions-enfants-h@ffffffff', 5), isNull);
      expect(ici('ablutions-enfants-h@0a1b2c3d', 6), isNull);
      expect(ici('ablutions-enfants-h', 6), isNull);
    });

    test('la page dite sur la carte est celle d aujourd hui', () {
      expect(
        _place(
          PartieLivre.ablutions,
          'ablutions-enfants-h@0a1b2c3d',
          5,
        ).numero(livre, editions: _editions),
        (page: 9, total: const ReglageLivre().plan(livre).dernier),
      );
      expect(
        _place(
          PartieLivre.ablutions,
          'ablutions-enfants-h@ffffffff',
          5,
        ).numero(livre, editions: _editions),
        isNull,
      );
    });

    test('la page retenue par une Classe aussi, dans chaque taille et chaque '
        'dessin', () {
      for (final AgeLivre age in AgeLivre.values) {
        for (final bool femme in <bool>[false, true]) {
          final SupportLivreClasse s = SupportLivreClasse(
            livre,
            ReglageLivre(age: age, femme: femme),
          );
          int? retenue(String garde, int page) =>
              s.pageRetenue(garde, page, editions: _editions);
          expect(retenue('adultes-f-lecture-0a1b', 5), 9);
          expect(retenue('enfants-h-4e5f', 2), 4);
          expect(retenue(s.version, 5), 5, reason: 'la meme edition');
          // La meme edition, dans un autre reglage : la meme page.
          expect(
            retenue(
              SupportLivreClasse.versionDe(
                livre,
                const ReglageLivre(age: AgeLivre.adolescents, lecture: true),
              ),
              5,
            ),
            5,
          );
        }
      }
    });
  });

  test('un livre dont le plan n a pas change garde ses numeros', () {
    const EditionsDAvant aucune =
        <PartieLivre, List<({Set<String> empreintes, List<int> pages})>>{};
    expect(ici('ablutions-enfants-h', 5, editions: aucune), 5);
    expect(ici('ablutions-enfants-h@0a1b2c3d', 5, editions: aucune), isNull);
  });

  test('un livre a lire se retrouve par sa lecon ou son verset, jamais par une '
      'table', () {
    const LivreClasse coran = LivreClasse.coran;
    const EditionsDAvant table =
        <PartieLivre, List<({Set<String> empreintes, List<int> pages})>>{
          PartieLivre.coran: <({Set<String> empreintes, List<int> pages})>[
            (empreintes: <String>{'0a1b2c3d'}, pages: <int>[8]),
          ],
        };
    for (final String pages in <String>['coran-enfants', 'x@0a1b2c3d']) {
      expect(
        _place(
          PartieLivre.coran,
          pages,
          1,
        ).pageDans(coran, _volet(coran), editions: table),
        isNull,
      );
    }
    expect(
      SupportLivreClasse(
        coran,
        const ReglageLivre(),
      ).pageRetenue('enfants-0000@coran.112.1.4', 137),
      isNull,
      reason: 'il faut lire le livre pour le dire',
    );
  });

  // Les vraies tables, le jour ou un livre en a une.
  for (final MapEntry<
        PartieLivre,
        List<({Set<String> empreintes, List<int> pages})>
      >
      e
      in pagesDAvant.entries) {
    test('${e.key.name} : aucun fichier d aujourd hui ne passe pour un ancien, '
        'et chaque ancienne page a la sienne', () {
      final LivreClasse l = LivreClasse.values.singleWhere(
        (LivreClasse x) => x.parties.contains(e.key),
      );
      for (final MapEntry<String, FichierLivre> f
          in fichiersLivresClasse.entries) {
        if (!f.key.startsWith('${e.key.name}-')) continue;
        final String empreinte = f.value.ressource!.empreinte;
        for (final int n in <int>[4, 8]) {
          expect(
            pageDAvant(e.key, empreinte.substring(0, n), 1),
            isNull,
            reason: '${f.key}, $n signes',
          );
        }
      }
      final VoletLivre v = _volet(l);
      for (final ({Set<String> empreintes, List<int> pages}) avant in e.value) {
        for (int page = 1; page <= avant.pages.length; page++) {
          for (final String garde in <String>[
            if (avant == e.value.first) '${e.key.name}-enfants-h',
            for (final String x in avant.empreintes)
              '${e.key.name}-enfants-h@$x',
          ]) {
            expect(
              _place(e.key, garde, page).pageDans(l, v),
              avant.pages[page - 1],
            );
          }
        }
      }
    });
  }
}
