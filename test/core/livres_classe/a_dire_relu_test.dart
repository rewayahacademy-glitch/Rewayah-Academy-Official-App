// Un verset change dans le livre oblige a relire ce que « A dire » en dit
// (pilote, 25/12/2026 : la feuille de l'enseignant disait encore « priez sur
// lui : c'est le Prophete ﷺ » d'une ligne qui portait deja un autre verset).
//
// `outils/supports-classe/a-dire-relu.json` garde l'empreinte de chaque ligne au
// jour ou les phrases ont ete relues en face du livre ; `a-dire.py --relu`
// l'ecrit, apres relecture.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/feuille_enseignant_donnees.g.dart';

const String _dossier = 'outils/supports-classe';

Map<String, Object?> _lire(String fichier) =>
    jsonDecode(File(fichier).readAsStringSync()) as Map<String, Object?>;

/// Les lignes de chaque lecon, revision et regle du livre, par leur code : un
/// code n'est qu'a un endroit du livre.
Map<String, List<String>> _livre() => <String, List<String>>{
  for (final String partie in <String>[
    'lettres',
    'voyelles',
    'lecture',
    'sourates',
  ])
    for (final Object? u
        in _lire('$_dossier/$partie.json')['unites']! as List<Object?>)
      if (u
          case <String, Object?>{
            'code': final String code,
            'lignes': final List<Object?> lignes,
          }
          when RegExp(r'^[LRN]\d+$').hasMatch(code))
        code: lignes.cast<String>(),
};

/// Les lecons dont la feuille parle : celles d'un titre, et celles nommees dans
/// une remarque (« lecon 39, ligne 4 »).
Set<String> _dites() {
  final Map<String, Object?> feuille = _lire(
    'web/${(feuilleEnseignantClasse.source as SourceWeb).chemin}',
  );
  final RegExp nommee = RegExp(
    r'(leçon|révision)\s+(\d+),\s+lignes?\s',
    caseSensitive: false,
  );
  return <String>{
    for (final Object? blocs
        in (feuille['parties']! as Map<String, Object?>).values)
      for (final Map<String, Object?> bloc
          in (blocs! as List<Object?>)
              .cast<Map<String, Object?>>()) ...<String>{
        for (final Object? ou in bloc['ou']! as List<Object?>)
          if (RegExp(r'^[LRN]\d+$').hasMatch(ou! as String)) ou as String,
        for (final Object? note in bloc['notes']! as List<Object?>)
          for (final RegExpMatch m in nommee.allMatches(note! as String))
            '${m[1]!.toLowerCase() == 'leçon' ? 'L' : 'R'}${m[2]}',
      },
  };
}

void main() {
  final Map<String, List<String>> relues =
      (_lire('$_dossier/a-dire-relu.json')['lecons']! as Map<String, Object?>)
          .map(
            (String code, Object? lignes) => MapEntry<String, List<String>>(
              code,
              (lignes! as List<Object?>).cast<String>(),
            ),
          );

  test('« A dire » : chaque lecon dont la feuille parle a ete relue', () {
    expect(relues.keys, unorderedEquals(_dites()));
  });

  test('« A dire » : aucune ligne n a change depuis sa relecture', () {
    final Map<String, List<String>> livre = _livre();
    expect(
      <String>[
        for (final MapEntry<String, List<String>> e in relues.entries)
          for (int i = 0; i < livre[e.key]!.length || i < e.value.length; i++)
            if (livre[e.key]!.elementAtOrNull(i) case final String? ligne
                when ligne == null ||
                    '${sha256.convert(utf8.encode(ligne))}'.substring(0, 8) !=
                        e.value.elementAtOrNull(i))
              '${e.key}, ligne ${i + 1}',
      ],
      isEmpty,
      reason:
          'relire dans « A dire » ce qui est dit de ces lignes, puis '
          'a-dire.py --relu',
    );
  });
}
