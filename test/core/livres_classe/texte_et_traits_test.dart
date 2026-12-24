// Ce qu'une page de livre de classe ne fait jamais au Coran : un trait qui
// n'est pas entre deux lettres du meme mot, un trait dans le nom d'Allah, une
// ligne qui finit sur une negation ou juste devant un « sauf », une page qui
// finit ailleurs qu'a un arret, un verset qui n'est pas celui du Mushaf, une
// sourate lue a rebours, une menace juste a cote d'une louange.
//
// Les pages sont ecrites par un autre programme (`outils/supports-classe`,
// branche `claude/supports-vivants`), qui a ses controles. Ceux-ci relisent les
// FICHIERS que l'application sert, avec leurs propres regles, sans rien lui
// demander (relecture du pilote, 24/12/2026 : au verset 84:21, un trait allait
// jusqu'au signe de prosternation).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/tc_coran/layout_madina_15.dart';
import 'package:rewayah_academy/core/tc_coran/port_layout_mushaf.dart';

import '../../support/mushaf_15l.dart'
    show chargerPoliceMadina15, layoutMadina15DesTests;

// ───────── Les regles ─────────

final RegExp _lettre = RegExp('[\u0621-\u063A\u0641-\u064A\u0671-\u06D3]');
final RegExp _signe = RegExp(r'\p{M}', unicode: true);

/// Les lettres qui ne se lient jamais a la suivante, et le kaf, dont la forme
/// changerait.
const String _sansLiaison = 'اٱأإآدذرزوؤةءىك';
const String _alifs = 'اٱأإآ';

/// Les signes d'arret du Mushaf ou une page peut finir.
const String _arrets = '\u06D6\u06D7\u06DA';

/// Pourquoi le trait [x] n'a pas le droit d'etre la dans [mot], ou `null`.
String? fauteDeTrait(String mot, TraitAllonge x, {required bool duMushaf}) {
  if (x.place <= 0 || x.place >= mot.length) return 'hors du mot';
  if (!_lettre.hasMatch(mot[x.place])) return 'pas devant une lettre';
  final String avant = mot.substring(0, x.place);
  final List<String> lettres = <String>[
    for (final String c in avant.split(''))
      if (!_signe.hasMatch(c)) c,
  ];
  if (lettres.isEmpty || !_lettre.hasMatch(lettres.last)) {
    return 'pas apres une lettre';
  }
  if (_sansLiaison.contains(lettres.last)) return 'apres ${lettres.last}';
  if (lettres.last == 'ل' && _alifs.contains(mot[x.place])) {
    return 'entre lam et alif';
  }
  if (RegExp('لل[\u064B-\u0652\u0670\u06E1]*ه').hasMatch(mot)) {
    return 'dans le nom d Allah';
  }
  if (RegExp('[\u064B\u08F0]').hasMatch(avant.substring(avant.length - 1))) {
    return 'entre un tanwin et son alif';
  }
  if (x.nombre < 1 || x.nombre > (duMushaf ? 3 : 2)) return 'trop long';
  return null;
}

/// Les lettres seules d'un mot : ni voyelle, ni chadda, ni madda, ni petit signe.
String _os(String mot) => _lettre
    .allMatches(mot)
    .map((RegExpMatch m) => m[0] == 'آ' ? 'ا' : m[0])
    .join();

Set<String> _mots(String liste) => liste.split(' ').toSet();

/// « Sauf ».
final Set<String> _sauf = _mots('إلا وإلا فإلا');

/// « Ne pas », sous toutes ses formes ; `ما` veut dire « ne pas » ou « ce que » :
/// dans les deux cas, la suite s'attend. `كلا` (« Non ! ») se tient seul.
final Set<String> _negations = _mots(
  'لا ولا فلا ألا أفلا أولا لم ولم فلم ألم أولم أفلم لن ولن فلن '
  'ليس وليس فليس أليس غير لما ولما ما وما فما بل',
);

/// Les autres petits mots qui attendent la suite.
final Set<String> _attendent = _mots(
  'من ومن فمن لمن ولمن مم عن وعن عم في وفي ففي لفي إلى وإلى على وعلى '
  'أن وأن بأن إن وإن فإن إنما إنه وإنه فإنه إنها إنهم وإنهم إنك إنكم كأنهم '
  'لعله لعلهم لعلكم كيف فكيف وكيف ٱلذي وٱلذي ٱلذين وٱلذين ٱلتي وٱلتي للذين '
  'كل وكل بكل بعد قبل إذا وإذا فإذا إذ أما وأما فأما هل فهل وهل ثم قد وقد '
  'فقد لقد سوف فسوف ولسوف حتى أو أم عند لو ولو كما كأن لعل يأيها ذي ذا ذو '
  'ذات',
);

/// Pourquoi une ligne ne peut pas finir entre [avant] et [apres], ou `null`. Une
/// fin de ligne n'est pas un arret, mais un eleve y reprend son souffle. A un
/// signe d'arret du Mushaf, elle finit toujours bien.
String? coupeInterdite(String avant, String apres) {
  if (RegExp('[\u06D6-\u06DB]').hasMatch(avant)) return null;
  if (_sauf.contains(_os(apres))) return 'devant « sauf »';
  // En 86:4, `لما` veut dire « sauf que ».
  if (_os(avant) == 'نفس' && _os(apres) == 'لما') return 'devant « sauf »';
  if (_negations.contains(_os(avant))) return 'sur une negation';
  return _coupeTrompeuse(_os(avant), _os(apres), avant);
}

/// Les fins de ligne qui trompent sans finir sur un petit mot (relecture du
/// 24/12/2026, sourates 89 a 111).
String? _coupeTrompeuse(String avant, String apres, String mot) {
  // « Que perissent les deux mains de mon pere », pour Abi Lahab (111:1).
  if (avant.startsWith('أب') && avant.length == 3 && apres == 'لهب') {
    return 'au milieu d un nom';
  }
  // « Adorateur de ce que vous avez adore », sans son « ne… pas » (109:3 a 5).
  if (apres == 'عابد' || apres == 'عبدون') return 'devant « adorateur »';
  // « Personne » est le sujet : sans lui, le verbe en aurait un autre.
  if (apres == 'أحد') return 'devant « personne »';
  if (avant == 'لأحد') return 'apres « personne n a »';
  // Le lam du nom d'Allah, fin apres une kasra, s'epaissirait (110:2).
  if (apres == 'ٱلله' && mot.endsWith('\u0650')) {
    return 'devant le nom d Allah';
  }
  return null;
}

/// Les mots d'une menace : le Feu, la perte, « vous saurez bientot ».
final Set<String> _motsDeMenace = _mots(
  'نار نارا ٱلنار ٱلجحيم جحيم ٱلحطمة هاوية ويل فويل تبت مسد سجيل عذاب عذابا '
  'ٱلعذاب سعيرا سقر سيعلمون',
);

/// Un verset qui menace.
bool menace(List<String> verset) {
  final List<String> mots = verset.map(_os).toList();
  return mots.any(_motsDeMenace.contains) ||
      ' ${mots.join(' ')} '.contains(' سوف تعلمون ');
}

/// Les mots d'un verset qui loue Allah, L'adore, Lui demande, ou dit ce qu'Il a
/// donne.
final Set<String> _motsVersAllah = _mots(
  'ٱلله لله بٱلله إياك وإياك رب ربي ربك ربه ربنا ربهم لربك بربك برب ٱلرحمن '
  'أعطينك أنزلنه',
);

/// Ceux-la nomment Allah dans un recit : « quand vient le secours d'Allah »,
/// « tu vois les gens entrer dans la religion d'Allah », que le Mushaf place
/// lui-meme juste avant Al-Masad ; « comment ton Seigneur a agi envers les gens
/// de l'elephant ».
const Set<(int, int)> _recits = <(int, int)>{(110, 1), (110, 2), (105, 1)};

/// Vrai quand deux lignes voisines, prises a deux sourates, mettent une menace
/// contre une louange, une adoration, un don ou une demande (pilote,
/// 24/12/2026).
bool seTouchentMal(((int, int), List<String>) a, ((int, int), List<String>) b) {
  if (a.$1.$1 == b.$1.$1) return false;
  bool versAllah(((int, int), List<String>) v) =>
      !_recits.contains(v.$1) &&
      !menace(v.$2) &&
      v.$2.map(_os).any(_motsVersAllah.contains);
  return menace(a.$2) && versAllah(b) || versAllah(a) && menace(b.$2);
}

/// Vrai quand la ligne finit, dans [verset], entre un « ne… pas » et le « sauf »
/// qui le suit : lu seul, le debut dirait plus que le verset.
bool avantSonSauf(List<String> verset, int fin) {
  bool arret(String m) => RegExp('[\u06D6-\u06DB]').hasMatch(m);
  int sauf = fin + 1;
  while (sauf < verset.length && !_sauf.contains(_os(verset[sauf]))) {
    if (arret(verset[sauf])) return false;
    sauf++;
  }
  if (sauf >= verset.length) return false;
  for (int i = fin; i >= 0 && !arret(verset[i]); i--) {
    if (_negations.contains(_os(verset[i]))) return true;
  }
  return false;
}

/// Vrai quand, au bout du dernier de ces [versets], « quant a celui dont la
/// balance sera lourde… » attend encore son « alors… » (101:6).
bool attendSonAlors(List<List<String>> versets) {
  for (final List<String> v in versets.reversed) {
    final bool tete = const <String>{'أما', 'فأما', 'وأما'}.contains(_os(v[0]));
    if (v.skip(tete ? 1 : 0).any((String m) => m.startsWith('\u0641\u064E'))) {
      return false;
    }
    if (tete) return true;
  }
  return false;
}

/// Ce qui reste en suspens d'un verset a l'autre : la sourate, le premier
/// verset, celui qui repond. Une page ne finit pas entre les deux (relecture du
/// pilote, 24/12/2026 : « quand viendra la catastrophe », 79:34).
///
/// « Quand… » d'abord ; en 84:5, la reponse est seulement entendue. Puis les
/// serments, jusqu'a ce qu'ils jurent ; et « celui qui empeche / un serviteur
/// qui prie » (96:9).
const List<(int, int, int)> _enSuspens = <(int, int, int)>[
  (79, 34, 37),
  (80, 33, 37),
  (81, 1, 14),
  (82, 1, 5),
  (84, 1, 5),
  (89, 21, 23),
  (99, 1, 4),
  (100, 9, 11),
  (110, 1, 3),
  (81, 15, 19),
  (84, 16, 19),
  (85, 1, 4),
  (86, 1, 4),
  (86, 11, 13),
  (89, 1, 5),
  (90, 1, 4),
  (91, 1, 9),
  (92, 1, 4),
  (93, 1, 3),
  (95, 1, 4),
  (96, 9, 10),
  (100, 1, 6),
  (103, 1, 2),
];

/// Les « quand » qui ont leur reponse dans leur verset : « quand tu es libre,
/// leve-toi » (94:7) ; et le `إذا` qui dit « et voici » (79:14).
const Set<(int, int)> _quandEntiers = <(int, int)>{
  (79, 14),
  (83, 3),
  (83, 13),
  (83, 30),
  (83, 31),
  (83, 32),
  (84, 21),
  (94, 7),
};

/// Vrai quand, au bout du verset [verset], une condition ou un serment attend
/// encore sa reponse.
bool attendSaReponse(int sourate, int verset) => _enSuspens.any(
  ((int, int, int) x) => x.$1 == sourate && x.$2 <= verset && verset < x.$3,
);

/// Vrai quand le verset s'ouvre sur « quand » (`إذا`), seul ou apres « Non ! ».
bool ouvreSurQuand(List<String> verset) {
  bool quand(String m) => _mots('إذا وإذا فإذا').contains(_os(m));
  return quand(verset[0]) ||
      (_os(verset[0]) == 'كلا' && verset.length > 1 && quand(verset[1]));
}

/// Vrai quand la ligne finit sur un petit mot qui attend la suite. `ثَمَّ`
/// (« la-bas », 81:21) et `بَعۡدُ` (« apres cela », 95:7) sont entiers.
bool enAttente(String mot) => switch (_os(mot)) {
  'ثم' => mot.startsWith('\u062B\u064F'),
  'بعد' || 'قبل' => !mot.endsWith('\u064F'),
  final String os => _sauf.contains(os) || _attendent.contains(os),
};

// ───────── Lire les fichiers ─────────

Map<String, Object?> _brut(String nom) => jsonDecode(
  File(
    'web/${(fichiersLivresClasse[nom]!.ressource!.source as SourceWeb).chemin}',
  ).readAsStringSync(),
) as Map<String, Object?>;

/// Tous les textes d'une page, dans l'ordre, groupes compris.
Iterable<OrdreTexte> _textes(List<OrdreDessin> ordres) sync* {
  for (final OrdreDessin o in ordres) {
    switch (o) {
      case OrdreTexte():
        yield o;
      case OrdreGroupe(:final List<OrdreDessin> suite):
        yield* _textes(suite);
      case OrdreEau(
        :final List<OrdreDessin> peau,
        :final List<OrdreDessin> sec,
        :final List<OrdreDessin> flots,
      ):
        yield* _textes(<OrdreDessin>[...peau, ...sec, ...flots]);
      case OrdreForme() || OrdreRect() || OrdreRond() || OrdreTrace():
        break;
    }
  }
}

bool _duMushaf(LivreLu lu, OrdreTexte o) =>
    lu.polices[lu.styles[o.style].police] == 'UthmanicHafs';

/// Un mot du corps de la page : ni un numero, ni un signe seul, ni l'en-tete.
bool _mot(LivreLu lu, OrdreTexte o) =>
    _duMushaf(lu, o) &&
    lu.styles[o.style].taille > 45 &&
    !o.texte.startsWith('سُورَةُ ') &&
    RegExp('[\u0621-\u064A\u0671]').hasMatch(o.texte);

typedef _MotDuCoran = ({String mot, int verset, int rang, bool fin});

void main() {
  /// Le Mushaf de l'application, verset par verset.
  late final Map<(int, int), List<String>> mushaf;

  setUpAll(() async {
    final LayoutMadina15 source = layoutMadina15DesTests();
    mushaf = <(int, int), List<String>>{};
    for (int n = 1; n <= 604; n++) {
      for (final SectionLigne ligne in (await source.layoutDe(n))!.lignes) {
        for (final SegmentVersetLigne s in ligne.segments) {
          mushaf
              .putIfAbsent((s.sourate, s.ayah), () => <String>[])
              .addAll(
                s.texte.split(RegExp(r'[\s\u00A0]+')).where(_lettre.hasMatch),
              );
        }
      }
    }
    // Sans le Mushaf, rien ne serait controle : l'essai echoue.
    expect(mushaf, hasLength(6236));
  });

  group('les regles elles-memes', () {
    String? trait(String mot, int place, [int nombre = 1]) =>
        fauteDeTrait(mot, (place: place, nombre: nombre), duMushaf: true);

    test('un trait devant le signe de prosternation est refuse', () {
      expect(trait('يَسۡجُدُونَۤ۩', 12, 2), 'pas devant une lettre');
      expect(trait('وَٱقۡتَرِب۩', 10), 'pas devant une lettre');
    });

    test(
      'dans le nom d Allah, apres une lettre qui ne se lie pas, entre lam et '
      'alif, entre un tanwin et son alif, trop long, hors du mot',
      () {
        expect(trait('ٱللَّهِ', 2), 'dans le nom d Allah');
        expect(trait('وَدُودࣱ', 2), startsWith('apres'));
        expect(trait('سَلَامࣱ', 4), 'entre lam et alif');
        expect(trait('كِتَٰبࣰا', 7), 'entre un tanwin et son alif');
        expect(trait('ٱلَّيۡلَ', 6, 4), 'trop long');
        expect(trait('ٱلَّيۡلَ', 8), 'hors du mot');
        expect(trait('ٱلَّيۡلَ', 6, 2), isNull);
      },
    );

    test('une ligne ne finit ni sur une negation, ni devant un « sauf »', () {
      expect(coupeInterdite('وَمَآ', 'أُمِرُوٓاْ'), 'sur une negation');
      expect(coupeInterdite('لَمۡ', 'يَكُنِ'), 'sur une negation');
      expect(coupeInterdite('ٱلۡكِتَٰبَ', 'إِلَّا'), 'devant « sauf »');
      expect(coupeInterdite('نَفۡسࣲ', 'لَّمَّا'), 'devant « sauf »');
      expect(coupeInterdite('كَلَّا', 'لَا'), isNull);
      expect(coupeInterdite('أَلَيۡسَ', 'ٱللَّهُ'), 'sur une negation');
      expect(coupeInterdite('كَيۡفَ', 'نُصِبَتۡ'), isNull);
      expect(coupeInterdite('أَبِي', 'لَهَبࣲ'), 'au milieu d un nom');
      expect(coupeInterdite('أَنَا۠', 'عَابِدࣱ'), 'devant « adorateur »');
      expect(coupeInterdite('أَنتُمۡ', 'عَٰبِدُونَ'), 'devant « adorateur »');
      expect(coupeInterdite('عَلَيۡهِ', 'أَحَدࣱ'), 'devant « personne »');
      expect(coupeInterdite('لِأَحَدٍ', 'عِندَهُۥ'), 'apres « personne n a »');
      expect(coupeInterdite('دِينِ', 'ٱللَّهِ'), 'devant le nom d Allah');
      expect(coupeInterdite('نَصۡرُ', 'ٱللَّهِ'), isNull);
      expect(enAttente('كَيۡفَ'), isTrue);
      expect(enAttente('إِلَّآ'), isTrue);
      expect(enAttente('ثُمَّ'), isTrue);
      expect(enAttente('ثَمَّ'), isFalse);
      expect(enAttente('بَعۡدِ'), isTrue);
      expect(enAttente('بَعۡدُ'), isFalse);
      expect(enAttente('نُصِبَتۡ'), isFalse);
    });

    test(
      '« tu verras l Enfer », puis « c est Toi que nous adorons » : refuse',
      () {
        ((int, int), List<String>) v(int s, int n) => ((s, n), mushaf[(s, n)]!);
        expect(seTouchentMal(v(1, 5), v(111, 3)), isTrue);
        expect(seTouchentMal(v(97, 1), v(105, 4)), isTrue);
        expect(seTouchentMal(v(102, 6), v(108, 1)), isTrue);
        expect(seTouchentMal(v(104, 4), v(106, 3)), isTrue);
        expect(seTouchentMal(v(102, 4), v(114, 1)), isTrue);
        expect(seTouchentMal(v(112, 1), v(114, 1)), isFalse);
        expect(seTouchentMal(v(109, 4), v(102, 6)), isFalse);
        // Le Mushaf les met lui-meme cote a cote.
        expect(seTouchentMal(v(110, 2), v(111, 1)), isFalse);
        expect(seTouchentMal(v(104, 5), v(104, 6)), isFalse);
      },
    );
  });

  group('les traits', () {
    for (final MapEntry<String, FichierLivre> f
        in fichiersLivresClasse.entries) {
      if (f.value.ressource == null) continue;
      test('${f.key} : entre deux lettres du meme mot, jamais dans le nom '
          'd Allah', () {
        final Map<String, Object?> brut = _brut(f.key);
        final LivreLu lu = LivreLu.depuisJson(brut);
        final List<String> fautes = <String>[];
        int traits = 0;
        // Une lettre etiree ressemble a une autre forme : dans « Apprendre a
        // lire », aucune dans une lecon ni une revision ; dans un petit texte,
        // un seul trait court par mot, au plus (pilote, 24/12/2026). « Les
        // sourates courtes » gardent les lignes du Mushaf.
        final bool lecons = f.key.contains(
          RegExp('^(lettres|voyelles|lecture)-'),
        );
        for (final String version
            in (brut['versions']! as Map<String, Object?>).keys) {
          final List<PageLue> pages = lu.pages(version);
          for (int i = 0; i < pages.length; i++) {
            final bool petitTexte =
                lecons &&
                lu
                    .chapitres(version)[pages[i].lieu.chapitre - 1]
                    .titre
                    .startsWith('Texte à lire');
            for (final OrdreTexte o in _textes(pages[i].ordres)) {
              if (o.traits.isEmpty) continue;
              if (lecons &&
                  !(petitTexte &&
                      !_duMushaf(lu, o) &&
                      o.traits.length == 1 &&
                      o.traits.single.nombre == 1)) {
                fautes.add('page ${i + 1}, ${o.texte} : une lettre etiree');
              }
              expect(o.dessine.replaceAll('\u0640', ''), o.texte);
              for (final TraitAllonge x in o.traits) {
                traits++;
                final String? faute = fauteDeTrait(
                  o.texte,
                  x,
                  duMushaf: _duMushaf(lu, o),
                );
                if (faute != null) {
                  fautes.add('page ${i + 1}, ${o.texte} (${x.place}) : $faute');
                }
              }
            }
          }
        }
        expect(fautes, isEmpty);
        expect(
          traits,
          f.key.contains(RegExp('^(lettres|lecture)-')) ? 0 : greaterThan(0),
        );
      });
    }
  });

  group('ou finissent les lignes et les pages du Coran', () {
    /// Les lignes qui finissent sur un petit mot qui attend la suite, relues une
    /// par une : toute autre est une faute. Deux sont sur la page choisie par le
    /// directeur (An-Naba') ; « sauf » finit la ligne quand la negation doit
    /// rester avec lui ; les autres laisseraient un trou, ou un mot seul.
    const Map<AgeLivre, List<String>> relues = <AgeLivre, List<String>>{
      AgeLivre.enfants: <String>[
        '78:2 عَنِ',
        '78:3 ٱلَّذِي',
        '83:2 ٱلَّذِينَ',
        '83:12 إِلَّا',
        '85:8 إِلَّآ',
        '86:4 كُلُّ',
        '86:8 إِنَّهُۥ',
        '88:6 إِلَّا',
        '88:18 وَإِلَى',
        '88:19 كَيۡفَ',
        '92:4 إِنَّ',
        '98:4 أُوتُواْ',
        '98:4 بَعۡدِ',
      ],
      AgeLivre.adolescents: <String>[
        '86:4 كُلُّ',
        '88:6 إِلَّا',
        '98:4 تَفَرَّقَ',
        '98:4 إِلَّا',
      ],
      AgeLivre.adultes: <String>['81:5 وَإِذَا', '98:4 إِلَّا'],
    };

    /// Les pages qui finissent avant la reponse, parce qu'entier, le passage
    /// serait ecrit trop petit : quatorze versets « quand… » (81:1 a 14), huit
    /// serments (91:1 a 8). Elles tournent apres un membre entier, et la page
    /// d'apres montre en gris ou l'on en etait. Elles sont sur la page que relit
    /// le directeur.
    const Map<AgeLivre, List<String>> tropLongues = <AgeLivre, List<String>>{
      AgeLivre.enfants: <String>['81:6', '91:6'],
      AgeLivre.adolescents: <String>['81:6'],
      AgeLivre.adultes: <String>[],
    };

    test('chaque « quand » a sa reponse connue', () {
      final List<String> oublies = <String>[
        for (final MapEntry<(int, int), List<String>> v in mushaf.entries)
          if ((v.key.$1 == 1 || v.key.$1 >= 78) &&
              ouvreSurQuand(v.value) &&
              !_quandEntiers.contains(v.key) &&
              !_enSuspens.any(
                ((int, int, int) x) =>
                    x.$1 == v.key.$1 && x.$2 <= v.key.$2 && v.key.$2 < x.$3,
              ))
            '${v.key.$1}:${v.key.$2}',
      ];
      expect(oublies, isEmpty);
      expect(attendSaReponse(79, 33), isFalse);
      expect(attendSaReponse(79, 34), isTrue);
      expect(attendSaReponse(79, 36), isTrue);
      expect(attendSaReponse(79, 37), isFalse);
      expect(ouvreSurQuand(mushaf[(89, 21)]!), isTrue);
      expect(ouvreSurQuand(mushaf[(79, 35)]!), isFalse);
    });

    for (final AgeLivre age in AgeLivre.values) {
      test(age.name, () {
        final LivreLu lu = LivreLu.depuisJson(_brut('coran-${age.name}'));
        final Map<int, List<_MotDuCoran>> textes = <int, List<_MotDuCoran>>{};
        for (final MapEntry<(int, int), List<String>> v in mushaf.entries) {
          for (final (int i, String mot) in v.value.indexed) {
            textes.putIfAbsent(v.key.$1, () => <_MotDuCoran>[]).add((
              mot: mot,
              verset: v.key.$2,
              rang: i,
              fin: i == v.value.length - 1,
            ));
          }
        }
        final List<String> fautes = <String>[];
        final List<String> attendent = <String>[];
        final List<String> suspens = <String>[];
        final Map<int, int> au = <int, int>{};
        int lignes = 0;
        final List<PageLue> pages = lu.pages('');
        // La premiere page ouvre le livre : elle ne porte aucun verset.
        expect(pages.first.lieu.chapitre, 0);
        for (int p = 1; p < pages.length; p++) {
          final int s = pages[p].lieu.chapitre;
          final List<_MotDuCoran> texte = textes[s]!;
          final List<OrdreTexte> mots = <OrdreTexte>[
            for (final OrdreTexte o in _textes(pages[p].ordres))
              if (_mot(lu, o)) o,
          ];
          if (!au.containsKey(s)) {
            au[s] = 0;
            if (s != 1) mots.removeRange(0, 4); // la basmala
          }
          for (int i = 0; i < mots.length; i++) {
            final _MotDuCoran m = texte[au[s]!];
            expect(mots[i].texte, m.mot, reason: 'page ${p + 1}');
            au[s] = au[s]! + 1;
            final bool finDePage = i == mots.length - 1;
            if (!finDePage && mots[i + 1].ancre.dy == mots[i].ancre.dy) {
              continue;
            }
            lignes++;
            final String ou = '$s:${m.verset} ${m.mot}';
            if (m.fin) {
              // « L'homme est en perdition », et la suite, « sauf ceux qui
              // croient », sur la page d'apres (95:5, 103:2) ; « malheur a ceux
              // qui prient » (107:4).
              final bool sauf =
                  au[s]! < texte.length &&
                  _sauf.contains(_os(texte[au[s]!].mot));
              if (finDePage && (sauf || (s == 107 && m.verset == 4))) {
                fautes.add('$ou : la page finit sans la suite');
              }
              if (finDePage &&
                  attendSonAlors(<List<String>>[
                    for (int v = 1; v <= m.verset; v++) mushaf[(s, v)]!,
                  ])) {
                fautes.add('$ou : « quant a celui qui » sans « alors »');
              }
              if (finDePage && attendSaReponse(s, m.verset)) {
                suspens.add('$s:${m.verset}');
              }
              continue;
            }
            if (finDePage && !m.mot.contains(RegExp('[$_arrets]'))) {
              fautes.add('$ou : une page finit au milieu du verset');
            }
            final String? faute = coupeInterdite(m.mot, texte[au[s]!].mot);
            if (faute != null) fautes.add('$ou : $faute');
            if (enAttente(m.mot) ||
                avantSonSauf(mushaf[(s, m.verset)]!, m.rang)) {
              attendent.add(ou);
            }
          }
        }
        expect(fautes, isEmpty);
        expect(attendent, relues[age]);
        expect(suspens, tropLongues[age]);
        expect(lignes, greaterThan(500));
        // Tout le texte y est.
        for (final int s in au.keys) {
          expect(au[s], textes[s]!.length, reason: 'sourate $s');
        }
      });
    }
  });

  group('les versets des autres livres', () {
    /// La phrase entiere de [verset] qui commence a [mots]`[i]` : du debut du
    /// verset, ou d'un signe d'arret, jusqu'a la fin, ou a un signe d'arret.
    /// Rend son nombre de mots, 0 sans elle.
    int phrase(List<String> verset, List<String> mots, int i) {
      bool arret(String m) => RegExp('[\u06D6-\u06D8\u06DA]').hasMatch(m);
      int mieux = 0;
      for (int a = 0; a < verset.length; a++) {
        if (a > 0 && !arret(verset[a - 1])) continue;
        int n = 0;
        while (a + n < verset.length &&
            i + n < mots.length &&
            verset[a + n] == mots[i + n]) {
          n++;
          final bool fin = a + n == verset.length || arret(verset[a + n - 1]);
          if (fin && n > mieux) mieux = n;
        }
      }
      return mieux;
    }

    /// Combien de suites de versets au moins, dans chaque partie.
    const Map<String, int> suites = <String, int>{
      'lettres': -1,
      'voyelles': 6,
      'lecture': 45,
      'sourates': 60,
    };

    for (final (String partie, AgeLivre age, int attendus)
        in <(String, AgeLivre, int)>[
          for (final AgeLivre a
              in AgeLivre.values) ...<(String, AgeLivre, int)>[
            // Aucun verset au chapitre 1 ; quinze entiers des que l'eleve peut
            // les lire, aux revisions 3, 5 et 6 ; le reste aux chapitres 6 et 7.
            ('lettres', a, -1),
            ('voyelles', a, 14),
            ('lecture', a, 78),
            ('sourates', a, 130),
          ],
        ]) {
      test(
        '$partie, ${age.name} : chaque verset annonce est la, au '
        'signe pres ; aucun autre mot de quatre lettres ne vient d ailleurs',
        () {
          final Map<String, Object?> brut = _brut('$partie-${age.name}');
          final LivreLu lu = LivreLu.depuisJson(brut);
          final Set<String> connus = <String>{
            for (final List<String> v in mushaf.values) ...v,
          };
          final List<Object?> pages =
              ((brut['versions']! as Map<String, Object?>)['']!
                      as Map<String, Object?>)['pages']!
                  as List<Object?>;
          int versets = 0;
          for (int p = 0; p < pages.length; p++) {
            // La page des dix-sept sourates porte leurs noms, pas un verset.
            final int ou = lu.pages('')[p].lieu.chapitre;
            if (lu.chapitres('')[ou - 1].code == 'S') continue;
            final List<String> mots = <String>[
              for (final OrdreTexte o in _textes(lu.pages('')[p].ordres))
                if (_mot(lu, o)) o.texte,
            ];
            for (final String m in mots) {
              final int lettres = _lettre.allMatches(m).length;
              expect(
                connus.contains(m) || lettres < 4,
                isTrue,
                reason: 'page ${p + 1} : $m',
              );
            }
            int i = 0;
            for (final Object? r
                in (pages[p]! as Map<String, Object?>)['v'] as List<Object?>? ??
                    const <Object?>[]) {
              final List<int> refs = (r! as List<Object?>).cast<int>();
              for (int v = refs[1]; v <= refs[2]; v++) {
                final List<String> verset = mushaf[(refs[0], v)]!;
                int n = 0;
                while (i < mots.length && (n = phrase(verset, mots, i)) == 0) {
                  i++;
                }
                expect(
                  n,
                  greaterThan(0),
                  reason: 'page ${p + 1}, ${refs[0]}:$v',
                );
                i += n;
                versets++;
              }
            }
          }
          expect(versets, greaterThan(attendus));
        },
      );

      // « Aucun exercice ne fait lire une sourate a rebours » (pilote,
      // 24/12/2026 ; Ibn Baz, reponse 13851). Une lecon peut tenir sur
      // plusieurs pages : on la relit d'un bout a l'autre.
      test('$partie, ${age.name} : dans une lecon, les versets d une meme '
          'sourate gardent l ordre du Mushaf', () {
        final List<Object?> pages =
            ((_brut('$partie-${age.name}')['versions']!
                        as Map<String, Object?>)['']!
                    as Map<String, Object?>)['pages']!
                as List<Object?>;
        final Map<(int, int), int> plusBas = <(int, int), int>{};
        int relus = 0;
        for (final Object? page in pages) {
          final Map<String, Object?> p = page! as Map<String, Object?>;
          final int lecon = (p['l']! as List<Object?>).first! as int;
          for (final Object? r
              in p['v'] as List<Object?>? ?? const <Object?>[]) {
            final List<int> refs = (r! as List<Object?>).cast<int>();
            expect(
              refs[1],
              greaterThanOrEqualTo(plusBas[(lecon, refs[0])] ?? 0),
              reason: 'lecon $lecon : ${refs[0]}:${refs[1]}',
            );
            plusBas[(lecon, refs[0])] = refs[2];
            relus++;
          }
        }
        expect(relus, greaterThan(suites[partie]!));
      });
    }

    // Pilote, 25/12/2026 : la fin de 11:90, de 22:75 et de 38:30 « passent pour
    // entiers a cause du numero ».
    for (final PartieLivre partie in <PartieLivre>[
      PartieLivre.lecture,
      PartieLivre.sourates,
    ]) {
      for (final AgeLivre age in AgeLivre.values) {
        test('${partie.name}, ${age.name} : un numero ferme un verset entier, '
            'ou la page dit que ce n en est que la fin', () {
          final LivreLu lu = LivreLu.depuisJson(
            _brut('${partie.name}-${age.name}'),
          );
          int entiers = 0;
          int fins = 0;
          final List<PageLue> pages = lu.pages('');
          for (int p = 0; p < pages.length; p++) {
            final List<OrdreTexte> suite = <OrdreTexte>[];
            int attendues = 0;
            int dites = 0;
            for (final OrdreTexte o in _textes(pages[p].ordres)) {
              if (o.texte == 'la fin du verset') dites++;
              if (_mot(lu, o)) suite.add(o);
              // Le numero est sur la ligne du dernier mot.
              if (!RegExp(r'^[٠-٩]+$').hasMatch(o.texte) ||
                  suite.isEmpty ||
                  (o.ancre.dy - suite.last.ancre.dy).abs() > 60) {
                continue;
              }
              final int numero = int.parse(
                String.fromCharCodes(<int>[
                  for (final int c in o.texte.codeUnits) c - 0x0660 + 0x30,
                ]),
              );
              final String lus = ' ${suite.map((m) => m.texte).join(' ')}';
              mushaf.entries.any(
                    (MapEntry<(int, int), List<String>> v) =>
                        v.key.$2 == numero &&
                        lus.endsWith(' ${v.value.join(' ')}'),
                  )
                  ? entiers++
                  : attendues++;
              suite.clear();
            }
            expect(dites, attendues, reason: 'page ${p + 1}');
            fins += dites;
          }
          expect(entiers, greaterThan(40));
          expect(fins, partie == PartieLivre.sourates ? 3 : 0);
        });
      }
    }

    test('une menace ne touche jamais une louange, d une ligne a la '
        'suivante', () {
      final List<String> fautes = <String>[];
      int voisines = 0;
      for (final String partie in <String>['lecture', 'sourates']) {
        for (final AgeLivre age in AgeLivre.values) {
          final List<Object?> pages =
              ((_brut('$partie-${age.name}')['versions']!
                          as Map<String, Object?>)['']!
                      as Map<String, Object?>)['pages']!
                  as List<Object?>;
          // Une revision tient sur plusieurs pages : on la relit a la suite.
          (int, ((int, int), List<String>))? avant;
          for (final Object? page in pages) {
            final Map<String, Object?> p = page! as Map<String, Object?>;
            final int lecon = (p['l']! as List<Object?>).first! as int;
            for (final Object? r
                in p['v'] as List<Object?>? ?? const <Object?>[]) {
              final List<int> refs = (r! as List<Object?>).cast<int>();
              for (int v = refs[1]; v <= refs[2]; v++) {
                final ((int, int), List<String>) ici = (
                  (refs[0], v),
                  mushaf[(refs[0], v)]!,
                );
                if (avant != null && avant.$1 == lecon) {
                  voisines++;
                  if (seTouchentMal(avant.$2, ici)) {
                    fautes.add(
                      '$partie, ${age.name}, lecon $lecon : '
                      '${avant.$2.$1} puis ${ici.$1}',
                    );
                  }
                }
                avant = (lecon, ici);
              }
            }
          }
        }
      }
      expect(fautes, isEmpty);
      expect(voisines, greaterThan(500));
    });

    // En 17:24, la chadda du premier « rabbi » vient du mot d'avant (« wa qul »).
    // L'invocation commence a « rabbi » : elle ne la porte pas.
    String sansLiaisonAuDebut(String m) =>
        m == '\u0631\u0651\u064E\u0628\u0651\u0650'
        ? '\u0631\u064E\u0628\u0651\u0650'
        : m;

    for (final MapEntry<String, FichierLivre> f
        in fichiersLivresClasse.entries) {
      if (f.value.ressource == null || !f.key.contains(RegExp('-[fh]\$'))) {
        continue;
      }
      test('${f.key} : ce qui est ecrit comme le Coran est du Coran, d un seul '
          'tenant', () {
        final LivreLu lu = LivreLu.depuisJson(_brut(f.key));
        for (final PageLue page in lu.pages('fr')) {
          final List<String> mots = <String>[
            for (final OrdreTexte o in _textes(page.ordres))
              if (_mot(lu, o)) o.texte,
          ];
          if (mots.isEmpty) continue;
          final String suite = ' ${mots.join(' ')} ';
          expect(
            mushaf.values.any(
              (List<String> v) =>
                  ' ${v.map(sansLiaisonAuDebut).join(' ')} '.endsWith(suite),
            ),
            isTrue,
            reason: mots.join(' '),
          );
        }
      });
    }
  });

  // Le dessin retenu pour le Moushaf (directeur, 24/12/2026 : « le conteneur du
  // nom doit avoir la meme largeur pour toutes les sourates avec n'importe quel
  // nom ») : un medaillon, et une rosace par numero de verset.
  group('les ornements', () {
    setUpAll(chargerPoliceMadina15);

    for (final AgeLivre age in AgeLivre.values) {
      test('${age.name} : le nom de chaque sourate dans le meme medaillon', () {
        for (final (String partie, int attendus) in <(String, int)>[
          ('coran', 38),
          ('sourates', 13),
        ]) {
          final LivreLu lu = LivreLu.depuisJson(_brut('$partie-${age.name}'));
          final Set<String> boites = <String>{};
          int noms = 0;
          for (final PageLue page in lu.pages('')) {
            for (final (int i, OrdreDessin o) in page.ordres.indexed) {
              if (o is! OrdreTexte ||
                  !o.texte.startsWith('سُورَةُ ') ||
                  lu.styles[o.style].taille < 60) {
                continue;
              }
              noms++;
              final Rect boite = lu
                  .trace((page.ordres[i - 1] as OrdreTrace).trace)
                  .getBounds();
              boites.add('$boite');
              final TextPainter nom = TextPainter(
                text: TextSpan(
                  text: o.texte,
                  style: TextStyle(
                    fontFamily: lu.polices[lu.styles[o.style].police],
                    fontSize: lu.styles[o.style].taille,
                  ),
                ),
                textDirection: TextDirection.rtl,
              )..layout();
              expect(o.ancre.dx, closeTo(lu.largeur / 2, 0.1));
              expect(boite.center.dx, closeTo(lu.largeur / 2, 0.1));
              // Le plus long des noms y tient, avec de l'air.
              expect(nom.width, lessThan(boite.width - 40), reason: o.texte);
              expect(nom.width, greaterThan(100));
              nom.dispose();
            }
          }
          expect(noms, attendus, reason: partie);
          expect(boites, hasLength(1), reason: partie);
        }
      });

      test('${age.name} : une rosace autour de chaque numero de verset', () {
        final LivreLu lu = LivreLu.depuisJson(_brut('coran-${age.name}'));
        int rosaces = 0;
        final List<int> rappels = <int>[];
        for (final PageLue page in lu.pages('')) {
          for (final (int i, OrdreDessin o) in page.ordres.indexed) {
            if (o is! OrdreForme) continue;
            // L'autre dessin partage : le verset rappele en haut d'une page
            // (passages_coran_test.dart).
            if (o.forme != 0) {
              rappels.add(o.forme);
              expect(o.place.dy, lessThan(200));
              continue;
            }
            rosaces++;
            final OrdreTexte n = page.ordres[i + 1] as OrdreTexte;
            expect(n.texte, matches('^[\u0660-\u0669]+\$'));
            expect((n.ancre.dx - o.place.dx).abs(), lessThan(6));
          }
        }
        // Un dessin par verset rappele, chacun montre une seule fois.
        expect(rappels, <int>[for (int f = 1; f < lu.formes.length; f++) f]);
        expect(
          rosaces,
          mushaf.keys.where(((int, int) v) => v.$1 == 1 || v.$1 >= 78).length,
        );
      });
    }
  });

  group('Les sourates courtes', () {
    /// Les lignes de chaque sourate : les mots, et ou chacun est sur la ligne.
    /// La hauteur, elle, depend de l'en-tete de la page.
    Map<int, List<String>> lignes(LivreLu lu, Iterable<(int, PageLue)> pages) {
      final Map<int, List<String>> lues = <int, List<String>>{};
      for (final (int sourate, PageLue page) in pages) {
        final Map<double, List<OrdreTexte>> parLigne =
            <double, List<OrdreTexte>>{};
        for (final OrdreTexte o in _textes(page.ordres)) {
          if (_mot(lu, o)) {
            parLigne.putIfAbsent(o.ancre.dy, () => <OrdreTexte>[]).add(o);
          }
        }
        for (final double y in parLigne.keys.toList()..sort()) {
          lues
              .putIfAbsent(sourate, () => <String>[])
              .add(
                <String>[
                  for (final OrdreTexte o in parLigne[y]!)
                    '${o.dessine} ${o.ancre.dx.round()} '
                        '${lu.styles[o.style].taille.round()}',
                ].join(' | '),
              );
        }
      }
      return lues;
    }

    for (final AgeLivre age in AgeLivre.values) {
      test('${age.name} : la page d une sourate est celle de Juz Amma, ligne '
          'pour ligne', () {
        final LivreLu coran = LivreLu.depuisJson(_brut('coran-${age.name}'));
        final LivreLu lu = LivreLu.depuisJson(_brut('sourates-${age.name}'));
        final List<ChapitreLivre> table = lu.chapitres('');
        final Map<String, int> sourates = <String, int>{
          for (final ChapitreLivre c in coran.chapitres('')) c.arabe: c.numero!,
        };
        final Map<int, List<String>> dansJuzAmma = lignes(
          coran,
          <(int, PageLue)>[
            for (final PageLue p in coran.pages('')) (p.lieu.chapitre, p),
          ],
        );
        final Map<int, List<String>> ici = lignes(lu, <(int, PageLue)>[
          for (final PageLue p in lu.pages(''))
            if (table[p.lieu.chapitre - 1] case ChapitreLivre(
              versets: _?,
              arabe: final String nom,
            ))
              (sourates[nom]!, p),
        ]);
        expect(ici.keys, <int>[for (int s = 111; s >= 99; s--) s]);
        for (final int s in ici.keys) {
          expect(ici[s], dansJuzAmma[s], reason: 'sourate $s');
        }
      });

      test('${age.name} : une revision ne montre jamais la suite du verset a '
          'reciter', () {
        final LivreLu lu = LivreLu.depuisJson(_brut('sourates-${age.name}'));
        final List<Object?> pages =
            ((_brut('sourates-${age.name}')['versions']!
                        as Map<String, Object?>)['']!
                    as Map<String, Object?>)['pages']!
                as List<Object?>;
        int revisions = 0;
        for (final (int i, PageLue p) in lu.pages('').indexed) {
          final String? code = lu.chapitres('')[p.lieu.chapitre - 1].code;
          if (code == null || !code.startsWith('R')) continue;
          revisions++;
          final Set<(int, int)> versets = <(int, int)>{
            for (final Object? v
                in (pages[i]! as Map<String, Object?>)['v']! as List<Object?>)
              if (v case <Object?>[final int s, final int a, final int b])
                for (int n = a; n <= b; n++) (s, n),
          };
          expect(versets, isNotEmpty);
          for (final (int s, int n) in versets) {
            expect(mushaf.containsKey((s, n + 1)), isTrue, reason: '$s:$n');
            expect(versets, isNot(contains((s, n + 1))), reason: '$s:$n');
          }
        }
        expect(revisions, greaterThanOrEqualTo(7));
      });
    }
  });
}
