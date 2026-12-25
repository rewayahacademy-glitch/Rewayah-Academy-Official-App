// En arabe, « UTC+03:00 » se lisait « +03:00UTC » : le decalage, isole seul,
// passait a gauche de « UTC » dans une phrase de droite a gauche. On mesure donc
// l'ordre a l'ecran, pas seulement le texte.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';

/// Le bord gauche, a l'ecran, du caractere [i] de [texte].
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
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  for (final AppLocale langue in <AppLocale>[
    AppLocale.ar,
    AppLocale.fr,
    AppLocale.en,
  ]) {
    test('« UTC », le signe, puis les heures : ${langue.name}', () async {
      await LocaleSettings.setLocale(langue);
      for (final String decalage in <String>['+03:00', '-05:30']) {
        for (final String phrase in <String>[
          t.historique.fuseauDetail(decalage: decalage),
          t.enseignant.profil.fuseauValeur(ville: 'Paris', decalage: decalage),
          t.enseignant.profil.fuseauValeur(ville: 'باريس', decalage: decalage),
          t.admin.observations.fuseau(decalage: decalage),
        ]) {
          final TextDirection sens = langue == AppLocale.ar
              ? TextDirection.rtl
              : TextDirection.ltr;
          final int utc = phrase.indexOf('UTC');
          final int signe = phrase.indexOf(decalage);
          final List<double> ordre = <double>[
            for (final int i in <int>[
              utc,
              utc + 2,
              signe,
              signe + 1,
              signe + decalage.length - 1,
            ])
              _gauche(phrase, i, sens),
          ];
          expect(
            ordre,
            orderedEquals(<double>[...ordre]..sort()),
            reason: phrase,
          );
        }
      }
    });
  }
}
