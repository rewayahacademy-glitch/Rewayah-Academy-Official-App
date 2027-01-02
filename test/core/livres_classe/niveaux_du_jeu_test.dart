// Les niveaux du jeu des lettres : leur ordre, ce qui s'ouvre, et la promesse
// faite le 02/01/2027, apres « elle dit lam, jim, l'ecran affiche la avec
// fatha » : ce qui se dit est ce qui s'affiche.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/niveaux_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_lettres.dart';

final RegExp _voyelle = RegExp('[\u064b-\u0652\u0670\u06e1]');

void main() {
  test('d abord la lettre seule, puis chaque voyelle', () {
    expect(<MondeDuJeu>{
      for (final NiveauDuJeu n in niveauxDuJeu) n.monde,
    }, MondeDuJeu.values.toSet());
    // Aucun monde ne revient : ils se suivent.
    for (int i = 1; i < niveauxDuJeu.length; i++) {
      expect(
        niveauxDuJeu[i].monde.index,
        greaterThanOrEqualTo(niveauxDuJeu[i - 1].monde.index),
      );
    }
    for (final NiveauDuJeu n in MondeDuJeu.lettres.niveaux) {
      expect(n.montre.join(), isNot(matches(_voyelle)), reason: n.cle);
    }
    expect(<String>{
      for (final NiveauDuJeu n in MondeDuJeu.lettres.niveaux)
        if (n.genre == GenreDeNiveau.uneLettre) ...n.lettres,
    }, hasLength(28));
    expect(<String>{
      for (final NiveauDuJeu n in niveauxDuJeu) n.cle,
    }, hasLength(niveauxDuJeu.length));
  });

  test('un niveau s ouvre quand le precedent est fini', () {
    const AvanceeDuJeu debut = AvanceeDuJeu(<String>{});
    expect(niveauxDuJeu.where(debut.ouvert), <NiveauDuJeu>[niveauxDuJeu.first]);
    expect(debut.prochain, niveauxDuJeu.first);
    final AvanceeDuJeu un = AvanceeDuJeu(<String>{niveauxDuJeu.first.cle});
    expect(niveauxDuJeu.where(un.ouvert), niveauxDuJeu.take(2));
    expect(un.prochain, niveauxDuJeu[1]);
    expect(
      niveauxDuJeu.every(const AvanceeDuJeu(<String>{}, libre: true).ouvert),
      isTrue,
    );
    expect(
      AvanceeDuJeu(<String>{for (final NiveauDuJeu n in niveauxDuJeu) n.cle})
          .prochain,
      isNull,
    );
    expect(niveauxDuJeu.last.suivant, isNull);
  });

  test('chaque lecon que le livre fait jouer a son niveau', () {
    for (final String l in <String>{...lettresDuJeu.keys, ...leconsSuivantes}) {
      expect(NiveauDuJeu.deLaLecon(l), isNotNull, reason: l);
    }
    expect(NiveauDuJeu.deLaLecon(null), isNull);
    expect(NiveauDuJeu.deLaLecon('ouverture'), isNull);
  });

  test('aucune case n est vide, sauf celle de tout l alphabet', () {
    for (final NiveauDuJeu n in niveauxDuJeu) {
      expect(
        n.montre.isEmpty,
        n.genre == GenreDeNiveau.toutes,
        reason: n.cle,
      );
    }
  });

  test('ce qui se dit est ce qui s affiche, a chaque niveau', () {
    for (final NiveauDuJeu n in niveauxDuJeu) {
      final JeuDuChapitre jeu = jeuDeLaLecon(n.lecon, n.etape);
      if (jeu == JeuDuChapitre.points || n.genre == GenreDeNiveau.uneLettre) {
        continue;
      }
      for (int graine = 0; graine < 30; graine++) {
        final PartieLettres p = PartieLettres(
          n.lecon,
          hasard: math.Random(graine),
          etape: n.etape,
        );
        expect(p.jeu, jeu, reason: n.cle);
        expect(p.questions, isNotEmpty, reason: n.cle);
        for (final QuestionLettres q in p.questions) {
          if (jeu == JeuDuChapitre.ecouter) {
            // La voix dit le nom d'une lettre : l'ecran n'en montre pas la
            // syllabe, et la bonne reponse est cette lettre.
            expect(q.morceaux, <String>[q.lettre], reason: n.cle);
            expect(q.choix.join(), isNot(matches(_voyelle)), reason: n.cle);
            expect(
              q.choix.where((String c) => c == q.lettre),
              hasLength(1),
              reason: n.cle,
            );
          }
          if (jeu == JeuDuChapitre.signe) {
            // La question decrit le signe de la lecon : une seule reponse le
            // porte.
            expect(q.choix, hasLength(3), reason: n.cle);
            expect(
              q.choix.toSet(),
              hasLength(3),
              reason: '${n.cle} ${q.choix}',
            );
            expect(
              q.choix.where(
                (String c) =>
                    c == signesDuJeu[n.lecon]!.sur(sansVoyelle(_sujet(c))),
              ),
              <String>[q.morceaux.single],
              reason: '${n.cle} ${q.choix}',
            );
          }
        }
      }
    }
  });
}

/// La lettre qui porte le signe : la seconde quand une hamza precede.
String _sujet(String c) {
  final List<String> l = lettresDuMot(c);
  return l.length > 1 && l.first == 'أَ' ? l[1] : l.first;
}
