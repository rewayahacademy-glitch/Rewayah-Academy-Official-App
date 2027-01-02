// La regle de fer d'« Apprendre a lire » (directeur, 24/12/2026 : « Apres juste
// les lettres qui n'ont aucun accent, aucune voyelle, tu introduis a la page
// suivante des mots qui ont tous les accents, toutes les voyelles possibles.
// Alors que c'est pas comme ca. »).
//
// Aucune page ne montre un signe que l'eleve n'a pas encore appris : ni une
// lecon, ni une revision, ni un petit texte, ni une annonce de chapitre, ni un
// titre. L'essai lit les pages servies par l'application, telles qu'elles se
// dessinent, dans les trois tailles.
//
// Le contenu a deja son controle (`outils/supports-classe/progression.py`), ou
// il est ecrit. Celui-ci ne lui reprend rien : il relit chaque mot dessine,
// lettre par lettre.
//
// Les noms arabes des regles suivent la meme loi, comme un titre. Un seul y
// echappe, nomme ci-dessous ([_titreSeul]).

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';

/// Chaque chose a apprendre, et la lecon qui l'apprend : l'ordre de la methode
/// de reference (docs/current/SUPPORTS-BIBLIOTHEQUE/
/// STRUCTURE-METHODE-LECTURE-2026-12-24.md) ; la lettre dans le mot avant la
/// premiere voyelle depuis le 02/01/2027.
const Map<String, int> _lecons = <String, int>{
  'une lettre seule': 1,
  'une lettre attachee': 2,
  'le ta rond': 2,
  'la fatha': 4,
  'un mot de plusieurs syllabes': 5,
  'la kasra': 7,
  'la damma': 10,
  'l alif qui allonge': 12,
  'l alif sans points, a la fin': 14,
  'l alif et sa madda': 14,
  'le petit alif': 15,
  'le ya qui allonge': 16,
  'le petit ya': 19,
  'le waw qui allonge': 20,
  'le petit waw': 23,
  'le soukoun': 24,
  'l alif de liaison': 26,
  'le soukoun de tous les jours': 28,
  'l alif de liaison de tous les jours': 28,
  'an': 29,
  'in': 30,
  'oun': 31,
  'la chadda et a': 32,
  'le lam qui ne s entend pas': 33,
  'la chadda et i': 34,
  'la chadda et ou': 35,
  'la chadda et le tanwin': 36,
  'l allongement long': 38,
  'la fin d un verset': 38,
  'le tanwin en escalier': 39,
  'une lettre doublee au debut du mot': 39,
  'le noun fondu': 39,
  'le noun cache': 40,
  'le petit mim': 40,
  'le mim sans signe': 41,
  'une lettre fondue dans sa voisine': 42,
  'le nom d Allah': 43,
  'un signe d arret': 44,
  'une lettre ecrite qui ne se dit pas': 45,
  'la hamza posee sur un waw ou un ya': 46,
  'les lettres qui ouvrent une sourate': 48,
};

/// La seule exception, nommee (pilote, 24/12/2026 : « le nom arabe d'une regle
/// est un titre, pas un exercice de lecture ») : le nom arabe du point de sortie
/// des lettres, au-dessus de la ligne 16 de la lecon 4. Il est la pour
/// l'enseignant, avant que l'eleve sache le lire ; les huit autres noms viennent
/// quand l'eleve sait les lire.
const (PartieLivre, String) _titreSeul = (PartieLivre.lettres, 'L4');

/// Ce qu'il demande trop tot : trois signes (la kasra, la damma, le soukoun), et
/// ce qu'ils font lire. Rien de plus.
const Set<String> _demandesDuTitreSeul = <String>{
  'la kasra',
  'la damma',
  'le soukoun de tous les jours',
  'un mot de plusieurs syllabes',
  'l alif qui allonge',
  'le waw qui allonge',
  'l alif de liaison de tous les jours',
};

/// Son texte, lu dans la liste fermee des noms de regles : le seul nom dont la
/// place est dans la premiere partie du livre.
final String _nomSeul = <String>[
  for (final Object? n
      in (jsonDecode(
            File('outils/supports-classe/noms-des-regles.json')
                .readAsStringSync(),
          ) as Map<String, Object?>)['noms']!
          as List<Object?>)
    if (((n! as Map<String, Object?>)['ici']! as List<Object?>).any(
      (Object? p) => (p! as List<Object?>).first == _titreSeul.$1.name,
    ))
      (n as Map<String, Object?>)['nom']! as String,
].single;

/// Un signe que le livre n'apprend nulle part.
const int _jamais = 1000;

const String _a = '\u064E', _i = '\u0650', _ou = '\u064F';
const String _an = '\u064B', _in = '\u064D', _oun = '\u064C';
const String _escaliers = '\u08F0\u08F1\u08F2';
const String _soukoun = '\u06E1', _rond = '\u0652', _double = '\u0651';
const String _petitAlif = '\u0670', _madda = '\u0653', _hamza = '\u0654\u0655';

/// Les lettres qui ouvrent des sourates, sans leurs signes.
const Set<String> _ouvrent = <String>{
  'الم', 'الر', 'المص', 'المر', 'كهيعص', 'طه', 'طسم', //
  'طس', 'يس', 'ص', 'حم', 'عسق', 'ق', 'ن',
};

/// Une lettre, et les signes qu'elle porte.
typedef _Lettre = ({String lettre, String signes});

final RegExp _signe = RegExp(r'\p{Mn}', unicode: true);

List<_Lettre> _lettres(String mot) {
  final List<_Lettre> l = <_Lettre>[];
  for (final String c in mot.split('')) {
    if (c == '\u200D') continue;
    if (_signe.hasMatch(c)) {
      l.last = (lettre: l.last.lettre, signes: l.last.signes + c);
    } else {
      l.add((lettre: c, signes: ''));
    }
  }
  return l;
}

/// Les choses qu'il faut savoir pour lire [mot], et la lecon de chacune. [jours]
/// : le mot est dans l'ecriture de tous les jours, pas dans celle du Mushaf.
Map<String, int> _demandes(String mot, {required bool jours}) {
  final Map<String, int> vues = <String, int>{};
  void voir(String chose) => vues[chose] = _lecons[chose]!;
  void inconnu(String quoi) => vues['inconnu : $quoi'] = _jamais;

  if (mot.contains(RegExp('[\u0660-\u0669\u06DD]'))) {
    voir('la fin d un verset');
    return vues;
  }
  if (mot == '\u06E9') {
    voir('un signe d arret');
    return vues;
  }
  final List<_Lettre> l = _lettres(mot);
  // « Alif, lam, mim » : chaque lettre se dit par son nom.
  if (!jours &&
      _ouvrent.contains(l.map((_Lettre x) => x.lettre).join()) &&
      !mot.contains(RegExp('[\u064B-\u0650\u0652\u06E1]')) &&
      (l.length > 1 || mot.contains(_madda))) {
    voir('les lettres qui ouvrent une sourate');
    return vues;
  }
  voir('une lettre seule');
  if (l.length > 1 || mot.contains('\u200D')) voir('une lettre attachee');
  final RegExp voyelle = RegExp('[$_a$_i$_ou$_an$_in$_oun$_escaliers]');
  if (l.where((_Lettre x) => x.signes.contains(voyelle)).length > 1) {
    voir('un mot de plusieurs syllabes');
  }
  final String nues = l.map((_Lettre x) => x.lettre).join();
  if (nues.contains(RegExp('^[وف]?[بت]?[اٱ]?لله(م)?\$'))) {
    voir('le nom d Allah');
  }
  // « Ana », moi : son dernier alif ne se dit pas.
  if (mot.contains(RegExp('^([وف]\u064E)?أَنَا\u06E0?\$'))) {
    voir('une lettre ecrite qui ne se dit pas');
  }

  for (int i = 0; i < l.length; i++) {
    final (:String lettre, :String signes) = l[i];
    final _Lettre? avant = i == 0 ? null : l[i - 1];
    final _Lettre? apres = i + 1 == l.length ? null : l[i + 1];
    bool porte(String x) => signes.contains(RegExp('[$x]'));
    bool avantPorte(String x) =>
        avant != null && avant.signes.contains(RegExp('[$x]'));
    final bool apresDouble = apres?.signes.contains(_double) ?? false;

    // Les signes, un par un : aucun ne passe sans avoir sa lecon.
    for (final String s in signes.split('')) {
      switch (s) {
        case '':
          break;
        case _a:
          voir('la fatha');
        case _i:
          voir('la kasra');
        case _ou:
          voir('la damma');
        case _soukoun:
          voir('le soukoun');
        case _rond:
          voir(
            jours
                ? 'le soukoun de tous les jours'
                : 'une lettre ecrite qui ne se dit pas',
          );
        case '\u06E0':
          voir('une lettre ecrite qui ne se dit pas');
        case _an:
          voir('an');
        case _in:
          voir('in');
        case _oun:
          voir('oun');
        case '\u08F0' || '\u08F1' || '\u08F2':
          voir('le tanwin en escalier');
        case _double:
          if (i == 0 && l.length > 1) {
            voir('une lettre doublee au debut du mot');
          }
          voir(
            porte(_a)
                ? 'la chadda et a'
                : porte(_i)
                ? 'la chadda et i'
                : porte(_ou)
                ? 'la chadda et ou'
                : 'la chadda et le tanwin',
          );
        case _petitAlif:
          voir(
            // « As-salat » : le waw ne se dit pas. « As-samawat » : il se dit.
            lettre == 'و' && !porte(_a)
                ? 'une lettre ecrite qui ne se dit pas'
                : 'le petit alif',
          );
        case _madda:
          voir('l allongement long');
        case '\u06E7':
          voir('le petit ya');
        case '\u06E2' || '\u06ED':
          voir('le petit mim');
        case '\u0654' || '\u0655':
          voir('la hamza posee sur un waw ou un ya');
        default:
          if (s.contains(RegExp('[\u06D6-\u06DB]'))) {
            voir('un signe d arret');
          } else {
            inconnu('U+${s.codeUnitAt(0).toRadixString(16)}');
          }
      }
    }

    // Les lettres qui sont elles-memes une chose a apprendre.
    switch (lettre) {
      case 'ة':
        voir('le ta rond');
      case 'ؤ' || 'ئ':
        voir('la hamza posee sur un waw ou un ya');
      case 'ٱ':
        voir('l alif de liaison');
        continue;
      case 'آ':
        voir('l alif et sa madda');
        continue;
      case '\u06E5':
        voir('le petit waw');
        continue;
      case '\u06E6':
        voir('le petit ya');
        continue;
    }
    if (!lettre.contains(RegExp('[\u0621-\u063A\u0640-\u064A]'))) {
      inconnu('la lettre $lettre');
    }

    // Une lettre qui ne porte ni voyelle ni soukoun : elle allonge, elle se fond,
    // ou elle ne se dit pas.
    if (l.length == 1 || porte('$_a$_i$_ou$_an$_in$_oun$_escaliers')) continue;
    if (porte('$_soukoun$_rond\u06E0')) continue;
    switch (lettre) {
      case 'ا' when jours && (apres?.signes.contains(_rond) ?? false):
        voir('l alif de liaison de tous les jours');
      case 'ا' when jours && apres?.lettre == 'ل' && apres!.signes.isEmpty:
        voir('l alif de liaison de tous les jours');
      case 'ا' || 'أ' when avantPorte(_a):
        voir('l alif qui allonge');
      case 'ا' || 'ى' when avantPorte('$_an\u08F0'):
        break; // l'alif qui accompagne « an »
      case 'ى' when porte(_petitAlif):
        break;
      case 'ى' when avantPorte(_a):
        voir('l alif sans points, a la fin');
      case 'ي' when avantPorte(_i):
        voir('le ya qui allonge');
      case 'و' when avantPorte(_ou):
        voir('le waw qui allonge');
      case 'و' when porte(_petitAlif):
        break;
      case 'ا' when jours && apres == null && avant?.lettre == 'و':
        voir('une lettre ecrite qui ne se dit pas');
      case 'ل' when apresDouble:
        voir('le lam qui ne s entend pas');
      case 'ن' when apres == null || apresDouble:
        voir('le noun fondu');
      case 'ن':
        voir('le noun cache');
      case 'م':
        voir('le mim sans signe');
      case '\u0640' when porte('$_petitAlif$_hamza') || signes.isEmpty:
        break; // le trait qui porte un petit signe
      case _ when !jours && (apres == null || apresDouble):
        voir('une lettre fondue dans sa voisine');
      default:
        inconnu('$lettre sans signe');
    }
  }
  return vues;
}

LivreLu _lire(PartieLivre partie, AgeLivre age) => LivreLu.depuisJson(
  jsonDecode(
    File(
      'web/${(fichiersLivresClasse['${partie.name}-${age.name}']!.ressource!.source as SourceWeb).chemin}',
    ).readAsStringSync(),
  ) as Map<String, Object?>,
);

/// Les textes d'une page, dans l'ordre, groupes compris.
Iterable<OrdreTexte> _textes(List<OrdreDessin> ordres) sync* {
  for (final OrdreDessin o in ordres) {
    switch (o) {
      case OrdreTexte():
        yield o;
      case OrdreGroupe(:final List<OrdreDessin> suite):
        yield* _textes(suite);
      case OrdreEau() || OrdreForme() || OrdreRect() || OrdreRond():
      case OrdreTrace():
        break;
    }
  }
}

final RegExp _arabe = RegExp('[\u0621-\u06FF\u08F0-\u08F2\u200D]+');

/// Tout ce qu'une page ecrit en arabe, mot par mot, la ligne d'ou il vient, et si
/// c'est l'ecriture de tous les jours. Le numero de la page, tout en bas, n'est
/// pas a lire.
List<({String mot, bool jours, String ligne})> _mots(LivreLu lu, PageLue page) {
  final List<OrdreTexte> textes = _textes(page.ordres).toList();
  final List<OrdreTexte> chiffres = <OrdreTexte>[
    for (final OrdreTexte o in textes)
      if (o.texte.contains(RegExp('^[\u0660-\u0669]+\$'))) o,
  ];
  final OrdreTexte numero = chiffres.reduce(
    (OrdreTexte x, OrdreTexte y) => y.ancre.dy > x.ancre.dy ? y : x,
  );
  return <({String mot, bool jours, String ligne})>[
    for (final OrdreTexte o in textes)
      if (!identical(o, numero))
        for (final RegExpMatch m in _arabe.allMatches(o.texte))
          (
            mot: m[0]!,
            jours: lu.polices[lu.styles[o.style].police] != 'UthmanicHafs',
            ligne: o.texte,
          ),
  ];
}

/// Les trois parties du livre.
const List<PartieLivre> _parties = <PartieLivre>[
  PartieLivre.lettres,
  PartieLivre.voyelles,
  PartieLivre.lecture,
];

void main() {
  group('la regle elle-meme', () {
    void verifier(String mot, String chose, {bool jours = false}) {
      final Map<String, int> vues = _demandes(mot, jours: jours);
      final int plusTard = vues.values.reduce(max);
      expect(vues.keys, contains(chose), reason: mot);
      expect(plusTard, _lecons[chose], reason: '$mot : $vues');
    }

    test('la page que le directeur a filmee est refusee', () {
      // Apres les lettres nues : « le matin », « la religion », avec l'article,
      // la chadda, le soukoun et toutes les voyelles.
      verifier('ٱلصُّبۡحِ', 'la chadda et ou');
      verifier('ٱلدِّينِ', 'la chadda et i');
      verifier('ٱللَّهِ', 'le nom d Allah');
    });

    test('chaque signe demande sa lecon', () {
      verifier('ب', 'une lettre seule');
      verifier('بَ', 'la fatha');
      verifier('\u200Dب\u200D', 'une lettre attachee');
      verifier('كَتَبَ', 'un mot de plusieurs syllabes');
      verifier('عَلِمَ', 'la kasra');
      verifier('كُتِبَ', 'la damma');
      verifier('قَالَ', 'l alif qui allonge');
      verifier('رَمَى', 'l alif sans points, a la fin', jours: true);
      verifier('آكُلُ', 'l alif et sa madda', jours: true);
      verifier('هَٰذَا', 'le petit alif');
      verifier('فِيهَا', 'le ya qui allonge');
      verifier('بِهِۦ', 'le petit ya');
      verifier('يَقُولُ', 'le waw qui allonge');
      verifier('لَهُۥ', 'le petit waw');
      verifier('مِنۡ', 'le soukoun');
      verifier('ٱلۡقَمَرَ', 'l alif de liaison');
      verifier('مِنْ', 'le soukoun de tous les jours', jours: true);
      verifier('الْقَلَمُ', 'l alif de liaison de tous les jours', jours: true);
      verifier('أَجۡرًا', 'an');
      verifier('شَجَرَةٍ', 'in');
      verifier('خَيۡرٌ', 'oun');
      verifier('إِنَّ', 'la chadda et a');
      verifier('ٱلشَّمۡسُ', 'le lam qui ne s entend pas');
      verifier('كُلِّ', 'la chadda et i');
      verifier('يُحِبُّ', 'la chadda et ou');
      verifier('حَقًّا', 'la chadda et le tanwin');
      verifier('جَا\u0653ءَ', 'l allongement long');
      verifier('٥', 'la fin d un verset');
      verifier('خَيۡرࣰا', 'le tanwin en escalier');
      verifier('لَّا', 'une lettre doublee au debut du mot');
      verifier('فَمَن', 'le noun fondu');
      verifier('عَنكَ', 'le noun cache');
      verifier('فَأَنۢبَتۡنَا', 'le petit mim');
      verifier('وَلَهُم', 'le mim sans signe');
      verifier('أَرَدتُّمۡ', 'une lettre fondue dans sa voisine');
      verifier('لِلَّهِ', 'le nom d Allah');
      verifier('يسٓ', 'les lettres qui ouvrent une sourate');
      verifier('جَمِيعًاۚ', 'un signe d arret');
      verifier('ٱلصَّلَوٰةَ', 'une lettre ecrite qui ne se dit pas');
      verifier('كَانُوا', 'une lettre ecrite qui ne se dit pas', jours: true);
      verifier('يُؤۡمِنُ', 'la hamza posee sur un waw ou un ya');
    });

    test('un signe que le livre n apprend pas est refuse', () {
      expect(
        _demandes('كتب', jours: true).values,
        contains(_jamais),
        reason: 'des lettres sans voyelle',
      );
      expect(_demandes('ب\u06DE', jours: false).values, contains(_jamais));
    });
  });

  group('« Apprendre a lire »', () {
    for (final AgeLivre age in AgeLivre.values) {
      test('${age.name} : aucune page ne montre un signe avant sa lecon', () {
        final List<String> fautes = <String>[];
        final Map<String, int> dAbord = <String, int>{};
        final Map<String, int> sortes = <String, int>{};
        final Set<String> duTitreSeul = <String>{};
        int apprise = 0;
        int pages = 0;
        for (final PartieLivre partie in _parties) {
          final LivreLu lu = _lire(partie, age);
          final List<ChapitreLivre> table = lu.chapitres('');
          for (final PageLue page in lu.pages('')) {
            pages++;
            final ChapitreLivre ici = table[page.lieu.chapitre - 1];
            final String code = ici.code ?? '';
            if (code.startsWith('L')) {
              // Les lecons se suivent sans en sauter une.
              final int n = int.parse(code.substring(1));
              expect(n - apprise, inInclusiveRange(0, 1), reason: code);
              apprise = n;
            }
            // L'annonce d'un chapitre montre le signe de sa premiere lecon ;
            // « Tout l'alphabet » ouvre la lecon 3. Une revision, un petit
            // texte, une fin de chapitre : rien de plus que la derniere lecon.
            final bool annonce = ici.titre.startsWith('Chapitre ');
            final int permis = annonce || code == 'A' ? apprise + 1 : apprise;
            final String sorte = annonce
                ? 'annonce'
                : ici.titre.startsWith('Texte à lire')
                ? 'texte'
                : ici.titre.startsWith('Fin du chapitre')
                ? 'fin'
                : code.isEmpty
                ? 'ouverture'
                : code[0];
            sortes[sorte] = (sortes[sorte] ?? 0) + 1;
            for (final (:String mot, :bool jours, :String ligne) in _mots(
              lu,
              page,
            )) {
              final bool titreSeul =
                  (partie, code) == _titreSeul && ligne == _nomSeul;
              _demandes(mot, jours: jours).forEach((String chose, int lecon) {
                if (titreSeul) {
                  if (lecon > permis) duTitreSeul.add(chose);
                  return;
                }
                dAbord.putIfAbsent(chose, () => permis);
                if (lecon > permis) {
                  fautes.add(
                    '${partie.name}, page $pages ($code ${ici.titre}) : $mot '
                    'demande « $chose », lecon $lecon, apres la lecon $permis',
                  );
                }
              });
              // Un petit texte n'est jamais dans l'ecriture du Mushaf.
              if (sorte == 'texte') expect(jours, isTrue, reason: mot);
            }
            if (sorte == 'texte') {
              expect(
                _textes(page.ordres).map((OrdreTexte o) => o.texte).join(' '),
                contains("ce n'est pas du Coran"),
              );
            }
          }
        }
        expect(fautes, isEmpty);
        // L'exception sert, et ne couvre que ce qu'elle dit.
        expect(duTitreSeul, _demandesDuTitreSeul);
        // Tout le livre a ete relu : ses 48 lecons, et chaque sorte de page.
        expect(apprise, 48);
        expect(pages, greaterThan(120));
        expect(
          sortes.keys,
          unorderedEquals(<String>[
            'ouverture', 'annonce', 'A', 'L', 'R', 'texte', 'fin', //
          ]),
        );
        expect(sortes['annonce'], 8);
        expect(sortes['fin'], 8);
        expect(sortes['texte'], greaterThanOrEqualTo(10));
        // Chaque chose se voit, et la premiere fois dans sa propre lecon : la
        // regle ci-dessus ne passe donc pas faute de rien chercher.
        expect(dAbord, _lecons);
      });
    }
  });
}
