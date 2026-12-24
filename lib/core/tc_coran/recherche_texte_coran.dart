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

  /// Vrai quand [tapes] se suivent dans [verset] ; « و », « ف », « ب », « ك »
  /// peuvent etre colles au premier.
  static bool suite(List<String> verset, List<String> tapes) {
    for (int i = 0; i + tapes.length <= verset.length; i++) {
      final String premier = verset[i];
      final bool debut =
          _pareils(premier, tapes.first) ||
          (premier.length > 1 &&
              'وفبك'.contains(premier[0]) &&
              _pareils(premier.substring(1), tapes.first));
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
    final List<VersetCorpus> ecrits = _phrase(
      proche,
      (_VersetIndexe v) => v.proche,
    ).expand((List<VersetCorpus> r) => r).toList();
    if (ecrits.isNotEmpty) return VersetsTrouves(exacts: ecrits);
    final String large = CleArabe.large(proche);
    if (large.isEmpty) return const VersetsTrouves();
    // La cle large confond des mots differents (« سلمان », « أسلمنا ») : elle ne
    // vaut que pour des mots entiers.
    final List<List<VersetCorpus>> larges = _phrase(
      large,
      (_VersetIndexe v) => v.large,
    );
    final List<String> tapes = proche.split(' ');
    final List<VersetCorpus> memes = <VersetCorpus>[];
    final List<VersetCorpus> bouts = <VersetCorpus>[];
    for (final VersetCorpus v in <VersetCorpus>[...larges[0], ...larges[1]]) {
      (_MemeMot.suite(_motsMarques(v), tapes) ? memes : bouts).add(v);
    }
    bouts.addAll(<VersetCorpus>[...larges[2], ...larges[3]]);
    if (memes.isNotEmpty) {
      return VersetsTrouves(exacts: memes, proches: bouts);
    }
    final List<String> mots = large.split(' ');
    if (mots.length > 1) {
      final List<VersetCorpus> suite = _surDeuxVersets(large, tapes);
      if (suite.isNotEmpty) return VersetsTrouves(exacts: suite);
      final List<VersetCorpus> tous = <VersetCorpus>[
        for (final VersetCorpus v in _tousLesMots(mots))
          if (tapes.every(
            (String m) => _MemeMot.suite(_motsMarques(v), <String>[m]),
          ))
            v,
      ];
      if (tous.isNotEmpty) return VersetsTrouves(exacts: tous);
    }
    return VersetsTrouves(
      proches: bouts.isNotEmpty ? bouts : await _aUneFautePres(large),
    );
  }

  static List<String> _motsMarques(VersetCorpus v) =>
      CleArabe.proche(_sansBasmala(v), dague: _MemeMot.dague).split(' ');

  /// Les versets qui portent [cle], par rang ([_rang]).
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
  List<VersetCorpus> _surDeuxVersets(String cle, List<String> tapes) =>
      <VersetCorpus>[
        for (int i = 0; i + 1 < _versets.length; i++)
          if (_versets[i].verset.sourate == _versets[i + 1].verset.sourate &&
              ' ${_versets[i].large} ${_versets[i + 1].large} '.contains(
                ' $cle ',
              ) &&
              _MemeMot.suite(<String>[
                ..._motsMarques(_versets[i].verset),
                ..._motsMarques(_versets[i + 1].verset),
              ], tapes))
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
