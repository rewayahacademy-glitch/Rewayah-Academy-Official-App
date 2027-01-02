// Le jeu d'une lettre : rien ne manque a aucune des vingt-huit.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/bouches_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_une_lettre.dart';
import 'package:rewayah_academy/core/livres_classe/traits_des_lettres.g.dart';
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu.g.dart';

void main() {
  final List<String> lettres = etapesDeLAlphabet.join().split('');

  test('vingt-huit lettres, chacune avec ses six etapes', () {
    expect(lettres.toSet(), hasLength(28));
    for (final String l in lettres) {
      expect(formesDesLettres, contains(l));
      expect(traitsDesLettres[l], isNotEmpty, reason: 'le trace de $l');
      expect(lettresDites, contains(l), reason: 'le nom de $l se dit');
      expect(lieuDe(l), isNot(LieuDeLettre.repos), reason: 'sa bouche');
      for (int graine = 0; graine < 20; graine++) {
        final PartieUneLettre p = PartieUneLettre(
          l,
          hasard: math.Random(graine),
        );
        expect(
          p.questions.map((QuestionDeLettre q) => q.etape).toSet(),
          EtapeLettre.values.toSet(),
        );
        // Dans l'ordre : on ne revient pas en arriere.
        int avant = 0;
        for (final QuestionDeLettre q in p.questions) {
          expect(q.etape.index, greaterThanOrEqualTo(avant));
          avant = q.etape.index;
          expect(q.bons, isNotEmpty);
          expect(q.bons.every((int i) => i < q.choix.length), isTrue);
        }
        final Iterable<QuestionDeLettre> son = p.questions.where(
          (QuestionDeLettre q) => q.genre == GenreQuestion.ouiNon,
        );
        expect(son.any((QuestionDeLettre q) => q.entendue == l), isTrue);
        expect(son.any((QuestionDeLettre q) => q.entendue != l), isTrue);
        // Une reponse fausse n'est jamais, a l'oeil, la bonne.
        for (final QuestionDeLettre q in p.questions.where(
          (QuestionDeLettre q) => q.genre == GenreQuestion.trouver,
        )) {
          for (int i = 0; i < q.choix.length; i++) {
            expect(q.choix[i].contains(l), q.bons.contains(i));
          }
        }
      }
    }
  });

  test('ses formes : trois places, ou deux si elle ne donne pas la main', () {
    for (final String l in lettres) {
      final Set<PlaceDansLeMot> places = <PlaceDansLeMot>{
        for (final QuestionDeLettre q in PartieUneLettre(
          l,
          hasard: math.Random(1),
        ).questions)
          ?q.place,
      };
      expect(
        places,
        sansSuite.contains(l)
            ? <PlaceDansLeMot>{PlaceDansLeMot.debut, PlaceDansLeMot.attachee}
            : <PlaceDansLeMot>{
                PlaceDansLeMot.debut,
                PlaceDansLeMot.milieu,
                PlaceDansLeMot.fin,
              },
      );
    }
  });

  test('ses mots : elle y est, au debut, dedans, a la fin ; leur sens ecrit ; '
      'aucun mot sacre', () async {
    final List<Traductions> langues = <Traductions>[
      for (final AppLocale l in AppLocale.values) await l.build(),
    ];
    final RegExp marques = RegExp('[\u064b-\u0652\u0670]');
    for (final String l in lettres) {
      final List<String> mots = motsDesLettres[l]!;
      expect(mots, hasLength(3));
      final List<String> nus = <String>[
        for (final String m in mots) m.replaceAll(marques, ''),
      ];
      expect(nus[0], startsWith(l == 'ا' ? 'ا' : l));
      final int dedans = nus[1].indexOf(l);
      expect(dedans, inExclusiveRange(0, nus[1].length - 1), reason: nus[1]);
      expect(nus[2], endsWith(l), reason: nus[2]);
      for (final String m in mots) {
        expect(marques.hasMatch(m), isTrue, reason: '$m, ses voyelles');
        expect(m, isNot(matches(RegExp('الله|اللّه|رَبّ|صَلَا|قُرْآن'))));
        for (final Traductions langue in langues) {
          expect(
            langue.livresClasse.uneLettre.sens[m],
            isNotEmpty,
            reason: '$m en ${langue.$meta.locale.languageCode}',
          );
        }
      }
    }
  });
}
