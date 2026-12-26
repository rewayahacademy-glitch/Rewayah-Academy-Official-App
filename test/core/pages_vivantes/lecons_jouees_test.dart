// Les lecons jouees servies par l'application (web/supports/ablutions.html,
// web/supports/priere.html).
//
// Elles sont ecrites par un programme (outils/supports-vivants/application,
// branche claude/supports-vivants). Ces essais relisent ce qu'elles emportent :
//
// - leurs paroles sont celles du document du programme, au signe pres, et chaque
//   mot a l'instant ou le lecteur le dit ;
// - aucune voix n'est dans le fichier, ni dans le depot, qui est public ; les
//   seules adresses sont celles des lecteurs ;
// - chaque chapitre du livre, dans ses six fichiers, sait ou elle s'ouvre, ou
//   dit que la lecon ne le fait pas.
//
// Ce qu'ils ne prouvent PAS : qu'elles se jouent d'un bout a l'autre (le robot de
// la branche le fait), ni qu'elles s'entendent sur un vrai telephone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';

const String _document =
    'docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md';

/// Ce qu'une lecon apprend, et la derniere de ses etapes.
class _Attendu {
  const _Attendu(
    this.paroles,
    this.etapes, {
    this.sansVoix = const <String>{},
    this.recite = const <String>[],
  });

  final List<String> paroles;
  final int etapes;

  /// Celles qui attendent encore la voix du lecteur : la carte le dit.
  final Set<String> sansVoix;

  /// Les sourates qu'on y recite.
  final List<String> recite;
}

const Map<LivreClasse, _Attendu> _lecons = <LivreClasse, _Attendu>{
  LivreClasse.ablutions: _Attendu(<String>[
    'bismillah',
    'attestation',
    'tawwabin',
  ], 8),
  LivreClasse.priere: _Attendu(
    <String>['takbir', 'ruku', 'leve', 'louange', 'sujud', 'pardon', 'salut'],
    5,
    sansVoix: <String>{'salut'},
    recite: <String>['1'],
  ),
};

/// Ce que la lecon emporte : `window.__LECON={…};`.
Map<String, Object?> _donnees(String page) {
  const String debut = 'window.__LECON=';
  final int i = page.indexOf(debut) + debut.length;
  return jsonDecode(page.substring(i, page.indexOf(';\n', i)))
      as Map<String, Object?>;
}

Map<String, Object?> _table(Object? x) => x! as Map<String, Object?>;

/// Ses fichiers du catalogue, garcon et fille, aux trois ages : pas ceux d'avant,
/// que le site garde une semaine.
List<Map<String, Object?>> _livre(LivreClasse livre) => <Map<String, Object?>>[
  for (final AgeLivre age in AgeLivre.values)
    for (final bool femme in <bool>[false, true])
      for (final VoletLivre v in ReglageLivre(
        age: age,
        femme: femme,
      ).plan(livre).ouverts)
        jsonDecode(
          File('web/${(v.etat.ressource!.source as SourceWeb).chemin}')
              .readAsStringSync(),
        ) as Map<String, Object?>,
];

void main() {
  test('un livre dessine se joue, le Coran s ecoute ; jamais les deux', () {
    for (final LivreClasse l in LivreClasse.values) {
      expect(l.seJoue, _lecons.containsKey(l), reason: l.name);
      expect(l.sEcoute, l == LivreClasse.coran, reason: l.name);
      if (!l.seJoue) expect(l.sansJeu, isEmpty, reason: l.name);
    }
  });

  for (final MapEntry<LivreClasse, _Attendu> x in _lecons.entries) {
    group(x.key.name, () {
      final _Attendu attendu = x.value;
      final String page = File('web/supports/${x.key.pageVivante}')
          .readAsStringSync();
      final Map<String, Object?> lecon = _donnees(page);
      final Map<String, Object?> textes = _table(lecon['textes']);

      test(
        'ses paroles sont celles du document du programme, au signe pres',
        () {
          expect(textes.keys, attendu.paroles);
          final String document = File(_document).readAsStringSync();
          for (final Object? t in textes.values) {
            expect(document, contains('> $t\n'));
          }
        },
      );

      test('chaque mot a son instant, dans l ordre', () {
        final Map<String, Object?> paroles = _table(
          _table(lecon['paroles'])['paroles'],
        );
        expect(paroles.keys, <String>[
          for (final String n in attendu.paroles)
            if (!attendu.sansVoix.contains(n)) 'p-$n',
        ]);
        for (final MapEntry<String, Object?> e in paroles.entries) {
          final Map<String, Object?> p = _table(e.value);
          final List<List<Object?>> mots = (p['mots']! as List<Object?>)
              .cast<List<Object?>>();
          final String texte = textes[e.key.substring(2)]! as String;
          expect(mots, hasLength(texte.split(' ').length), reason: e.key);
          final double duree =
              (p['b']! as num).toDouble() - (p['a']! as num).toDouble();
          double avant = -1;
          for (final List<Object?> m in mots) {
            final double debut = (m.first! as num).toDouble();
            final double fin = (m.last! as num).toDouble();
            expect(debut, greaterThan(avant), reason: e.key);
            expect(fin, greaterThan(debut), reason: e.key);
            expect(fin, lessThanOrEqualTo(duree), reason: e.key);
            avant = debut;
          }
          // Le poids du fichier : s'il change, la parole ne se joue pas.
          expect(_table(p['f'])['o'], greaterThan(50000));
        }
      });

      test('ce qu on y recite vient des pages du Coran, verset par verset, et '
          'chaque verset a sa voix', () {
        final List<Object?> sourates =
            _table(lecon['donnees'])['coran']! as List<Object?>;
        final Map<String, Object?> voix = lecon['recitation'] == null
            ? <String, Object?>{}
            : _table(lecon['recitation']);
        expect(voix.keys, attendu.recite);
        expect(
          sourates.map((Object? s) => '${_table(s)['s']}'),
          attendu.recite,
        );
        if (sourates.isEmpty) return;
        // Le meme texte que la page du Coran, deja comparee au Moushaf.
        final String coran = File(
          'web/supports/${LivreClasse.coran.pageVivante}',
        ).readAsStringSync();
        for (final Object? s in sourates) {
          final List<Object?> versets = _table(s)['v']! as List<Object?>;
          for (final Object? v in versets) {
            expect(coran, contains(jsonEncode(v)));
          }
          expect(
            _table(_table(voix['${_table(s)['s']}'])['v']).keys,
            containsAll(<String>[
              for (int i = 1; i <= versets.length; i++) '$i',
            ]),
          );
        }
      });

      test('les voix se lisent chez qui les publie, une adresse chacune ; '
          'aucune voix dans la page', () {
        String? adresse(String nom) =>
            RegExp('<meta name="$nom" content="([^"]+)">')
                .allMatches(page)
                .map((RegExpMatch m) => m.group(1))
                .singleOrNull;
        expect(
          adresse('paroles'),
          'https://archive.org/download/mp3-smart-muzakir/',
        );
        expect(
          adresse('recitation'),
          attendu.recite.isEmpty
              ? isNull
              : 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/',
        );
        final Set<String> hotes = RegExp('https?://([a-z0-9.-]+)')
            .allMatches(page)
            .map((RegExpMatch m) => m.group(1)!)
            .toSet();
        expect(hotes, <String>{
          'archive.org',
          'www.w3.org',
          if (attendu.recite.isNotEmpty) 'cdn.mp3quran.net',
        });
        // Un seul petit son : les bruits de la page (un appui, une goutte), que
        // l'academie fabrique elle-meme.
        final RegExpMatch bruits = RegExp(
          'data:audio/[a-z0-9]+;base64,([A-Za-z0-9+/=]+)',
        ).allMatches(page).single;
        expect(bruits.group(1)!.length, lessThan(60000));
      });

      test('chaque chapitre du livre, dans ses six fichiers, sait ou elle s '
          'ouvre, ou n a pas de jeu', () {
        final Map<String, Object?> moments = _table(lecon['moments']);
        final List<Map<String, Object?>> livres = _livre(x.key);
        expect(livres, hasLength(6));
        for (final Map<String, Object?> livre in livres) {
          final List<Object?> chapitres =
              _table(_table(livre['versions'])['fr'])['chapitres']!
                  as List<Object?>;
          final Set<String> titres = <String>{
            for (final Object? c in chapitres)
              (c! as List<Object?>).first! as String,
          };
          expect(<String>{...moments.keys, ...x.key.sansJeu}, titres);
        }
        expect(moments.keys.toSet().intersection(x.key.sansJeu), isEmpty);
        final Iterable<int> etapes = moments.values.cast<int>();
        expect(etapes.first, 0);
        expect(etapes.last, attendu.etapes);
        expect(etapes.every((int e) => e >= 0 && e <= attendu.etapes), isTrue);
      });

      test(
        'trois ages, chacun son dialogue ; aucun mot que l academie refuse',
        () {
          final Map<String, Object?> dites = _table(lecon['repliques']);
          expect(dites.keys, <String>['enfant', 'adolescent', 'adulte']);
          for (final MapEntry<String, Object?> ton in dites.entries) {
            final Iterable<String> phrases = _table(ton.value).values
                .map((Object? r) => _table(r)['texte']! as String);
            expect(phrases.length, greaterThan(20), reason: ton.key);
            for (final String p in phrases) {
              expect(
                p.toLowerCase(),
                isNot(matches(r'devoirs|échec|raté|perdu|pas grave|score|—')),
              );
              // Une voix de synthese ne dit jamais l'arabe : aucune n'en a.
              expect(p, isNot(matches(RegExp('[\u0600-\u06ff]'))));
            }
          }
        },
      );

      test('ses polices sont celles que l application sert, et elle dit les '
          'memes mots', () {
        final Iterable<RegExpMatch> polices = RegExp(
          r'url\(\.\./assets/(assets/fonts/[^)]+)\)',
        ).allMatches(page);
        expect(polices, hasLength(4));
        for (final RegExpMatch p in polices) {
          expect(File(p.group(1)!).existsSync(), isTrue, reason: p.group(1));
        }
        for (final MotPageVivante m in MotPageVivante.values) {
          expect(page, contains('"${m.name}"'));
        }
      });
    });
  }
}
