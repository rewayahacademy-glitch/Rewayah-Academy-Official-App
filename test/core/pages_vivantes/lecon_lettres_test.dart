// La lecon des lettres ba, ta, tha (web/supports/lettres.html) : prete, et
// qu'aucun bouton n'ouvre encore (pilote, 26/12/2026).
//
// Elle est ecrite par un programme (outils/supports-vivants/application, branche
// claude/supports-vivants). Ces essais relisent ce qu'elle emporte : son arabe
// est celui du Moushaf, ses voix restent chez qui les publie, et son histoire ne
// porte aucune invocation.
//
// Ce qu'ils ne prouvent PAS : qu'elle se joue d'un bout a l'autre (le robot de la
// branche le fait), ni qu'elle s'entend sur un vrai telephone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';

Map<String, Object?> _table(Object? x) => x! as Map<String, Object?>;

void main() {
  final String page = File('web/supports/lettres.html').readAsStringSync();
  const String debut = 'window.__LECON=';
  final int i = page.indexOf(debut) + debut.length;
  final Map<String, Object?> lecon = _table(
    jsonDecode(page.substring(i, page.indexOf(';\n', i))),
  );
  final Map<String, Object?> donnees = _table(lecon['donnees']);

  test('son arabe est celui du Moushaf de l application, au signe pres', () {
    final String mot = donnees['mot']! as String;
    // Un verset du Moushaf : « ¦sourate:verset:… ».
    final RegExp premier = RegExp('[;¦]14:27:1:${RegExp.escape(mot)} ');
    expect(
      Directory('web/livres')
          .listSync()
          .whereType<File>()
          .where((File f) => f.uri.pathSegments.last.startsWith('madina15-p'))
          .any((File f) => premier.hasMatch(f.readAsStringSync())),
      isTrue,
      reason: 'le premier mot du verset 27 d Ibrahim',
    );
    // La meme Fatiha que la page du Coran, deja comparee au Moushaf.
    final List<Object?> fatiha = donnees['fatiha']! as List<Object?>;
    final String coran = File('web/supports/coran.html').readAsStringSync();
    expect(fatiha, hasLength(7));
    for (final Object? v in fatiha) {
      expect(coran, contains(jsonEncode(v)));
    }
    // L'enquete : tha n'est jamais dans la Fatiha, et les trois sont dans le mot.
    expect(fatiha.join(), isNot(contains('\u062b')));
    expect(fatiha.join(), allOf(contains('\u0628'), contains('\u062a')));
    for (final String lettre in <String>['\u0628', '\u062a', '\u062b']) {
      expect(mot, contains(lettre));
    }
  });

  test('chaque lettre et le verset se lisent chez qui les publie ; aucune voix '
      'dans la page', () {
    final Map<String, Object?> lettres = _table(
      _table(lecon['paroles'])['paroles'],
    );
    expect(lettres.keys, <String>['l-ba', 'l-ta', 'l-tha']);
    final Map<String, Object?> verset = _table(
      _table(lecon['verset'])['paroles'],
    );
    expect(verset.keys, <String>['v-14-27']);
    for (final Object? x in <Object?>[...lettres.values, ...verset.values]) {
      final Map<String, Object?> p = _table(x);
      expect(p['b']! as num, greaterThan(p['a']! as num));
      // Le poids du fichier : s'il change, le son ne se joue pas.
      expect(_table(p['f'])['o'], greaterThan(50000));
    }
    String? adresse(String nom) =>
        RegExp('<meta name="$nom" content="([^"]+)">')
            .allMatches(page)
            .map((RegExpMatch m) => m.group(1))
            .singleOrNull;
    expect(
      adresse('paroles'),
      'https://archive.org/download/TheArabicAlphabet2/',
    );
    expect(
      adresse('recitation'),
      'https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/',
    );
    expect(
      RegExp('https?://([a-z0-9.-]+)')
          .allMatches(page)
          .map((RegExpMatch m) => m.group(1)!)
          .toSet(),
      <String>{'archive.org', 'cdn.mp3quran.net', 'www.w3.org'},
    );
    // Un seul petit son : les bruits de la page, que l'academie fabrique.
    final RegExpMatch bruits = RegExp(
      'data:audio/[a-z0-9]+;base64,([A-Za-z0-9+/=]+)',
    ).allMatches(page).single;
    expect(bruits.group(1)!.length, lessThan(60000));
  });

  test('trois ages, chacun son dialogue ; aucune invocation, aucun mot que l '
      'academie refuse', () {
    final Map<String, Object?> dites = _table(lecon['repliques']);
    expect(dites.keys, <String>['enfant', 'adolescent', 'adulte']);
    for (final MapEntry<String, Object?> ton in dites.entries) {
      final Iterable<Map<String, Object?>> phrases = _table(ton.value).values
          .map(_table);
      expect(phrases.length, greaterThan(40), reason: ton.key);
      for (final Map<String, Object?> r in phrases) {
        final String p = r['texte']! as String;
        // Pas dans un jeu sans les mots dates du directeur (24/12/2026).
        expect(p.toLowerCase(), isNot(contains('allah')), reason: p);
        expect(r['ar'], isNull, reason: p);
        expect(p, isNot(matches(RegExp('[\u0600-\u06ff]'))), reason: p);
        expect(
          p.toLowerCase(),
          isNot(matches(r'devoirs|échec|raté|perdu|pas grave|score|—')),
        );
      }
    }
  });

  test('ses polices sont celles que l application sert, et elle dit les memes '
      'mots', () {
    final Iterable<RegExpMatch> polices = RegExp(
      r'url\(\.\./assets/(assets/fonts/[^)]+)\)',
    ).allMatches(page);
    expect(polices, isNotEmpty);
    for (final RegExpMatch p in polices) {
      expect(File(p.group(1)!).existsSync(), isTrue, reason: p.group(1));
    }
    for (final MotPageVivante m in MotPageVivante.values) {
      expect(page, contains('"${m.name}"'));
    }
  });
}
