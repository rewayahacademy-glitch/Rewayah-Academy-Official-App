// Les deux autres jeux du chapitre 1 d'« Apprendre a lire » (directeur,
// 31/12/2026 : « une vraie strategie de jeu [...] juste l'apprentissage du
// debut ») : ecouter une lettre et la toucher ; remettre les lettres d'un mot
// dans l'ordre. Ici, ce qu'on demande et ce qui est juste ; rien ne se dessine.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'lettres_du_jeu.dart' show JeuDuChapitre, jeuDeLaLecon;

/// La lecon « la lettre dans le mot » : on y remet les trois formes d'une lettre
/// dans l'ordre, pas un mot.
const String leconDesFormes = 'L2';

/// Ce qu'on demande une fois, avec ses reponses.
@immutable
class QuestionLettres {
  /// Cree la question.
  const QuestionLettres({
    required this.manche,
    required this.morceaux,
    required this.choix,
    this.modele = true,
    this.lie = '',
  });

  /// La manche (0, 1, 2) : une fenetre du phare.
  final int manche;

  /// Ce qu'il faut toucher, dans l'ordre de la lecture. Une seule lettre quand on
  /// ecoute ; les lettres d'un mot, ou les mots d'une phrase, sinon.
  final List<String> morceaux;

  /// Ce qui est propose, melange.
  final List<String> choix;

  /// Vrai : le mot reste ecrit pendant qu'on cherche. Faux : on l'a lu, il s'en
  /// va, et on le refait de memoire.
  final bool modele;

  /// Ce qui se met entre deux morceaux : rien dans un mot, une espace ailleurs.
  final String lie;

  /// Le mot, ou la phrase, en entier.
  String get entier => morceaux.join(lie);

  /// La lettre a entendre, sans sa voyelle : la voix dit son nom.
  String get lettre => sansVoyelle(morceaux.first);
}

/// Une lettre sans fatha, kasra ni damma ; l'alif a hamza se nomme alif.
String sansVoyelle(String signe) {
  final String s = signe.replaceAll(RegExp('[\u064b-\u0652\u200d]'), '');
  return s == 'أ' || s == 'إ' ? 'ا' : s;
}

/// Un mot, lettre par lettre : chaque lettre garde sa voyelle.
List<String> lettresDuMot(String mot) =>
    RegExp('[\u0621-\u064a][\u064b-\u0652]*')
        .allMatches(mot)
        .map((RegExpMatch m) => m.group(0)!)
        .toList();

/// Ce que chaque lecon met en jeu. Rien n'y est invente : tout est ecrit sur ses
/// pages, un essai l'y cherche. Aucun verset, aucune invocation. Le ya seul ou en
/// fin de mot n'y est pas : la police du Coran l'ecrit sans ses points, et l'eleve
/// vient d'apprendre qu'il en a deux.
const Map<String, String> contenuDuJeu = <String, String>{
  // Les noms des lettres.
  'L1': 'ا ب ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل م ن ه و',
  // Les memes, avec la voyelle de la lecon.
  'L4': 'أَ بَ تَ ثَ جَ حَ خَ دَ ذَ رَ زَ سَ شَ صَ ضَ طَ ظَ عَ غَ فَ قَ كَ لَ مَ نَ هَ وَ',
  'L7': 'إِ بِ تِ ثِ جِ حِ خِ دِ ذِ رِ زِ سِ شِ صِ ضِ طِ عِ ظِ فِ غِ قِ لِ كِ مِ نِ هِ وِ',
  'L10': 'أُ بُ تُ ثُ جُ حُ خُ دُ ذُ رُ زُ سُ شُ صُ ضُ طُ عُ ظُ فُ غُ قُ لُ كُ مُ نُ هُ وُ',
  // Une lettre au debut, au milieu, a la fin.
  'L2': 'ب‍ ‍ب‍ ‍ب|ج‍ ‍ج‍ ‍ج|س‍ ‍س‍ ‍س|ص‍ ‍ص‍ ‍ص|ط‍ ‍ط‍ ‍ط|ع‍ ‍ع‍ ‍ع|ف‍ ‍ف‍ ‍ف|ق‍ ‍ق‍ ‍ق|ك‍ ‍ك‍ ‍ك|ل‍ ‍ل‍ ‍ل|م‍ ‍م‍ ‍م|ن‍ ‍ن‍ ‍ن|ه‍ ‍ه‍ ‍ه',
  // Des mots.
  'L5': 'فَتَحَ|جَمَعَ|خَلَقَ|جَعَلَ|ذَهَبَ|رَجَعَ|دَخَلَ|كَتَبَ|صَبَرَ|شَكَرَ|أَخَذَ|وَعَدَ|حَضَرَ|نَزَلَ|نَظَرَ|سَأَلَ',
  'L8': 'عَلِمَ|عَمِلَ|سَمِعَ|شَهِدَ|شَرِبَ|فَرِحَ|حَفِظَ',
  'L11':
      'كُتِبَ|خُلِقَ|وُلِدَ|ذُكِرَ|يَعِدُ|رُسُلُ|سُبُلَ|مَعَهُ|تَجِدُ|يَصِلُ',
  // Des phrases.
  'L6': 'كَتَبَ وَقَرَأَ|ذَهَبَ وَرَجَعَ|زَرَعَ وَحَصَدَ|طَبَخَ وَأَكَلَ|جَلَسَ مَعَكَ',
  'L9': 'سَمِعَ وَفَهِمَ|رَكِبَ وَنَزَلَ|لَعِبَ وَتَعِبَ|كَتَبَ بِيَدِهِ|ضَحِكَ مَعَكَ',
  'R1': 'قَلَمُكَ مَعَكَ|غَسَلَ يَدَهُ وَأَكَلَ|رَكِبَ جَمَلَهُ وَذَهَبَ|وَضَعَ وَلَدُكَ كُتُبَهُ|قَطَفَ ثَمَرَةَ شَجَرَتِهِ|تَجِدُ سَمَرُ قَلَمَكَ|تَصِلُ هِبَةُ مَعَكَ',
};

/// Les lettres qu'on confond a l'oeil, puis a l'oreille.
const List<String> _aLOeil = <String>['بتث', 'جحخ', 'دذر', 'سشص', 'طظض', 'فقغ'];
const List<String> _aLOreille = <String>['حهخ', 'تطث', 'سصش', 'دضذ', 'قكغ'];

/// Combien de manches, et combien de questions dans chacune.
const int manchesDuJeu = 3;

/// Une partie d'« Ecouter » ou de « Assembler » : trois manches, une fenetre
/// chacune. Une question manquee revient a la fin de sa manche. Ni chronometre,
/// ni points : ce qui a demande de l'aide se note « A renforcer ».
class PartieLettres {
  /// Cree une partie de la lecon [lecon].
  PartieLettres(this.lecon, {math.Random? hasard})
    : jeu = jeuDeLaLecon(lecon),
      _hasard = hasard ?? math.Random() {
    _file.addAll(jeu == JeuDuChapitre.ecouter ? _aEcouter() : _aAssembler());
    total = _file.length;
  }

  /// Le code de la lecon.
  final String lecon;

  /// Le jeu qu'elle demande.
  final JeuDuChapitre jeu;

  final math.Random _hasard;

  /// Combien de questions, sans celles qui reviennent.
  late final int total;

  final List<QuestionLettres> _file = <QuestionLettres>[];
  final Set<String> _manquees = <String>{};
  final Map<int, List<QuestionLettres>> _faites =
      <int, List<QuestionLettres>>{};
  int _rang = 0;
  int _place = 0;
  int _erreurs = 0;

  /// La question ; `null` : la partie est finie.
  QuestionLettres? get question => _rang < _file.length ? _file[_rang] : null;

  /// Le rang de la question, depuis zero.
  int get rang => _rang;

  /// Combien de questions sont derriere, de 0 a 1.
  double get avance => _rang / _file.length;

  /// Combien de morceaux sont deja a leur place.
  int get place => _place;

  /// Combien d'erreurs sur ce qu'on cherche maintenant.
  int get erreurs => _erreurs;

  /// Vrai quand on a commence sans avoir fini : la partie se reprend la.
  bool get enCours => question != null && (_rang > 0 || _place > 0);

  /// L'eleve touche [morceau] : vrai si c'est lui.
  bool toucher(String morceau) {
    final QuestionLettres q = question!;
    if (q.morceaux[_place] != morceau) {
      _erreurs++;
      _manquees.add(q.entier);
      return false;
    }
    _place++;
    _erreurs = 0;
    return true;
  }

  /// Vrai quand la question est entiere.
  bool get entiere => _place >= question!.morceaux.length;

  /// Passe a la suivante. Une question manquee revient une fois, a la fin de sa
  /// manche.
  void suivante() {
    final QuestionLettres q = question!;
    final List<QuestionLettres> faites = _faites[q.manche] ??=
        <QuestionLettres>[];
    final bool revenue = faites.any(
      (QuestionLettres f) => f.entier == q.entier,
    );
    if (!revenue) faites.add(q);
    if (!revenue && _manquees.contains(q.entier)) {
      int fin = _file.lastIndexWhere(
        (QuestionLettres x) => x.manche == q.manche,
      );
      if (fin < _rang) fin = _rang;
      _file.insert(fin + 1, q);
    }
    _rang++;
    _place = 0;
    _erreurs = 0;
  }

  /// Ce qui a demande de l'aide, dans l'ordre ou on l'a vu.
  List<String> get aRenforcer => <String>[
    for (int m = 0; m < manchesDuJeu; m++)
      for (final QuestionLettres q in _faites[m] ?? const <QuestionLettres>[])
        if (_manquees.contains(q.entier)) q.entier,
  ];

  /// Une ligne par manche : ce qu'on y montre, et si tout y etait su. Ce qui est
  /// a renforcer passe devant.
  List<({String montre, bool sue})> get bilan => <({String montre, bool sue})>[
    for (int m = 0; m < manchesDuJeu; m++)
      if (_faites[m] case final List<QuestionLettres> f)
        (
          montre: f
              .firstWhere(
                (QuestionLettres q) => _manquees.contains(q.entier),
                orElse: () => f.last,
              )
              .entier,
          sue: !f.any((QuestionLettres q) => _manquees.contains(q.entier)),
        ),
  ];

  // ───────── Ce qu'on demande ─────────

  List<T> _melange<T>(Iterable<T> l) => l.toList()..shuffle(_hasard);

  /// Trois fois trois lettres : loin l'une de l'autre, puis celles qu'on confond a
  /// l'oeil, puis a l'oreille. Chacune se demande une fois.
  List<QuestionLettres> _aEcouter() {
    final Map<String, String> signes = <String, String>{
      for (final String s in contenuDuJeu[lecon]!.split(' ')) sansVoyelle(s): s,
    };
    final Set<String> vues = <String>{};
    // Trois lettres de trois familles : aucune ne se confond.
    List<String> loin() {
      final List<String> pris = <String>[];
      for (final String l in _melange(signes.keys)) {
        final bool proche = <String>[
          ..._aLOeil,
          ..._aLOreille,
        ].any((String f) => f.contains(l) && pris.any(f.contains));
        if (!vues.contains(l) && !proche) pris.add(l);
        if (pris.length == 3) break;
      }
      return pris;
    }

    List<String> famille(List<String> f) => _melange(f)
        .map((String x) => x.split(''))
        .firstWhere(
          (List<String> x) =>
              x.every((String l) => signes.containsKey(l) && !vues.contains(l)),
          orElse: loin,
        );
    final List<QuestionLettres> file = <QuestionLettres>[];
    for (int m = manchesDuJeu - 1; m >= 0; m--) {
      final List<String> trio = famille(switch (m) {
        2 => _aLOreille,
        1 => _aLOeil,
        _ => const <String>[],
      });
      vues.addAll(trio);
      file.insertAll(0, <QuestionLettres>[
        for (final String l in _melange(trio))
          QuestionLettres(
            manche: m,
            morceaux: <String>[signes[l]!],
            choix: _melange(trio.map((String x) => signes[x]!)),
          ),
      ]);
    }
    return file;
  }

  /// Deux mots par manche. A la derniere, le mot se lit, puis s'en va ; une phrase
  /// aussi, et deux mots d'une autre s'y melent.
  List<QuestionLettres> _aAssembler() {
    final List<String> tout = contenuDuJeu[lecon]!.split('|');
    final bool formes = lecon == leconDesFormes;
    final bool phrases = !formes && tout.first.contains(' ');
    final List<String> pris = _melange(tout)
        .take(math.min(tout.length, 2 * manchesDuJeu))
        .toList();
    // Les plus courts d'abord.
    if (!formes) {
      pris.sort((String a, String b) => a.length.compareTo(b.length));
    }
    return <QuestionLettres>[
      for (final (int i, String mot) in pris.indexed)
        () {
          final int manche = i * manchesDuJeu ~/ pris.length;
          final List<String> morceaux = formes || phrases
              ? mot.split(' ')
              : lettresDuMot(mot);
          final List<String> autres = phrases
              ? _melange(
                  tout
                      .where((String x) => x != mot)
                      .expand((String x) => x.split(' '))
                      .where((String x) => !morceaux.contains(x))
                      .toSet(),
                ).take(math.max(0, 4 - morceaux.length)).toList()
              : const <String>[];
          List<String> choix = _melange(<String>[...morceaux, ...autres]);
          for (int k = 0; k < 9 && listEquals(choix, morceaux); k++) {
            choix = _melange(choix);
          }
          return QuestionLettres(
            manche: manche,
            morceaux: morceaux,
            choix: choix,
            modele: !phrases && manche < manchesDuJeu - 1,
            lie: formes || phrases ? ' ' : '',
          );
        }(),
    ];
  }
}
