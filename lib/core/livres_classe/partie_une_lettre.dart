// Une lettre apprise en entier (directeur, 02/01/2027 : « Quelles sont les
// actions que tu prevois pour ces lettres pour que l'enfant cerne tous les
// aspects ? » ; « tu commences tout a 20 %, tu laisses les 80 % ») : ses points,
// son nom et d'ou elle sort, sa forme seule, ses formes dans un mot, son
// ecriture, de vrais mots. Les vingt-huit lettres passent par les memes six
// etapes. Ici, ce qu'on demande et ce qui est juste ; rien ne se dessine.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'bouches_donnees.g.dart' show LieuDeLettre;
import 'jeu_points_donnees.g.dart' show formesDesLettres;
import 'partie_lettres.dart' show lettresDuMot, sansSignes, sansVoyelle;
import 'partie_points.dart' show FormeLettre, ZonePoints;
import 'traits_des_lettres.g.dart';

/// Les six etapes d'une lettre, dans l'ordre.
enum EtapeLettre {
  /// Combien de points, et ou.
  points,

  /// Son nom, et d'ou elle sort.
  son,

  /// Toute seule, parmi ses soeurs.
  seule,

  /// Au debut, au milieu, a la fin d'un mot.
  formes,

  /// Ecrite du doigt.
  ecrire,

  /// Dans de vrais mots.
  mots,
}

/// Ce qu'on demande de faire.
enum GenreQuestion {
  /// Choisir combien de points.
  nombre,

  /// Toucher l'endroit ou ils se mettent.
  zone,

  /// On dit un nom : est-ce elle ?
  ouiNon,

  /// La trouver partout ou elle est.
  trouver,

  /// Choisir la forme de cette place du mot.
  place,

  /// La tracer, trait par trait, puis ses points.
  tracer,

  /// La toucher dans un mot.
  dansLeMot,
}

/// Une place dans le mot.
enum PlaceDansLeMot {
  /// Au debut.
  debut,

  /// Au milieu.
  milieu,

  /// A la fin.
  fin,

  /// Attachee a la lettre d'avant : pour celles qui ne donnent pas la main a la
  /// suivante, c'est la meme forme au milieu et a la fin.
  attachee,
}

/// Une question, et ses reponses.
@immutable
class QuestionDeLettre {
  /// Cree la question.
  const QuestionDeLettre({
    required this.etape,
    required this.genre,
    required this.choix,
    required this.bons,
    this.place,
    this.entendue = '',
    this.mot = '',
  });

  /// Le mot tel qu'il se montre : sans ses petits signes, que l'eleve n'a pas
  /// encore appris (directeur, 02/01/2027 : « d'abord les lettres qui n'ont pas
  /// d'accent [...] et on la combine avec les autres »).
  String get motNu => sansSignes(mot);

  /// L'etape.
  final EtapeLettre etape;

  /// Ce qu'on fait.
  final GenreQuestion genre;

  /// Ce qui se touche.
  final List<String> choix;

  /// Les rangs justes.
  final Set<int> bons;

  /// La place demandee.
  final PlaceDansLeMot? place;

  /// La lettre qu'on dit.
  final String entendue;

  /// Le mot.
  final String mot;

  /// Combien de bonnes reponses il faut toucher ; dans un mot, une suffit.
  int get besoin => switch (genre) {
    GenreQuestion.trouver || GenreQuestion.tracer => bons.length,
    _ => 1,
  };
}

/// Celles qui ne donnent pas la main a la lettre d'apres.
const String sansSuite = 'ادذرزو';

const String _liant = '\u200d';

/// La forme de [lettre] a cette [place].
String formeDe(String lettre, PlaceDansLeMot place) => switch (place) {
  PlaceDansLeMot.debut =>
    sansSuite.contains(lettre) ? lettre : '$lettre$_liant',
  PlaceDansLeMot.milieu =>
    sansSuite.contains(lettre) ? '$_liant$lettre' : '$_liant$lettre$_liant',
  PlaceDansLeMot.fin || PlaceDansLeMot.attachee => '$_liant$lettre',
};

/// D'ou sort chaque lettre : Ibn al-Jazari, al-Muqaddima al-Jazariyya, vers 9 a
/// 19 (Turath, « Fath Rabb al-bariyya », p. 32).
LieuDeLettre lieuDe(String lettre) => switch (lettre) {
  'ا' => LieuDeLettre.vide,
  'ه' => LieuDeLettre.gorgeBas,
  'ع' || 'ح' => LieuDeLettre.gorgeMilieu,
  'غ' || 'خ' => LieuDeLettre.gorgeHaut,
  'ق' => LieuDeLettre.langueFond,
  'ك' => LieuDeLettre.langueFondAvant,
  'ج' || 'ش' || 'ي' => LieuDeLettre.langueMilieu,
  'ض' => LieuDeLettre.langueBord,
  'ل' => LieuDeLettre.langueGencive,
  'ن' => LieuDeLettre.langueGenciveNez,
  'ر' => LieuDeLettre.langueGenciveArriere,
  'ط' || 'د' || 'ت' => LieuDeLettre.langueRacine,
  'ص' || 'ز' || 'س' => LieuDeLettre.langueSifflet,
  'ظ' || 'ذ' || 'ث' => LieuDeLettre.langueBordDents,
  'ف' => LieuDeLettre.levreDents,
  'ب' || 'م' => LieuDeLettre.levres,
  'و' => LieuDeLettre.levresRondes,
  _ => LieuDeLettre.repos,
};

/// Trois vrais mots par lettre : elle y est au debut, au milieu, a la fin. Des
/// mots de la vie de tous les jours ; aucun n'est un nom d'Allah ni une parole
/// de la priere.
const Map<String, List<String>> motsDesLettres = <String, List<String>>{
  'ا': <String>['اِسْم', 'بَاب', 'عَصَا'],
  'ب': <String>['بَيْت', 'حَبْل', 'قَلْب'],
  'ت': <String>['تَمْر', 'كِتَاب', 'بَيْت'],
  'ث': <String>['ثَلْج', 'كَثِير', 'مُثَلَّث'],
  'ج': <String>['جَمَل', 'شَجَرَة', 'ثَلْج'],
  'ح': <String>['حَلِيب', 'بَحْر', 'مِلْح'],
  'خ': <String>['خُبْز', 'نَخْلَة', 'مَطْبَخ'],
  'د': <String>['دَرْس', 'مَدْرَسَة', 'يَد'],
  'ذ': <String>['ذَهَب', 'حِذَاء', 'تِلْمِيذ'],
  'ر': <String>['رَمْل', 'كُرَة', 'قَمَر'],
  'ز': <String>['زَيْت', 'خِزَانَة', 'خُبْز'],
  'س': <String>['سَمَاء', 'مَسْجِد', 'شَمْس'],
  'ش': <String>['شَمْس', 'عُشْب', 'عُشّ'],
  'ص': <String>['صَابُون', 'عَصِير', 'قَمِيص'],
  'ض': <String>['ضَوْء', 'خُضَار', 'بَيْض'],
  'ط': <String>['طَرِيق', 'مَطَر', 'خَيْط'],
  'ظ': <String>['ظِلّ', 'نَظَّارَة', 'حِفْظ'],
  'ع': <String>['عَسَل', 'لُعْبَة', 'إِصْبَع'],
  'غ': <String>['غُرْفَة', 'مَغْرِب', 'صَمْغ'],
  'ف': <String>['فَم', 'سَفِينَة', 'صَيْف'],
  'ق': <String>['قَلَم', 'بَقَرَة', 'طَرِيق'],
  'ك': <String>['كِتَاب', 'سُكَّر', 'سَمَك'],
  'ل': <String>['لَوْن', 'قَلَم', 'جَمَل'],
  'م': <String>['مَاء', 'شَمْس', 'فَم'],
  'ن': <String>['نَار', 'عِنَب', 'عَيْن'],
  'ه': <String>['هِلَال', 'نَهْر', 'وَجْه'],
  'و': <String>['وَرَق', 'مَوْز', 'دَلْو'],
  'ي': <String>['يَد', 'بَيْت', 'كُرْسِيّ'],
};

/// Celles qu'on confond a l'oeil : les memes dans un mot qu'on les prenne
/// seules ou attachees.
const Map<String, String> _seules = <String, String>{
  'ا': 'لكط',
  'ب': 'تثنف',
  'ت': 'بثنق',
  'ث': 'تبشن',
  'ج': 'حخع',
  'ح': 'جخع',
  'خ': 'حجغ',
  'د': 'ذرو',
  'ذ': 'دزن',
  'ر': 'زدو',
  'ز': 'رذن',
  'س': 'شصث',
  'ش': 'سضث',
  'ص': 'ضطس',
  'ض': 'صظش',
  'ط': 'ظصا',
  'ظ': 'طضا',
  'ع': 'غحج',
  'غ': 'عخف',
  'ف': 'قغو',
  'ق': 'فنو',
  'ك': 'لدا',
  'ل': 'كان',
  'م': 'هوف',
  'ن': 'بتق',
  'ه': 'مون',
  'و': 'رفق',
  'ي': 'نسب',
};
const Map<String, String> _auMilieu = <String, String>{
  'ا': 'لكط',
  'ب': 'تني',
  'ت': 'بنث',
  'ث': 'تنش',
  'ج': 'حخع',
  'ح': 'جخم',
  'خ': 'حجغ',
  'د': 'ذرا',
  'ذ': 'دزا',
  'ر': 'زدو',
  'ز': 'رذو',
  'س': 'شيص',
  'ش': 'سثض',
  'ص': 'ضطم',
  'ض': 'صظغ',
  'ط': 'ظصل',
  'ظ': 'طضل',
  'ع': 'غحم',
  'غ': 'عفخ',
  'ف': 'قغع',
  'ق': 'فتغ',
  'ك': 'لطه',
  'ل': 'كطن',
  'م': 'عهص',
  'ن': 'بتث',
  'ه': 'مكع',
  'و': 'رزد',
  'ي': 'بتن',
};

/// Celles dont le nom sonne presque pareil, pour « est-ce elle ? ».
const Map<String, String> _cousines = <String, String>{
  'ا': 'بل',
  'ب': 'تث',
  'ت': 'بط',
  'ث': 'تس',
  'ج': 'شم',
  'ح': 'خه',
  'خ': 'حغ',
  'د': 'ضذ',
  'ذ': 'دز',
  'ر': 'زغ',
  'ز': 'رذ',
  'س': 'شص',
  'ش': 'سج',
  'ص': 'سض',
  'ض': 'دص',
  'ط': 'تظ',
  'ظ': 'ذط',
  'ع': 'غح',
  'غ': 'عخ',
  'ف': 'ثه',
  'ق': 'كغ',
  'ك': 'قل',
  'ل': 'نا',
  'م': 'نب',
  'ن': 'مل',
  'ه': 'حف',
  'و': 'فم',
  'ي': 'جن',
};

/// Une lettre, de ses points a de vrais mots. Une erreur ne ferme rien : la
/// question attend, puis la reponse se montre ; l'etape se note « A renforcer ».
class PartieUneLettre {
  /// Cree la partie de [lettre].
  PartieUneLettre(this.lettre, {math.Random? hasard})
    : _hasard = hasard ?? math.Random() {
    _questions = <QuestionDeLettre>[
      ..._points(),
      ..._son(),
      _trouver(EtapeLettre.seule, (String l) => l, _seules[lettre]!),
      ..._formes(),
      _ecrire(),
      ..._mots(),
    ];
  }

  /// La lettre.
  final String lettre;

  final math.Random _hasard;
  late final List<QuestionDeLettre> _questions;
  final Set<int> _trouves = <int>{};
  final Set<EtapeLettre> _aidees = <EtapeLettre>{};
  int _rang = 0;
  int _erreurs = 0;

  /// Son dessin, et ses points.
  FormeLettre get forme => formesDesLettres[lettre]!;

  /// Les questions.
  List<QuestionDeLettre> get questions => _questions;

  /// La question ; `null` : la lettre est apprise.
  QuestionDeLettre? get question =>
      _rang < _questions.length ? _questions[_rang] : null;

  /// Le rang de la question, depuis zero.
  int get rang => _rang;

  /// Ce qui est deja trouve dans cette question.
  Set<int> get trouves => _trouves;

  /// Combien d'erreurs sur cette question.
  int get erreurs => _erreurs;

  /// Vrai quand la question est entiere.
  bool get entiere => _trouves.length >= question!.besoin;

  /// Une bonne reponse qui reste a toucher.
  int get reponse =>
      question!.bons.firstWhere((int i) => !_trouves.contains(i));

  /// Vrai quand on a commence sans avoir fini.
  bool get enCours => question != null && (_rang > 0 || _trouves.isNotEmpty);

  /// Les etapes reussies sans aide.
  bool sue(EtapeLettre e) => !_aidees.contains(e);

  /// Les formes deja rangees, place par place, dans cette etape.
  List<PlaceDansLeMot> get rangees => <PlaceDansLeMot>[
    for (final QuestionDeLettre q in _questions.take(_rang)) ?q.place,
    if (question case QuestionDeLettre(:final PlaceDansLeMot place)
        when entiere)
      place,
  ];

  /// L'eleve touche la reponse de rang [i] : vrai si c'est juste.
  bool toucher(int i) {
    if (!question!.bons.contains(i)) {
      _erreurs++;
      _aidees.add(question!.etape);
      return false;
    }
    _trouves.add(i);
    _erreurs = 0;
    return true;
  }

  /// Passe a la suivante.
  void suivante() {
    _rang++;
    _trouves.clear();
    _erreurs = 0;
  }

  // ───────── Ce qu'on demande ─────────

  List<T> _melange<T>(Iterable<T> l) => l.toList()..shuffle(_hasard);

  List<QuestionDeLettre> _points() => <QuestionDeLettre>[
    QuestionDeLettre(
      etape: EtapeLettre.points,
      genre: GenreQuestion.nombre,
      choix: const <String>['0', '1', '2', '3'],
      bons: <int>{forme.nombre},
    ),
    if (forme.nombre > 0)
      QuestionDeLettre(
        etape: EtapeLettre.points,
        genre: GenreQuestion.zone,
        choix: <String>[for (final ZonePoints z in ZonePoints.values) z.name],
        bons: <int>{forme.zone.index},
      ),
  ];

  /// Trois noms : le sien deux fois sur trois, ou une fois.
  List<QuestionDeLettre> _son() {
    final List<String> autres = _cousines[lettre]!.split('');
    return <QuestionDeLettre>[
      for (final String dite in _melange(<String>[
        lettre,
        autres.first,
        _hasard.nextBool() ? lettre : autres.last,
      ]))
        QuestionDeLettre(
          etape: EtapeLettre.son,
          genre: GenreQuestion.ouiNon,
          choix: const <String>['oui', 'non'],
          bons: <int>{if (dite == lettre) 0 else 1},
          entendue: dite,
        ),
    ];
  }

  QuestionDeLettre _trouver(
    EtapeLettre etape,
    String Function(String lettre) forme,
    String soeurs,
  ) {
    final List<String> choix = _melange(<String>[
      for (int i = 0; i < 3; i++) forme(lettre),
      for (final String s in soeurs.split('').take(3)) forme(s),
    ]);
    return QuestionDeLettre(
      etape: etape,
      genre: GenreQuestion.trouver,
      choix: choix,
      bons: <int>{
        for (final (int i, String c) in choix.indexed)
          if (c == forme(lettre)) i,
      },
    );
  }

  List<QuestionDeLettre> _formes() {
    final bool seule = sansSuite.contains(lettre);
    final List<PlaceDansLeMot> places = seule
        ? const <PlaceDansLeMot>[PlaceDansLeMot.debut, PlaceDansLeMot.attachee]
        : const <PlaceDansLeMot>[
            PlaceDansLeMot.debut,
            PlaceDansLeMot.milieu,
            PlaceDansLeMot.fin,
          ];
    final List<String> choix = _melange(
      places.map((PlaceDansLeMot p) => formeDe(lettre, p)),
    );
    return <QuestionDeLettre>[
      for (final PlaceDansLeMot p in places)
        QuestionDeLettre(
          etape: EtapeLettre.formes,
          genre: GenreQuestion.place,
          choix: choix,
          bons: <int>{choix.indexOf(formeDe(lettre, p))},
          place: p,
        ),
      _trouver(
        EtapeLettre.formes,
        (String l) => formeDe(l, PlaceDansLeMot.milieu),
        _auMilieu[lettre]!,
      ),
    ];
  }

  QuestionDeLettre _ecrire() {
    final int traits = traitsDesLettres[lettre]!.length;
    final int gestes = traits + (forme.nombre > 0 ? 1 : 0);
    return QuestionDeLettre(
      etape: EtapeLettre.ecrire,
      genre: GenreQuestion.tracer,
      choix: <String>[
        for (int i = 0; i < gestes; i++) i < traits ? 'trait' : 'points',
      ],
      bons: <int>{for (int i = 0; i < gestes; i++) i},
    );
  }

  List<QuestionDeLettre> _mots() => <QuestionDeLettre>[
    for (final String mot in motsDesLettres[lettre]!)
      QuestionDeLettre(
        etape: EtapeLettre.mots,
        genre: GenreQuestion.dansLeMot,
        choix: <String>[
          for (final String l in lettresDuMot(mot)) sansSignes(l),
        ],
        bons: <int>{
          for (final (int i, String l) in lettresDuMot(mot).indexed)
            if (sansVoyelle(l) == lettre) i,
        },
        mot: mot,
      ),
  ];
}
