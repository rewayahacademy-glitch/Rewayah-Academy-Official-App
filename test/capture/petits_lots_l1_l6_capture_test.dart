// Captures R3 des petits lots L1 (code PIN au clavier) et R-04 (parcours
// d'offres a la deuxieme personne, l'adulte s'inscrit pour lui-meme), aux six
// tailles 390x844, 844x390, 768x1024, 1024x768, 1280x800, 1440x900. Donnees de
// demonstration (prenom fictif « Amina »).
//
// Saute sans CAPTURE_DIR. Les captures de la demande de creneau (L6) sont
// ecrites par `test/features/suivi_demandes/refuser_tailles_test.dart`.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/widgets/pin_pad.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';

import '../parcours/faux_service_offres.dart';
import 'outil_capture.dart';

const Map<String, Size> _tailles = <String, Size>{
  '390x844': Size(390, 844),
  '844x390': Size(844, 390),
  '768x1024': Size(768, 1024),
  '1024x768': Size(1024, 768),
  '1280x800': Size(1280, 800),
  '1440x900': Size(1440, 900),
};

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('captures L1 et R-04', skip: sautSansCapture, () {
    for (final MapEntry<String, Size> taille in _tailles.entries) {
      testWidgets('code PIN au clavier ${taille.key}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        // La phrase « Tape ton code ou touche les chiffres » ne se montre que
        // sur ordinateur : la capture prend une plateforme de bureau.
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        fixerVueCapture(tester, taille.value, 1);
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: Center(
                child: SingleChildScrollView(
                  child: PinPad(onCodeComplet: (String _) {}),
                ),
              ),
            ),
          ),
        );
        await stabiliser(tester);
        // Deux chiffres tapes au clavier : deux pastilles pleines.
        await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
        await tester.sendKeyEvent(LogicalKeyboardKey.numpad7);
        await stabiliser(tester);
        await capturer(tester, 'pin_clavier_${taille.key}');
      });

      testWidgets('parcours a la deuxieme personne ${taille.key}', (
        WidgetTester tester,
      ) async {
        masquerRubanDebug();
        fixerVueCapture(tester, taille.value, 1);
        await tester.pumpWidget(
          hoteCapture(
            const ParcoursOffresPage(eleveId: 'e1', soi: true),
            surcharges: <Override>[
              serviceOffresProvider.overrideWithValue(
                FauxServiceOffres(
                  parcoursRendu: <ParcoursApprenant>[apprenantDeTest()],
                ),
              ),
            ],
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'parcours_soi_age_${taille.key}');
      });
    }
  });
}
