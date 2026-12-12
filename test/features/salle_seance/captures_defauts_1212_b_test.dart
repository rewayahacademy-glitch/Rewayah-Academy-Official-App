// DEFAUTS-1212-B : captures avant / apres des trois defauts de la salle
// (loupe sur tablette, poignee de la capsule repliee, surlignage orange en
// sombre). Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=docs/current/captures/E2E/DEFAUTS-1212-B CAPTURE_PHASE=avant \
//     flutter test test/features/salle_seance/captures_defauts_1212_b_test.dart
// Constat seulement : aucune assertion sur le rendu, aucun code touche.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/content_position.dart';
import 'package:rewayah_academy/core/tc_classe/session_persistante.dart';
import 'package:rewayah_academy/core/tc_outils/annotation_layer.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/seance_vivante.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../../capture/outil_capture.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';

final String _phase = Platform.environment['CAPTURE_PHASE'] ?? 'avant';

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

  group('DEFAUTS-1212-B', skip: sautSansCapture, () {
    const List<(String, Size)> tailles = <(String, Size)>[
      ('390', Size(390, 844)),
      ('1024', Size(1024, 1366)),
      ('1194', Size(1194, 834)),
    ];
    for (final (String n, Size taille) in tailles) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String th = theme == ThemeMode.light ? 'clair' : 'sombre';
        for (final (String r, String role) in <(String, String)>[
          ('ens', 'teacher'),
          ('eleve', 'student'),
        ]) {
          testWidgets('$r $n $th : page ouverte, commandes visibles', (
            WidgetTester tester,
          ) async {
            await monterScene(tester, role: role, taille: taille, theme: theme);
            await capturerVue(tester, '$_phase-$r-$n-$th-1-ouverte');
            // toucher la page : commandes, loupe et capsule reviennent
            await tester.tapAt(
              tester.getCenter(find.byKey(TelephonePleinEcran.clePage).first),
            );
            await _images(tester, const Duration(milliseconds: 700));
            await capturerVue(tester, '$_phase-$r-$n-$th-2-toucher');
          });
          testWidgets('$r $n $th : capsule repliee', (
            WidgetTester tester,
          ) async {
            await monterScene(tester, role: role, taille: taille, theme: theme);
            await _images(tester, const Duration(milliseconds: 300));
            final Finder poignee = find.byKey(VignetteAimantee.clePoignee);
            if (poignee.evaluate().isNotEmpty) {
              await tester.tap(poignee.first);
              await _images(tester, const Duration(milliseconds: 400));
              await capturerVue(tester, '$_phase-$r-$n-$th-3a-rangement');
              await _images(tester, const Duration(milliseconds: 1500));
              await capturerVue(
                tester,
                '$_phase-$r-$n-$th-3b-rangement-1500ms',
              );
              await tester.tapAt(const Offset(150, 300));
              await _images(tester, const Duration(milliseconds: 500));
              await capturerVue(tester, '$_phase-$r-$n-$th-3c-apres-toucher');
            }
            await capturerVue(tester, '$_phase-$r-$n-$th-3-capsule-repliee');
          });
        }
      }
    }

    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      final String th = theme == ThemeMode.light ? 'clair' : 'sombre';
      testWidgets('surligneur couleurs $th', (WidgetTester tester) async {
        await monterScene(
          tester,
          role: 'student',
          taille: const Size(390, 844),
          theme: theme,
        );
        final ProviderContainer c = ProviderScope.containerOf(
          tester.element(find.byType(SallePage)),
        );
        final SeanceVivante seance = seanceTenue(
          c.read(controleurSessionProvider),
          's1',
        )!;
        final AnnotationLayer couche = (await seance.synchro!.depot.couche(
          resourceId: 'mushaf-madina-15',
          portee: PorteeAnnotation.temporaire,
        ))!;
        double y = 0.2;
        for (final CouleurFranche cf in <CouleurFranche>[
          CouleurFranche.orange,
          CouleurFranche.bleu,
          CouleurFranche.rose,
        ]) {
          await seance.synchro!.depot.ajouterTrait(
            couche.id,
            TraitVectoriel(
              id: 'surl-${cf.name}',
              ancrage: const ContentPosition.page(
                resourceId: 'mushaf-madina-15',
                resourceVersionId: '1',
                page: 42,
              ),
              outil: OutilTrait.surligneur,
              couleur: cf,
              points: <PointNormalise>[
                PointNormalise(0.15, y),
                PointNormalise(0.85, y),
              ],
            ),
          );
          y += 0.15;
        }
        await _images(tester, const Duration(milliseconds: 600));
        await capturerVue(tester, '$_phase-surligneur-390-$th');
      });
    }
  });
}
