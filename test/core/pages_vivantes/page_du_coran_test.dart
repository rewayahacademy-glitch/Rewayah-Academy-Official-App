// La page « Ecouter » servie par l'application (web/supports/coran.html).
//
// Elle est ecrite par un programme (outils/supports-vivants/application, branche
// claude/supports-vivants). Ces essais relisent ce qu'elle emporte :
//
// - chaque mot du Coran est celui du Mushaf de l'application, au signe pres ;
// - chaque mot a l'instant ou il est dit, et chaque verset sa voix ;
// - la voix vient de mp3quran.net, et de nulle part ailleurs ; aucune
//   recitation, aucune video n'est dans le depot, qui est public ;
// - la page et l'application emploient les memes mots.
//
// Ce qu'ils ne prouvent PAS : que la voix s'entend sur un vrai telephone.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';

const String _dossier = 'web/supports';

/// Le Mushaf de l'application : « 112:1 » vers son verset.
Map<String, String> _mushaf() {
  final Map<String, StringBuffer> v = <String, StringBuffer>{};
  final List<File> fichiers =
      Directory('web/livres')
          .listSync()
          .whereType<File>()
          .where((File f) => f.uri.pathSegments.last.startsWith('madina15-p'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  for (final File f in fichiers) {
    final Map<String, Object?> lu =
        jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
    for (final Object? page in lu['donnees']! as List<Object?>) {
      for (final String ligne in (page! as String).split('\n')) {
        if (!ligne.startsWith('T;')) continue;
        for (final String bout
            in ligne.split(';').skip(2).join(';').split('¦')) {
          final List<String> x = bout.split(':');
          final StringBuffer ici = v.putIfAbsent(
            '${x[0]}:${x[1]}',
            StringBuffer.new,
          );
          if (ici.isNotEmpty) ici.write(' ');
          ici.write(x.skip(3).join(':'));
        }
      }
    }
  }
  return v.map((String k, StringBuffer t) => MapEntry<String, String>(k, '$t'));
}

/// Ce que la page emporte : `window.__CORAN={…};`.
Map<String, Object?> _donnees(String page) {
  const String debut = 'window.__CORAN=';
  final int i = page.indexOf(debut) + debut.length;
  return jsonDecode(page.substring(i, page.indexOf(';\n', i)))
      as Map<String, Object?>;
}

void main() {
  final String page = File('$_dossier/coran.html').readAsStringSync();
  final Map<String, Object?> donnees = _donnees(page);
  final List<Map<String, Object?>> sourates =
      (donnees['sourates']! as List<Object?>).cast<Map<String, Object?>>();
  final Map<String, Object?> voix = donnees['voix']! as Map<String, Object?>;

  test('chaque livre qui annonce une page vivante a son fichier', () {
    for (final LivreClasse l in LivreClasse.values) {
      if (l.pageVivante case final String f) {
        expect(File('$_dossier/$f').existsSync(), isTrue, reason: l.name);
      }
    }
    expect(LivreClasse.coran.pageVivante, 'coran.html');
  });

  test('Al-Fatiha et la partie Amma, mot pour mot celles du Mushaf', () {
    final Map<String, String> mushaf = _mushaf();
    expect(sourates.map((Map<String, Object?> s) => s['s']), <int>[
      1,
      for (int n = 78; n <= 114; n++) n,
    ]);
    int versets = 0;
    for (final Map<String, Object?> s in sourates) {
      final List<Object?> v = s['v']! as List<Object?>;
      for (int i = 0; i < v.length; i++) {
        versets++;
        expect(v[i], mushaf['${s['s']}:${i + 1}'], reason: '${s['s']}:$i');
      }
      expect(mushaf.containsKey('${s['s']}:${v.length + 1}'), isFalse);
      expect(s['basmala'], s['s'] == 1 ? '' : mushaf['1:1']);
    }
    expect(versets, 571);
  });

  test(
    'chaque mot a son instant, dans l ordre ; les enfants viennent apres',
    () {
      for (final Map<String, Object?> s in sourates) {
        final Map<String, Object?> v =
            (voix['${s['s']}']! as Map<String, Object?>)['v']!
                as Map<String, Object?>;
        final List<Object?> textes = <Object?>[
          s['basmala'],
          ...s['v']! as List<Object?>,
        ];
        for (int k = s['s'] == 1 ? 1 : 0; k < textes.length; k++) {
          final int mots = (textes[k]! as String).split(' ').length;
          final Set<int> dits = <int>{};
          for (final Object? p in v['$k']! as List<Object?>) {
            final Map<String, Object?> phrase = p! as Map<String, Object?>;
            final List<List<Object?>> m = (phrase['m']! as List<Object?>)
                .cast<List<Object?>>();
            for (int j = 0; j < m.length; j++) {
              dits.add((phrase['i']! as int) + j);
              final double debut = (m[j][0]! as num).toDouble();
              expect(debut, lessThan((m[j][1]! as num).toDouble()));
              if (j > 0) {
                expect(debut, greaterThan((m[j - 1][0]! as num).toDouble()));
              }
            }
            expect(
              ((phrase['e']! as List<Object?>).last! as num).toDouble(),
              greaterThan((m.last.last! as num).toDouble() - 0.5),
            );
          }
          expect(dits, <int>{for (int i = 0; i < mots; i++) i});
        }
      }
    },
  );

  test('la voix se lit chez qui la publie, a une seule adresse ; aucune '
      'recitation dans le depot', () {
    expect(
      RegExp('<meta name="recitation" content="([^"]+)">')
          .allMatches(page)
          .single
          .group(1),
      'https://cdn.mp3quran.net/audio/muhammad-minshawi/r3/',
    );
    // Le poids de chaque lecture : une lecture qui change ne se joue pas.
    for (final MapEntry<String, Object?> e in voix.entries) {
      final Map<String, Object?> f =
          (e.value! as Map<String, Object?>)['f']! as Map<String, Object?>;
      expect(f['o'], greaterThan(100000), reason: e.key);
    }
    final Set<String> hotes = RegExp('https?://([a-z0-9.-]+)')
        .allMatches(page)
        .map((RegExpMatch m) => m.group(1)!)
        .toSet();
    expect(hotes, <String>{'cdn.mp3quran.net'});
    for (final FileSystemEntity f in Directory(
      _dossier,
    ).listSync(recursive: true)) {
      // Les voix de Bilal et de Khadija, et le nom des lettres
      // (`voix_dites_test.dart`) : jamais une recitation.
      if (f.path.startsWith('$_dossier/voix')) continue;
      expect(f.path, isNot(matches(r'\.(mp3|mp4|m4a|ogg|wav|webm|aac)$')));
    }
  });

  test('ses polices sont celles que l application sert', () {
    final Iterable<RegExpMatch> polices = RegExp(
      r'url\(\.\./assets/(assets/fonts/[^)]+)\)',
    ).allMatches(page);
    expect(polices, hasLength(2));
    for (final RegExpMatch p in polices) {
      expect(File(p.group(1)!).existsSync(), isTrue, reason: p.group(1));
    }
  });

  test('aucun mot arabe avant son ecriture (directeur, 31/12/2026)', () {
    for (final String f in <String>[
      'coran',
      'ablutions',
      'priere',
      'lettres',
    ]) {
      final String p = File('$_dossier/$f.html').readAsStringSync();
      // Les deux ecritures arabes ne sont pas dans le style : elles n'existent
      // qu'une fois arrivees, et la page ne s'ouvre pas avant.
      expect(
        p,
        isNot(matches(RegExp('@font-face\\{font-family:"?(Uthmanic|Taha)'))),
        reason: f,
      );
      for (final String police in <String>[
        'UthmanicHafs-v-3.0.ttf',
        'UthmanTahaNaskh-Regular.otf',
      ]) {
        expect(p, contains(police), reason: f);
        expect(File('assets/fonts/$police').existsSync(), isTrue);
      }
      expect(p, contains('Réessayer'), reason: f);
    }
  });

  test('la page et l application emploient les memes mots', () {
    for (final MotPageVivante m in MotPageVivante.values) {
      expect(page, contains('"${m.name}"'));
      expect(MotPageVivante.lire('{"quoi":"${m.name}"}'), m);
    }
    for (final Object? autre in <Object?>[
      null,
      7,
      '',
      'retour',
      '[]',
      '{"quoi":"payer"}',
      '{"quoi":7}',
      <String, String>{'quoi': 'retour'},
    ]) {
      expect(MotPageVivante.lire(autre), isNull, reason: '$autre');
    }
  });

  test('hors du web, elle se lit a l adresse servie de l application', () {
    final Uri u = adressePageVivante('coran.html', <String, String>{
      'ton': 'enfant',
      's': '112',
    });
    expect(
      '$u',
      '${VersionMagasin.origine}/supports/coran.html?ton=enfant&s=112',
    );
    expect(
      '${adressePageVivante('coran.html', const <String, String>{})}',
      '${VersionMagasin.origine}/supports/coran.html',
    );
  });
}
