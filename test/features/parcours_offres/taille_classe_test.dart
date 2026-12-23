// CLASSE-DITE-CLAIREMENT (directeur, 23/12/2026) : la ou elle choisit, la
// famille lit que le cours se donne a plusieurs, et le nombre d'eleves au plus
// vient du reglage de la direction, jamais d'une valeur de repli.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/features/parcours_offres/libelles_vitrine.dart';
import 'package:rewayah_academy/features/parcours_offres/vitrine_carte.dart';

import '../../support/harnais.dart';

ReglesAcademie _regles(Map<String, dynamic> json) =>
    ReglesAcademie.depuisJson(json);

final ReglesAcademie _lues = _regles(const <String, dynamic>{
  'capacite_enfant': 4,
  'capacite_adulte': 7,
});

String _nu(String s) => s.replaceAll(RegExp('[\u00a0\u2066-\u2069]'), ' ');

void main() {
  test('le nombre est celui du reglage, selon le public', () {
    String dit({required bool adulte}) => _nu(
      classeEtTaille('Garçons', regles: _lues, adulte: adulte, ouverte: false),
    );
    expect(dit(adulte: false), 'Garçons · 4 élèves au plus');
    expect(dit(adulte: true), 'Garçons · 7 élèves au plus');
  });

  test('reglage pas lu, ou classe deja ouverte : aucun nombre', () {
    for (final (ReglesAcademie?, bool) cas in <(ReglesAcademie?, bool)>[
      (null, false),
      (_regles(const <String, dynamic>{}), false),
      (_lues, true),
    ]) {
      expect(
        classeEtTaille(null, regles: cas.$1, adulte: false, ouverte: cas.$2),
        t.vitrine.avecAutres,
      );
    }
  });

  for (final double largeur in <double>[320, 1280]) {
    testWidgets('la carte l ecrit, a $largeur et en texte double', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = Size(largeur, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: 2,
            maxScaleFactor: 2,
            child: Scaffold(
              body: SingleChildScrollView(
                child: CarteVitrineVue(
                  carte: CarteVitrine.depuisJson(const <String, dynamic>{
                    'carte': 'c1',
                    'etat': 'disponible',
                    'langue': 'francais',
                    'cote': 'garcons',
                    'creneaux': <Object?>[
                      <String, Object?>{
                        'jour': 2,
                        'heure': 19,
                        'minute': 0,
                        'duree': 60,
                      },
                    ],
                  }),
                  choisie: false,
                  onChoisir: () {},
                ),
              ),
            ),
          ),
          surcharges: <Override>[
            reglesAcademieProvider.overrideWith((_) async => _lues),
            languesCoursProvider.overrideWith(
              (_) async => const <LangueCours>[],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Text && _nu(w.data ?? '').contains('4 élèves au plus'),
        ),
        findsOneWidget,
      );
    });
  }
}
