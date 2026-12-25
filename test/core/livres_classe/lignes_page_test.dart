// Ou est chaque ligne, chaque verset, sur chaque page de nos livres de lecture,
// dans les trois tailles : lu dans le dessin de la page, et compte contre ce que
// le livre numerote. Un repere de la table sans place sur sa page ne se
// marquerait pas.
import 'dart:convert' show jsonDecode, utf8;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/lignes_page.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/reperes_livres.g.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';

import '../../support/livres_du_site.dart';

void main() {
  for (final AgeLivre age in AgeLivre.values) {
    for (final LivreClasse livre in <LivreClasse>[
      LivreClasse.coran,
      LivreClasse.apprendre,
    ]) {
      test('${livre.name}, ${age.name} : chaque repere a sa place', () {
        final SuiteDeReperes suite = SuiteDeReperes.de(livre.ressourceId)!;
        final List<Borne> vus = <Borne>[];
        for (final VoletLivre volet in ReglageLivre(
          age: age,
        ).plan(livre).ouverts) {
          final SourceWeb source = volet.etat.ressource!.source as SourceWeb;
          final LivreLu lu = LivreLu.depuisJson(
            jsonDecode(utf8.decode(fichiersDuSite[source.chemin]!))
                as Map<String, Object?>,
          );
          for (final (int i, PageLue page) in lu.pages('').indexed) {
            final LieuLivre l = page.lieu;
            final String ou = lu.coran
                ? '${l.chapitre}'
                : codesDesLecons[volet.partie]![l.chapitre - 1];
            final String ici = '${volet.partie.name}, page ${i + 1}, $ou';
            if (suite.place(Borne(1, ou: ou)) == null) continue;
            final PageALire lire = PageALire.de(lu, '', page);
            final Rect papier = Offset.zero & Size(lu.largeur, lu.hauteur);
            if (lire.versets.isNotEmpty) {
              final int premier = souratesDesLecons[ou]?.$2 ?? 1;
              expect(
                <int>[for (final VersetLu v in lire.versets) v.numero],
                <int>[for (int v = l.debut; v <= l.fin; v++) v + premier - 1],
                reason: ici,
              );
              for (final VersetLu v in lire.versets) {
                expect(v.mots, isNotEmpty, reason: ici);
                expect(v.bandes, isNotEmpty, reason: ici);
                expect(v.couleur, greaterThanOrEqualTo(0), reason: ici);
                for (final Rect b in v.bandes) {
                  expect(papier.contains(b.center), isTrue, reason: ici);
                }
                final Borne repere = Borne(v.numero - premier + 1, ou: ou);
                // Un long verset, en grands mots, va parfois sur deux pages.
                if (vus.lastOrNull != repere) vus.add(repere);
              }
              continue;
            }
            expect(souratesDesLecons.containsKey(ou), isFalse, reason: ici);
            expect(lire.lignes, isNotEmpty, reason: ici);
            double bas = 0;
            for (final RRect r in lire.lignes) {
              expect(r.top, greaterThanOrEqualTo(bas - 1), reason: ici);
              expect(r.width, greaterThan(lu.largeur * 0.8), reason: ici);
              expect(r.bottom, lessThan(lu.hauteur), reason: ici);
              bas = r.bottom;
            }
            if (suite.reperes.contains((ou, 1))) {
              // Un petit texte, un tableau : il se prend entier, sur une page.
              vus.add(Borne(1, ou: ou));
              continue;
            }
            expect(lire.lignes, hasLength(l.fin - l.debut + 1), reason: ici);
            for (int n = l.debut; n <= l.fin; n++) {
              vus.add(Borne(n, ou: ou));
            }
          }
        }
        expect(vus, <Borne>[
          for (int i = 0; i < suite.longueur; i++) suite.a(i)!,
        ]);
      });
    }
  }
}
