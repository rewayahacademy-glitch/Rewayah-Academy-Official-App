// Les pages vivantes dans la langue de l'application (directeur, 01/01/2027 :
// « actuellement tout est en francais, et rien ne suit la langue de l'app »).
//
// Une page et une langue : un fichier, que seule la personne qui lit cette
// langue telecharge. Cet essai relit les fichiers servis : aucune phrase dite
// ne manque, et aucune voix fabriquee ne dit une parole sacree.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu_en.g.dart' as en;
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu_es.g.dart' as es;
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu_pt.g.dart' as pt;

/// Ce qu'une voix fabriquee ne dit pas, en anglais, espagnol et portugais.
final RegExp _interdit = RegExp(
  r'all[aá]h|\balá\b|\blord\b|señor|senhor|praise|glory|gloria|glória|forgive|'
  r'perd[oó]n|perdoa|mercy|miseric|peace be|la paz|a paz|bismi|salam|prophet|'
  'profeta|repent|[\u0600-\u06ff]',
  caseSensitive: false,
);

typedef _Objet = Map<String, Object?>;

_Objet _phrases(String page, String langue) =>
    jsonDecode(
          File('web/supports/langues/$page-$langue.json').readAsStringSync(),
        )
        as _Objet;

_Objet _lecon(String page) {
  final String html = File('web/supports/$page.html').readAsStringSync();
  const String debut = 'window.__LECON=';
  final int i = html.indexOf(debut) + debut.length;
  return jsonDecode(html.substring(i, html.indexOf(';\n', i))) as _Objet;
}

void main() {
  for (final String langue in <String>['en', 'es', 'pt', 'ar']) {
    test('$langue : chaque phrase de Bilal et de Khadija a la sienne', () {
      for (final String page in <String>['ablutions', 'priere', 'lettres']) {
        final _Objet dites = _phrases(page, langue)['dites']! as _Objet;
        final _Objet tons = _lecon(page)['repliques']! as _Objet;
        for (final Object? ton in tons.values) {
          for (final Object? r in (ton! as _Objet).values) {
            final String fr = (r! as _Objet)['texte']! as String;
            final String? x = dites[fr] as String?;
            expect(x, isNotNull, reason: '$page : $fr');
            expect(x!.split('|').length, fr.split('|').length, reason: fr);
          }
        }
      }
    });

    test('$langue : « Ecouter » et les lecons ont les memes boutons', () {
      final _Objet coran = _phrases('coran', langue)['ecran']! as _Objet;
      for (final String k in <String>['Commencer', 'Réessayer', 'Réglages']) {
        expect(coran[k], isA<String>());
        expect(coran[k], isNot(k));
      }
    });

    test('$langue : une voix fabriquee ne dit ni arabe ni parole sacree', () {
      for (final String page in <String>['ablutions', 'priere', 'lettres']) {
        final _Objet p = _phrases(page, langue);
        final _Objet? voix = p['voix'] as _Objet?;
        if (langue == 'ar') expect(voix, isNull);
        if (voix == null) continue;
        final _Objet dites = p['dites']! as _Objet;
        final _Objet tons = _lecon(page)['repliques']! as _Objet;
        for (final MapEntry<String, Object?> v in voix.entries) {
          final _Objet piste = (v.value! as _Objet)['piste']! as _Objet;
          expect(
            File('web/supports/${piste['fichier']}').lengthSync(),
            (v.value! as _Objet)['poids'],
          );
          for (final String id in (piste['repliques']! as _Objet).keys) {
            final _Objet r = (tons[v.key]! as _Objet)[id]! as _Objet;
            expect(r['ar'], isNull, reason: '$page $id');
            expect(dites[r['texte']], isNot(matches(_interdit)));
          }
        }
      }
    });
  }

  test('les jeux : les memes regles, et chaque son existe', () {
    for (final Map<String, String> p in <Map<String, String>>[
      en.phrases,
      es.phrases,
      pt.phrases,
    ]) {
      expect(p.length, greaterThan(100));
      p.forEach((String phrase, String son) {
        expect(phrase, isNot(matches(_interdit)));
        expect(File('web/supports/voix/$son').existsSync(), isTrue);
      });
    }
  });
}
