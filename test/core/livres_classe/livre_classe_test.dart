// Le plan d'un livre (une partie pas encore ouverte se saute et garde ses
// numeros), le reglage garde sur l'appareil, et la lecture d'une page.

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/trace_svg.dart';

const RessourceLivre _fichier = RessourceLivre(
  id: 'essai',
  nature: NatureRessource.donnees,
  source: SourceWeb('livres/essai.json'),
  empreinte: '0123456789abcdef',
  taille: 1,
);

/// Trois parties : 1 a 10, 11 a 25 (fermee), 26 a 30.
const PlanLivre _plan = PlanLivre(<VoletLivre>[
  (
    partie: PartieLivre.lettres,
    fichier: 'a',
    etat: FichierLivre(premier: 1, pages: 10, ressource: _fichier),
  ),
  (
    partie: PartieLivre.voyelles,
    fichier: 'b',
    etat: FichierLivre(premier: 11, pages: 15),
  ),
  (
    partie: PartieLivre.lecture,
    fichier: 'c',
    etat: FichierLivre(premier: 26, pages: 5, ressource: _fichier),
  ),
]);

Map<String, Object?> _livre({Object? texte, Object? sombres}) =>
    <String, Object?>{
      'format': 1,
      'livre': 'coran',
      'l': 1000,
      'h': 1700,
      'polices': <String>['UthmanicHafs'],
      'couleurs': <String>['#FFFFFF', '#110E2080'],
      'sombres': ?sombres,
      'styles': <Object?>[
        <Object?>[40.5, 0, 400, 1],
      ],
      'traces': <String>['M0 0L10 0L10 10Z'],
      'formes': <Object?>[
        <Object?>[
          <Object?>['p', 0, 1, -1, 0],
        ],
      ],
      'chapitres': <Object?>[
        <Object?>[1, 1, 'الفاتحة', 'الفَاتِحة'],
      ],
      'versions': <String, Object?>{
        '': <String, Object?>{
          'pages': <Object?>[
            <String, Object?>{
              'l': <int>[1, 1, 3],
              'o': <Object?>[
                <Object?>['r', 0, 0, 1000, 1700, 0, 0, -1, 0],
                texte ?? <Object?>['t', 'يَوۡمِ', 500, 300, 0],
                <Object?>['f', 0, 10, 20, 2],
              ],
            },
            <String, Object?>{
              'l': <int>[1, 4, 7],
              'o': <Object?>[
                <Object?>['c', 5, 5, 3, 0, -1, 0],
              ],
            },
          ],
        },
      },
    };

void main() {
  group('le plan', () {
    test('une partie fermee compte dans les numeros, et se saute', () {
      expect(_plan.pages, 15);
      expect(_plan.premier, 1);
      expect(_plan.dernier, 30);
      expect(_plan.apres(10), 26);
      expect(_plan.avant(26), 10);
      expect(_plan.apres(9), 10);
      expect(_plan.avant(27), 26);
      expect(_plan.apres(30), isNull);
      expect(_plan.avant(1), isNull);
    });

    test('une page d une partie fermee mene a la premiere page d apres', () {
      expect(_plan.contient(12), isFalse);
      expect(_plan.contient(26), isTrue);
      expect(_plan.borner(12), 26);
      expect(_plan.borner(0), 1);
      expect(_plan.borner(400), 30);
      expect(_plan.voletDe(26).partie, PartieLivre.lecture);
      expect(_plan.voletDe(10).partie, PartieLivre.lettres);
    });

    test('le rang et le numero se repondent, page a page', () {
      for (int rang = 0; rang < _plan.pages; rang++) {
        expect(_plan.rang(_plan.numero(rang)), rang);
      }
      expect(_plan.numero(9), 10);
      expect(_plan.numero(10), 26);
      expect(_plan.numero(99), 30);
    });
  });

  group('les livres', () {
    test('un document de la Bibliotheque designe son livre', () {
      for (final LivreClasse l in LivreClasse.values) {
        expect(LivreClasse.deRessource(l.ressourceId), l);
        expect(LivreClasse.deRessource(l.ressourceId.toUpperCase()), l);
      }
      expect(
        LivreClasse.deRessource('c0a4a000-0000-4000-8000-0000000c0a4a'),
        isNull,
      );
      expect(
        LivreClasse.values.map((LivreClasse l) => l.ressourceId).toSet(),
        hasLength(LivreClasse.values.length),
      );
    });

    test('le reglage garde se relit ; une valeur abimee est ignoree', () {
      for (final AgeLivre a in AgeLivre.values) {
        for (final bool f in <bool>[true, false]) {
          for (final bool l in <bool>[true, false]) {
            final ReglageLivre r = ReglageLivre(age: a, femme: f, lecture: l);
            expect(ReglageLivre.depuis(r.garde), r);
          }
        }
      }
      expect(ReglageLivre.depuis(null), isNull);
      expect(ReglageLivre.depuis(''), isNull);
      expect(ReglageLivre.depuis('geants|0|0'), isNull);
      expect(ReglageLivre.depuis('adultes|0'), isNull);
    });
  });

  group('une page lue', () {
    test('ses ordres, son lieu, sa table, son texte', () {
      final LivreLu lu = LivreLu.depuisJson(_livre());
      final PageLue page = lu.page('', 1);
      expect(page.ordres, hasLength(3));
      expect(page.lieu.debut, 1);
      expect(page.lieu.fin, 3);
      expect(lu.texteDe(page), 'يَوۡمِ');
      expect(lu.couleurs[0], const Color(0xFFFFFFFF));
      expect(lu.couleurs[1], const Color(0x80110E20));
      expect(lu.chapitres('').single.numero, 1);
      // Hors du fichier : la page la plus proche, jamais une erreur.
      expect(lu.page('', 0), same(page));
      expect(lu.page('', 99).lieu.debut, 4);
      // Dans une autre taille, on retrouve le lieu.
      expect(lu.pageDe(const LieuLivre(1, 5, 5), ''), 2);
      expect(lu.pageDe(const LieuLivre(1, 2, 4), ''), 1);
      expect(lu.pageDe(const LieuLivre(9), ''), 1);
    });

    test('un trait allonge se dessine, et ne change jamais le texte', () {
      final LivreLu lu = LivreLu.depuisJson(
        _livre(
          texte: <Object?>[
            't',
            'ٱلۡيَوۡمِ',
            500,
            300,
            0,
            <Object?>[
              <Object?>[6, 3],
            ],
          ],
        ),
      );
      final OrdreTexte o = lu.page('', 1).ordres[1] as OrdreTexte;
      expect(o.texte, 'ٱلۡيَوۡمِ');
      expect(o.dessine.replaceAll('\u0640', ''), o.texte);
      expect('\u0640'.allMatches(o.dessine), hasLength(3));
      expect(lu.texteDe(lu.page('', 1)), 'ٱلۡيَوۡمِ');
    });

    test('sans page sombre ecrite, la page reste claire', () {
      final LivreLu claire = LivreLu.depuisJson(_livre());
      expect(claire.couleursDe(sombre: true), claire.couleurs);
      final LivreLu deux = LivreLu.depuisJson(
        _livre(sombres: <String>['#110E20', '#FFFFFF']),
      );
      expect(deux.couleursDe(sombre: true).first, const Color(0xFF110E20));
      expect(deux.couleursDe(sombre: false).first, const Color(0xFFFFFFFF));
    });

    test('un format inconnu ou un ordre inconnu est refuse', () {
      expect(
        () => LivreLu.depuisJson(<String, Object?>{'format': 2}),
        throwsFormatException,
      );
      expect(
        () => LivreLu.depuisJson(_livre(texte: <Object?>['z', 1])),
        throwsFormatException,
      );
    });
  });

  group('un trace', () {
    test('lignes, courbes, arcs, absolus et relatifs', () {
      expect(
        lireTrace('M10 10H20V30h-10z').getBounds(),
        const Rect.fromLTRB(10, 10, 20, 30),
      );
      expect(
        lireTrace('m10,10l10,0 0,20-10,0z').getBounds(),
        const Rect.fromLTRB(10, 10, 20, 30),
      );
      final Rect arc = lireTrace('M0 5A5 5 0 0 1 10 5').getBounds();
      expect(arc.width, closeTo(10, 0.1));
      expect(arc.height, closeTo(5, 0.1));
      final Rect courbe = lireTrace('M0 0C0 10 10 10 10 0S20-10 20 0')
          .getBounds();
      expect(courbe.left, closeTo(0, 0.01));
      expect(courbe.right, closeTo(20, 0.01));
    });

    test('nombres colles, exposants, plusieurs suites', () {
      expect(
        lireTrace('M.5.5L1e1 .5').getBounds(),
        const Rect.fromLTRB(0.5, 0.5, 10, 0.5),
      );
      expect(
        lireTrace('M0 0L1 1M5 5L6 6').getBounds(),
        const Rect.fromLTRB(0, 0, 6, 6),
      );
    });
  });
}
