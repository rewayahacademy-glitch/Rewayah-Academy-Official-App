// Les fichiers des livres de classe : chaque ligne du catalogue dit la verite
// sur son fichier, une partie retenue n'a aucun fichier, et le texte du Coran y
// est celui du Mushaf de Medine, mot pour mot et signe pour signe.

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
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';

import '../../support/mushaf_15l.dart' show layoutMadina15DesTests;

String _chemin(RessourceLivre r) => 'web/${(r.source as SourceWeb).chemin}';

LivreLu _lire(String nom) => LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      File(_chemin(fichiersLivresClasse[nom]!.ressource!)).readAsBytesSync(),
    ),
  ) as Map<String, Object?>,
);

/// Tous les reglages qui changent un fichier.
Iterable<(LivreClasse, ReglageLivre)> _tous() sync* {
  for (final LivreClasse l in LivreClasse.values) {
    for (final AgeLivre a in AgeLivre.values) {
      yield (l, ReglageLivre(age: a));
      if (l.dessine) yield (l, ReglageLivre(age: a, femme: true));
    }
  }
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
        },
      );
    });

    // Le livre sautait des lettres nues aux versets : sa deuxieme partie etait
    // ecrite, et fermee (directeur, 24/12/2026).
    test('« Apprendre a lire » : ses quatre parties sont ouvertes, dans chaque '
        'taille, sans un trou dans les pages', () {
      for (final AgeLivre a in AgeLivre.values) {
        final PlanLivre plan = ReglageLivre(age: a).plan(LivreClasse.apprendre);
        expect(plan.ouverts.map((VoletLivre v) => v.partie), <PartieLivre>[
          PartieLivre.lettres,
          PartieLivre.voyelles,
          PartieLivre.lecture,
          PartieLivre.sourates,
        ]);
        expect(plan.pages, plan.dernier);
      }
    });

    // Une place gardee avant le 24/12/2026 dit un rang de l'ancien plan. La
    // table la mene a la lecon qui enseigne la meme chose ; sans elle, le
    // lecteur rouvrirait une autre lecon, celle du meme rang.
    test('une place gardee dans l ancien plan a sa lecon dans le nouveau', () {
      List<String?> codes(PartieLivre avant) => <String?>[
        for (final (PartieLivre p, int rang)
            in placesDuPlanDAvant[avant]!.values)
          _lire('${p.name}-enfants').chapitres('')[rang - 1].code,
      ];

      expect(placesDuPlanDAvant.keys, <PartieLivre>[
        PartieLivre.lettres,
        PartieLivre.lecture,
      ]);
      // Tous les rangs que l'ancien livre pouvait garder, sans un oubli.
      expect(placesDuPlanDAvant[PartieLivre.lettres]!.keys, <int>[
        for (int n = 1; n <= 25; n++) n,
      ]);
      expect(placesDuPlanDAvant[PartieLivre.lecture]!.keys, <int>[
        for (int n = 1; n <= 15; n++) n,
      ]);
      // Tout l'alphabet ; les lettres par leur nom ; la fatha.
      expect(codes(PartieLivre.lettres), <String>[
        'A',
        for (int n = 2; n <= 22; n++) 'L1',
        for (int n = 23; n <= 25; n++) 'L2',
      ]);
      // L'article ; les petites lettres ; les signes ; l'arret ; le lam du nom
      // d'Allah ; les phrases ; les passages.
      expect(codes(PartieLivre.lecture), <String>[
        for (int n = 1; n <= 3; n++) 'L26',
        'L15',
        for (int n = 5; n <= 6; n++) 'L45',
        for (int n = 7; n <= 9; n++) 'L38',
        for (int n = 10; n <= 12; n++) 'L43',
        'R10',
        for (int n = 14; n <= 15; n++) 'R8',
      ]);
      // Une place gardee par le livre d'aujourd'hui n'est jamais deplacee.
      expect(
        empreintesDuPlanDAvant.intersection(<String>{
          for (final FichierLivre f in fichiersLivresClasse.values)
            if (f.ressource != null) f.ressource!.empreinte.substring(0, 8),
        }),
        isEmpty,
      );
    });

    test('dans chaque livre, les pages se suivent d une partie a l autre', () {
      for (final (LivreClasse l, ReglageLivre r) in _tous()) {
        int suivante = 1;
        for (final VoletLivre v in r.plan(l).volets) {
          expect(v.etat.premier, suivante, reason: v.fichier);
          expect(v.etat.pages, greaterThan(0));
          suivante = v.etat.dernier + 1;
        }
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
        final FichierLivre? f = fichiersLivresClasse['${p.name}-enfants'];
        if (feuille.de(p).isEmpty) continue;
        expect(f?.ressource, isNotNull, reason: p.name);
        final Set<String> endroits = <String>{
          RemarqueEnseignant.partout,
          for (final ChapitreLivre c in _lire(
            '${p.name}-enfants',
          ).chapitres(''))
            c.code ?? '${c.numero}',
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
        for (final PageLue p in lu.pages('')) {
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

      test('les versets se suivent sans trou, ${age.name}', () {
        final LivreLu lu = _lire('coran-${age.name}');
        LieuLivre? avant;
        for (final PageLue p in lu.pages('')) {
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
