// Le petit signe de l'age, en haut d'un livre : six personnes, six dessins
// (directeur, 24/12/2026 : « un petit icône en haut qui désigne l'enfant ou
// l'adulte »).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/signes_age.g.dart';

void main() {
  test('le petit signe de chaque age, pour chaque personne', () {
    final LivreLu signes = LivreLu.depuisJson(
      jsonDecode(signesDeLAge) as Map<String, Object?>,
    );
    final Set<int> dessins = <int>{};
    for (final AgeLivre a in AgeLivre.values) {
      for (final String qui in <String>['h', 'f']) {
        final Map<String, Object?> brut =
            (jsonDecode(signesDeLAge) as Map<String, Object?>)['versions']!
                as Map<String, Object?>;
        expect(brut.keys, contains('${a.name}-$qui'));
        expect(signes.page('${a.name}-$qui', 1).ordres, isNotEmpty);
        dessins.add(jsonEncode(brut['${a.name}-$qui']).hashCode);
      }
    }
    expect(dessins, hasLength(6), reason: 'six personnes differentes');
  });
}
