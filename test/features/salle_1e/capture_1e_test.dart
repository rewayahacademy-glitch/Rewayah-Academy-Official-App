// SALLE-1E : captures de preuve de la revue UX (donnees de demonstration).
//   CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-1E flutter test \
//     test/features/salle_1e/capture_1e_test.dart
// Chaque image : `<taille>-<profil>-<theme>-<scene>.png`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/depot_cahiers.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart'
    show portCorpusCoranProvider;
import 'package:rewayah_academy/features/cahier/cahier_page.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/cahier_sourates.dart';
import '../../support/fin_1d.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/scene_salle.dart';
import '../cahier/cahier_1d_test.dart' show etats1d;

const List<Size> tailles1e = <Size>[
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

  group('SALLE-1E : captures de la scene', skip: sautSansCapture, () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final (String profil, String role, InterfaceMode mode) p
          in <(String, String, InterfaceMode)>[
            ('enseignant', 'teacher', InterfaceMode.standard),
            ('adulte', 'student', InterfaceMode.standard),
            ('enfant', 'student', InterfaceMode.enfant),
          ]) {
        for (final Size taille in tailles1e) {
          testWidgets('${_n(taille)} ${p.$1} ${theme.name} : Coran', (
            WidgetTester tester,
          ) async {
            await monterScene(
              tester,
              role: p.$2,
              taille: taille,
              theme: theme,
              mode: p.$3,
            );
            await capturerVue(
              tester,
              '${_n(taille)}-${p.$1}-${theme.name}-coran',
            );
          });
        }
      }
    }

    // Apres la fin : micro, camera et « Reduire » retires, une seule sortie ;
    // les statuts disent Present / Absent / Parti.
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final PersonneFin p in personnesFin) {
        for (final Size taille in tailles1e) {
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
          testWidgets('${_n(taille)} ${p.nom} ${theme.name} : seul apres la '
              'fin', (WidgetTester tester) async {
            await monterFin(
              tester,
              personne: p,
              maintenant: finDemo.add(const Duration(minutes: 5, seconds: 10)),
              taille: taille,
              theme: theme,
            );
            await tester.pump(const Duration(seconds: 1));
            await capturerVue(
              tester,
              '${_n(taille)}-${p.nom}-${theme.name}-seul-apres-fin',
            );
          });
        }
      }
    }

    // La barre du chrono (SPEC §1) : repliee, depliee, et +05:10 apres la fin.
    for (final PersonneFin p in <PersonneFin>[enseignantFin, adulteFin]) {
      for (final Size taille in tailles1e) {
        testWidgets('${_n(taille)} ${p.nom} : barre du chrono', (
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
          await capturerVue(
            tester,
            '${_n(taille)}-${p.nom}-light-chrono-replie',
          );
          final Finder barre = find.byType(ChronoSalle);
          if (barre.evaluate().isNotEmpty) {
            await tester.tap(barre.first, warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 500));
          }
          await capturerVue(
            tester,
            '${_n(taille)}-${p.nom}-light-chrono-deplie',
          );
        });
      }
    }

    // Le cahier : le cas nominal montre le selecteur de sourates qui marche.
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final Size taille in tailles1e) {
        testWidgets('${_n(taille)} enseignant ${theme.name} : cahier nominal', (
          WidgetTester tester,
        ) async {
          fixerVueCapture(tester, taille, 1);
          await tester.pumpWidget(
            hoteCapture(
              const CahierPage(seanceId: 's1'),
              themeMode: theme,
              surcharges: <Override>[
                serviceEnseignantProvider.overrideWithValue(
                  etats1d['constat nominal']!(),
                ),
                depotRapportsProvider.overrideWithValue(FauxDepotRapports()),
                serviceReseauProvider.overrideWithValue(
                  FauxServiceReseau(horsLigneRendu: false),
                ),
                portCorpusCoranProvider.overrideWithValue(
                  CorpusSourates(souratesDeLaMigration()),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          await capturerVue(
            tester,
            '${_n(taille)}-enseignant-${theme.name}-cahier-nominal',
          );
        });
      }
    }

    // Un toucher efface l'ile et la barre (6) ; le profil deplie sans point
    // vert (7) ; la pastille du son en haut-parleur barre (20).
    for (final (String, String) p in <(String, String)>[
      ('adulte', 'student'),
    ]) {
      testWidgets('390 ${p.$1} : temoin du micro, puis un toucher efface', (
        WidgetTester tester,
      ) async {
        await monterScene(tester, role: p.$2, microMoi: true);
        await capturerVue(tester, '390x844-${p.$1}-light-temoin-micro');
        await tester.tapAt(const Offset(195, 400));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        await capturerVue(tester, '390x844-${p.$1}-light-toucher-efface');
      });

      testWidgets('390 ${p.$1} : pastille du son', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = await monterScene(tester, role: p.$2);
        moteur.activerSonDebloque = false;
        moteur.bloquerSon(bloque: true);
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(200, 400));
        await tester.pumpAndSettle();
        await capturerVue(tester, '390x844-${p.$1}-light-pastille-son');
      });
    }

    testWidgets('390 enseignant : profil deplie, sans point vert', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher');
      await tester.tap(find.byKey(CapsuleVideoTelephone.cleDeplier));
      await tester.pumpAndSettle();
      await capturerVue(tester, '390x844-enseignant-light-profil-deplie');
    });
  });
}
