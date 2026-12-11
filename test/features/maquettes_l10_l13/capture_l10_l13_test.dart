// L10 a L13 (maquettes de l'enseignant, 11/12/2026) : captures R3 des ecrans
// de l'espace de l'enseignant. Sautees sans CAPTURE_DIR.
//
// Donnees fictives : celles de la demonstration de l'enseignant
// (`test/support/demo`). Ce fichier ne depend que de ce qui existe avant et
// apres le lot : il sert aux captures « avant » (sur `main`) comme « apres ».
// Regenerer : `CAPTURE_DIR=<dossier> flutter test
// test/features/maquettes_l10_l13/capture_l10_l13_test.dart`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_eleve_enseignant.dart';
import 'package:rewayah_academy/features/remplacements/remplacements_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/demo/classe_demo.dart';
import '../../support/demo/demo_classe_page.dart';
import '../../support/demo/demo_enseignant_page.dart';
import '../../support/demo/enseignant_demo.dart';
import '../../support/harnais.dart' show FauxDepotRapports;

List<Override> get _base => <Override>[
  depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
];

Future<void> _monter(
  WidgetTester tester,
  Size taille,
  ThemeMode mode,
  Widget ecran, {
  List<Override> surcharges = const <Override>[],
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      ecran,
      themeMode: mode,
      surcharges: <Override>[..._base, ...surcharges],
    ),
  );
  await stabiliser(tester);
}

void main() {
  group('captures L10 a L13', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    const List<(String, Size)> tailles = <(String, Size)>[
      ('390', Size(390, 844)),
      ('768', Size(768, 1024)),
      ('1280', Size(1280, 800)),
      ('1440', Size(1440, 900)),
    ];
    final List<(String, Widget Function(), EtatDemoEnseignant?)>
    ecrans = <(String, Widget Function(), EtatDemoEnseignant?)>[
      (
        'L10-aujourdhui',
        () =>
            const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.aujourdhui),
        null,
      ),
      (
        'L11-classes',
        () => const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes),
        null,
      ),
      (
        'L11-dossier-classe',
        () => const EcranEnseignantDemo(etat: EtatDemoClasse.fenetreOuverte),
        null,
      ),
      (
        'L13-revenus',
        () => const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.revenus),
        null,
      ),
      (
        'L13-compte',
        () => const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.profil),
        null,
      ),
      (
        'L13-disponibilites',
        () => const CoquilleEnseignantDemo(
          ecran: EcranDemoEnseignant.disponibilites,
        ),
        null,
      ),
      (
        'L12-point-fin-seance',
        () => const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.cahier),
        null,
      ),
    ];
    for (final (String nom, Size taille) in tailles) {
      for (final ThemeMode mode in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String th = mode == ThemeMode.light ? 'clair' : 'sombre';
        for (final (String id, Widget Function() ecran, _) in ecrans) {
          testWidgets('$id $nom $th', (WidgetTester tester) async {
            await _monter(tester, taille, mode, ecran());
            await capturer(tester, '$id-$nom-$th');
          });
        }
        testWidgets('L12-fiche-eleve $nom $th', (WidgetTester tester) async {
          await _monter(
            tester,
            taille,
            mode,
            const EcranEnseignantDemo(etat: EtatDemoClasse.fenetreOuverte),
          );
          final Finder ligne = find.text('Mariam').last;
          await tester.ensureVisible(ligne);
          await stabiliser(tester);
          await tester.tap(ligne);
          await stabiliser(tester);
          expect(find.byKey(FicheEleveEnseignant.signalerKey), findsWidgets);
          await capturer(tester, 'L12-fiche-eleve-$nom-$th');
        });
        testWidgets('L13-remplacements $nom $th', (WidgetTester tester) async {
          await _monter(
            tester,
            taille,
            mode,
            const RemplacementsPage(),
            surcharges: surchargesCoquilleEnseignantDemo(
              EtatDemoEnseignant.nominal,
            ),
          );
          await capturer(tester, 'L13-remplacements-$nom-$th');
        });
      }
    }
    // Etats : aujourd'hui et classes vides, hors ligne (sombre, 390 et 1280).
    for (final (String nom, Size taille) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1280', const Size(1280, 800)),
    ]) {
      for (final EtatDemoEnseignant etat in <EtatDemoEnseignant>[
        EtatDemoEnseignant.vide,
        EtatDemoEnseignant.horsLigne,
      ]) {
        for (final (String id, EcranDemoEnseignant e)
            in <(String, EcranDemoEnseignant)>[
              ('L10-aujourdhui', EcranDemoEnseignant.aujourdhui),
              ('L11-classes', EcranDemoEnseignant.classes),
              ('L13-revenus', EcranDemoEnseignant.revenus),
            ]) {
          testWidgets('$id etat ${etat.name} $nom', (
            WidgetTester tester,
          ) async {
            await _monter(
              tester,
              taille,
              ThemeMode.dark,
              CoquilleEnseignantDemo(ecran: e, etat: etat),
            );
            await capturer(tester, '$id-etat-${etat.name}-$nom-sombre');
          });
        }
      }
    }
  });
}
