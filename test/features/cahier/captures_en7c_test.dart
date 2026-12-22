// Jamais sans `CAPTURE_DIR`.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/demo_enseignant_page.dart';
import '../../support/demo/enseignant_demo.dart';
import '../../support/harnais.dart';

Future<void> _monter(WidgetTester tester, Size taille, ThemeMode mode) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      const CoquilleEnseignantDemo(
        ecran: EcranDemoEnseignant.cahier,
        etat: EtatDemoEnseignant.nominal,
      ),
      surcharges: <Override>[
        depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
      ],
      themeMode: mode,
    ),
  );
  await stabiliser(tester);
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await stabiliser(tester);
  await tester.tap(cible);
  await stabiliser(tester);
  await tester.pump(const Duration(milliseconds: 700));
  await stabiliser(tester);
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

void main() {
  group('Capture : EN-7c', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('390', const Size(390, 2600)),
      ('1440', const Size(1440, 1400)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String suffixe = '${l}_${mode.name}';
        testWidgets('en7c_echelle_$suffixe', (WidgetTester tester) async {
          await _monter(tester, taille, mode);
          await _toucher(tester, find.text('Nour'));
          await capturer(tester, 'en7c_eleve_prerempli_$suffixe');
          await _toucher(tester, _cle('cahier-performance-acquis'));
          await _toucher(tester, _cle('cahier-faiblesse-waqf'));
          await capturer(tester, 'en7c_eleve_choisi_$suffixe');
          await _toucher(tester, find.text(t.enseignant.cahier.ajusterValider));
          await capturer(tester, 'en7c_cahier_$suffixe');
        });
      }
    }

    // Aucune zone n'est sautee. Puis le devoir saisi, enregistre, et la feuille
    // rouverte : la phrase « deja note ».
    for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      for (final double largeur in <double>[390, 320]) {
        final String l = '${largeur.toInt()}';
        final String sombre = mode == ThemeMode.dark ? '_sombre' : '';
        testWidgets('en7c_feuille_texte200_$l$sombre', (
          WidgetTester tester,
        ) async {
          fixerVueCapture(tester, Size(largeur, 844), 1);
          await tester.pumpWidget(
            hoteCapture(
              const CoquilleEnseignantDemo(
                ecran: EcranDemoEnseignant.cahier,
                etat: EtatDemoEnseignant.nominal,
              ),
              surcharges: <Override>[
                depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
              ],
              themeMode: mode,
              echelleTexte: 2,
            ),
          );
          await stabiliser(tester);
          await capturer(tester, 'en7c_cahier_texte200_$l$sombre');
          await _toucher(tester, find.text('Nour'));

          final ScrollPosition defilement = tester
              .state<ScrollableState>(
                find
                    .ancestor(
                      of: find.byType(FeuilleAjusterCahier),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position;
          final double pas = defilement.viewportDimension * 0.8;
          int page = 1;
          while (true) {
            await capturer(
              tester,
              'en7c_feuille_texte200_${l}_p${'$page'.padLeft(2, '0')}$sombre',
            );
            if (defilement.pixels >= defilement.maxScrollExtent) {
              break;
            }
            defilement.jumpTo(
              math.min(defilement.pixels + pas, defilement.maxScrollExtent),
            );
            await stabiliser(tester);
            page++;
          }
          expect(tester.takeException(), isNull);

          // Le devoir saisi par l'enseignant (donnee de la demonstration : le
          // devoir precedent de Nour), enregistre, puis la feuille rouverte.
          final String devoir = DonneesEnseignantDemo.brouillonCahier()
              .participants
              .first
              .devoirPrecedent!;
          await tester.enterText(_cle('cahier-devoir'), devoir);
          await stabiliser(tester);
          await _toucher(tester, find.text(t.enseignant.cahier.ajusterValider));
          await _toucher(tester, find.text('Nour'));
          await tester.ensureVisible(_cle('cahier-devoir'));
          await stabiliser(tester);
          await capturer(
            tester,
            'en7c_feuille_texte200_${l}_devoir_saisi$sombre',
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
