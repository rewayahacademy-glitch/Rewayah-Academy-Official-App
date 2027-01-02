// Les deux autres jeux du chapitre 1 d'« Apprendre a lire » (directeur,
// 31/12/2026 : « une vraie strategie de jeu [...] juste l'apprentissage du
// debut ») : ecouter une lettre et la toucher ; remettre les lettres d'un mot
// dans l'ordre. Ici, ce qu'on demande et ce qui est juste ; rien ne se dessine.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'lettres_du_jeu.dart' show JeuDuChapitre, etapesDuJeu, jeuDeLaLecon;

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
/// pages, un essai l'y cherche ; la lecon 2 montre une lettre par dessin, le jeu
/// y ajoute ses soeurs (ت et ث avec ب). Aucun verset, aucune invocation.
const Map<String, String> contenuDuJeu = <String, String>{
  // Les noms des lettres.
  'L1': 'ا ب ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل م ن ه و ي',
  // Les memes, avec la voyelle de la lecon.
  'L4': 'أَ بَ تَ ثَ جَ حَ خَ دَ ذَ رَ زَ سَ شَ صَ ضَ طَ ظَ عَ غَ فَ قَ كَ لَ مَ نَ هَ وَ يَ',
  'L7': 'إِ بِ تِ ثِ جِ حِ خِ دِ ذِ رِ زِ سِ شِ صِ ضِ طِ عِ ظِ فِ غِ قِ لِ كِ مِ نِ هِ وِ يِ',
  'L10': 'أُ بُ تُ ثُ جُ حُ خُ دُ ذُ رُ زُ سُ شُ صُ ضُ طُ عُ ظُ فُ غُ قُ لُ كُ مُ نُ هُ وُ يُ',
  // Une lettre au debut, au milieu, a la fin ; six ne s'attachent pas a la
  // suivante : seule, puis attachee.
  'L2': 'ا ‍ا|ب‍ ‍ب‍ ‍ب|ت‍ ‍ت‍ ‍ت|ث‍ ‍ث‍ ‍ث|ج‍ ‍ج‍ ‍ج|ح‍ ‍ح‍ ‍ح|خ‍ ‍خ‍ ‍خ|د ‍د|ذ ‍ذ|ر ‍ر|ز ‍ز|س‍ ‍س‍ ‍س|ش‍ ‍ش‍ ‍ش|ص‍ ‍ص‍ ‍ص|ض‍ ‍ض‍ ‍ض|ط‍ ‍ط‍ ‍ط|ظ‍ ‍ظ‍ ‍ظ|ع‍ ‍ع‍ ‍ع|غ‍ ‍غ‍ ‍غ|ف‍ ‍ف‍ ‍ف|ق‍ ‍ق‍ ‍ق|ك‍ ‍ك‍ ‍ك|ل‍ ‍ل‍ ‍ل|م‍ ‍م‍ ‍م|ن‍ ‍ن‍ ‍ن|ه‍ ‍ه‍ ‍ه|و ‍و|ي‍ ‍ي‍ ‍ي',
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

/// Celles qui se ressemblent, et celles qui sonnent presque pareil, pour choisir
/// de bonnes fausses reponses a une etape.
const List<String> _soeurs = <String>[
  'بتثن',
  'نيبت',
  'جحخ',
  'دذرزو',
  'سشصض',
  'صضطظ',
  'عغ',
  'فقغو',
  'كل',
  'مه',
];
const List<String> _cousines = <String>[
  'حهخع',
  'تطدث',
  'سصشث',
  'دضذ',
  'قكغ',
  'ظذز',
  'اع',
];

/// Combien de manches, et combien de questions dans chacune.
const int manchesDuJeu = 3;

/// Une partie d'« Ecouter » ou de « Assembler » : trois manches, une fenetre
/// chacune. Une question manquee revient a la fin de sa manche. Ni chronometre,
/// ni points : ce qui a demande de l'aide se note « A renforcer ».
class PartieLettres {
  /// Cree une partie de la lecon [lecon], a cette [etape] ([etapesDuJeu]) ;
  /// `null`, ou la derniere : tout se melange. [aRevoir] : les lettres qui
  /// avaient demande de l'aide la fois d'avant ; elles reviennent.
  PartieLettres(
    this.lecon, {
    math.Random? hasard,
    this.etape,
    Iterable<String> aRevoir = const <String>[],
  }) : jeu = jeuDeLaLecon(lecon),
       _hasard = hasard ?? math.Random() {
    final List<String> etapes = etapesDuJeu(lecon);
    final int e = etape ?? etapes.length;
    final List<String> nouvelles = e >= 0 && e < etapes.length
        ? etapes[e].split('')
        : const <String>[];
    final List<String> connues = <String>{
      for (final String l in etapes.take(e)) ...l.split(''),
    }.difference(nouvelles.toSet()).toList();
    final List<String> revoir = <String>[
      for (final String l in aRevoir)
        if (!nouvelles.contains(l)) l,
    ];
    final bool ecoute = jeu == JeuDuChapitre.ecouter;
    _file.addAll(
      nouvelles.isEmpty
          ? (ecoute ? _aEcouter(revoir) : _aAssembler(revoir))
          : ecoute
          ? _etapeAEcouter(nouvelles, connues, revoir)
          : _etapeDesFormes(nouvelles, connues, revoir),
    );
    total = _file.length;
  }

  /// L'etape ; `null` : tout se melange.
  final int? etape;

  /// Le code de la lecon.
  final String lecon;

  /// Le jeu qu'elle demande.
  final JeuDuChapitre jeu;

  final math.Random _hasard;

  /// Combien de questions, sans celles qui reviennent.
  late final int total;

  final List<QuestionLettres> _file = <QuestionLettres>[];

  /// Tout ce que la partie demande, pour charger les voix d'avance.
  List<QuestionLettres> get questions =>
      List<QuestionLettres>.unmodifiable(_file);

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
      _manquees.add(_cle(q));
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
    if (!revenue && _manquees.contains(_cle(q))) {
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

  /// Une lettre ratee puis reussie a la manche d'apres y est bien sue.
  static String _cle(QuestionLettres q) => '${q.manche} ${q.entier}';

  /// Les lettres qui ont demande de l'aide, sans voyelle : elles reviennent a la
  /// partie d'apres. Vide pour des mots.
  List<String> get lettresARevoir =>
      jeu == JeuDuChapitre.ecouter || lecon == leconDesFormes
      ? <String>{
          for (final List<QuestionLettres> f in _faites.values)
            for (final QuestionLettres q in f)
              if (_manquees.contains(_cle(q))) q.lettre,
        }.toList()
      : const <String>[];

  /// Ce qui a demande de l'aide, dans l'ordre ou on l'a vu.
  List<String> get aRenforcer => <String>[
    for (int m = 0; m < manchesDuJeu; m++)
      for (final QuestionLettres q in _faites[m] ?? const <QuestionLettres>[])
        if (_manquees.contains(_cle(q))) q.entier,
  ];

  /// Une ligne par manche : ce qu'on y montre, et si tout y etait su. Ce qui est
  /// a renforcer passe devant.
  List<({String montre, bool sue})> get bilan => <({String montre, bool sue})>[
    for (int m = 0; m < manchesDuJeu; m++)
      if (_faites[m] case final List<QuestionLettres> f)
        (
          montre: f
              .firstWhere(
                (QuestionLettres q) => _manquees.contains(_cle(q)),
                orElse: () => f.last,
              )
              .entier,
          sue: !f.any((QuestionLettres q) => _manquees.contains(_cle(q))),
        ),
  ];

  // ───────── Ce qu'on demande ─────────

  List<T> _melange<T>(Iterable<T> l) => l.toList()..shuffle(_hasard);

  /// Trois fois trois lettres : loin l'une de l'autre, puis celles qu'on confond a
  /// l'oeil, puis a l'oreille. Chacune se demande une fois.
  List<QuestionLettres> _aEcouter(List<String> revoir) {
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
      // Ce qui etait a revoir ouvre la partie.
      final List<String> dAvant = m == 0
          ? revoir.where((String l) => !vues.contains(l)).take(3).toList()
          : const <String>[];
      final List<String> trio = dAvant.isEmpty
          ? famille(switch (m) {
              2 => _aLOreille,
              1 => _aLOeil,
              _ => const <String>[],
            })
          : <String>[
              ...dAvant,
              ..._melange(
                signes.keys.where(
                  (String l) => !vues.contains(l) && !dAvant.contains(l),
                ),
              ).take(3 - dAvant.length),
            ];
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

  /// Une etape a l'oreille. D'abord les lettres nouvelles ; puis chacune au
  /// milieu de celles qui lui ressemblent ; puis celles d'avant, qui sonnent
  /// presque pareil. Quand une etape porte deux lignes (les voyelles), chaque
  /// lettre ne se demande qu'une fois.
  List<QuestionLettres> _etapeAEcouter(
    List<String> nouvelles,
    List<String> connues,
    List<String> revoir,
  ) {
    final Map<String, String> signes = <String, String>{
      for (final String s in contenuDuJeu[lecon]!.split(' ')) sansVoyelle(s): s,
    };
    // Avec une voyelle, toutes les lettres sont deja connues.
    final bool voyelle = lecon != 'L1';
    final List<String> tout = voyelle
        ? signes.keys.toList()
        : <String>[...connues, ...nouvelles];
    QuestionLettres demande(int manche, String l, List<String> familles) {
      bool proche(String x) =>
          familles.any((String f) => f.contains(l) && f.contains(x));
      final List<String> parmi = manche == 0 && !voyelle ? nouvelles : tout;
      final List<String> autres = _melange(parmi.where((String x) => x != l))
        ..sort(
          (String a, String b) => (proche(b) ? 1 : 0) - (proche(a) ? 1 : 0),
        );
      return QuestionLettres(
        manche: manche,
        morceaux: <String>[signes[l]!],
        choix: _melange(
          <String>[l, ...autres.take(2)].map((String x) => signes[x]!),
        ),
      );
    }

    final List<String> dAvant = <String>[
      ..._melange(revoir),
      ..._melange(connues.where((String l) => !revoir.contains(l))),
    ];
    final List<List<String>> manches;
    if (voyelle) {
      final List<String> file = <String>[
        ..._melange(nouvelles),
        ...dAvant,
      ].take(math.max(9, nouvelles.length)).toList();
      manches = <List<String>>[
        for (int m = 0; m < manchesDuJeu; m++)
          <String>[for (int i = m; i < file.length; i += manchesDuJeu) file[i]],
      ];
    } else {
      manches = <List<String>>[
        _melange(nouvelles),
        _melange(nouvelles).take(3).toList(),
        <String>{...dAvant, ..._melange(nouvelles)}.take(3).toList(),
      ];
    }
    return <QuestionLettres>[
      for (final (int m, List<String> ls) in manches.indexed)
        for (final String l in ls)
          demande(m, l, switch (m) {
            0 => const <String>[],
            1 => _soeurs,
            _ => _cousines,
          }),
    ];
  }

  /// Une etape des formes : les lettres nouvelles d'abord, celles d'avant
  /// ensuite, et la derniere manche de memoire.
  List<QuestionLettres> _etapeDesFormes(
    List<String> nouvelles,
    List<String> connues,
    List<String> revoir,
  ) {
    final Map<String, List<String>> formes = <String, List<String>>{
      for (final String m in contenuDuJeu[lecon]!.split('|'))
        sansVoyelle(m.split(' ').first): m.split(' '),
    };
    final List<String> reprises = <String>[
      ..._melange(revoir),
      ..._melange(connues.where((String l) => !revoir.contains(l))),
      ..._melange(nouvelles),
    ].take(2).toList();
    return <QuestionLettres>[
      for (final (int i, String l) in <String>[
        ...nouvelles,
        ...reprises,
      ].indexed)
        () {
          final List<String> morceaux = formes[l]!;
          // Deux formes seulement : une lettre voisine s'y mele.
          final List<String> autres = morceaux.length > 2
              ? const <String>[]
              : _melange(<String>[...nouvelles, ...connues])
                    .where((String x) => x != l)
                    .take(1)
                    .map((String x) => formes[x]!.last)
                    .toList();
          List<String> choix = _melange(<String>[...morceaux, ...autres]);
          for (int k = 0; k < 9 && listEquals(choix, morceaux); k++) {
            choix = _melange(choix);
          }
          return QuestionLettres(
            manche: i ~/ 2,
            morceaux: morceaux,
            choix: choix,
            modele: i < 4,
            lie: ' ',
          );
        }(),
    ];
  }

  /// Deux mots par manche. A la derniere, le mot se lit, puis s'en va ; une phrase
  /// aussi, et deux mots d'une autre s'y melent.
  List<QuestionLettres> _aAssembler(List<String> revoir) {
    final List<String> tout = contenuDuJeu[lecon]!.split('|');
    final bool formes = lecon == leconDesFormes;
    final bool phrases = !formes && tout.first.contains(' ');
    final List<String> pris = <String>{
      for (final String m in tout)
        if (formes && revoir.contains(sansVoyelle(m.split(' ').first))) m,
      ..._melange(tout),
    }.take(math.min(tout.length, 2 * manchesDuJeu)).toList();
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
