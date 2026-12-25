// En production, le coffre du point de fin de seance est celui de l'appareil.
// Celui de la memoire, la valeur par defaut, dirait « garde » alors que rien ne
// survit a la fermeture de l'application.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/point_seance/coffre_cahiers.dart';

void main() {
  test('main.dart pose le coffre de l appareil', () {
    final String main = File('lib/main.dart')
        .readAsLinesSync()
        .where((String l) => !l.trimLeft().startsWith('//'))
        .join('\n')
        .replaceAll(RegExp(r'\s+'), '');
    expect(
      main,
      contains('coffreCahiersProvider.overrideWithValue(coffreDeLAppareil())'),
    );
  });

  test('le coffre de l appareil n est jamais celui de la memoire', () {
    expect(coffreDeLAppareil(), isNot(isA<CoffreCahiersMemoire>()));
  });
}
