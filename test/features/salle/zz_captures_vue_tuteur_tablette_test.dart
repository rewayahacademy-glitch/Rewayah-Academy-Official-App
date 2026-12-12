// SALLE-VUE-ELEVE, complements : (1) le VRAI parcours du tuteur en visite
// (`EntreeObservationPage`, route de `routes_tc_g.dart`), (2) la tablette.
// Saute sans CAPTURE_DIR. Constat seulement, aucun code de l'application.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/tc_observation_ui/routes_tc_g.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';
import '../../teaching_core/e/faux/faux_classe.dart';
import '../../teaching_core/g/faux/faux_observation.dart';
import '../../teaching_core/g/support/hote_tc_g.dart';

Future<void> _images(WidgetTester tester, Duration d) async {
  for (int ms = 0; ms < d.inMilliseconds; ms += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('SALLE-VUE-ELEVE complements', skip: sautSansCapture, () {
    for (final Size taille in const <Size>[Size(390, 844), Size(1280, 800)]) {
      final String n = '${taille.width.toInt()}';
      testWidgets('tuteur visite $n', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        final FauxMoteurClasse moteur = FauxMoteurClasse();
        final FauxServiceVideoClasse video = FauxServiceVideoClasse(
          acces0: accesDe('guardian_observer'),
        );
        final FauxPortPolitique politique = FauxPortPolitique();
        addTearDown(politique.fermer);
        await tester.pumpWidget(
          hoteRoutantTcG(
            depart: RoutesTcG.versObservation('s1'),
            routes: routesTcG(),
            surcharges: surchargesTcG(
              role: AppRole.guardian,
              politique: politique,
              moteur: moteur,
              video: video,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await capturerVue(tester, 'tuteur-visite-$n-00-vestibule');
        final Finder observer = find.text(
          t.tc.observation.explication.observer,
        );
        await tester.ensureVisible(observer);
        await tester.pumpAndSettle();
        await tester.tap(observer);
        await tester.pumpAndSettle();
        moteur.publier(<ParticipantSalle>[
          participantDe(identite: 'prof-1', role: 'teacher', camera: true),
          participantDe(identite: 'enfant-1', role: 'student', camera: true),
        ]);
        politique.flux.add(
          unBudget(
            restant: const Duration(seconds: 95),
            total: const Duration(seconds: 120),
            visitesUtilisees: 1,
            visitesMax: 2,
            visiteEnCours: true,
          ),
        );
        await tester.pumpAndSettle();
        await capturerVue(
          tester,
          'tuteur-visite-$n-01-en-visite-sans-document',
        );
        await tester.pumpAndSettle();
        await capturerVue(
          tester,
          'tuteur-visite-$n-02-en-visite-coran-presente',
        );
        politique.flux.add(
          unBudget(
            restant: const Duration(seconds: 25),
            total: const Duration(seconds: 120),
            visitesUtilisees: 1,
            visitesMax: 2,
            visiteEnCours: true,
          ),
        );
        await tester.pumpAndSettle();
        await capturerVue(tester, 'tuteur-visite-$n-03-fin-proche-25s');
        politique.flux.add(
          unBudget(
            restant: Duration.zero,
            total: const Duration(seconds: 120),
            visitesUtilisees: 1,
            visitesMax: 2,
            peutEntrer: false,
          ),
        );
        await tester.pumpAndSettle();
        await capturerVue(tester, 'tuteur-visite-$n-04-visite-terminee');
      });
    }

    for (final Size taille in const <Size>[Size(820, 1180), Size(1180, 820)]) {
      final String n = '${taille.width.toInt()}x${taille.height.toInt()}';
      testWidgets('tablette eleve $n', (WidgetTester tester) async {
        await monterScene(tester, role: 'student', taille: taille);
        await capturerVue(tester, 'eleve-tablette-$n-01-juste-apres-ouverture');
        await _images(tester, const Duration(seconds: 3));
        await capturerVue(tester, 'eleve-tablette-$n-02-3s-plus-tard');
      });
    }
  });
}
