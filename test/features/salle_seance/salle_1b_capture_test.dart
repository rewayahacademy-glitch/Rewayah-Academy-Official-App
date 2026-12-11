// SALLE-1B : les captures de preuve (donnees de demonstration, jamais la
// production). Sautees sans CAPTURE_DIR :
//   CAPTURE_DIR=docs/current/captures/E2E/SALLE-1B flutter test \
//     test/features/salle_seance/salle_1b_capture_test.dart
// Chaque image : `<taille>-<role>-<theme>-<scene>.png`, le Coran presente page 42.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';

const List<Size> _tailles = <Size>[
  Size(390, 844),
  Size(844, 390),
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('SALLE-1B : captures', skip: sautSansCapture, () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final String role in <String>['teacher', 'student']) {
        final String r = role == 'teacher' ? 'enseignant' : 'eleve';
        for (final Size taille in _tailles) {
          testWidgets('${_n(taille)} $r ${theme.name} : Coran partage', (
            WidgetTester tester,
          ) async {
            await monterScene(tester, role: role, taille: taille, theme: theme);
            await capturerVue(
              tester,
              '${_n(taille)}-$r-${theme.name}-coran-partage',
            );
          });
        }
      }
    }

    testWidgets('1024 enseignant : Bibliotheque ouverte (un seul onglet)', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: _tailles[3]);
      await tester.tap(
        find.byKey(const ValueKey<String>('salle-bibliotheque')),
      );
      await tester.pumpAndSettle();
      await capturerVue(tester, '1024x768-enseignant-light-t06-bibliotheque');
    });

    testWidgets('844 enseignant : panneau Eleves par-dessus la page', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', taille: _tailles[1]);
      await tester.tap(find.byKey(const ValueKey<String>('salle-eleves')));
      await tester.pumpAndSettle();
      await capturerVue(tester, '844x390-enseignant-light-t06-eleves-dessus');
    });

    testWidgets('390 enseignant : profil deplie en largeur (B01)', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher');
      await tester.tap(find.byKey(CapsuleVideoTelephone.cleDeplier));
      await tester.pumpAndSettle();
      await capturerVue(tester, '390x844-enseignant-light-b01-profil');
    });

    for (final String role in <String>['teacher', 'student']) {
      testWidgets('390 $role : Connexion retablie (B02)', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle m = await monterScene(tester, role: role);
        m.poser(EtatSalle.retabli);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();
        await capturerVue(
          tester,
          '390x844-${role == 'teacher' ? 'enseignant' : 'eleve'}-light-b02-retablie',
        );
      });
    }

    testWidgets('390 eleve : camera eteinte, rouge et barree (T04)', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', cameraMoi: false);
      await capturerVue(tester, '390x844-eleve-light-t04-camera-eteinte');
    });

    testWidgets(
      '1440 enseignant : camera eteinte, « Vous » plus petit (T04, T08)',
      (WidgetTester tester) async {
        await monterScene(
          tester,
          role: 'teacher',
          taille: _tailles[5],
          cameraMoi: false,
        );
        await capturerVue(
          tester,
          '1440x900-enseignant-light-t08-camera-eteinte',
        );
      },
    );

    testWidgets('390 eleve : micro ouvert, temoin dans la barre du haut', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', microMoi: true);
      await capturerVue(tester, '390x844-eleve-light-temoin-micro');
    });

    testWidgets('390 eleve : un toucher a efface la barre', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', microMoi: true);
      await tester.tapAt(const Offset(195, 400));
      await tester.pump(const Duration(milliseconds: 600));
      await capturerVue(tester, '390x844-eleve-light-toucher-efface');
    });

    testWidgets('390 eleve : son reellement muet, pastille (T01)', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle m = await monterScene(tester, role: 'student');
      m.activerSonDebloque = false;
      m.bloquerSon(bloque: true);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 400));
      await tester.pumpAndSettle();
      expect(find.byKey(SallePage.activerSonKey), findsOneWidget);
      await capturerVue(tester, '390x844-eleve-light-t01-pastille-son');
    });

    for (final Size taille in <Size>[_tailles[0], _tailles[2]]) {
      testWidgets('${_n(taille)} enfant : Interface guidee (B05)', (
        WidgetTester tester,
      ) async {
        await monterScene(
          tester,
          role: 'student',
          taille: taille,
          mode: InterfaceMode.enfant,
        );
        await capturerVue(tester, '${_n(taille)}-enfant-light-b05-guidee');
      });
    }
  });
}
