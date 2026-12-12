// SALLE-FINITIONS : captures avant / apres avec les VRAIES polices.
// SALF-01 : l'enseignant a 1280, page partagee. SALF-02 : la pause a 390 et
// 1280, deux images a 1 s d'ecart. Saute sans CAPTURE_DIR ; ETAT_CAPTURE
// (« avant » ou « apres ») prefixe les noms.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';
import 'package:rewayah_academy/features/salle_seance/relais_salle.dart';

import '../support/harnais.dart' show FauxMoteurSalle;
import '../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../support/salle_chrono.dart';
import '../support/scene_salle.dart';
import 'outil_capture.dart';

final String _etat = Platform.environment['ETAT_CAPTURE'] ?? 'apres';

Future<void> _avancer(WidgetTester tester, Duration d) async {
  for (int i = 0; i < d.inMilliseconds ~/ 16; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  tearDown(() => PraxisPancarte.boucle = false);

  group('captures', skip: sautSansCapture, () {
    testWidgets('SALF-01 : enseignant 1280, page partagee', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: const Size(1280, 800));
      await tester.pumpAndSettle();
      await capturerVue(tester, '${_etat}_salf01_enseignant_1280');
    });

    for (final Size taille in const <Size>[Size(390, 844), Size(1280, 800)]) {
      testWidgets('SALF-02 : pause ${taille.width.toInt()}', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle moteur = await monterSalleChrono(
          tester,
          role: 'student',
          taille: taille,
        );
        PraxisPancarte.boucle = true;
        moteur.recevoirDonnees(
          PaquetDonnees(
            sujet: sujetPauseSalle,
            charge: utf8.encode(
              jsonEncode(
                chargePause(
                  PauseSeance(
                    statut: StatutPause.enCours,
                    dureePrevueMinutes: 10,
                    debutUtc: DateTime.now().toUtc(),
                  ),
                ),
              ),
            ),
            fiable: true,
            emetteurIdentite: 't1',
          ),
        );
        await _avancer(tester, const Duration(milliseconds: 1500));
        await capturerVue(
          tester,
          '${_etat}_salf02_pause_${taille.width.toInt()}_a',
        );
        await _avancer(tester, const Duration(seconds: 1));
        await capturerVue(
          tester,
          '${_etat}_salf02_pause_${taille.width.toInt()}_b',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });
}
