// Les textes des contrats poses en base sont ceux des modeles, au caractere
// pres : ce que la direction a relu est ce que les personnes signent. Un morceau
// de migration se recopie a la main dans l'outil d'installation ; il doit rester
// court, ne cacher aucun caractere invisible et porter ses propres empreintes.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

const Map<String, String> _modeles = <String, String>{
  'teacher_service_contract': 'contrat-enseignant',
  'family_service_contract': 'contrat-famille',
  'teacher_conduct_code': 'code-conduite',
  'teacher_pay_conditions': 'remuneration',
  'recording_and_control_notice': 'information-visites',
};

final RegExp _pose = RegExp(
  r"\('([a-z_]+)', '(fr|en|ar)', \$texte\$(.*?)\$texte\$,\s*\$points\$(.*?)\$points\$\)",
  dotAll: true,
);
final RegExp _empreintes = RegExp(
  r"\('([a-z_]+)', '(fr|en|ar)',\s*'([0-9a-f]{32})' \|\| '([0-9a-f]{32})',\s*'([0-9a-f]{32})' \|\| '([0-9a-f]{32})'\)",
);
final RegExp _signe = RegExp(r"'(.)', U&'\\([0-9A-F]{4})'\)");
final RegExp _invisible = RegExp(
  '[\u00a0\u202f\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]',
);

String _modele(String sorte, String suffixe) {
  final File f = File(
    'docs/current/CONTRATS-1222/modeles/${_modeles[sorte]}.$suffixe.txt',
  );
  return f.existsSync()
      ? f.readAsStringSync().replaceAll(RegExp(r'^\n+|\n+$'), '')
      : '';
}

String _empreinte(String s) => sha256.convert(utf8.encode(s)).toString();

void main() {
  // La derniere serie posee : les textes reecrits du 23/12/2026. Une nouvelle
  // version ecrit une nouvelle serie, et cette ligne la suit.
  final List<File> morceaux =
      Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.contains('_contrats_textes_b'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));

  test('chaque morceau est court et ne cache aucun caractere invisible', () {
    expect(morceaux, isNotEmpty);
    for (final File f in morceaux) {
      expect(f.lengthSync(), lessThanOrEqualTo(33000), reason: f.path);
      expect(_invisible.hasMatch(f.readAsStringSync()), isFalse);
    }
  });

  test('les quinze textes sont poses une fois, tels que dans les modeles, et '
      'chaque morceau porte leurs empreintes', () {
    final Set<String> vus = <String>{};
    for (final File f in morceaux) {
      final String sql = f.readAsStringSync();
      final Map<String, String> signes = <String, String>{
        for (final RegExpMatch m in _signe.allMatches(sql))
          m[1]!: String.fromCharCode(int.parse(m[2]!, radix: 16)),
      };
      String retablir(String s) => signes.entries.fold(
        s,
        (String t, MapEntry<String, String> e) => t.replaceAll(e.key, e.value),
      );
      final Map<String, (String, String)> attendues =
          <String, (String, String)>{
            for (final RegExpMatch m in _empreintes.allMatches(sql))
              '${m[1]}.${m[2]}': ('${m[3]}${m[4]}', '${m[5]}${m[6]}'),
          };
      final Set<String> ici = <String>{};
      for (final RegExpMatch m in _pose.allMatches(sql)) {
        final String cle = '${m[1]}.${m[2]}';
        final String corps = retablir(m[3]!);
        final String points = (jsonDecode(retablir(m[4]!)) as List<Object?>)
            .cast<Map<String, Object?>>()
            .map((Map<String, Object?> p) => '${p['titre']}\n${p['texte']}')
            .join('\n\n');
        expect(corps, _modele(m[1]!, m[2]!), reason: cle);
        expect(points, _modele(m[1]!, 'points.${m[2]}'), reason: cle);
        expect(attendues[cle], (_empreinte(corps), _empreinte(points)));
        expect(vus.add(cle), isTrue, reason: '$cle pose deux fois');
        ici.add(cle);
      }
      expect(attendues.keys.toSet(), ici, reason: f.path);
    }
    expect(vus, hasLength(_modeles.length * 3));
  });

  test('les versions se posent dans le dernier morceau seulement', () {
    const String pose = 'INSERT INTO private.contrats_versions';
    for (final File f in morceaux) {
      expect(
        f.readAsStringSync().contains(pose),
        f == morceaux.last,
        reason: f.path,
      );
    }
  });
}
