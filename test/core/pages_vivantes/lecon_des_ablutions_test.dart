// La lecon « Les ablutions » servie par l'application
// (web/supports/ablutions.html).
//
// Elle est ecrite par un programme (outils/supports-vivants/application, branche
// claude/supports-vivants). Ces essais relisent ce qu'elle emporte :
//
// - ses trois paroles sont celles du document du programme, au signe pres, et
//   chaque mot a l'instant ou le lecteur le dit ;
// - aucune voix n'est dans le fichier, ni dans le depot, qui est public ; la
//   seule adresse est celle du lecteur ;
// - chaque chapitre du livre, dans ses six fichiers, sait ou elle s'ouvre.
//
// Ce qu'ils ne prouvent PAS : qu'elle se joue d'un bout a l'autre (le robot de la
// branche le fait), ni qu'elle s'entend sur un vrai telephone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';

const String _document =
    'docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md';

/// Ce que la lecon emporte : `window.__LECON={…};`.
Map<String, Object?> _donnees(String page) {
  const String debut = 'window.__LECON=';
  final int i = page.indexOf(debut) + debut.length;
  return jsonDecode(page.substring(i, page.indexOf(';\n', i)))
      as Map<String, Object?>;
}

Map<String, Object?> _table(Object? x) => x! as Map<String, Object?>;

void main() {
  final String page = File('web/supports/${LivreClasse.ablutions.pageVivante}')
      .readAsStringSync();
  final Map<String, Object?> lecon = _donnees(page);
  final Map<String, Object?> textes = _table(lecon['textes']);

  test('le livre se joue, il ne s ecoute pas ; le Coran, lui, s ecoute', () {
    expect(LivreClasse.ablutions.seJoue, isTrue);
    expect(LivreClasse.ablutions.sEcoute, isFalse);
    expect(LivreClasse.coran.sEcoute, isTrue);
    expect(LivreClasse.coran.seJoue, isFalse);
    for (final LivreClasse l in LivreClasse.values) {
      if (l.pageVivante == null) {
        expect(l.seJoue || l.sEcoute, isFalse, reason: l.name);
      }
    }
  });

  test('trois paroles, celles du document du programme, au signe pres', () {
    expect(textes.keys, <String>['bismillah', 'attestation', 'tawwabin']);
    final String document = File(_document).readAsStringSync();
    for (final Object? t in textes.values) {
      expect(document, contains('> $t\n'));
    }
  });

  test('chaque mot a son instant, dans l ordre', () {
    final Map<String, Object?> paroles = _table(
      _table(lecon['paroles'])['paroles'],
    );
    expect(paroles.keys, textes.keys.map((String n) => 'p-$n'));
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

  test('la voix se lit chez qui la publie, a une seule adresse ; aucune voix '
      'dans la page', () {
    expect(
      RegExp('<meta name="paroles" content="([^"]+)">')
          .allMatches(page)
          .single
          .group(1),
      'https://archive.org/download/mp3-smart-muzakir/',
    );
    final Set<String> hotes = RegExp('https?://([a-z0-9.-]+)')
        .allMatches(page)
        .map((RegExpMatch m) => m.group(1)!)
        .toSet();
    expect(hotes, <String>{'archive.org', 'www.w3.org'});
    // Un seul petit son : les bruits de la page (un appui, une goutte), que
    // l'academie fabrique elle-meme.
    final RegExpMatch bruits = RegExp(
      'data:audio/[a-z0-9]+;base64,([A-Za-z0-9+/=]+)',
    ).allMatches(page).single;
    expect(bruits.group(1)!.length, lessThan(60000));
  });

  test('chaque chapitre du livre, dans ses six fichiers, sait ou elle s ouvre '
      '; elle n en connait pas d autre', () {
    final Map<String, Object?> moments = _table(lecon['moments']);
    final List<File> fichiers = Directory('web/livres')
        .listSync()
        .whereType<File>()
        .where(
          (File f) => f.uri.pathSegments.last.startsWith('classe-ablutions-'),
        )
        .toList();
    expect(fichiers.length, greaterThanOrEqualTo(6));
    final Set<String> vus = <String>{};
    for (final File f in fichiers) {
      final Map<String, Object?> livre =
          jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
      final Map<String, Object?> fr = _table(_table(livre['versions'])['fr']);
      for (final Object? c in fr['chapitres']! as List<Object?>) {
        final String titre = (c! as List<Object?>).first! as String;
        expect(moments, contains(titre), reason: f.path);
        vus.add(titre);
      }
    }
    expect(moments.keys.toSet(), vus);
    // L'ordre du livre est celui de la lecon.
    final List<int> etapes = moments.values.cast<int>().toList();
    expect(etapes, List<int>.of(etapes)..sort());
    expect((etapes.first, etapes.last), (0, 8));
  });

  test('trois ages, chacun son dialogue ; aucun mot que l academie refuse', () {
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
        // Une voix de synthese ne dit jamais l'arabe : aucune phrase n'en a.
        expect(p, isNot(matches(RegExp('[\u0600-\u06ff]'))));
      }
    }
  });

  test('ses polices sont celles que l application sert, et elle dit les memes '
      'mots', () {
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
}
