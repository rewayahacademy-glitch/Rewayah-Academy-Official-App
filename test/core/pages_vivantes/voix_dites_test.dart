// Les voix de Bilal et de Khadija (outils/supports-vivants/voix/dites.py).
//
// Une voix fabriquee ne dit JAMAIS le Coran, sa traduction, une invocation, le
// nom d'Allah ni une parole de la priere (directeur). Cet essai relit, sans
// passer par le programme qui les fabrique, chaque phrase qui a une voix ; il
// verifie que chaque son existe, qu'il est petit, et que l'auteur est cite.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/partie_lettres.dart';
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu.g.dart';
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu_en.g.dart' as en;
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu_es.g.dart' as es;
import 'package:rewayah_academy/core/livres_classe/voix_du_jeu_pt.g.dart' as pt;

const String _voix = 'web/supports/voix';

/// Ce qu'une voix fabriquee ne dit pas, sans accent ni majuscule.
final RegExp _interdit = RegExp(
  'allah|tachahh|seigneur|louange|gloire|pardonne|demande pardon|akbar|misericorde|'
  r'au nom d|\bamin|salam|la paix|bismi|beni|subh|hamd|rabb|temoigne|prophete|'
  'immense|tres-haut|repentan|purifie|[\u0600-\u06ff]',
);

String _nu(String t) => t
    .toLowerCase()
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll('ô', 'o');

Map<String, Object?> _lecon(String support) {
  final String page = File('web/supports/$support.html').readAsStringSync();
  const String debut = 'window.__LECON=';
  final int i = page.indexOf(debut) + debut.length;
  return jsonDecode(page.substring(i, page.indexOf(';\n', i)))
      as Map<String, Object?>;
}

void main() {
  /// Les phrases qui ont une voix, dans les trois lecons et les jeux.
  final List<(String, String)> dites = <(String, String)>[];
  final Set<String> fichiers = <String>{};

  setUpAll(() {
    for (final String s in <String>['ablutions', 'priere', 'lettres']) {
      final Map<String, Object?> d = _lecon(s);
      final Map<String, Object?> phrases =
          d['repliques']! as Map<String, Object?>;
      for (final MapEntry<String, Object?> e
          in (d['voix']! as Map<String, Object?>).entries) {
        final Map<String, Object?> v = e.value! as Map<String, Object?>;
        final Map<String, Object?> piste = v['piste']! as Map<String, Object?>;
        final String fichier = piste['fichier']! as String;
        fichiers.add(fichier.replaceFirst('voix/', ''));
        expect(File('web/supports/$fichier').lengthSync(), v['poids']);
        final Map<String, Object?> deCetAge =
            phrases[e.key]! as Map<String, Object?>;
        for (final String id
            in (piste['repliques']! as Map<String, Object?>).keys) {
          final Map<String, Object?> r = deCetAge[id]! as Map<String, Object?>;
          expect(
            r['ar'],
            isNull,
            reason: '$s $id : une phrase avec de l arabe',
          );
          dites.add(('$s, ${e.key}, $id', r['texte']! as String));
        }
      }
    }
    for (final MapEntry<String, String> e in phrasesDuJeu.entries) {
      dites.add(('jeux', e.key.substring(2)));
      fichiers.add(e.value);
    }
    fichiers.addAll(lettresDites.values);
    // Les autres langues : leurs phrases se relisent dans
    // langues_des_pages_test ; ici, leurs fichiers.
    for (final Map<String, String> v in <Map<String, String>>[
      en.phrases,
      es.phrases,
      pt.phrases,
    ]) {
      fichiers.addAll(v.values);
    }
    for (final String s in <String>['ablutions', 'priere', 'lettres']) {
      for (final String l in <String>['en', 'es', 'pt']) {
        final Object? voix = (jsonDecode(
          File('web/supports/langues/$s-$l.json').readAsStringSync(),
        ) as Map<String, Object?>)['voix'];
        for (final Object? v
            in ((voix as Map<String, Object?>?) ?? const <String, Object?>{})
                .values) {
          final Object? piste = (v! as Map<String, Object?>)['piste'];
          fichiers.add(
            ((piste! as Map<String, Object?>)['fichier']! as String)
                .replaceFirst('voix/', ''),
          );
        }
      }
    }
  });

  test('aucune voix fabriquee ne dit une parole sacree', () {
    expect(dites.length, greaterThan(600));
    for (final (String ou, String texte) in dites) {
      expect(_nu(texte), isNot(matches(_interdit)), reason: '$ou : $texte');
    }
  });

  test('chaque lettre des jeux a sa vraie voix humaine', () {
    for (final String l in formesDesLettres.keys) {
      if (l == 'ء') continue;
      expect(lettresDites, contains(l));
    }
    for (final MapEntry<String, String> e in contenuDuJeu.entries) {
      if (!<String>['L1', 'L4', 'L7', 'L10'].contains(e.key)) continue;
      for (final String s in e.value.split(' ')) {
        expect(lettresDites, contains(sansVoyelle(s)), reason: '${e.key} $s');
      }
    }
  });

  test('chaque son existe, aucun n est de trop, et rien n est lourd', () {
    final Set<String> poses = <String>{
      for (final FileSystemEntity f in Directory(
        _voix,
      ).listSync(recursive: true))
        if (f is File) f.path.replaceFirst('$_voix/', ''),
    };
    expect(poses, fichiers);
    for (final String f in poses) {
      expect(f, endsWith('.m4a'));
      expect(
        File('$_voix/$f').lengthSync(),
        lessThan(f.startsWith('jeux/') ? 60000 : 3000000),
        reason: f,
      );
    }
  });

  test('ceux qui ont fait les voix sont cites', () {
    for (final String s in <String>['ablutions', 'priere', 'lettres']) {
      expect(
        File('web/supports/$s.html').readAsStringSync(),
        allOf(contains('Kyutai'), contains('CC-BY 4.0')),
      );
    }
    final String liste = File(
      'docs/current/SUPPORTS-BIBLIOTHEQUE/PHRASES-DITES.md',
    ).readAsStringSync();
    expect(liste, allOf(contains('Kyutai'), contains('Rima Bitar')));
  });
}
