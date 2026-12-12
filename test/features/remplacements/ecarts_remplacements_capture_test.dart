// ECARTS-MAQUETTES, Remplacements de l'enseignant : captures de l'ecran et de
// la feuille « Assurer ce remplacement ? », 390 et 1440, clair et sombre,
// donnees de demonstration. Sautees sans CAPTURE_DIR
// (test/capture/LISEZ-MOI.md). `CAPTURE_PREFIXE` nomme la serie (avant, apres).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/absence_remplacement.dart';
import 'package:rewayah_academy/features/journee/absence_remplacement_vue.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart'
    show dateLisible;
import 'package:rewayah_academy/features/remplacements/remplacements_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/demo_enseignant_page.dart';
import '../../support/demo/enseignant_demo.dart';

class _PortAssurer implements ReponseRemplacement {
  @override
  Future<bool> assurer(OffreRemplacement offre) async => true;
}

void main() {
  final String prefixe = Platform.environment['CAPTURE_PREFIXE'] ?? 'apres';
  group('Captures ECARTS-REMPLACEMENTS', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String l, Size taille) in <(String, Size)>[
      ('390', const Size(390, 1500)),
      ('1440', const Size(1440, 1000)),
    ]) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        testWidgets('page_${l}_${mode.name}', (WidgetTester tester) async {
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const RemplacementsPage(),
              themeMode: mode,
              surcharges: surchargesCoquilleEnseignantDemo(
                EtatDemoEnseignant.nominal,
              ),
            ),
          );
          await stabiliser(tester);
          await capturer(tester, '$prefixe-page-${l}_${mode.name}');
        });

        testWidgets('feuille_${l}_${mode.name}', (WidgetTester tester) async {
          fixerVueCapture(
            tester,
            Size(taille.width, l == '390' ? 844 : 900),
            1,
          );
          final OffreRemplacement offre =
              DonneesEnseignantDemo.offreRemplacement();
          await tester.pumpWidget(
            hoteCapture(
              Builder(
                builder: (BuildContext c) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    ouvrirFeuilleRemplacement(
                      c,
                      port: _PortAssurer(),
                      offre: offre,
                      date: dateLisible(offre.debut),
                    );
                  });
                  return const SizedBox.expand();
                },
              ),
              themeMode: mode,
            ),
          );
          await stabiliser(tester);
          await capturer(tester, '$prefixe-feuille-${l}_${mode.name}');
        });
      }
    }
  });
}
