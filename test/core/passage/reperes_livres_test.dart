// Les reperes de nos livres sont ceux des pages : chaque page de chaque livre,
// dans les trois tailles, dit une lecon et des lignes qui existent, et aucune
// ligne ne manque. La table recopiee en base est la meme.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart'
    show pagesDAvant;
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/passage/reperes_livres.g.dart';

import '../../support/livres_du_site.dart';

LivreLu _lu(VoletLivre v) => LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      fichiersDuSite[(v.etat.ressource!.source as SourceWeb).chemin]!,
    ),
  ) as Map<String, Object?>,
);

void main() {
  for (final AgeLivre age in AgeLivre.values) {
    test('« Apprendre a lire », ${age.name} : chaque ligne de chaque page', () {
      final ReglageLivre reglage = ReglageLivre(age: age);
      final Map<String, Set<int>> vues = <String, Set<int>>{};
      final List<String> ordre = <String>[];
      for (final VoletLivre v in reglage.plan(LivreClasse.apprendre).ouverts) {
        final LivreLu lu = _lu(v);
        final List<String> codes = codesDesLecons[v.partie]!;
        expect(codes, hasLength(lu.chapitres('').length));
        for (int n = 1; n <= v.etat.pages; n++) {
          final LieuLivre l = lu.page('', n).lieu;
          final String code = codes[l.chapitre - 1];
          // Le code imprime dans la table du livre, quand il y en a un.
          final String? imprime = lu.chapitres('')[l.chapitre - 1].code;
          if (imprime != null) expect(imprime, code, reason: '$v page $n');
          if (ordre.lastOrNull != code) ordre.add(code);
          vues.putIfAbsent(code, () => <int>{}).addAll(<int>[
            for (int i = l.debut; i <= l.fin; i++) i,
          ]);
        }
      }
      final List<Repere> reperes =
          reperesDesLivres[LivreClasse.apprendre]!.values.last;
      // Le meme ordre que les pages, sans les annonces ni les fins de chapitre.
      expect(
        <String>[
          for (final String c in ordre)
            if (!RegExp(r'^(O|[CF]\d+)$').hasMatch(c)) c,
        ],
        <String>[for (final (String ou, _) in reperes) ou],
      );
      for (final (String ou, int rangs) in reperes) {
        if (rangs == 1 && vues[ou]!.length > 1) {
          // Il se prend entier : le tableau des lettres, un petit texte.
          expect(ou, matches(r'^(A|T\d+)$'));
          continue;
        }
        expect(vues[ou], <int>{for (int i = 1; i <= rangs; i++) i}, reason: ou);
      }
    });
  }

  for (final LivreClasse livre in LivreClasse.values.where(
    (LivreClasse l) => l.dessine,
  )) {
    test('${livre.name} : un repere par geste, sur sa page, a tout age', () {
      final PartieLivre partie = livre.parties.single;
      final List<String> codes = codesDesPages[partie]!;
      final List<String> moments = momentsDesPages[partie]!;
      final List<String> gestes = <String>[
        for (final (String ou, _) in reperesDesLivres[livre]!.values.last) ou,
      ];
      // L'ouverture, les annonces et les revisions comptent parmi les pages, pas
      // parmi les gestes : un travail deja donne s'ouvre sur la page d'avant,
      // la ou elle est aujourd'hui.
      expect(codes.where((String c) => c != sansGeste), gestes);
      final List<Repere> premiers = reperesDesLivres[livre]!.values.first;
      final List<int> pagesDAlors = pagesDAvant[partie]!.first.pages;
      expect(premiers, hasLength(pagesDAlors.length));
      for (final (int i, (String ou, _)) in premiers.indexed) {
        expect(codes[pagesDAlors[i] - 1], isNot(sansGeste), reason: ou);
        if (codes.contains(ou)) {
          expect(codes.indexOf(ou) + 1, pagesDAlors[i], reason: ou);
        }
      }
      expect(moments, hasLength(codes.length));
      expect(detailsDesPages[partie], hasLength(codes.length));
      for (final AgeLivre age in AgeLivre.values) {
        for (final bool femme in <bool>[false, true]) {
          final VoletLivre v = ReglageLivre(
            age: age,
            femme: femme,
          ).plan(livre).ouverts.single;
          final LivreLu lu = _lu(v);
          // Chaque page porte le titre que la table lui donne.
          expect(
            <String>[
              for (int n = 1; n <= v.etat.pages; n++)
                lu.chapitres('fr')[lu.page('fr', n).lieu.chapitre].titre,
            ],
            moments,
            reason: '${age.name}, femme $femme',
          );
        }
      }
    });
  }

  test('la table de la base est la meme', () {
    const Map<String, LivreClasse> familles = <String, LivreClasse>{
      'lire': LivreClasse.apprendre,
      'ablutions': LivreClasse.ablutions,
      'priere': LivreClasse.priere,
      'invocations': LivreClasse.invocations,
    };
    final List<String> lignes = File('tool/reperes_des_livres.csv')
        .readAsLinesSync();
    expect(lignes.first, 'famille,edition,ordre,ou,rangs');
    expect(lignes.skip(1).toList(), <String>[
      for (final MapEntry<String, LivreClasse> f in familles.entries)
        for (final MapEntry<int, List<Repere>> e
            in reperesDesLivres[f.value]!.entries)
          for (final (int i, (String ou, int rangs)) in e.value.indexed)
            '${f.key},${e.key},${i + 1},$ou,$rangs',
    ]);
    // Le juz 'Amma en grands mots a les reperes du Coran.
    expect(reperesDesLivres.containsKey(LivreClasse.coran), isFalse);
  });
}
