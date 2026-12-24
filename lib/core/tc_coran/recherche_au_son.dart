// Chercher dans le Coran en lettres latines, comme on l'entend : « qoul houwa
// allah », « inna a3tayna », « rabbi zidni ilma » ; et les noms des sourates,
// ecrits comme chacun les ecrit.
//
// Regles reprises de l'essai montre au directeur le 23/12/2026
// (`outils/moushaf-essai/chercher.js`) : chaque verset s'ecrit une fois comme il
// se dit, la phrase tapee recoit la meme ecriture, et les deux se comparent. Le
// texte affiche ne change pas.

import 'dart:math' as math;
import 'dart:typed_data';

import 'port_corpus_coran.dart';

const Map<String, String> _sons = <String, String>{
  'ب': 'b', 'ت': 't', 'ث': 't', 'ج': 'j', 'ح': 'h', 'خ': 'X', 'د': 'd', //
  'ذ': 'd', 'ر': 'r', 'ز': 'z', 'س': 's', 'ش': 'S', 'ص': 's', 'ض': 'd', //
  'ط': 't', 'ظ': 'd', 'غ': 'G', 'ف': 'f', 'ق': 'k', 'ك': 'k', 'ل': 'l', //
  'م': 'm', 'ن': 'n', 'ه': 'h', 'ة': 't', //
};

const Map<String, String> _voyelles = <String, String>{
  '\u064E': 'a', '\u064F': 'u', '\u0650': 'i', '\u064B': 'an', //
  '\u064C': 'un', '\u064D': 'in', '\u0670': 'a', '\u0657': 'an', //
  '\u065E': 'un', '\u0656': 'in', //
};

/// Les lettres d'ouverture se disent par leur nom.
const Map<String, String> _ouvertures = <String, String>{
  'الم': 'aliflammim', 'المص': 'aliflammimsad', 'الر': 'aliflamra', //
  'المر': 'aliflammimra', 'كهيعص': 'kafhaiainsad', 'طه': 'taha', //
  'طسم': 'tasinmim', 'طس': 'tasin', 'يس': 'iasin', 'ص': 'sad', //
  'حم': 'hamim', 'عسق': 'ainsinkaf', 'ق': 'kaf', 'ن': 'nun', //
};

final RegExp _marque = RegExp('[\u064B-\u0652\u0656\u0657\u065E\u06E1]');
final RegExp _voyelleBreve = RegExp('[\u064E-\u0650]');
final RegExp _horsLettres = RegExp('[^\u0621-\u064A]');
final RegExp _doubles = RegExp(r'(.)\1+');
final RegExp _voyellesLatines = RegExp('[aiu]');

String _serrer(String s) =>
    s.replaceAllMapped(_doubles, (Match m) => m.group(1)!);

String _os(String s) => _serrer(s.replaceAll(_voyellesLatines, ''));

/// Un mot du Coran, comme il se dit ; [debut] : le premier du verset (la hamza
/// de liaison s'y entend).
String _dire(String mot, {required bool debut}) {
  final StringBuffer r = StringBuffer();
  String a(int i) => i < mot.length ? mot[i] : '';
  bool marque(int i) => a(i).isNotEmpty && _marque.hasMatch(a(i));
  for (int i = 0; i < mot.length; i++) {
    final String c = mot[i];
    if (_voyelles[c] case final String v) {
      r.write(v);
      continue;
    }
    if (c == 'ٱ') {
      // L'article devant une lettre solaire ne se dit pas.
      final bool solaire =
          a(i + 1) == 'ل' &&
          !marque(i + 2) &&
          _sons.containsKey(a(i + 2)) &&
          (a(i + 3) == '\u0651' || a(i + 4) == '\u0651');
      if (solaire) {
        if (debut) r.write('a');
        i++;
      } else if (debut) {
        r.write(a(i + 1) == 'ل' ? 'a' : 'i');
      }
      continue;
    }
    if (c == 'و' || c == 'ي' || c == 'ى') {
      final bool dite =
          marque(i + 1) || (a(i + 1) == '\u0653' && marque(i + 2));
      if (a(i + 1) != '\u0670' && dite) r.write(c == 'و' ? 'u' : 'i');
      continue;
    }
    r.write(_sons[c] ?? '');
  }
  return r.toString();
}

const Map<String, String> _accents = <String, String>{
  'à': 'a', 'â': 'a', 'ä': 'a', 'ā': 'a', 'á': 'a', 'é': 'e', 'è': 'e', //
  'ê': 'e', 'ë': 'e', 'ē': 'e', 'î': 'i', 'ï': 'i', 'ī': 'i', 'í': 'i', //
  'ô': 'o', 'ö': 'o', 'ō': 'o', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ù': 'u', //
  'ú': 'u', 'ḥ': 'h', 'ṣ': 's', 'ḍ': 'd', 'ṭ': 't', 'ẓ': 'z', 'ḏ': 'd', //
  'ṯ': 't', 'ḫ': 'kh', 'ġ': 'gh', 'š': 'sh', 'ç': 's', //
};

String _sansAccents(String s) => s
    .toLowerCase()
    .split('')
    .map((String c) => _accents[c] ?? c)
    .join()
    .replaceAll(RegExp("[\u0300-\u036F‘’'`ʿʾ]"), '');

/// Ce que la personne tape, ecrit comme [_dire] ecrit le verset.
String _entendre(String tape) => _sansAccents(tape)
    .replaceAllMapped(
      RegExp(r'([bcdfgjklmnqrstwz])e(?=[\s-]|$)'),
      (Match m) => m.group(1)!,
    )
    .replaceAll(RegExp('c(?=[eiy])'), 's')
    .replaceAll('dj', 'j')
    .replaceAll(RegExp('ch|sh'), 'S')
    .replaceAll(RegExp('kh|5'), 'X')
    .replaceAll('gh', 'G')
    .replaceAll('th', 't')
    .replaceAll('dh', 'd')
    .replaceAll(RegExp('ou|oo'), 'u')
    .replaceAll('ee', 'i')
    .replaceAll('7', 'h')
    .replaceAll(RegExp('[q9c]'), 'k')
    .replaceAll('w', 'u')
    .replaceAll(RegExp('[ye]'), 'i')
    .replaceAll('o', 'u')
    .replaceAll(RegExp('[^bdfghijklmnrstzuaXSG]'), '');

/// Le nombre de lettres a changer, ajouter ou retirer.
int ecartDeLettres(String a, String b) {
  List<int> avant = List<int>.generate(b.length + 1, (int i) => i);
  for (int i = 1; i <= a.length; i++) {
    final List<int> ligne = List<int>.filled(b.length + 1, i);
    for (int j = 1; j <= b.length; j++) {
      ligne[j] = math.min(
        math.min(avant[j] + 1, ligne[j - 1] + 1),
        avant[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      );
    }
    avant = ligne;
  }
  return avant[b.length];
}

/// Le passage de [texte] le plus proche de [cle], a [max] lettres pres, ou
/// `null`.
({int debut, int fin, int ecart})? passageProche(
  String texte,
  String cle,
  int max,
) {
  final int n = cle.length;
  List<int> cout = List<int>.generate(n + 1, (int k) => k);
  List<int> debuts = List<int>.filled(n + 1, 0);
  int meilleur = max + 1;
  ({int debut, int fin, int ecart})? trouve;
  for (int j = 1; j <= texte.length; j++) {
    final List<int> c = List<int>.filled(n + 1, 0);
    final List<int> d = List<int>.filled(n + 1, j);
    for (int k = 1; k <= n; k++) {
      final int change = cout[k - 1] + (texte[j - 1] == cle[k - 1] ? 0 : 1);
      final int retire = c[k - 1] + 1;
      final int ajoute = cout[k] + 1;
      if (change <= retire && change <= ajoute) {
        c[k] = change;
        d[k] = debuts[k - 1];
      } else if (ajoute <= retire) {
        c[k] = ajoute;
        d[k] = debuts[k];
      } else {
        c[k] = retire;
        d[k] = d[k - 1];
      }
    }
    cout = c;
    debuts = d;
    if (c[n] < meilleur) {
      meilleur = c[n];
      trouve = (debut: d[n], fin: j, ecart: meilleur);
    }
  }
  return trouve;
}

/// Ce qu'une recherche dans le texte a trouve : [exacts] contient ce qui est
/// tape ; sinon [proches] en est a une ou deux lettres, le plus proche d'abord.
/// Jamais les deux.
class VersetsTrouves {
  /// Des versets qui contiennent ce qui est tape.
  const VersetsTrouves.exacts(this.exacts) : proches = const <VersetCorpus>[];

  /// Des versets qui s'en approchent seulement.
  const VersetsTrouves.proches(this.proches) : exacts = const <VersetCorpus>[];

  /// Les versets qui contiennent ce qui est tape.
  final List<VersetCorpus> exacts;

  /// Les versets les plus proches, quand aucun ne le contient.
  final List<VersetCorpus> proches;
}

/// Coupe un long calcul : rend la main a l'ecran tous les [pas] tours. Un
/// navigateur n'a qu'un fil : l'attente animee doit pouvoir avancer.
Future<void>? laisserPasser(int tour, {int pas = 300}) =>
    tour > 0 && tour % pas == 0 ? Future<void>.delayed(Duration.zero) : null;

/// Un texte sans espaces, et le mot d'ou vient chaque lettre.
class _Piste {
  const _Piste(this.texte, this.mots);

  final String texte;
  final Uint8List mots;

  /// Vrai quand la lettre [i] commence un mot.
  bool commenceMot(int i) => i == 0 || mots[i - 1] != mots[i];
}

/// L'index du Coran tel qu'il s'entend.
class RechercheAuSon {
  RechercheAuSon._(this._versets);

  /// Ecrit chaque verset comme il se dit. [sansBasmala] rend le texte d'un
  /// verset sans la basmala d'ouverture.
  static Future<RechercheAuSon> depuis(
    List<VersetCorpus> versets,
    String Function(VersetCorpus verset) sansBasmala,
  ) async {
    final RechercheAuSon index = RechercheAuSon._(versets);
    for (int n = 0; n < versets.length; n++) {
      if (laisserPasser(n) case final Future<void> pause) await pause;
      index._ajouter(versets[n], sansBasmala);
    }
    return index;
  }

  void _ajouter(
    VersetCorpus v,
    String Function(VersetCorpus verset) sansBasmala,
  ) {
    final StringBuffer son = StringBuffer();
    final List<int> deSon = <int>[];
    final StringBuffer os = StringBuffer();
    final List<int> deOs = <int>[];
    String derniereSon = '';
    String derniereOs = '';
    final List<String> mots = sansBasmala(v).split(' ');
    for (int i = 0; i < mots.length; i++) {
      final String? ouverture =
          i == 0 && v.numero <= 2 && !_voyelleBreve.hasMatch(mots[i])
          ? _ouvertures[mots[i].replaceAll(_horsLettres, '')]
          : null;
      final String dit = ouverture ?? _dire(mots[i], debut: i == 0);
      for (int k = 0; k < dit.length; k++) {
        final String c = dit[k];
        if (c != derniereSon) {
          son.write(c);
          deSon.add(math.min(i, 255));
          derniereSon = c;
        }
        if (c != 'a' && c != 'i' && c != 'u' && c != derniereOs) {
          os.write(c);
          deOs.add(math.min(i, 255));
          derniereOs = c;
        }
      }
    }
    _son.add(_Piste(son.toString(), Uint8List.fromList(deSon)));
    _squelette.add(_Piste(os.toString(), Uint8List.fromList(deOs)));
    final int numero = _son.length - 1;
    for (final String mot in mots) {
      for (final String forme in _formesDe[mot] ??= _formes(mot)) {
        final List<int> versets = _motsEntiers[forme] ??= <int>[];
        if (versets.isEmpty || versets.last != numero) versets.add(numero);
      }
    }
  }

  final List<VersetCorpus> _versets;
  final List<_Piste> _son = <_Piste>[];
  final List<_Piste> _squelette = <_Piste>[];

  /// Les versets de chaque mot, comme il se dit seul : une recherche courte («
  /// allah », « moussa », « sabr ») ne vaut que pour un mot entier.
  final Map<String, List<int>> _motsEntiers = <String, List<int>>{};
  final Map<String, Set<String>> _formesDe = <String, Set<String>>{};

  /// En dessous, ce qui s'entend se trouve au milieu de trop de mots.
  static const int _sonsDansUnMot = 5;
  static const int _sonsMinimum = 3;

  static final RegExp _finDeMot = RegExp(r'(an|in|un|a|i|u)$');
  static const String _appel = 'ي\u064E\u0670';
  static final RegExp _liaison = RegExp('^(ua|fa|bi|ka|ta)');

  /// Un mot dit seul : tel quel, sans sa voyelle de fin, sans ce qui s'y colle
  /// (« wa », « bi »...), sans l'article.
  static Set<String> _formes(String mot) {
    final int alif = mot.indexOf('ٱل');
    final String entier = _serrer(_dire(mot, debut: true));
    final Set<String> debuts = <String>{entier};
    if (alif > 0) {
      debuts.add(_serrer(_dire(mot.substring(alif), debut: true)));
    } else if (mot.startsWith(_appel) && entier.startsWith('ia')) {
      // « يَٰمُوسَىٰ », « يَٰٓـَٔادَمُ » : le mushaf colle « ya » au nom.
      final String nom = entier.substring(2);
      debuts.addAll(<String>[nom, 'a$nom']);
    } else if (_liaison.hasMatch(entier)) {
      debuts.add(entier.replaceFirst(_liaison, ''));
    }
    if (alif >= 0) {
      // « ٱلصَّبْر » se tape « sabr », sans l'article.
      debuts.add(
        _serrer(
          _dire(
            mot.substring(alif + 2).replaceFirst('\u0652', ''),
            debut: false,
          ),
        ),
      );
    }
    return <String>{
      for (final String d in debuts) ...<String>[
        d,
        d.replaceFirst(_finDeMot, ''),
      ],
    };
  }

  /// Les versets ou s'entend [requete], les plus proches d'abord.
  Future<VersetsTrouves> chercher(String requete) async {
    final String son = _serrer(_entendre(requete));
    final String os = _os(son);
    if (son.length < _sonsMinimum || os.isEmpty) {
      return const VersetsTrouves.exacts(<VersetCorpus>[]);
    }
    if (son.length < _sonsDansUnMot || os.length < 2) {
      return VersetsTrouves.exacts(_rendre(_motsEntiers[son] ?? const <int>[]));
    }
    final String sansVoyelle = son.replaceFirst(RegExp('^[aiu]'), '');
    final Map<int, int> rangs = <int, int>{};
    for (final String cle in <String>{son, sansVoyelle}) {
      for (final MapEntry<int, int> r in _dans(_son, cle).entries) {
        rangs.putIfAbsent(r.key, () => r.value);
      }
    }
    final List<int> exacts = _parRang(rangs);
    final Map<int, double> notes = <int, double>{};
    if (os.length >= 3) {
      final double seuil = os.length < 4 ? 0.34 : 0.6;
      for (int i = 0; i < _squelette.length; i++) {
        final int p = _squelette[i].texte.indexOf(os);
        if (p < 0) continue;
        final double note = _note(son, i, p, p + os.length);
        if (note < seuil) notes[i] = note;
      }
    }
    if (exacts.isEmpty && notes.isEmpty) {
      if (os.length > 5) {
        final List<int> suite = <int>{
          ..._surPlusieurs(_son, son),
          ..._surPlusieurs(_squelette, os),
        }.toList();
        if (suite.isNotEmpty) return VersetsTrouves.exacts(_rendre(suite));
      }
      // Une faute permise pour cinq lettres.
      if (os.length > 4) {
        final int max = math.max(1, os.length ~/ 5);
        for (int i = 0; i < _squelette.length; i++) {
          if (laisserPasser(i) case final Future<void> pause) await pause;
          final ({int debut, int fin, int ecart})? p = passageProche(
            _squelette[i].texte,
            os,
            max,
          );
          if (p == null || p.fin <= p.debut) continue;
          final double note = _note(son, i, p.debut, p.fin);
          if (note < 0.55) notes[i] = note;
        }
        return VersetsTrouves.proches(_rendre(_parNote(notes)));
      }
    }
    return VersetsTrouves.exacts(
      _rendre(<int>{...exacts, ..._parNote(notes)}.toList()),
    );
  }

  static List<int> _parNote(Map<int, double> notes) => notes.keys.toList()
    ..sort((int a, int b) {
      final int par = (notes[a]! * 8).round().compareTo(
        (notes[b]! * 8).round(),
      );
      return par != 0 ? par : a.compareTo(b);
    });

  List<VersetCorpus> _rendre(List<int> indices) => <VersetCorpus>[
    for (final int i in indices) _versets[i],
  ];

  /// 0 : au debut du verset ; 1 : au debut d'un mot ; 2 : ailleurs.
  static Map<int, int> _dans(List<_Piste> pistes, String cle) => <int, int>{
    for (int i = 0; i < pistes.length; i++)
      if (pistes[i].texte.indexOf(cle) case final int p when p >= 0)
        i: p == 0 ? 0 : (pistes[i].commenceMot(p) ? 1 : 2),
  };

  static List<int> _parRang(Map<int, int> rangs) =>
      rangs.keys.toList()..sort((int a, int b) {
        final int par = rangs[a]!.compareTo(rangs[b]!);
        return par != 0 ? par : a.compareTo(b);
      });

  /// L'ecart entre ce qui est tape et les mots entendus entre [debut] et [fin]
  /// du squelette, en part de la longueur tapee.
  double _note(String son, int i, int debut, int fin) {
    final _Piste os = _squelette[i];
    final _Piste entier = _son[i];
    final int de = entier.mots.indexOf(os.mots[debut]);
    final int a = entier.mots.lastIndexOf(os.mots[fin - 1]);
    if (de < 0 || a < de) return 1;
    return ecartDeLettres(son, entier.texte.substring(de, a + 1)) / son.length;
  }

  /// Une phrase recitee d'un trait court sur deux a quatre versets : le premier
  /// est rendu.
  List<int> _surPlusieurs(List<_Piste> pistes, String cle) => <int>[
    for (int i = 0; i + 1 < pistes.length; i++)
      if (_court(pistes, i, cle)) i,
  ];

  bool _court(List<_Piste> pistes, int i, String cle) {
    final String premier = pistes[i].texte;
    final StringBuffer suite = StringBuffer(premier);
    for (int k = 1; k < 4 && i + k < pistes.length; k++) {
      if (_versets[i + k].sourate != _versets[i].sourate) break;
      suite.write(pistes[i + k].texte);
    }
    final int p = _serrer(suite.toString()).indexOf(cle);
    return p >= 0 && p < premier.length;
  }
}

/// Les noms des sourates en lettres latines.
class NomsDesSourates {
  /// Prepare les noms de [sourates].
  NomsDesSourates(List<SourateVM> sourates)
    : _cles = <(SourateVM, String, String)>[
        for (final SourateVM s in sourates)
          if (_cle(s.nomTranslittere) case (final String x, final String os))
            (s, x, os),
      ];

  final List<(SourateVM, String, String)> _cles;

  static final RegExp _titre = RegExp(
    r'^\s*(sourate|surate|surah|surat|sourat|sura)\s+',
  );
  static final RegExp _article = RegExp(
    r'^(al|an|as|ash|ach|at|ath|ad|adh|ar|az|el|en|es|ech|et|ed|er|ez|l)[- ]+',
  );
  static final RegExp _articleColle = RegExp(
    '^(al|an|as|ach|ash|at|ad|ar|az|el)(?=[a-z]{3})',
  );

  /// Les autres noms de quelques sourates, et leurs premiers mots.
  static const Map<String, int> _aussi = <String, int>{
    'mumin': 40, 'bani israil': 17, 'iqra': 96, 'amma': 78, //
    'inchirah': 94, 'alam nachrah': 94, 'dahr': 76, 'tabarak': 67, //
    'lahab': 111, 'abi lahab': 111, 'baraa': 9, 'hamim': 41, 'ha mim': 41, //
    'noun': 68, 'nun': 68, //
  };

  static (String, String) _cle(String nom) {
    final String x = _serrer(
      _entendre(
        _sansAccents(nom)
            .trim()
            .replaceFirst(_titre, '')
            .replaceFirst(_article, ''),
      ),
    );
    return (x, _os(x));
  }

  /// Les sourates que [requete] nomme, la plus proche d'abord.
  List<SourateVM> chercher(String requete) {
    final (String, String) entier = _cle(requete);
    if (entier.$1.length < 2) return const <SourateVM>[];
    final (String, String) sansArticle = _cle(
      requete
          .toLowerCase()
          .trim()
          .replaceFirst(_titre, '')
          .replaceFirst(_articleColle, ''),
    );
    final List<(double, SourateVM)> notes = <(double, SourateVM)>[];
    final int? aussi = _aussi[requete.toLowerCase().trim()];
    for (final (SourateVM s, String x, String os) in _cles) {
      double note = s.numero == aussi ? -1 : 9;
      for (final (String kx, String kos) in <(String, String)>[
        entier,
        sansArticle,
      ]) {
        if (kx.isEmpty) continue;
        note = math.min(note, _note(x, os, kx, kos));
      }
      if (note < 9) notes.add((note, s));
    }
    if (notes.isEmpty) return const <SourateVM>[];
    final double mieux = notes
        .map(((double, SourateVM) n) => n.$1)
        .reduce(math.min);
    notes
      ..removeWhere(((double, SourateVM) n) => mieux <= 1.5 && n.$1 > 2)
      ..sort(((double, SourateVM) a, (double, SourateVM) b) {
        final int par = a.$1.compareTo(b.$1);
        return par != 0 ? par : a.$2.numero.compareTo(b.$2.numero);
      });
    return <SourateVM>[for (final (double, SourateVM) n in notes) n.$2];
  }

  static double _note(String x, String os, String kx, String kos) {
    if (x == kx) return 0;
    if (kos.isNotEmpty && os == kos) {
      final int ecart = ecartDeLettres(x, kx);
      if (ecart <= 2) return 1 + ecart / 10;
    }
    if (kx.length > 2 && x.startsWith(kx)) return 2;
    if (kx.length > 3 && x.contains(kx)) return 3;
    if (kos.length > 2 && os == kos) return 4;
    if (kx.length > 4 && ecartDeLettres(x, kx) <= 1) return 5;
    return 9;
  }
}
