// Comment un passage se dit : jamais « 78:6 », jamais « L12 », dans les trois
// langues de l'application.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/reperes_livres.g.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/features/passage/mots_du_passage.dart';

Passage _p(String support, Borne debut, [Borne? fin, int? edition]) =>
    Passage(support: support, edition: edition, debut: debut, fin: fin);

Borne _b(String ou, int rang) => Borne(rang, ou: ou);

/// Sans les marques invisibles qui tiennent un nom dans le sens de sa langue.
String _nu(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

void main() {
  final String lire = LivreClasse.apprendre.ressourceId;
  final String ablutions = LivreClasse.ablutions.ressourceId;
  final String priere = LivreClasse.priere.ressourceId;

  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('en francais', () {
    final Map<Passage, (String, String, String)>
    dits = <Passage, (String, String, String)>{
      _p(supportCoran, _b('78', 6), _b('78', 16)): (
        "Sourate An-Naba', versets 6 à 16",
        "Sourate An-Naba'",
        'versets 6 à 16',
      ),
      _p(supportCoran, _b('112', 1), _b('112', 1)): (
        'Sourate Al-Ikhlâs, verset 1',
        'Sourate Al-Ikhlâs',
        'verset 1',
      ),
      _p(lire, _b('L12', 3), _b('L12', 6)): (
        'Leçon 12, lignes 3 à 6',
        'Leçon 12',
        'lignes 3 à 6',
      ),
      _p(lire, _b('R3', 2), _b('R3', 2)): (
        'Révision 3, ligne 2',
        'Révision 3',
        'ligne 2',
      ),
      // Dans la premiere edition du livre, une lecon apprenait une sourate et
      // comptait ses versets : la lecon 60 commence au septieme.
      _p(lire, _b('L60', 1), _b('L60', 5), 1): (
        "Sourate Al-'Âdiyât, versets 7 à 11",
        "Sourate Al-'Âdiyât",
        'versets 7 à 11',
      ),
      _p(lire, _b('T1', 1), _b('T1', 1)): (
        'Texte à lire : Notre maison',
        'Texte à lire : Notre maison',
        '',
      ),
      _p(lire, _b('A', 1), _b('A', 1)): (
        "Tout l'alphabet",
        "Tout l'alphabet",
        '',
      ),
      _p(ablutions, _b('mains', 1), _b('mains', 1)): (
        'Les mains',
        'Les mains',
        '',
      ),
      _p('un-document', const Borne(2), const Borne(5)): (
        'Pages 2 à 5',
        '',
        'pages 2 à 5',
      ),
    };
    dits.forEach((Passage p, (String, String, String) attendu) {
      expect(_nu(p.enMots).replaceAll('\u00a0', ' '), attendu.$1);
      expect(_nu(p.lieuEnMots).replaceAll('\u00a0', ' '), attendu.$2);
      expect(_nu(p.plageEnMots), attendu.$3);
    });
  });

  test('d une sourate, d une lecon ou d un geste a l autre', () {
    final Passage coran = _p(supportCoran, _b('78', 38), _b('79', 5));
    expect(
      coran.enMots,
      "Sourate An-Naba', verset 38 jusqu'à sourate An-Nâzi'ât, verset 5",
    );
    expect(coran.lieuEnMots, 'Le Coran');
    final Passage lecons = _p(lire, _b('L12', 8), _b('L13', 2));
    expect(lecons.enMots, "Leçon 12, ligne 8, jusqu'à Leçon 13, ligne 2");
    expect(lecons.lieuEnMots, 'Apprendre à lire');
    final Passage gestes = _p(ablutions, _b('mains', 1), _b('visage', 1));
    expect(gestes.enMots, "Les mains, jusqu'à Le visage");
    expect(gestes.lieuEnMots, 'Les ablutions');
    // Deux pages d'un meme moment : le moment.
    expect(
      _p(priere, _b('ouverture-1', 1), _b('ouverture-2', 1)).enMots,
      'Debout',
    );
  });

  test('un bout, dans la bulle au-dessus du doigt', () {
    final Passage p = _p(supportCoran, _b('78', 6), _b('78', 16));
    expect(p.borneEnMots(_b('78', 6)), 'verset 6');
    expect(p.enVersets, isTrue);
    final Passage l = _p(lire, _b('L12', 3), _b('L12', 6));
    expect(l.borneEnMots(_b('L12', 6)), 'ligne 6');
    expect(l.enVersets, isFalse);
    // La lecon 60 n'apprenait une sourate que dans la premiere edition.
    expect(l.borneEnMots(_b('L60', 1)), 'ligne 1');
    final Passage avant = _p(lire, _b('L60', 1), _b('L60', 5), 1);
    expect(avant.borneEnMots(_b('L60', 1)), 'verset 7');
    expect(avant.enVersets, isTrue);
  });

  test('en anglais et en arabe, aucun code et aucun mot francais', () async {
    for (final (AppLocale langue, String attendu) in <(AppLocale, String)>[
      (AppLocale.en, "Surah An-Naba', verses 6 to 16"),
      (AppLocale.ar, 'سورة النبإ، الآيات 6 إلى 16'),
    ]) {
      await LocaleSettings.setLocale(langue);
      expect(
        _nu(_p(supportCoran, _b('78', 6), _b('78', 16)).enMots),
        attendu,
        reason: langue.languageCode,
      );
      final String lecon = _nu(_p(lire, _b('L12', 3), _b('L12', 6)).enMots);
      expect(lecon, contains('12'));
      expect(lecon, isNot(contains('L12')));
      expect(lecon, isNot(contains('ligne')));
    }
  });

  test('chaque repere de chaque livre se dit', () {
    for (final MapEntry<LivreClasse, Map<int, List<Repere>>> l
        in reperesDesLivres.entries) {
      for (final (String ou, int rangs) in l.value.values.last) {
        final Passage p = _p(l.key.ressourceId, _b(ou, 1), _b(ou, rangs));
        expect(p.enMots, isNotEmpty, reason: '${l.key.name} $ou');
        expect(p.enMots, isNot(matches(RegExp(r'\b[A-Z]\d+\b'))), reason: ou);
      }
    }
  });
}
