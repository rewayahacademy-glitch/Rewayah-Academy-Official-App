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
  static String proche(String texte) => texte
      // « ٱلَّيْل » s'ecrit avec un seul lam dans le mushaf.
      .replaceAll(_nuit, 'الليل')
      .replaceAll(_dagueFinale, 'ي')
      .replaceAll(_dagueSurLettre, 'ا')
      .replaceAll('\u0670', 'ا')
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

  /// Le nombre de versets indexes.
  int get nombreVersets => _versets.length;

  /// En dessous, un debut de mot ne se cherche pas : trop de versets.
  static const int _lettresDebutDeMot = 3;

  /// Les versets ou se trouve [requete], les plus proches d'abord, puis dans
  /// l'ordre du mushaf.
  List<VersetCorpus> chercher(String requete) {
    final String proche = CleArabe.proche(requete);
    if (proche.isEmpty) return const <VersetCorpus>[];
    final List<VersetCorpus> exacts = _phrase(
      proche,
      (_VersetIndexe v) => v.proche,
    );
    if (exacts.isNotEmpty) return exacts;
    final String large = CleArabe.large(proche);
    if (large.isEmpty) return const <VersetCorpus>[];
    final List<VersetCorpus> larges = _phrase(
      large,
      (_VersetIndexe v) => v.large,
    );
    if (larges.isNotEmpty) return larges;
    final List<String> mots = large.split(' ');
    if (mots.length < 2) return const <VersetCorpus>[];
    final List<VersetCorpus> suite = _surDeuxVersets(large);
    return suite.isNotEmpty ? suite : _tousLesMots(mots);
  }

  List<VersetCorpus> _phrase(String cle, String Function(_VersetIndexe) lire) {
    final List<List<VersetCorpus>> rangs = <List<VersetCorpus>>[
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
          (pour != null && ' $texte'.contains(pour) ? 1 : null);
      if (rang != null) rangs[rang].add(v.verset);
    }
    return <VersetCorpus>[...rangs[0], ...rangs[1], ...rangs[2]];
  }

  /// 0 : des mots entiers (« و », « ف », « ب », « ك » colles acceptes) ;
  /// 1 : un debut de mot ; 2 : dans un mot ; `null` : absent.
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
      if (finMot && (debutMot || colle)) return 0;
      if (partiel) {
        final int rang = debutMot || colle ? 1 : 2;
        if (meilleur == null || rang < meilleur) meilleur = rang;
      }
      i = texte.indexOf(cle, i + 1);
    }
    return meilleur;
  }

  /// Une phrase recitee d'un trait peut courir sur deux versets : le premier
  /// des deux est rendu.
  List<VersetCorpus> _surDeuxVersets(String cle) => <VersetCorpus>[
    for (int i = 0; i + 1 < _versets.length; i++)
      if (_versets[i].verset.sourate == _versets[i + 1].verset.sourate &&
          ' ${_versets[i].large} ${_versets[i + 1].large} '.contains(' $cle '))
        _versets[i].verset,
  ];

  /// Tous les mots, dans n'importe quel ordre.
  List<VersetCorpus> _tousLesMots(List<String> mots) => <VersetCorpus>[
    for (final _VersetIndexe v in _versets)
      if (mots.every((String m) => ' ${v.large} '.contains(' $m '))) v.verset,
  ];
}

/// Les noms des sourates, tels qu'on les tape en lettres latines.
abstract final class CleNomSourate {
  static final RegExp _titre = RegExp(
    r'^(sourate|surate|surah|sourat|sura)\s*',
  );
  static const Map<String, String> _accents = <String, String>{
    'à': 'a', 'â': 'a', 'ä': 'a', 'ā': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', //
    'ë': 'e', 'î': 'i', 'ï': 'i', 'ī': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o', //
    'û': 'u', 'ü': 'u', 'ū': 'u', 'ù': 'u', 'ḥ': 'h', 'ṣ': 's', 'ḍ': 'd', //
    'ṭ': 't', 'ẓ': 'z', 'ç': 's',
  };

  /// La cle d'un nom : « Yaseen », « Yassin » et « ya sin » se rejoignent.
  static String de(String nom) {
    final StringBuffer lettres = StringBuffer();
    for (final String c in nom.toLowerCase().trim().split('')) {
      lettres.write(_accents[c] ?? c);
    }
    return lettres
        .toString()
        .replaceFirst(_titre, '')
        .replaceAll(RegExp('[^a-z0-9]'), '')
        .replaceAll('ee', 'i')
        .replaceAll('oo', 'u')
        .replaceAll('ou', 'u')
        .replaceAll('ch', 'sh')
        .replaceAll('y', 'i')
        .replaceAllMapped(RegExp(r'(.)\1+'), (Match m) => m[1]!);
  }

  /// Vrai quand [cle] designe le nom [nom], a une faute de frappe pres.
  static bool proche(String cle, String nom) {
    if (cle.length < 4) return false;
    final String complet = de(nom);
    final int tiret = nom.indexOf('-');
    final String court = tiret < 0 ? complet : de(nom.substring(tiret + 1));
    return _ecart(cle, complet) <= 1 || _ecart(cle, court) <= 1;
  }

  /// Le nombre de lettres a changer, ajouter ou retirer.
  static int _ecart(String a, String b) {
    if ((a.length - b.length).abs() > 1) return 2;
    List<int> avant = List<int>.generate(b.length + 1, (int i) => i);
    for (int i = 1; i <= a.length; i++) {
      final List<int> ligne = List<int>.filled(b.length + 1, i);
      for (int j = 1; j <= b.length; j++) {
        final int change = avant[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
        final int ajoute = ligne[j - 1] + 1;
        final int retire = avant[j] + 1;
        ligne[j] = change < ajoute
            ? (change < retire ? change : retire)
            : (ajoute < retire ? ajoute : retire);
      }
      avant = ligne;
    }
    return avant[b.length];
  }
}
