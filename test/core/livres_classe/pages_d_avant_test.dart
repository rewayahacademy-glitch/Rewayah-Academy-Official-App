// Un livre dessine a recu son ouverture, ses annonces, ses revisions et sa
// pratique (directeur, 24/12/2026) : ses pages d'avant n'ont pas bouge entre
// elles, mais elles ont change de numero. La table `pagesDAvant` dit ou se lit
// maintenant chacune ; sans elle, une place gardee ouvrirait un autre geste.
// Ceci la relit sur les fichiers que l'application sert.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';

/// Le moment de chaque page, dans l'ordre, tel qu'il etait servi jusqu'au
/// 24/12/2026 : ecrit ici a part, sans rien lire de ce qui fait la table.
const Map<PartieLivre, List<String>> _avant = <PartieLivre, List<String>>{
  PartieLivre.ablutions: <String>[
    'Au début',
    'Les mains',
    'La bouche et le nez',
    'Le visage',
    'Les bras',
    'Les bras',
    'La tête',
    'Les oreilles',
    'Les pieds',
    'Les pieds',
    'À la fin',
    'À la fin',
    'À la fin',
    "Dans l'ordre",
  ],
  PartieLivre.priere: <String>[
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    "L'inclinaison",
    'Le redressement',
    'Le redressement',
    'La prosternation',
    "L'assise",
    'La prosternation',
    'La deuxième unité',
    'Le tachahhoud',
    'Le tachahhoud',
    'Le tachahhoud',
    'Le tachahhoud',
    "S'il reste des unités",
    'La dernière assise',
    'La dernière assise',
    'La dernière assise',
    'La dernière assise',
    'Le salut',
    'Le salut',
    'Les cinq prières',
  ],
  PartieLivre.invocations: <String>[
    'À table',
    'À table',
    'À table',
    'Avec les autres',
    'Avec les autres',
    'Avec les autres',
    'Avec les autres',
    'Avec les autres',
    'Au lever et au coucher',
    'Au lever et au coucher',
    'À la maison',
    'À la maison',
    'À la maison',
    'À la maison',
    'À la mosquée',
    'À la mosquée',
    'Dans le cœur',
    'Dans le cœur',
    'Dans le cœur',
  ],
};

/// Les pages servies du 25/12/2026 au 01/01/2027, avec le nom que chacune porte
/// aujourd'hui : l'ouverture s'appelle « Le livre » ; l'appel a la priere, le
/// matin et le soir, sont passes devant, et les parties se comptent apres eux.
const Map<PartieLivre, List<String>> _depuis = <PartieLivre, List<String>>{
  PartieLivre.ablutions: <String>[
    'Le livre',
    'Partie 1\u00a0: Du début au visage',
    'Au début',
    'Les mains',
    'La bouche et le nez',
    'Le visage',
    'Révision 1',
    'Partie 2\u00a0: Des bras aux pieds',
    'Les bras',
    'Les bras',
    'La tête',
    'Les oreilles',
    'Les pieds',
    'Les pieds',
    'Révision 2',
    'Partie 3\u00a0: Quand on a fini',
    'À la fin',
    'À la fin',
    'À la fin',
    'Révision 3',
    "Dans l'ordre",
    'La pratique complète',
  ],
  PartieLivre.priere: <String>[
    'Le livre',
    'Partie 2\u00a0: Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Debout',
    'Révision 2',
    "Partie 3\u00a0: S'incliner, se prosterner",
    "L'inclinaison",
    'Le redressement',
    'Le redressement',
    'La prosternation',
    "L'assise",
    'La prosternation',
    'La deuxième unité',
    'Révision 3',
    'Partie 4\u00a0: Le tachahhoud',
    'Le tachahhoud',
    'Le tachahhoud',
    'Le tachahhoud',
    'Le tachahhoud',
    "S'il reste des unités",
    'Révision 4',
    'Partie 5\u00a0: La fin de la prière',
    'La dernière assise',
    'La dernière assise',
    'La dernière assise',
    'La dernière assise',
    'Le salut',
    'Le salut',
    'Révision 5',
    'Les cinq prières',
    'La pratique complète',
  ],
  PartieLivre.invocations: <String>[
    'Le livre',
    'Partie 1\u00a0: À table',
    'À table',
    'À table',
    'À table',
    'Révision 1',
    'Partie 2\u00a0: Avec les autres',
    'Avec les autres',
    'Avec les autres',
    'Avec les autres',
    'Avec les autres',
    'Avec les autres',
    'Révision 2',
    'Partie 3\u00a0: À la maison',
    'Au lever et au coucher',
    'Au lever et au coucher',
    'À la maison',
    'À la maison',
    'À la maison',
    'À la maison',
    'Révision 3',
    'Partie 5\u00a0: À la mosquée et dehors',
    'À la mosquée',
    'À la mosquée',
    'Dans le cœur',
    'Dans le cœur',
    'Dans le cœur',
    'Révision 6',
    'La pratique complète',
  ],
};

/// Les six fichiers d'un livre dessine.
Iterable<(String, FichierLivre)> _fichiers(
  PartieLivre p,
) => <(String, FichierLivre)>[
  for (final MapEntry<String, FichierLivre> f in fichiersLivresClasse.entries)
    if (f.key.startsWith('${p.name}-')) (f.key, f.value),
];

LivreLu _lire(FichierLivre f) => LivreLu.depuisJson(
  jsonDecode(
    File('web/${(f.ressource!.source as SourceWeb).chemin}').readAsStringSync(),
  ) as Map<String, Object?>,
);

void main() {
  for (final PartieLivre p in _avant.keys) {
    test('${p.name} : deux editions d avant', () {
      expect(pagesDAvant[p], hasLength(2));
    });

    for (final (int n, List<String> avant) in <List<String>>[
      _avant[p]!,
      _depuis[p]!,
    ].indexed) {
      final ({Set<String> empreintes, List<int> pages}) table =
          pagesDAvant[p]![n];
      final String quoi = '${p.name}, edition ${n + 1}';

      test('$quoi : chaque page d avant se lit la ou la table le dit, aux '
          'trois tailles, pour chaque personne, avec et sans la lecture', () {
        expect(table.pages, hasLength(avant.length));
        expect(_fichiers(p), hasLength(6));
        for (final (String nom, FichierLivre f) in _fichiers(p)) {
          final LivreLu lu = _lire(f);
          for (final String v in const <String>['fr', 'fr-lecture']) {
            final List<PageLue> pages = lu.pages(v);
            final List<ChapitreLivre> chapitres = lu.chapitres(v);
            String moment(int page) =>
                chapitres[pages[page - 1].lieu.chapitre].titre;
            expect(
              <String>[for (final int n in table.pages) moment(n)],
              avant,
              reason: '$nom, $v',
            );
          }
        }
      });

      test('$quoi : deux pages d avant ne se lisent pas a la meme page', () {
        expect(table.pages.toSet(), hasLength(table.pages.length));
      });

      test('$quoi : une place d aujourd hui ne passe jamais pour une place '
          'd avant', () {
        expect(table.empreintes, hasLength(6));
        // Une place garde huit caracteres de l'empreinte ; une classe, quatre.
        final Set<String> quatre = <String>{
          for (final String e in table.empreintes) e.substring(0, 4),
        };
        for (final String e in table.empreintes) {
          expect(e, matches(RegExp(r'^[0-9a-f]{8}$')));
        }
        for (final (String nom, FichierLivre f) in _fichiers(p)) {
          expect(
            quatre,
            isNot(contains(f.ressource!.empreinte.substring(0, 4))),
            reason: nom,
          );
        }
      });
    }
  }
}
