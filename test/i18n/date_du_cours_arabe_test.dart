// En arabe, la date d'un cours se lisait a l'envers dans une phrase qui
// l'isole (« أكتوبر 2 الجمعة »). On mesure l'ordre a l'ecran : le jour, son
// numero, puis le mois, dans le sens de lecture.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

double _gauche(String texte, int i, TextDirection sens) {
  final TextPainter peintre = TextPainter(
    text: TextSpan(text: texte, style: const TextStyle(fontSize: 20)),
    textDirection: sens,
  )..layout(maxWidth: 4000);
  final double x = peintre
      .getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1))
      .first
      .left;
  peintre.dispose();
  return x;
}

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('le jour, le numero, puis le mois, de droite a gauche', () async {
    await LocaleSettings.setLocale(AppLocale.ar);
    final DateTime d = DateTime(2026, 10, 2);
    final String date = jourDuCours(d);
    for (final String phrase in <String>[
      date,
      t.cartesEleve.jourA(jour: date, heure: '18:10'),
      t.cartesEleve.derniereFois(jour: date),
    ]) {
      final List<double> ordre = <double>[
        for (final String mot in <String>[
          t.disponibilites.joursLongs[4],
          '2',
          t.commun.dates.mois[9],
        ])
          _gauche(phrase, phrase.indexOf(mot), TextDirection.rtl),
      ];
      expect(
        ordre,
        orderedEquals(<double>[...ordre]..sort((a, b) => b.compareTo(a))),
        reason: '$phrase $ordre',
      );
    }
  });
}
