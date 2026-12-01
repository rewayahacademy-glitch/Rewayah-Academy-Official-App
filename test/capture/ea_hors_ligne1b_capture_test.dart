// EA-HORS-LIGNE-1b : captures de preuve du bandeau hors ligne partage
// (« Pas de reseau. Ce qui est deja affiche reste consultable. »), de l'etat
// d'erreur des demandes admin (qui ne reemploie plus le bandeau), et du
// cahier enseignant hors ligne avec un depot en file.
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
// Chaque capture verifie aussi qu'aucun mot n'est coupe ni tronque.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';

import '../support/aucun_mot_coupe.dart';
import '../support/demo/demo_enseignant_page.dart';
import '../support/demo/enseignant_demo.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

void main() {
  group('Capture : EA-HORS-LIGNE-1b', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    // Le cahier enseignant hors ligne, un depot en file : le bandeau et le
    // marqueur « En attente d'envoi » ne se contredisent pas.
    for (final (String, Size, ThemeMode, double) cas
        in <(String, Size, ThemeMode, double)>[
          (
            'cahier_en_file_390_clair',
            const Size(390, 844),
            ThemeMode.light,
            1,
          ),
          (
            'cahier_en_file_390_sombre',
            const Size(390, 844),
            ThemeMode.dark,
            1,
          ),
          (
            'cahier_en_file_320x2_clair',
            const Size(320, 1100),
            ThemeMode.light,
            2,
          ),
        ]) {
      testWidgets(cas.$1, (WidgetTester tester) async {
        fixerVueCapture(tester, cas.$2, 1);
        await tester.pumpWidget(
          hoteCapture(
            const CoquilleEnseignantDemo(
              ecran: EcranDemoEnseignant.cahier,
              etat: EtatDemoEnseignant.horsLigne,
            ),
            // La file locale en memoire : la base drift reelle demande un
            // dossier temporaire que `flutter test` n'a pas.
            surcharges: <Override>[
              depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
            ],
            themeMode: cas.$3,
            echelleTexte: cas.$4,
          ),
        );
        await stabiliser(tester);
        final Finder valider = find.byKey(
          const ValueKey<String>('cahier-valider'),
        );
        await tester.ensureVisible(valider);
        await stabiliser(tester);
        await tester.tap(valider);
        await stabiliser(tester);
        // La soumission de demonstration repond apres 600 ms.
        await tester.pump(const Duration(milliseconds: 700));
        await stabiliser(tester);
        expect(find.text(t.reseau.horsLigne), findsOneWidget);
        expect(find.text(t.enseignant.cahier.enFileTitre), findsOneWidget);
        verifierAucunMotCoupe(tester, find.byType(OfflineBanner));
        debugPrint('PNG ${await capturer(tester, 'ea_hl1b_${cas.$1}')}');
      });
    }
  });
}
