import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/dossier/versions_contrat.dart';

/// L'exemplaire imprime du code de conduite porte les mots que l'enseignant a
/// lus a l'ecran. Un texte change dans l'application demande une nouvelle
/// version, et une nouvelle ligne au serveur.
void main() {
  final String migration = File(
    'supabase/migrations/20261223200000_code_conduite_imprimable.sql',
  ).readAsStringSync();

  for (final String langue in <String>['fr', 'en', 'ar']) {
    test('$langue : le texte du serveur est celui de l ecran', () {
      final Map<String, dynamic> code =
          (jsonDecode(File('assets/i18n/$langue.i18n.json').readAsStringSync())
                  as Map<String, dynamic>)['codeConduite']
              as Map<String, dynamic>;
      final List<Object?> regles = code['regles'] as List<Object?>;
      final String attendu = <String>[
        code['intro'] as String,
        for (final (int i, Object? r) in regles.indexed) '${i + 1}. $r',
      ].join('\n\n');
      expect(
        migration,
        contains(
          "('teacher_conduct_code', '${VersionsContrat.codeConduite}', "
          "'$langue', \$texte\$$attendu\$texte\$)",
        ),
      );
    });
  }
}
