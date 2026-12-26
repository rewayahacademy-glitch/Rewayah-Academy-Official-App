// L'ancien envoi arrive pendant que l'enseignant en confirme un nouveau de la
// meme seance : l'effacement de l'ancien n'emporte jamais le nouveau (pilote,
// 25/12/2026).

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/point_seance/coffre_cahiers.dart';

/// Un coffre qui prend [attente] a chaque geste ; zero : il repond tout de
/// suite.
class _Lent extends CoffreCahiersMemoire {
  _Lent(this.attente);

  final Duration attente;

  Future<void> _attendre() => attente == Duration.zero
      ? Future<void>.value()
      : Future<void>.delayed(attente);

  @override
  Future<Map<String, String>> lire(String profilId, RayonCahier rayon) async {
    final Map<String, String> lu = await super.lire(profilId, rayon);
    await _attendre();
    return lu;
  }

  @override
  Future<void> ecrire(
    String profilId,
    RayonCahier rayon,
    String seanceId,
    String? texte,
  ) async {
    await _attendre();
    await super.ecrire(profilId, rayon, seanceId, texte);
  }
}

void main() {
  for (final int ms in <int>[0, 4]) {
    test('coffre en $ms ms : le nouvel envoi reste, a tout moment', () async {
      // Le nouvel envoi part a chaque instant possible de l'effacement.
      for (int pas = 0; pas <= 14; pas++) {
        final _Lent coffre = _Lent(Duration(milliseconds: ms));
        final RayonGarde rayon = RayonGarde(coffre, 'a', RayonCahier.envois);
        expect(await rayon.ecrire('s1', 'ancien'), isTrue);
        final Future<bool> efface = rayon.effacerSi(
          's1',
          (Object? garde) => garde == 'ancien',
        );
        for (int i = 0; i < pas; i++) {
          await (ms == 0
              ? Future<void>.value()
              : Future<void>.delayed(const Duration(milliseconds: 1)));
        }
        expect(await rayon.ecrire('s1', 'nouveau'), isTrue);
        await efface;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          (await rayon.lire())['s1'],
          'nouveau',
          reason: 'nouvel envoi au pas $pas',
        );
      }
    });

    test('coffre en $ms ms : l ancien s efface, celui d un autre onglet '
        'reste', () async {
      final _Lent coffre = _Lent(Duration(milliseconds: ms));
      final RayonGarde rayon = RayonGarde(coffre, 'a', RayonCahier.envois);
      await rayon.ecrire('s1', 'ancien');
      expect(await rayon.effacerSi('s1', (Object? g) => g == 'ancien'), isTrue);
      expect(await rayon.lire(), isEmpty);
      await rayon.ecrire('s1', 'autre onglet');
      expect(
        await rayon.effacerSi('s1', (Object? g) => g == 'ancien'),
        isFalse,
      );
      expect((await rayon.lire())['s1'], 'autre onglet');
    });
  }
}
