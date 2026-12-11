// SALLE-L14-L15 : captures de preuve (donnees de demonstration, faux moteur).
//   CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-L14-L15 flutter test \
//     test/features/salle_l14/capture_l14_test.dart
// Chaque image : `<taille>-<profil>-<theme>-<scene>.png`. Des captures de
// test, pas la preuve en production (rien n'est rejoue sur un vrai LiveKit).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';

import '../../capture/outil_capture.dart';
import '../../support/fin_1d.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';

const List<Size> taillesL14 = <Size>[
  Size(390, 844),
  Size(844, 390),
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1366, 768),
  Size(1440, 900),
];

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

const List<(String, String, InterfaceMode)> _profils =
    <(String, String, InterfaceMode)>[
      ('enseignant', 'teacher', InterfaceMode.standard),
      ('adulte', 'student', InterfaceMode.standard),
      ('enfant', 'student', InterfaceMode.enfant),
    ];

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('SALLE-L14-L15 : captures', skip: sautSansCapture, () {
    // La salle, page partagee, micro ouvert (pastille des barres de la voix
    // sur le bouton Micro), aux sept tailles, clair et sombre, trois profils.
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final (String, String, InterfaceMode) p in _profils) {
        for (final Size taille in taillesL14) {
          testWidgets('${_n(taille)} ${p.$1} ${theme.name} : micro ouvert', (
            WidgetTester tester,
          ) async {
            await monterScene(
              tester,
              role: p.$2,
              taille: taille,
              theme: theme,
              mode: p.$3,
              microMoi: true,
              moderer: p.$2 == 'teacher',
            );
            await capturerVue(
              tester,
              '${_n(taille)}-${p.$1}-${theme.name}-micro-ouvert',
            );
          });
        }
      }
    }

    // Une arrivee (« +1 ») puis un depart (« −1 ») dans la barre, chez qui
    // conduit la seance (avec le chrono, comme en production).
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final Size taille in taillesL14) {
        testWidgets('${_n(taille)} enseignant ${theme.name} : depart', (
          WidgetTester tester,
        ) async {
          final SalleFin salle = await monterFin(
            tester,
            personne: enseignantFin,
            maintenant: finDemo.subtract(const Duration(minutes: 30)),
            taille: taille,
            theme: theme,
            seul: false,
          );
          ParticipantSalle p(String id, String role, {bool local = false}) =>
              ParticipantSalle(
                identite: id,
                nom: id == 'e9' ? 'Zaynab' : '',
                role: role,
                estLocal: local,
                micro: false,
                camera: false,
                parle: false,
                qualite: QualiteLien.bonne,
              );
          await tester.pump(AppMouvement.calmeEntree);
          salle.moteur.publier(<ParticipantSalle>[
            p('t1', 'teacher', local: true),
            p('e1', 'student'),
            p('e9', 'student'),
          ]);
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(milliseconds: 600));
          await capturerVue(
            tester,
            '${_n(taille)}-enseignant-${theme.name}-arrivee',
          );
          await tester.pump(const Duration(seconds: 6));
          salle.moteur.publier(<ParticipantSalle>[
            p('t1', 'teacher', local: true),
            p('e1', 'student'),
          ]);
          await tester.pump(const Duration(seconds: 9));
          await tester.pump(const Duration(milliseconds: 600));
          await capturerVue(
            tester,
            '${_n(taille)}-enseignant-${theme.name}-depart',
          );
          await tester.pump(const Duration(seconds: 6));
          await tester.pump(const Duration(seconds: 1));
        });
      }
    }

    // La barre du chrono depliee au toucher (defaut 5).
    for (final PersonneFin p in <PersonneFin>[enseignantFin, adulteFin]) {
      for (final Size taille in taillesL14) {
        testWidgets('${_n(taille)} ${p.nom} : chrono deplie', (
          WidgetTester tester,
        ) async {
          await monterFin(
            tester,
            personne: p,
            maintenant: finDemo.subtract(const Duration(minutes: 12)),
            taille: taille,
            seul: false,
          );
          await tester.pump(const Duration(seconds: 1));
          final Finder barre = find.byKey(DynamiqueChrono.cleDeplier);
          if (barre.evaluate().isEmpty) return;
          await tester.tap(barre.first, warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.byKey(DynamiqueChrono.cleDepliee), findsOneWidget);
          await capturerVue(
            tester,
            '${_n(taille)}-${p.nom}-light-chrono-deplie',
          );
        });
      }
    }

    // Apres la fin, avec la classe (« hors liste » : la pastille Quitter ne
    // recouvre plus la tuile au telephone couche).
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final PersonneFin p in personnesFin) {
        for (final Size taille in <Size>[
          const Size(844, 390),
          const Size(390, 844),
        ]) {
          testWidgets('${_n(taille)} ${p.nom} ${theme.name} : apres la fin', (
            WidgetTester tester,
          ) async {
            await monterFin(
              tester,
              personne: p,
              maintenant: finDemo.add(const Duration(minutes: 5, seconds: 10)),
              taille: taille,
              theme: theme,
              seul: false,
            );
            await tester.pump(const Duration(seconds: 1));
            await capturerVue(
              tester,
              '${_n(taille)}-${p.nom}-${theme.name}-apres-fin',
            );
          });
        }
      }
    }

    // Un toucher sur la page efface la capsule et la barre ; le temoin du
    // micro reste dans la barre du haut (SPEC du 01/12, comme FaceTime).
    for (final (String, String) p in <(String, String)>[
      ('adulte', 'student'),
      ('enseignant', 'teacher'),
    ]) {
      testWidgets('390 ${p.$1} : un toucher efface', (
        WidgetTester tester,
      ) async {
        await monterScene(tester, role: p.$2, microMoi: true);
        await tester.tapAt(const Offset(195, 450));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        await capturerVue(tester, '390x844-${p.$1}-light-toucher-efface');
      });
    }
  });
}
