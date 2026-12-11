import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';

/// C1-FENETRE, revue du pilote (04/12/2026, point 6) : le chiffre 5 vit a deux
/// endroits, [seuilEntreeSalle] (l'ecran) et `private.salle_ouverture` (le
/// serveur, qui decide : `p_debut - make_interval(mins => 5)`). Ce test les
/// garde egaux : changer l'un sans l'autre le fait echouer.
void main() {
  test('la salle ouvre 5 minutes avant, cote ecran', () {
    expect(seuilEntreeSalle, const Duration(minutes: 5));
    expect(seuilOuvertureSalle, const Duration(minutes: 20));
  });

  test(
    'la derniere definition de private.salle_ouverture porte le meme chiffre',
    () {
      final List<File> definitions =
          Directory('supabase/migrations')
              .listSync()
              .whereType<File>()
              .where((File f) => f.path.endsWith('.sql'))
              .where(
                (File f) => f.readAsStringSync().contains(
                  'CREATE OR REPLACE FUNCTION private.salle_ouverture(',
                ),
              )
              .toList()
            ..sort((File a, File b) => a.path.compareTo(b.path));
      expect(definitions, isNotEmpty);
      final String sql = definitions.last.readAsStringSync();
      expect(
        sql,
        contains(
          'p_debut - pg_catalog.make_interval(mins => '
          '${seuilEntreeSalle.inMinutes})',
        ),
      );
    },
  );
}
