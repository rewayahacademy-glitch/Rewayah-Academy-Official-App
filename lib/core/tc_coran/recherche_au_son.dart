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

/// Les lettres que [_sons] confond avec une autre, ou oublie.
const Map<String, String> _sonsFins = <String, String>{
  'ع': '3', 'ح': '7', 'ق': '9', 'ة': 'T', 'ث': 'c', //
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
///
/// [fins] : les lettres que les sons confondent restent distinctes (ع « 3 », ح «
/// 7 », ق « 9 », ة « T », ث « c »,
/// l'alif long qui finit un mot « A ») et la hamza de liaison se note « W ». [lettres] recoit
/// alors, pour chaque son, la place de sa lettre dans le mot.
String _dire(
  String mot, {
  required bool debut,
  bool fins = false,
  List<int>? lettres,
}) {
  final StringBuffer r = StringBuffer();
  String a(int i) => i < mot.length ? mot[i] : '';
  bool marque(int i) => a(i).isNotEmpty && _marque.hasMatch(a(i));
  void ecrire(int i, String son) {
    r.write(son);
    for (int k = 0; k < son.length; k++) {
      lettres?.add(i);
    }
  }

  for (int i = 0; i < mot.length; i++) {
    final String c = mot[i];
    if (_voyelles[c] case final String v) {
      ecrire(i, v);
      continue;
    }
    if (c == 'ٱ') {
      // L'article devant une lettre solaire ne se dit pas.
      final bool solaire =
          a(i + 1) == 'ل' &&
          !marque(i + 2) &&
          _sons.containsKey(a(i + 2)) &&
          (a(i + 3) == '\u0651' || a(i + 4) == '\u0651');
      if (fins) ecrire(i, 'W');
      if (solaire) {
        if (debut && !fins) ecrire(i, 'a');
        i++;
      } else if (debut && !fins) {
        ecrire(i, a(i + 1) == 'ل' ? 'a' : 'i');
      }
      continue;
    }
    if (c == 'و' || c == 'ي' || c == 'ى') {
      final bool dite =
          marque(i + 1) || (a(i + 1) == '\u0653' && marque(i + 2));
      if (a(i + 1) != '\u0670' && dite) ecrire(i, c == 'و' ? 'u' : 'i');
      continue;
    }
    ecrire(i, (fins ? _sonsFins[c] : null) ?? _sons[c] ?? '');
  }
  if (fins && _alifFinal.hasMatch(mot)) ecrire(mot.length - 1, 'A');
  return r.toString();
}

/// Un alif long a la fin : « شِئْنَا » n'est pas « شِئْن » et sa voyelle de cas. L'alif
/// d'un tanwin ne se dit pas.
final RegExp _alifFinal = RegExp('[^\u064B][اى][\u06D6-\u06ED\u0653]*\$');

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
///
/// [fins] : « 3 », « 7 », « 9 » et « q » restent tels quels, « th » devient « Q »
/// (« fath » se lit t puis h, « thalatha » non).
String _entendre(String tape, {bool fins = false}) =>
    // Le « e » muet se retire avant les accents : « café » finit par un son.
    _sansAccents(
          tape.toLowerCase().replaceAllMapped(
            RegExp(r'([bcdfgjklmnqrstwz])e(?=[\s-]|$)'),
            (Match m) => m.group(1)!,
          ),
        )
        .replaceAll(RegExp('c(?=[eiy])'), 's')
        .replaceAll('ph', 'f')
        .replaceAll('dj', 'j')
        .replaceAll(RegExp('ch|sh'), 'S')
        .replaceAll(RegExp('kh|5'), 'X')
        .replaceAll('gh', 'G')
        .replaceAll('th', fins ? 'Q' : 't')
        .replaceAll('dh', 'd')
        .replaceAll(RegExp('ou|oo'), 'u')
        .replaceAll('ee', 'i')
        .replaceAll('c', 'k')
        .replaceAll('q', '9')
        .replaceAll('7', fins ? '7' : 'h')
        .replaceAll('9', fins ? '9' : 'k')
        .replaceAll('3', fins ? '3' : '')
        .replaceAll('w', 'u')
        .replaceAll(RegExp('[ye]'), 'i')
        .replaceAll('o', 'u')
        .replaceAll(RegExp('[^bdfghijklmnrstzuaXSGQ379]'), '');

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
/// tape ; [proches] s'en approche seulement, le plus proche d'abord. Un verset
/// n'est jamais donne pour ce qu'il n'est pas : un doute le range dans
/// [proches].
class VersetsTrouves {
  /// Cree la reponse.
  const VersetsTrouves({
    this.exacts = const <VersetCorpus>[],
    this.proches = const <VersetCorpus>[],
  });

  /// Les versets qui contiennent ce qui est tape.
  final List<VersetCorpus> exacts;

  /// Les versets proches, jamais deja dans [exacts].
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

/// Un mot du mushaf, sons fins, et les places ou un mot commence vraiment : son
/// debut, puis apres « wa », « fa », « bi », « li », « ka » ou l'article qui s'y
/// collent.
class _MotEntendu {
  const _MotEntendu(
    this.sons,
    this.debuts, {
    this.allah = false,
    this.lettresNommees = false,
    int? radical,
  }) : radical = radical ?? sons.length;

  factory _MotEntendu.de(String mot, Set<String> mots) {
    final List<int> lettres = <int>[];
    final String sons = _dire(mot, debut: false, fins: true, lettres: lettres);
    final Set<int> debuts = <int>{0};
    int i = 0;
    void noter() {
      final int k = lettres.indexWhere((int l) => l >= i);
      if (k >= 0) debuts.add(k);
    }

    for (int tour = 0; tour < 2; tour++) {
      final String? colle = _colle.matchAsPrefix(mot, i)?.group(0);
      if (colle == null) break;
      final String reste = mot.substring(i + colle.length);
      // « وَجَدَ » n'est pas « wa » puis « jada » : le reste doit etre un mot du
      // Coran a lui seul.
      if (!reste.startsWith('ٱ') && !mots.contains(_sansFin(reste))) break;
      i += colle.length;
      noter();
    }
    if (_article.matchAsPrefix(mot, i)?.group(0) case final String article) {
      i += article.length;
      noter();
    } else if (_vocatif.matchAsPrefix(mot, i)?.group(0) case final String ya) {
      i += ya.length;
      noter();
    }
    // La voyelle de cas : un signe pose sur la derniere lettre, jamais une
    // lettre (« وَلَا » n'est pas « وَلَوْ » ni « وَلَئِنْ »).
    final Match? cas = _cas.firstMatch(mot);
    final int radical = cas == null
        ? -1
        : lettres.indexWhere((int l) => l >= cas.start);
    return _MotEntendu(
      sons,
      debuts.toList(),
      allah: _allah.hasMatch(mot),
      radical: radical < 0 ? null : radical,
    );
  }

  final String sons;
  final List<int> debuts;
  final bool allah;

  /// La place ou commence la voyelle de cas ; la fin du mot s'il n'en a pas.
  final int radical;

  /// Les lettres d'ouverture, dites par leur nom : « ya sin » s'y coupe.
  final bool lettresNommees;

  static final RegExp _allah = RegExp(
    '^(?:ٱ|ب\u0650ٱ|)ل[\u0650]?ل\u0651?\u064E?\u0651?ه[\u064B-\u0652]?',
  );
  static final RegExp _colle = RegExp(
    '[وفلك]\u0651?\u064E|[وفك]\u064E\u0651|[بل]\u0651?\u0650|[بل]\u0650\u0651',
  );
  static final RegExp _cas = RegExp(
    '(?:[\u064E-\u0650\u064C\u064D]|\u064B[اى]?)[\u06D6-\u06ED]*\$',
  );
  static final RegExp _article = RegExp('ٱل\u0652?|(?<=ل\u0650)ل\u0652');
  static final RegExp _vocatif = RegExp('ي\u064E\u0670\u0653?\u0640?');
  static final RegExp _fin = RegExp('[\u064B-\u0650\u06D6-\u06ED]+\$');

  /// Le mot sans sa voyelle de fin.
  static String _sansFin(String mot) => mot.replaceFirst(_fin, '');
}

/// Ce que la personne tape, compare aux mots entendus : les sons, dans l'ordre,
/// sans rien de moins. Un ع que l'on ne tape pas est permis ; un « 3 » tape
/// l'exige.
class _Saisie {
  factory _Saisie(String requete) {
    final List<_Saisie> mots = <_Saisie>[
      for (final String m in requete.trim().split(RegExp(r'[\s-]+')))
        if (_entendre(m, fins: true).isNotEmpty) _Saisie._mot(m),
    ];
    return _Saisie._(
      _serrer(_entendre(requete, fins: true)).length,
      const <RegExp>[],
      mots: mots,
    );
  }

  factory _Saisie._mot(String requete) {
    final String sons = _serrer(_entendre(requete, fins: true));
    String un(String c) => switch (c) {
      'h' => '[h7T]',
      'k' => '[k9]',
      't' => '[tTc]',
      'a' || 'i' || 'u' => '[${c}W]',
      _ => c,
    };
    final List<String> cles = <String>[
      for (final String c in sons.split(''))
        if (c == 'Q') '(?:c|[tT][h7])' else un(c),
    ];
    String motif({required bool finCourte}) {
      // Un ع au debut du mot, que l'on ne tape pas : « ilm », « issa ».
      final StringBuffer r = StringBuffer(cles.first == '3' ? '' : '3?');
      for (final (int i, String c) in cles.indexed) {
        if (i > 0) r.write('[3WA]*');
        final bool repete =
            !c.startsWith('(') && !(finCourte && i == cles.length - 1);
        r.write(repete ? '$c(?:[3WA]*$c)*' : c);
      }
      // « dounia » finit par l'alif long ; « chien » n'est pas « شِئْنَا ».
      if (cles.last.endsWith('W]')) r.write('A?');
      return r.toString();
    }

    return _Saisie._(
      sons.length,
      <RegExp>[RegExp(motif(finCourte: false)), RegExp(motif(finCourte: true))],
      premier: sons[0],
      dernier: sons[sons.length - 1],
    );
  }

  const _Saisie._(
    this.longueur,
    this._motifs, {
    this.mots = const <_Saisie>[],
    this.premier = '',
    this.dernier = '',
  });

  /// Les mots tapes, un a un.
  final List<_Saisie> mots;

  /// Le premier et le dernier son.
  final String premier;
  final String dernier;

  /// Le nombre de sons tapes.
  final int longueur;
  final List<RegExp> _motifs;

  /// Les fins possibles de la saisie quand elle commence en [debut].
  Iterable<int> fins(String texte, int debut) sync* {
    for (final RegExp m in _motifs) {
      if (m.matchAsPrefix(texte, debut)?.end case final int fin) yield fin;
    }
  }
}

/// Un verset, mot a mot : ses sons fins, et ou chaque mot commence et finit.
class _Verset {
  _Verset(this.mots) {
    final StringBuffer r = StringBuffer();
    for (final _MotEntendu m in mots) {
      debuts.addAll(<int>[for (final int d in m.debuts) r.length + d]);
      r.write(m.sons);
      if (m.allah) nomDAllah.add(finsDeMot.length);
      coupes.addAll(<int>[
        for (final int d in m.debuts) r.length - m.sons.length + d,
        if (m.lettresNommees)
          for (int k = 0; k < m.sons.length; k++) r.length - m.sons.length + k,
      ]);
      radicaux.add(r.length - m.sons.length + m.radical);
      finsDeMot.add(r.length);
    }
    texte = r.toString();
  }

  final List<_MotEntendu> mots;
  late final String texte;

  /// Les places ou un espace tape peut tomber.
  final Set<int> coupes = <int>{};
  final List<int> debuts = <int>[];
  final List<int> finsDeMot = <int>[];

  /// Ou commence la voyelle de cas de chaque mot.
  final List<int> radicaux = <int>[];

  /// Les mots qui sont le nom d'Allah.
  final Set<int> nomDAllah = <int>{};

  int motDe(int place) {
    int k = 0;
    while (finsDeMot[k] <= place) {
      k++;
    }
    return k;
  }

  static final RegExp _muettes = RegExp(r'^[3W]*T?$');

  static final RegExp _terminaison = RegExp(
    '^[aiu]?(?:T?(?:una|ina|ani|aini)|aA?[tT](?:an|in|un|a|i|u)?'
    r'|(?:ni|na|ka|ki|kum|kuma|hu|hi|ha|hum|him|huma|hima|hun+a))?A?$',
  );

  /// Vrai quand il ne reste du mot qu'une terminaison : un pluriel, un duel, un
  /// feminin, un pronom (« moumin », « mouminoun »).
  bool termine(int fin) =>
      _terminaison.hasMatch(texte.substring(fin, finsDeMot[motDe(fin - 1)]));

  /// Ou finit la phrase [mots] commencee en [debut] ; `null` : pas ici. Chaque
  /// espace tape tombe entre deux mots, ou apres un prefixe colle ; la voyelle de
  /// cas d'un mot peut se taire. Le dernier mot est entier, a sa terminaison
  /// pres.
  int? phrase(List<_Saisie> mots, int debut, [int k = 0]) {
    for (final int fin in mots[k].fins(texte, debut)) {
      if (k == mots.length - 1) {
        // Un mot court ne se prolonge pas : « ma balle » n'est pas « مَا بَلَوْنَا ».
        final bool unSeul =
            mots[k].longueur > 4 && motDe(debut) == motDe(fin - 1);
        if (entier(fin) || (unSeul && termine(fin))) return fin;
        continue;
      }
      for (final int suite in _suites(fin, mots[k], mots[k + 1])) {
        if (phrase(mots, suite, k + 1) case final int f) return f;
      }
    }
    return null;
  }

  Iterable<int> _suites(int fin, _Saisie avant, _Saisie apres) sync* {
    // « ash shamsi » : le meme son, tape deux fois.
    if (avant.dernier == apres.premier && coupes.contains(fin - 1)) {
      yield fin - 1;
    }
    int q = fin;
    while (q < texte.length) {
      if (coupes.contains(q)) yield q;
      // « bismi llah » : la hamza de liaison ne se dit pas.
      if (texte[q] == 'W' && coupes.contains(q)) yield q + 1;
      if (!'3WA'.contains(texte[q])) break;
      q++;
    }
    final int bout = finsDeMot[motDe(fin - 1)];
    if (bout > q && bout < texte.length && entier(fin)) {
      yield bout;
      if (texte[bout] == 'W') yield bout + 1;
    }
  }

  /// Vrai quand rien ne reste du mot apres [fin], sinon sa voyelle de cas.
  bool entier(int fin) {
    final int radical = radicaux[motDe(fin - 1)];
    // Une voyelle longue se tape une fois : « moussa », « مُوسَىٰٓ ».
    int i = fin;
    while (i < radical &&
        texte[i] == texte[fin - 1] &&
        'aiu'.contains(texte[i])) {
      i++;
    }
    return i >= radical || _muettes.hasMatch(texte.substring(i, radical));
  }
}

/// L'index du Coran tel qu'il s'entend.
class RechercheAuSon {
  RechercheAuSon._(this._versets, this._sansBasmala);

  /// Ecrit chaque verset comme il se dit. [sansBasmala] rend le texte d'un
  /// verset sans la basmala d'ouverture.
  static Future<RechercheAuSon> depuis(
    List<VersetCorpus> versets,
    String Function(VersetCorpus verset) sansBasmala,
  ) async {
    final RechercheAuSon index = RechercheAuSon._(versets, sansBasmala);
    final Map<String, Set<String>> colles = <String, Set<String>>{};
    for (int n = 0; n < versets.length; n++) {
      if (laisserPasser(n) case final Future<void> pause) await pause;
      for (final String mot in index._motsDe(versets[n])) {
        index._vocabulaire.add(_MotEntendu._sansFin(mot));
        if (_MotEntendu._colle.matchAsPrefix(mot)?.group(0)
            case final String c) {
          (colles[_MotEntendu._sansFin(mot.substring(c.length))] ??= <String>{})
              .add(c[0]);
        }
      }
    }
    // « جِبْرِيل » n'est jamais seul, mais il suit « wa » et « li » : c'est un mot.
    index._vocabulaire.addAll(<String>[
      for (final MapEntry<String, Set<String>> e in colles.entries)
        if (e.value.length > 1) e.key,
    ]);
    for (int n = 0; n < versets.length; n++) {
      if (laisserPasser(n) case final Future<void> pause) await pause;
      index._ajouter(versets[n]);
    }
    return index;
  }

  void _ajouter(VersetCorpus v) {
    final StringBuffer son = StringBuffer();
    final List<int> deSon = <int>[];
    final StringBuffer os = StringBuffer();
    final List<int> deOs = <int>[];
    String derniereSon = '';
    String derniereOs = '';
    final List<String> mots = _motsDe(v);
    for (int i = 0; i < mots.length; i++) {
      final String? ouverture = _nomDesLettres(v, i, mots[i]);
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
    _entendus.add(
      _Verset(<_MotEntendu>[
        for (final (int i, String mot) in mots.indexed)
          _ouverture(v, i, mot) ??
              (_connus[mot] ??= _MotEntendu.de(mot, _vocabulaire)),
      ]),
    );
  }

  /// Les lettres d'ouverture d'une sourate, dites par leur nom.
  static _MotEntendu? _ouverture(VersetCorpus v, int i, String mot) {
    final String? dit = _nomDesLettres(v, i, mot);
    return dit == null
        ? null
        : _MotEntendu(dit, const <int>[0], lettresNommees: true);
  }

  static String? _nomDesLettres(VersetCorpus v, int i, String mot) =>
      i == 0 && v.numero <= 2 && !_voyelleBreve.hasMatch(mot)
      ? _ouvertures[mot.replaceAll(_horsLettres, '')]
      : null;

  final List<VersetCorpus> _versets;
  final String Function(VersetCorpus verset) _sansBasmala;
  final List<_Piste> _son = <_Piste>[];
  final List<_Piste> _squelette = <_Piste>[];

  /// Les versets, mot a mot, pour ce qui se dit « trouve ».
  final List<_Verset> _entendus = <_Verset>[];
  final Map<String, _MotEntendu> _connus = <String, _MotEntendu>{};

  /// Les mots du Coran, sans leur voyelle de fin.
  final Set<String> _vocabulaire = <String>{};

  /// En dessous, un son se trouve au milieu de trop de mots : le mot entier.
  static const int _sonsDansUnMot = 5;
  static const int _sonsMinimum = 3;

  static final RegExp _finDeMot = RegExp(r'(an|in|un|a|i|u)$');

  /// Les lettres qu'aucun mot du Coran ne porte : la requete n'en vient pas.
  static final RegExp _etrangeres = RegExp('p(?!h)|[vx]');

  /// Les versets ou s'entend [requete]. Exact : tous ses sons, dans l'ordre,
  /// voyelles comprises. Les memes consonnes avec d'autres voyelles, ou une
  /// lettre d'ecart : proche.
  Future<VersetsTrouves> chercher(String requete) async {
    if (_etrangeres.hasMatch(requete.toLowerCase())) {
      return const VersetsTrouves();
    }
    final bool unMot = !requete.trim().contains(RegExp(r'[\s-]'));
    final String son = _serrer(_entendre(requete));
    final String os = _os(son);
    final _Saisie saisie = _Saisie(requete);
    if (saisie.longueur < _sonsMinimum) {
      return const VersetsTrouves();
    }
    final Map<int, int> rangs = <int, int>{};
    for (int i = 0; i < _entendus.length; i++) {
      if (laisserPasser(i, pas: 1500) case final Future<void> pause) {
        await pause;
      }
      final int? rang = unMot
          ? _rang(_entendus[i], saisie.mots.first)
          : _rangPhrase(_entendus[i], saisie.mots);
      if (rang != null) rangs[i] = rang;
    }
    if (unMot) {
      if (rangs.isNotEmpty || son.length < _sonsDansUnMot) {
        return VersetsTrouves(exacts: _rendre(_parRang(rangs)));
      }
    } else if (rangs.isEmpty) {
      for (int i = 0; i + 1 < _entendus.length; i++) {
        if (i % 300 == 0) await Future<void>.delayed(Duration.zero);
        if (_surLaSuite(i, saisie.mots)) rangs[i] = 0;
      }
    }
    final Map<int, double> notes = <int, double>{};
    // Trois consonnes d'un seul mot se retrouvent dans n'importe quoi.
    if (os.length >= (unMot ? 4 : 3)) {
      final double seuil = unMot || os.length < 4 ? 0.34 : 0.6;
      for (int i = 0; i < _squelette.length; i++) {
        if (rangs.containsKey(i)) continue;
        final int p = _squelette[i].texte.indexOf(os);
        if (p < 0) continue;
        final double note = _note(son, i, p, p + os.length);
        if (note < seuil) notes[i] = note;
      }
    }
    if (rangs.isEmpty && notes.isEmpty) {
      if (os.length > 5) {
        final List<int> suite = _surPlusieurs(_squelette, os);
        if (suite.isNotEmpty) return VersetsTrouves(proches: _rendre(suite));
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
      }
    }
    return VersetsTrouves(
      exacts: _rendre(_parRang(rangs)),
      proches: _rendre(_parNote(notes)),
    );
  }

  /// Le verset contient-il le mot tape ? `null` : non. Un mot entier, a sa
  /// terminaison pres quand il est assez long (« moumin », « mouminoun »). Le
  /// plus petit rang d'abord : le mot entier.
  static int? _rang(_Verset v, _Saisie saisie) {
    int? meilleur;
    for (final int d in v.debuts) {
      for (final int fin in saisie.fins(v.texte, d)) {
        final bool entier = v.entier(fin);
        final int dernier = v.motDe(fin - 1);
        if (v.motDe(d) == dernier) {
          if (!entier &&
              (saisie.longueur < _sonsDansUnMot || !v.termine(fin))) {
            continue;
          }
        } else if (!entier || !v.nomDAllah.contains(dernier)) {
          // « tomate » n'est pas « thumma'tou » : seul le nom d'Allah s'ecrit
          // attache aux mots d'avant (« bismillah », « inchallah »).
          continue;
        }
        if (entier) return 0;
        meilleur = 1;
      }
    }
    return meilleur;
  }

  /// Le verset contient-il la phrase tapee ? 0 : il commence par elle.
  static int? _rangPhrase(_Verset v, List<_Saisie> mots) {
    for (final int d in v.debuts) {
      if (v.phrase(mots, d) != null) return d == 0 ? 0 : 1;
    }
    return null;
  }

  /// Une phrase recitee d'un trait court sur deux a quatre versets.
  bool _surLaSuite(int i, List<_Saisie> mots) {
    final _Verset premier = _entendus[i];
    final List<int> debuts = <int>[
      for (final int d in premier.debuts)
        if (mots.first.fins(premier.texte, d).isNotEmpty) d,
    ];
    if (debuts.isEmpty) return false;
    final _Verset suite = _Verset(<_MotEntendu>[
      ...premier.mots,
      for (int k = 1; k < 4 && i + k < _entendus.length; k++)
        if (_versets[i + k].sourate == _versets[i].sourate)
          ..._entendus[i + k].mots,
    ]);
    return debuts.any((int d) => suite.phrase(mots, d) != null);
  }

  List<String> _motsDe(VersetCorpus v) => _sansBasmala(v).split(' ');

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
    final String dit = entier.texte.substring(de, a + 1);
    // La voyelle de fin d'un mot se tait quand on le tape seul.
    return math.min(
          ecartDeLettres(son, dit),
          ecartDeLettres(son, dit.replaceFirst(_finDeMot, '')),
        ) /
        son.length;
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
    'noun': 68, 'nun': 68, 'fat7': 48, 'al fat7': 48, //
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
    if (RechercheAuSon._etrangeres.hasMatch(requete.toLowerCase())) {
      return const <SourateVM>[];
    }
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
    final int? aussi =
        _aussi[requete.toLowerCase().trim().replaceFirst(_titre, '').trim()];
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
