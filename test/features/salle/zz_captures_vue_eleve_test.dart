// SALLE-VUE-ELEVE : ce que VOIT l'eleve (et le tuteur en visite) dans la salle,
// la vraie `SallePage`, de vraies polices, donnees de demonstration seulement.
// Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=docs/current/captures/E2E/SALLE-VUE-ELEVE \
//     flutter test test/features/salle/zz_captures_vue_eleve_test.dart
// Constat seulement : aucun code de l'application n'est touche.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderContainer, ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/content_position.dart';
import 'package:rewayah_academy/core/tc_classe/session_persistante.dart';
import 'package:rewayah_academy/core/tc_outils/annotation_layer.dart';
import 'package:rewayah_academy/core/tc_realtime/codec_message_pedagogique.dart';
import 'package:rewayah_academy/core/tc_realtime/port_realtime_pedagogique.dart';
import 'package:rewayah_academy/core/tc_realtime/types_message.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';
import 'package:rewayah_academy/features/salle_seance/chrono_salle.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/seance_vivante.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart' show chargerPoliceMadina15;
import '../../support/salle_chrono.dart';
import '../../support/scene_salle.dart';

import 'package:rewayah_academy/features/salle_seance/relais_salle.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';
import 'package:rewayah_academy/features/salle/synchro_salle.dart'
    show typePointeurSalle, typeParoleSalle;

const Size _tel = Size(390, 844);
const Size _ordi = Size(1280, 800);

String _n(Size s) => '${s.width.toInt()}';

Future<void> _images(WidgetTester tester, Duration d) async {
  for (int ms = 0; ms < d.inMilliseconds; ms += 16) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

const ContentPosition _page42 = ContentPosition.page(
  resourceId: 'mushaf-madina-15',
  resourceVersionId: '1',
  page: 42,
);

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('SALLE-VUE-ELEVE', skip: sautSansCapture, () {
    for (final Size taille in <Size>[_tel, _ordi]) {
      final String n = _n(taille);
      testWidgets('eleve $n : barre depliee puis repliee', (
        WidgetTester tester,
      ) async {
        await monterSalleChrono(tester, role: 'student', taille: taille);
        await capturerVue(tester, 'eleve-$n-clair-03a-barre-depliee');
        await _images(tester, const Duration(seconds: 3));
        await capturerVue(tester, 'eleve-$n-clair-03b-barre-repliee-apres-2s');
        // un toucher sur la page rappelle les commandes
        await tester.tapAt(
          tester.getCenter(find.byKey(TelephonePleinEcran.clePage).first),
        );
        await _images(tester, const Duration(milliseconds: 700));
        await capturerVue(tester, 'eleve-$n-clair-03c-toucher-page');
      });

      testWidgets('eleve $n : ile repos / micro / camera', (
        WidgetTester tester,
      ) async {
        await monterScene(
          tester,
          role: 'student',
          taille: taille,
          microMoi: true,
        );
        await capturerVue(tester, 'eleve-$n-clair-04b-micro-ouvert');
      });
      testWidgets('eleve $n : camera eteinte', (WidgetTester tester) async {
        await monterScene(
          tester,
          role: 'student',
          taille: taille,
          cameraMoi: false,
        );
        await capturerVue(tester, 'eleve-$n-clair-04c-camera-eteinte');
      });
      testWidgets('eleve $n : appel de l enseignant', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle m = await monterSalleChrono(
          tester,
          role: 'student',
          taille: taille,
        );
        m.recevoirDonnees(
          PaquetDonnees(
            sujet: sujetProtocolePedagogique,
            charge: messageVersOctets(
              messageRappelDiscret(
                sessionId: 's1',
                emetteurProfilId: 't1',
                academyId: 'RA-26-e1',
                maintenantUtc: DateTime.now(),
              ),
            ),
            fiable: true,
            emetteurIdentite: 't1',
          ),
        );
        await _images(tester, const Duration(milliseconds: 800));
        await capturerVue(tester, 'eleve-$n-clair-04d-appel-enseignant');
      });
      testWidgets('eleve $n : recitation', (WidgetTester tester) async {
        final FauxMoteurSalle m = await monterSalleChrono(
          tester,
          role: 'student',
          taille: taille,
        );
        m.recevoirDonnees(
          PaquetDonnees(
            sujet: sujetProtocolePedagogique,
            charge: messageVersOctets(
              MessagePedagogique(
                type: typeParoleSalle,
                sessionId: 's1',
                emetteurProfilId: 't1',
                charge: const <String, dynamic>{
                  'profil': 'e1',
                  'prenom': 'Yasmine',
                },
                emisLeUtc: DateTime.now().toUtc(),
              ),
            ),
            fiable: true,
            emetteurIdentite: 't1',
          ),
        );
        await _images(tester, const Duration(milliseconds: 800));
        await capturerVue(tester, 'eleve-$n-clair-07-recitation-moi');
      });
      testWidgets('eleve $n : trait + pointeur de l enseignant', (
        WidgetTester tester,
      ) async {
        final FauxMoteurSalle m = await monterSalleChrono(
          tester,
          role: 'student',
          taille: taille,
        );
        final ProviderContainer c = ProviderScope.containerOf(
          tester.element(find.byType(SallePage)),
        );
        final SeanceVivante seance = seanceTenue(
          c.read(controleurSessionProvider),
          's1',
        )!;
        final AnnotationLayer couche = (await seance.synchro!.depot.couche(
          resourceId: _page42.resourceId,
          portee: PorteeAnnotation.temporaire,
        ))!;
        await seance.synchro!.depot.ajouterTrait(
          couche.id,
          const TraitVectoriel(
            id: 'trait-demo',
            ancrage: _page42,
            outil: OutilTrait.stylet,
            points: <PointNormalise>[
              PointNormalise(0.2, 0.3),
              PointNormalise(0.5, 0.32),
              PointNormalise(0.8, 0.3),
            ],
          ),
        );
        await _images(tester, const Duration(milliseconds: 500));
        await capturerVue(tester, 'eleve-$n-clair-05-trait-enseignant');
        expect(m, isNotNull);
      });
      testWidgets('eleve $n : interface guidee', (WidgetTester tester) async {
        await monterScene(
          tester,
          role: 'student',
          taille: taille,
          mode: InterfaceMode.enfant,
        );
        await capturerVue(tester, 'eleve-$n-clair-08a-guidee-coran');
      });
      testWidgets('tuteur $n : entree', (WidgetTester tester) async {
        await monterScene(
          tester,
          role: 'guardian_observer',
          taille: taille,
          document: false,
        );
        await capturerVue(tester, 'tuteur-$n-clair-01-entree');
      });
      testWidgets('tuteur $n : Coran ouvert', (WidgetTester tester) async {
        await monterScene(tester, role: 'guardian_observer', taille: taille);
        await capturerVue(tester, 'tuteur-$n-clair-02-coran-ouvert');
      });
    }

    for (final Size taille in <Size>[_tel, _ordi]) {
      final String n = _n(taille);
      testWidgets('eleve $n : pause', (WidgetTester tester) async {
        final FauxMoteurSalle m = await monterSalleChrono(
          tester,
          role: 'student',
          taille: taille,
        );
        PraxisPancarte.boucle = true;
        m.recevoirDonnees(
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
        await _images(tester, const Duration(milliseconds: 1500));
        await capturerVue(tester, 'eleve-$n-clair-06a-pause');
        await _images(tester, const Duration(seconds: 3));
        await capturerVue(tester, 'eleve-$n-clair-06b-pause-3s-plus-tard');
        PraxisPancarte.boucle = false;
        await tester.pumpWidget(const SizedBox.shrink());
      });
      testWidgets('eleve $n : ile depliee', (WidgetTester tester) async {
        await monterSalleChrono(tester, role: 'student', taille: taille);
        final Finder f = find.byKey(ChronoSalle.cleBasculer);
        if (f.evaluate().isNotEmpty) {
          await tester.tap(f.first);
          await _images(tester, const Duration(milliseconds: 700));
        }
        await capturerVue(
          tester,
          'eleve-$n-clair-03d-ile-depliee-${f.evaluate().isNotEmpty ? 'ok' : 'introuvable'}',
        );
      });
    }
    testWidgets('eleve 390 : capsule video depliee', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student');
      await tester.tap(find.byKey(CapsuleVideoTelephone.cleDeplier));
      await _images(tester, const Duration(milliseconds: 700));
      await capturerVue(tester, 'eleve-390-clair-03e-capsule-depliee');
    });
    for (final Size taille in <Size>[_tel, _ordi]) {
      for (final ThemeMode th in <ThemeMode>[ThemeMode.light]) {
        testWidgets('eleve ${_n(taille)} : guidee sans document', (
          WidgetTester tester,
        ) async {
          await monterScene(
            tester,
            role: 'student',
            taille: taille,
            mode: InterfaceMode.enfant,
            document: false,
          );
          await capturerVue(
            tester,
            'eleve-${_n(taille)}-clair-08b-guidee-entree',
          );
        });
        testWidgets('eleve ${_n(taille)} : guidee micro ouvert', (
          WidgetTester tester,
        ) async {
          await monterScene(
            tester,
            role: 'student',
            taille: taille,
            mode: InterfaceMode.enfant,
            microMoi: true,
          );
          await capturerVue(
            tester,
            'eleve-${_n(taille)}-clair-08c-guidee-micro-ouvert',
          );
        });
      }
    }
    for (final Size taille in <Size>[_tel, _ordi]) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String th = theme == ThemeMode.light ? 'clair' : 'sombre';
        testWidgets('eleve ${_n(taille)} $th : entree sans document', (
          WidgetTester tester,
        ) async {
          await monterScene(
            tester,
            role: 'student',
            taille: taille,
            theme: theme,
            document: false,
          );
          await capturerVue(
            tester,
            'eleve-${_n(taille)}-$th-01-entree-sans-document',
          );
        });
        testWidgets('eleve ${_n(taille)} $th : Coran ouvert', (
          WidgetTester tester,
        ) async {
          await monterScene(
            tester,
            role: 'student',
            taille: taille,
            theme: theme,
          );
          await capturerVue(tester, 'eleve-${_n(taille)}-$th-02-coran-ouvert');
        });
      }
    }
  });
}
