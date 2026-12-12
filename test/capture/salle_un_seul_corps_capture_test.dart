// SALLE-UN-SEUL-CORPS (directeur, 11/12/2026 : « l'ile, la barre et le
// mushaf appartiennent a un seul corps ») : captures de TEST de la vraie page
// `/salle` (`SallePage`, faux moteur du harnais, donnees de demonstration :
// aucune vraie personne), le Coran partage (page 42), pour l'eleve et
// l'enseignant, a 390 x 844, 768 x 1024, 1080 x 810 et 1280 x 800, polices
// reelles. Etats : commandes visibles, masquees, ile depliee, etagere ouverte
// (enseignant), pause. Ce ne sont pas des captures de la vraie application ;
// la preuve reste celle du directeur en production, apres fusion.
//
// Le meme fichier, lance sur la branche de depart, donne les captures
// « avant » (il n'emploie que des cles qui existent des deux cotes).
//
// CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-UN-SEUL-CORPS/apres \
//   flutter test test/capture/salle_un_seul_corps_capture_test.dart
//
// Saute sans CAPTURE_DIR. Nommage : corps_<role>_<largeur>_<etat>.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/relais_salle.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../support/harnais.dart';
import '../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../support/salle_chrono.dart';
import 'outil_capture.dart';

const List<(Size, double, EdgeInsets, String)> _cadres =
    <(Size, double, EdgeInsets, String)>[
      (Size(390, 844), 2, EdgeInsets.only(top: 47, bottom: 34), '390x844'),
      (Size(768, 1024), 2, EdgeInsets.only(top: 24, bottom: 20), '768x1024'),
      (Size(1080, 810), 1, EdgeInsets.only(top: 24, bottom: 20), '1080x810'),
      (Size(1280, 800), 1, EdgeInsets.zero, '1280x800'),
    ];

/// Laisse les commandes s'effacer (au-dela de l'ancien delai de 3 s).
Future<void> _attendreMasquage(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Un toucher au milieu de la page : les commandes reviennent.
Future<void> _montrer(WidgetTester tester, Size cadre) async {
  await tester.tapAt(Offset(cadre.width / 2, cadre.height / 2));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  group('Capture : SALLE-UN-SEUL-CORPS', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final String role in <String>['enseignant', 'eleve']) {
      for (final (Size cadre, double densite, EdgeInsets zone, String l)
          in _cadres) {
        final String base = 'corps_${role}_$l';
        testWidgets(base, (WidgetTester tester) async {
          await monterSalleChrono(
            tester,
            role: role == 'enseignant' ? 'teacher' : 'student',
            taille: cadre,
            densite: densite,
            zoneSure: zone,
          );
          await _attendreMasquage(tester);
          debugPrint('PNG ${await capturer(tester, '${base}_masquees')}');
          await _montrer(tester, cadre);
          debugPrint('PNG ${await capturer(tester, '${base}_visibles')}');
          final Finder deplier = find.byKey(DynamiqueChrono.cleDeplier);
          if (deplier.evaluate().isNotEmpty) {
            await tester.tap(deplier.first, warnIfMissed: false);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 600));
            debugPrint('PNG ${await capturer(tester, '${base}_ile')}');
            await tester.pump(const Duration(seconds: 6));
          }
          if (role == 'enseignant') {
            await _montrer(tester, cadre);
            final Finder plus = find.byKey(
              TelephonePleinEcran.cleCommandesToucher,
            );
            final Finder bibliotheque = find.text(
              t.salle.seance.commandes.bibliotheque,
            );
            final Finder ouvrir = plus.evaluate().isNotEmpty
                ? plus
                : bibliotheque;
            if (ouvrir.evaluate().isNotEmpty) {
              await tester.tap(ouvrir.first, warnIfMissed: false);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 800));
              debugPrint('PNG ${await capturer(tester, '${base}_etagere')}');
            }
          }
          expect(tester.takeException(), isNull);
        });

        testWidgets('${base}_pause', (WidgetTester tester) async {
          final DateTime debut = DateTime.now().toUtc();
          final PauseSeance pause = PauseSeance(
            statut: StatutPause.enCours,
            dureePrevueMinutes: 10,
            debutUtc: debut,
            peutPiloter: role == 'enseignant',
          );
          final FauxMoteurSalle moteur = await monterSalleChrono(
            tester,
            role: role == 'enseignant' ? 'teacher' : 'student',
            taille: cadre,
            densite: densite,
            zoneSure: zone,
            pause: () => pause,
            autres: <Override>[
              ancreServeurMesureeProvider.overrideWith(
                (Ref _) async =>
                    AncreServeur(serveurUtc: debut, appareil: DateTime.now()),
              ),
            ],
          );
          // La pause relayee par l'enseignant (L17), comme dans la salle.
          moteur.recevoirDonnees(
            PaquetDonnees(
              sujet: sujetPauseSalle,
              charge: utf8.encode(jsonEncode(chargePause(pause))),
              fiable: true,
              emetteurIdentite: 't1',
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(milliseconds: 600));
          debugPrint('PNG ${await capturer(tester, '${base}_pause')}');
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
