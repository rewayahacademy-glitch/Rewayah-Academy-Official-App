// La recherche dans le texte du Coran, sur l'appareil.
//
// Le texte lu est celui du livre « tanzil » deja livre avec l'application :
// aucune requete en base, et rien ne change dans ce qui s'affiche. Seules des
// **cles** sont calculees a cote, pour comparer ce que la personne tape avec ce
// que le mushaf ecrit.
//
// Deux cles, parce que le mushaf n'ecrit pas comme on tape :
// - la cle **proche** enleve les voyelles et rend les alifs suscrits
//   (« ٱلْكِتَٰب » se lit « الكتاب ») ;
// - la cle **large** enleve en plus tous les alifs et les hamzas isolees, et la
//   lettre finale « ي / ى » (« ٱلرَّحْمَٰن » et « الرحمن » se rejoignent). Elle
//   ne sert que si la cle proche ne trouve rien.

import 'package:flutter/foundation.dart';

import 'port_corpus_coran.dart';
import 'recherche_au_son.dart';

/// Les deux ecritures reduites d'un texte arabe.
abstract final class CleArabe {
  static const String _voyelles = '[\u064B-\u065F\u06D6-\u06ED]*';
  // « مُوسَىٰ » finit par une lettre, « ٱلتَّوْرَىٰة » en cache une au milieu.
  static final RegExp _dagueFinale = RegExp('ى\u0670(?=$_voyelles(?: |\$))');
  static final RegExp _dagueSurLettre = RegExp('[وى]\u0670');
  static final RegExp _nuit = RegExp('ٱل\u064E?\u0651\u064E?يْل');
  // Voyelles, signes d'arret, petites lettres du mushaf, traits d'union.
  static final RegExp _signes = RegExp(
    '[\u0610-\u061A\u064B-\u065F\u06D6-\u06E4\u06E5\u06E6\u06E9-\u06ED'
    '\u0640\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
  );
  static final RegExp _alifs = RegExp('[\u0671\u0623\u0625]');
  static final RegExp _autres = RegExp('[^\u0621-\u064A ]');
  static final RegExp _espaces = RegExp(' +');
  static final RegExp _appel = RegExp('(^| )يا (?=[^ ])');

  /// La cle proche : sans voyelles, alifs suscrits rendus, ecritures d'une meme
  /// lettre reunies.
  ///
  /// [dague] : la lettre mise pour un alif suscrit.
  static String proche(String texte, {String dague = 'ا'}) => texte
      // « ٱلَّيْل » s'ecrit avec un seul lam dans le mushaf.
      .replaceAll(_nuit, 'الليل')
      .replaceAll(_dagueFinale, 'ي')
      .replaceAll(_dagueSurLettre, dague)
      .replaceAll('\u0670', dague)
      .replaceAll('\u06E7', 'ي')
      .replaceAll('\u06E8', 'ن')
      .replaceAll('\u0654', 'ئ')
      .replaceAll(_signes, '')
      .replaceAll('آ', 'ءا')
      .replaceAll(_alifs, 'ا')
      .replaceAll('ک', 'ك')
      .replaceAll(RegExp('[یى]'), 'ي')
      .replaceAll(RegExp('[ھہةۃ]'), 'ه')
      .replaceAll(_autres, ' ')
      .replaceAll(_espaces, ' ')
      .trim()
      // « يا أيها » s'ecrit en un mot dans le mushaf.
      .replaceAllMapped(_appel, (Match m) => '${m[1]}يا');

  /// La cle large, tiree de la cle proche [cle].
  static String large(String cle) => cle
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll(RegExp('[اء]'), '')
      .replaceAll(RegExp('ي+'), 'ي')
      .replaceAll(RegExp('و+'), 'و')
      .replaceAll(RegExp(r'ي(?= |$)'), '')
      .replaceAll(_espaces, ' ')
      .trim();
}

/// Le mot tape est-il celui du mushaf ? La cle large confond des mots
/// differents (« سلمان » et « أَسْلَمْنَا ») parce qu'elle oublie tous les alifs.
/// Ici, seul un alif suscrit peut manquer d'un cote : « الرحمن » s'ecrit sans
/// lui, le mushaf le note au-dessus. Un alif ecrit en toutes lettres compte.
abstract final class _MemeMot {
  /// La lettre qui tient la place de l'alif suscrit : arabe, et d'aucun mot du
  /// Coran.
  static const String dague = '\u063B';

  static String _reduit(String mot) => mot
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ء', '')
      .replaceAll(RegExp('ي+'), 'ي')
      .replaceAll(RegExp('و+'), 'و')
      .replaceAll(RegExp('ا+'), 'ا')
      .replaceFirst(RegExp(r'ي$'), '');

  static bool _pareils(String verset, String tape) {
    final StringBuffer motif = StringBuffer('^');
    for (final String c in _reduit(verset).split('')) {
      motif.write(c == dague ? 'ا?' : c);
    }
    return RegExp('$motif\$').hasMatch(_reduit(tape));
  }

  /// Vrai quand [tapes] se suivent dans [verset] ; un prefixe peut etre colle au
  /// premier, si [colle] le dit de ce mot et de ces lettres.
  static bool suite(
    List<String> verset,
    List<String> tapes,
    bool Function(int mot, String avant) colle,
  ) {
    for (int i = 0; i + tapes.length <= verset.length; i++) {
      final String premier = verset[i];
      final bool debut =
          _pareils(premier, tapes.first) ||
          // « لِلرَّحْمَٰنِ » : « ل » prend la place de l'alif de l'article.
          (tapes.first.startsWith('ال') &&
              tapes.first.length > 4 &&
              <String>['', 'و', 'ف'].any(
                (String avant) => _pareils(
                  premier,
                  '$avant'
                  'لل${tapes.first.substring(2)}',
                ),
              )) ||
          <int>[1, 2, 3, 4].any(
            (int n) =>
                premier.length > n + 1 &&
                _pareils(premier.substring(n), tapes.first) &&
                colle(i, premier.substring(0, n)),
          );
      if (!debut) continue;
      int k = 1;
      while (k < tapes.length && _pareils(verset[i + k], tapes[k])) {
        k++;
      }
      if (k == tapes.length) return true;
    }
    return false;
  }
}

/// Ce qui se colle a un mot du mushaf : « و », « ف », « ب », « ل », « ك », « س »,
/// l'article, et ce qui se colle apres lui.
abstract final class _Colle {
  static final RegExp _lettre = RegExp(
    '[وفلك](?:\u0651?\u064E|\u064E\u0651)|[بل](?:\u0651?\u0650|\u0650\u0651)'
    '|س\u064E(?=[يتن]|أ(?!\u064Eل))'
    // Le serment (« تَٱللَّهِ »), l'interrogation (« أَكَانَ »).
    '|ت\u064E(?=ٱلل)|أ\u064E(?![\u0621-\u064A]\u0652)',
  );
  // L'article ; « يَٰ » de l'appel, ecrit attache.
  static final RegExp _article = RegExp(
    'ٱل\u0652?|(?<=ل\u0650)ل\u0652?|ي\u064E\u0670\u0653?\u0640?',
  );

  /// Ce qui suit le mot dans sa cle proche : une terminaison, un pronom.
  static final RegExp _apres = RegExp(
    '^(?:ي|ا|تا|(?:و|وا|ن|ت|تم|تمو|تما|تن|نا|ون|ين|ان|ات|تان|تين)?'
    '(?:ه|ها|هم|هن|هما|ك|كم|كن|كما|ني|نا|ي)?)\$',
  );

  static final RegExp _an = RegExp('\u0670ن[\u064B-\u0652\u06D6-\u06ED]*\$');

  /// Vrai quand [reste] n'est qu'une terminaison de [mot], apres [cle].
  /// « ٱلرَّحْمَٰن » n'est pas « رحم » au duel, ni « رَحِمَنَا » « رحمن ».
  static bool termine(String cle, String reste, String mot) =>
      _apres.hasMatch(reste) &&
      !(reste == 'ان' && _an.hasMatch(mot)) &&
      !(cle.endsWith('رحمن') && reste.isNotEmpty) &&
      !(cle.endsWith('لله') && reste.isNotEmpty) &&
      // « لِكَيْلَا » est « كَيْ لَا ».
      !(cle.endsWith('كيل') && reste == 'ا' && mot.contains('كَيْلَا'));

  static final RegExp _comme = RegExp('ك\u0651?\u064Eأ');

  /// « كَأَن » (comme si) n'est pas « كَان » : l'un ne vaut que si on l'a tape.
  static bool comme(String mot, int place) =>
      _comme.matchAsPrefix(mot, place) != null;

  /// La place, dans [mot] du mushaf, de ce qui suit [avant] (en cle proche) ;
  /// `null` si [avant] n'est pas fait de prefixes. [sur] : l'article ou la
  /// hamza de liaison le prouvent.
  static ({int place, bool sur})? apres(String mot, String avant) {
    // « ءَآللَّهُ » : l'interrogation devant l'article.
    if (avant == 'ءء' && mot.startsWith('ء\u064Eآلل')) {
      return (place: 2, sur: true);
    }
    int i = 0;
    String lu = '';
    bool article = false;
    while (lu.length < avant.length) {
      if (article) return null;
      Match? m = _article.matchAsPrefix(mot, i);
      if (m != null && avant.startsWith('$lu${CleArabe.proche(m[0]!)}')) {
        article = true;
      } else {
        m = _lettre.matchAsPrefix(mot, i);
      }
      if (m == null) return null;
      lu += CleArabe.proche(m[0]!);
      i = m.end;
      if (!avant.startsWith(lu)) return null;
    }
    return (place: i, sur: article || mot.startsWith('ٱ', i));
  }

  static final RegExp _chadda = RegExp('^(.)\u0651');

  /// Le debut de [reste] (texte du mushaf) qui porte les [lettres] tapees, avec
  /// ses voyelles, sans celle de la derniere lettre.
  static String porte(String reste, int lettres) {
    int k = 1;
    while (k < reste.length &&
        CleArabe.proche(reste.substring(0, k)).length < lettres) {
      k++;
    }
    return reste
        .substring(0, k)
        .replaceFirstMapped(_chadda, (Match m) => m[1]!);
  }
}

/// Un verset et ses cles.
@immutable
class _VersetIndexe {
  const _VersetIndexe(this.verset, this.proche, this.large);

  final VersetCorpus verset;
  final String proche;
  final String large;
}

/// L'index du texte, construit une fois sur l'appareil.
class RechercheTexteCoran {
  RechercheTexteCoran._(this._versets);

  /// Construit l'index de [pages], lues dans l'ordre du mushaf. Rend la main
  /// entre deux groupes de pages : l'ecran ne se fige pas.
  static Future<RechercheTexteCoran> depuis(
    Future<List<PageCorpus?>> Function(int premiere, int derniere) lirePages, {
    required int nombrePages,
    int pas = 20,
  }) async {
    // Les groupes se lisent ensemble ; ils se rangent dans l'ordre.
    final List<List<PageCorpus?>> groupes = await Future.wait(
      <Future<List<PageCorpus?>>>[
        for (int p = 1; p <= nombrePages; p += pas)
          lirePages(p, p + pas - 1 > nombrePages ? nombrePages : p + pas - 1),
      ],
    );
    final List<_VersetIndexe> versets = <_VersetIndexe>[];
    String basmala = '';
    for (final List<PageCorpus?> groupe in groupes) {
      for (final PageCorpus? page in groupe) {
        for (final VersetCorpus v in page?.versets ?? const <VersetCorpus>[]) {
          String proche = CleArabe.proche(v.texte);
          if (v.sourate == 1 && v.numero == 1) {
            basmala = proche;
          } else if (v.numero == 1 &&
              basmala.isNotEmpty &&
              proche.startsWith('$basmala ')) {
            // La basmala d'ouverture precede le premier verset : elle n'est pas
            // un resultat de chaque sourate.
            proche = proche.substring(basmala.length + 1);
          }
          versets.add(_VersetIndexe(v, proche, CleArabe.large(proche)));
        }
      }
      await Future<void>.delayed(Duration.zero);
    }
    return RechercheTexteCoran._(versets);
  }

  final List<_VersetIndexe> _versets;

  /// Le meme texte comme il s'entend, prepare a la premiere recherche en
  /// lettres latines.
  late final Future<RechercheAuSon> _auSon = RechercheAuSon.depuis(
    <VersetCorpus>[for (final _VersetIndexe v in _versets) v.verset],
    _sansBasmala,
  );

  /// Les versets ou s'entend [requete], tapee en lettres latines.
  Future<VersetsTrouves> chercherAuSon(String requete) async =>
      (await _auSon).chercher(requete);

  /// Les quatre mots de la basmala d'ouverture ne comptent pas.
  static String _sansBasmala(VersetCorpus v) {
    if (v.numero != 1 || v.sourate == 1) return v.texte;
    final List<String> mots = v.texte.split(' ');
    return mots.length > 4 &&
            CleArabe.proche(mots.take(2).join(' ')) == 'بسم الله'
        ? mots.skip(4).join(' ')
        : v.texte;
  }

  /// Le nombre de versets indexes.
  int get nombreVersets => _versets.length;

  /// En dessous, un debut de mot ne se cherche pas : trop de versets.
  static const int _lettresDebutDeMot = 3;

  /// Les versets ou se trouve [requete], dans l'ordre du mushaf, et ceux qui
  /// s'en approchent, dits comme tels.
  Future<VersetsTrouves> chercher(String requete) async {
    final String proche = CleArabe.proche(requete);
    if (proche.isEmpty) return const VersetsTrouves();
    final ({
      List<VersetCorpus> exacts,
      List<VersetCorpus> proches,
      Set<String> refuses,
      bool entiers,
    })
    ecrits = _ecrits(proche, comme: requete.contains('كأ'));
    if (ecrits.entiers) {
      return VersetsTrouves(exacts: ecrits.exacts, proches: ecrits.proches);
    }
    final String large = CleArabe.large(proche);
    if (large.isEmpty) {
      return VersetsTrouves(exacts: ecrits.exacts, proches: ecrits.proches);
    }
    bool porte(List<VersetCorpus> versets, List<String> tapes) =>
        _porte(versets, tapes, ecrits.refuses);
    // La cle large confond des mots differents (« سلمان », « أسلمنا ») : elle ne
    // vaut que pour des mots entiers.
    final List<List<VersetCorpus>> larges = _phrase(
      large,
      (_VersetIndexe v) => v.large,
    );
    final List<String> tapes = proche.split(' ');
    final Set<VersetCorpus> memes = <VersetCorpus>{...ecrits.exacts};
    final Set<VersetCorpus> bouts = <VersetCorpus>{...ecrits.proches};
    for (final VersetCorpus v in larges.expand((List<VersetCorpus> r) => r)) {
      if (porte(<VersetCorpus>[v], tapes)) {
        memes.add(v);
        bouts.remove(v);
      } else {
        bouts.add(v);
      }
    }
    if (memes.isNotEmpty) {
      return VersetsTrouves(
        exacts: memes.toList(),
        proches: bouts.where((VersetCorpus v) => !memes.contains(v)).toList(),
      );
    }
    final List<String> mots = large.split(' ');
    if (mots.length > 1) {
      final List<VersetCorpus> suite = _surDeuxVersets(
        large,
        (List<VersetCorpus> v) => porte(v, tapes),
      );
      if (suite.isNotEmpty) return VersetsTrouves(exacts: suite);
      final List<VersetCorpus> tous = <VersetCorpus>[
        for (final VersetCorpus v in _tousLesMots(mots))
          if (tapes.every((String m) => porte(<VersetCorpus>[v], <String>[m])))
            v,
      ];
      if (tous.isNotEmpty) return VersetsTrouves(exacts: tous);
    }
    return VersetsTrouves(
      proches: bouts.isNotEmpty ? bouts.toList() : await _aUneFautePres(large),
    );
  }

  static List<String> _motsMarques(VersetCorpus v) =>
      CleArabe.proche(_sansBasmala(v), dague: _MemeMot.dague).split(' ');

  /// Les mots de [versets] portent-ils [tapes] ? [refuses] : les mots dont la
  /// premiere lettre n'est pas un prefixe.
  static bool _porte(
    List<VersetCorpus> versets,
    List<String> tapes,
    Set<String> refuses,
  ) {
    late final List<String> ecrits = <String>[
      for (final VersetCorpus v in versets) ..._sansBasmala(v).split(' '),
    ];
    return _MemeMot.suite(
      <String>[for (final VersetCorpus v in versets) ..._motsMarques(v)],
      tapes,
      (int i, String avant) =>
          !refuses.contains(ecrits[i]) &&
          _Colle.apres(ecrits[i], avant) != null,
    );
  }

  /// Tous les mots du mushaf, une fois chacun.
  late final Set<String> _mots = <String>{
    for (final _VersetIndexe v in _versets)
      ..._sansBasmala(v.verset).split(' '),
  };

  /// Les versets ou [cle] est ecrite. Trouve : des mots entiers, prefixe colle
  /// et terminaison permis. Au milieu d'un autre mot (« نور » dans « ٱلتَّنُّورُ ») :
  /// proche.
  ({
    List<VersetCorpus> exacts,
    List<VersetCorpus> proches,
    Set<String> refuses,
    bool entiers,
  })
  _ecrits(String cle, {required bool comme}) {
    final int premier = cle.split(' ').first.length;
    final bool phrase = cle.contains(' ');
    final bool partiel = cle.length >= _lettresDebutDeMot;
    // « للعالمين » porte « العالمين » : le « ل » y prend la place de l'alif.
    // « لِلَّهِ » porte le nom d'Allah.
    final bool allah = cle == 'الله' || cle.startsWith('الله ');
    final bool kaan = cle.startsWith('كان');
    final String? pour = allah
        ? cle.substring(1)
        : cle.startsWith('ال') && cle.length > 4
        ? 'لل${cle.substring(2)}'
        : null;
    final Map<VersetCorpus, int> rangs = <VersetCorpus, int>{};
    final Set<VersetCorpus> milieux = <VersetCorpus>{};
    final Set<String> portes = <String>{};
    final Map<String, String> connues = <String, String>{};
    // Ce mot commence-t-il par un prefixe, ou est-ce sa premiere lettre ?
    final List<(VersetCorpus, String, int, int)> doutes =
        <(VersetCorpus, String, int, int)>[];
    void ranger(VersetCorpus v, int rang) {
      if (rang < (rangs[v] ?? 9)) rangs[v] = rang;
    }

    String porte(String mot, int place) =>
        connues['$place $mot'] ??= _Colle.porte(mot.substring(place), premier);

    for (final _VersetIndexe v in _versets) {
      final String texte = v.proche;
      late final List<String> ecrits = _sansBasmala(v.verset).split(' ');
      for (final String cherche in <String>[cle, ?pour]) {
        int i = texte.indexOf(cherche);
        for (; i >= 0; i = texte.indexOf(cherche, i + 1)) {
          final int debut = i == 0 ? 0 : texte.lastIndexOf(' ', i - 1) + 1;
          final int fin = i + cherche.length;
          final int bout = texte.indexOf(' ', fin);
          final String avant = texte.substring(debut, i);
          final String reste = texte.substring(
            fin,
            bout < 0 ? texte.length : bout,
          );
          final bool colle = avant.isEmpty || avant == 'و' || avant == 'ف';
          if (allah && cherche != cle && !colle) continue;
          if (!partiel) {
            if (avant.isEmpty && reste.isEmpty) ranger(v.verset, 0);
            continue;
          }
          final String mot =
              ecrits[' '.allMatches(texte.substring(0, fin)).length];
          if (!_Colle.termine(cle, reste, mot)) {
            milieux.add(v.verset);
            continue;
          }
          if (cherche != cle) {
            if (colle) {
              ranger(v.verset, allah && !phrase ? 0 : 2);
            } else {
              milieux.add(v.verset);
            }
            continue;
          }
          final String tete =
              ecrits[' '.allMatches(texte.substring(0, i)).length];
          if (kaan && avant.isEmpty && _Colle.comme(tete, 0) != comme) {
            milieux.add(v.verset);
            continue;
          }
          if (avant.isEmpty && reste.isNotEmpty && _autreMot(tete, premier)) {
            milieux.add(v.verset);
            continue;
          }
          if (avant.isEmpty) {
            ranger(v.verset, reste.isEmpty ? 0 : 2);
            portes.add(porte(tete, 0));
            continue;
          }
          final ({int place, bool sur})? p = _Colle.apres(tete, avant);
          if (p == null || (kaan && _Colle.comme(tete, p.place) != comme)) {
            milieux.add(v.verset);
            continue;
          }
          final int rang = reste.isNotEmpty || avant.contains('ل')
              ? 2
              : phrase
              ? 1
              : 0;
          if (p.sur) {
            ranger(v.verset, rang);
            portes.add(porte(tete, p.place));
          } else {
            doutes.add((v.verset, tete, p.place, rang));
          }
        }
      }
    }
    final Set<String> refuses = <String>{};
    final Map<String, bool> juges = <String, bool>{};
    for (final (VersetCorpus v, String mot, int place, int rang) in doutes) {
      final bool prefixe = juges[mot] ??=
          portes.contains(porte(mot, place)) ||
          // Un « أ » de tete est le plus souvent celui du mot.
          !mot.startsWith('أ') && !_estDuMot(mot, place, porte);
      if (prefixe) {
        ranger(v, rang);
      } else {
        refuses.add(mot);
        milieux.add(v);
      }
    }
    final List<VersetCorpus> exacts = <VersetCorpus>[
      for (int r = 0; r < 3; r++)
        for (final _VersetIndexe v in _versets)
          if (rangs[v.verset] == r) v.verset,
    ];
    return (
      exacts: exacts,
      proches: <VersetCorpus>[
        for (final _VersetIndexe v in _versets)
          if (milieux.contains(v.verset) && !rangs.containsKey(v.verset))
            v.verset,
      ],
      refuses: refuses,
      // Un mot entier, une phrase entiere : le mushaf l'ecrit comme on le tape.
      entiers: exacts.isNotEmpty && (phrase || rangs.containsValue(0)),
    );
  }

  /// [mot] commence par les [lettres] tapees, mais c'en est un autre : « ٱلْهَوَىٰ »
  /// pour « اله », « لَكُنتُمْ » pour « لكن ».
  bool _autreMot(String mot, int lettres) {
    if (mot.startsWith('ٱل')) {
      return lettres < 5 && !_nomDAllah.hasMatch(mot);
    }
    final Match? colle = _Colle._lettre.matchAsPrefix(mot);
    return colle != null && _mots.contains(mot.substring(colle.end));
  }

  static final RegExp _nomDAllah = RegExp('^ٱلل\u0651?\u064E');

  /// Vrai quand la lettre placee avant [place] appartient au mot : il se lit
  /// ailleurs avec elle derriere un prefixe (« وَكِيل », « ٱلْوَكِيل »).
  bool _estDuMot(String mot, int place, String Function(String, int) porte) {
    int i = place - 1;
    while (i > 0 && !RegExp('[\u0621-\u064A]').hasMatch(mot[i])) {
      i--;
    }
    final String entier =
        '${mot.substring(i, place).replaceAll('\u0651', '')}${porte(mot, place)}';
    return _mots.any((String m) => m.indexOf(entier, 1) > 0);
  }

  /// Les versets qui portent [cle] (large), par rang ([_rang]).
  List<List<VersetCorpus>> _phrase(
    String cle,
    String Function(_VersetIndexe) lire,
  ) {
    final List<List<VersetCorpus>> rangs = <List<VersetCorpus>>[
      <VersetCorpus>[],
      <VersetCorpus>[],
      <VersetCorpus>[],
      <VersetCorpus>[],
    ];
    // « للعالمين » porte « العالمين » : le « ل » y prend la place de l'alif.
    final String? pour = cle.startsWith('ال') && cle.length > 4
        ? ' لل${cle.substring(2)}'
        : null;
    for (final _VersetIndexe v in _versets) {
      final String texte = lire(v);
      final int? rang =
          _rang(texte, cle) ??
          (pour != null && ' $texte'.contains(pour) ? 2 : null);
      if (rang != null) rangs[rang].add(v.verset);
    }
    return rangs;
  }

  /// 0 : des mots entiers (pour un seul mot, « و », « ف », « ب », « ك » colles
  /// comptent autant) ; 1 : une phrase entiere derriere une de ces lettres ; 2 :
  /// un debut de mot ; 3 : dans un mot ; `null` : absent.
  static int? _rang(String texte, String cle) {
    int? meilleur;
    final bool partiel = cle.length >= _lettresDebutDeMot;
    int i = texte.indexOf(cle);
    while (i >= 0) {
      final int fin = i + cle.length;
      final bool finMot = fin == texte.length || texte[fin] == ' ';
      final bool debutMot = i == 0 || texte[i - 1] == ' ';
      final bool colle =
          !debutMot &&
          partiel &&
          'وفبك'.contains(texte[i - 1]) &&
          (i == 1 || texte[i - 2] == ' ');
      if (finMot && (debutMot || (colle && !cle.contains(' ')))) return 0;
      if (partiel) {
        final int rang = finMot && colle
            ? 1
            : debutMot || colle
            ? 2
            : 3;
        if (meilleur == null || rang < meilleur) meilleur = rang;
      }
      i = texte.indexOf(cle, i + 1);
    }
    return meilleur;
  }

  /// Une phrase recitee d'un trait peut courir sur deux versets : le premier
  /// des deux est rendu.
  List<VersetCorpus> _surDeuxVersets(
    String cle,
    bool Function(List<VersetCorpus> versets) porte,
  ) => <VersetCorpus>[
    for (int i = 0; i + 1 < _versets.length; i++)
      if (_versets[i].verset.sourate == _versets[i + 1].verset.sourate &&
          ' ${_versets[i].large} ${_versets[i + 1].large} '.contains(
            ' $cle ',
          ) &&
          porte(<VersetCorpus>[_versets[i].verset, _versets[i + 1].verset]))
        _versets[i].verset,
  ];

  /// Une faute permise pour cinq lettres, le verset le plus proche d'abord.
  /// A egalite, un mot entier passe avant un bout de mot.
  Future<List<VersetCorpus>> _aUneFautePres(String cle) async {
    if (cle.replaceAll(' ', '').length < 5) return const <VersetCorpus>[];
    final int max = cle.length ~/ 5;
    final List<(int, int)> notes = <(int, int)>[];
    for (int i = 0; i < _versets.length; i++) {
      if (laisserPasser(i) case final Future<void> pause) await pause;
      final String texte = _versets[i].large;
      final ({int debut, int fin, int ecart})? p = passageProche(
        texte,
        cle,
        max,
      );
      if (p == null) continue;
      final bool motsEntiers =
          (p.debut == 0 || texte[p.debut - 1] == ' ') &&
          (p.fin == texte.length || texte[p.fin] == ' ');
      notes.add((p.ecart * 2 + (motsEntiers ? 0 : 1), i));
    }
    notes.sort(((int, int) a, (int, int) b) {
      final int par = a.$1.compareTo(b.$1);
      return par != 0 ? par : a.$2.compareTo(b.$2);
    });
    return <VersetCorpus>[
      for (final (int, int) n in notes) _versets[n.$2].verset,
    ];
  }

  /// Tous les mots, dans n'importe quel ordre.
  List<VersetCorpus> _tousLesMots(List<String> mots) => <VersetCorpus>[
    for (final _VersetIndexe v in _versets)
      if (mots.every((String m) => ' ${v.large} '.contains(' $m '))) v.verset,
  ];
}
