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

/// Une correction courte : la version nouvelle se copie de la precedente avec une
/// phrase changee. La langue, la phrase d'avant, celle d'apres, et l'empreinte du
/// texte entier avant puis apres.
final RegExp _retouche = RegExp(
  r"\('(fr|en|ar)',\s*\$avant\$(.*?)\$avant\$,\s*\$apres\$(.*?)\$apres\$,\s*"
  r"'([0-9a-f]{32})' \|\| '([0-9a-f]{32})',\s*'([0-9a-f]{32})' \|\| '([0-9a-f]{32})'\)",
  dotAll: true,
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
  // Les textes reecrits du 23/12/2026, puis le contrat de la famille du
  // 24/12/2026, seul, corrige d'une phrase le 25/12/2026. Une nouvelle version
  // ecrit une nouvelle serie ou une retouche, et cette liste la suit : le dernier
  // texte pose est celui du modele.
  const List<String> series = <String>[
    '_contrats_textes_b',
    '_contrat_famille_c',
  ];
  final List<File> morceaux =
      Directory('supabase/migrations')
          .listSync()
          .whereType<File>()
          .where((File f) => series.any(f.path.contains))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  final File retouche = File(
    'supabase/migrations/20261226399000_contrat_famille_prenom_et_photo.sql',
  );

  test('chaque morceau est court et ne cache aucun caractere invisible', () {
    expect(morceaux, isNotEmpty);
    for (final File f in <File>[...morceaux, retouche]) {
      expect(f.lengthSync(), lessThanOrEqualTo(33000), reason: f.path);
      expect(_invisible.hasMatch(f.readAsStringSync()), isFalse);
    }
  });

  test(
    'les derniers textes poses sont ceux des modeles, une fois par serie, et '
    'chaque morceau ou retouche porte leurs empreintes',
    () {
      final Set<String> vus = <String>{};
      final Map<String, (String, String)> derniers =
          <String, (String, String)>{};
      for (final File f in morceaux) {
        final String sql = f.readAsStringSync();
        final Map<String, String> signes = <String, String>{
          for (final RegExpMatch m in _signe.allMatches(sql))
            m[1]!: String.fromCharCode(int.parse(m[2]!, radix: 16)),
        };
        String retablir(String s) => signes.entries.fold(
          s,
          (String t, MapEntry<String, String> e) =>
              t.replaceAll(e.key, e.value),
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
          expect(attendues[cle], (_empreinte(corps), _empreinte(points)));
          final String serie = series.firstWhere(f.path.contains);
          expect(vus.add('$serie $cle'), isTrue, reason: '$cle pose deux fois');
          derniers[cle] = (corps, points);
          ici.add(cle);
        }
        expect(attendues.keys.toSet(), ici, reason: f.path);
      }
      final List<RegExpMatch> retouches = _retouche
          .allMatches(retouche.readAsStringSync())
          .toList();
      expect(
        <String?>[for (final RegExpMatch m in retouches) m[1]],
        <String>['fr', 'en', 'ar'],
      );
      for (final RegExpMatch m in retouches) {
        final String cle = 'family_service_contract.${m[1]}';
        final (String corps, String points) = derniers[cle]!;
        expect(_empreinte(corps), '${m[4]}${m[5]}', reason: '$cle avant');
        expect(corps.split(m[2]!), hasLength(2), reason: '$cle une fois');
        final String neuf = corps.replaceFirst(m[2]!, m[3]!);
        expect(_empreinte(neuf), '${m[6]}${m[7]}', reason: '$cle apres');
        derniers[cle] = (neuf, points);
      }
      expect(derniers, hasLength(_modeles.length * 3));
      for (final MapEntry<String, (String, String)> e in derniers.entries) {
        final [String sorte, String langue] = e.key.split('.');
        expect(e.value.$1, _modele(sorte, langue), reason: e.key);
        expect(e.value.$2, _modele(sorte, 'points.$langue'), reason: e.key);
      }
    },
  );

  test('les versions se posent dans le dernier morceau de chaque serie', () {
    const String pose = 'INSERT INTO private.contrats_versions';
    for (final File f in morceaux) {
      expect(
        f.readAsStringSync().contains(pose),
        series.any(
          (String s) => f == morceaux.lastWhere((File x) => x.path.contains(s)),
        ),
        reason: f.path,
      );
    }
  });
}
