// R-12 et L17 (11/12/2026) : les captures de preuve de l'avant-salle (interrupteurs,
// appareil choisi, « Ecouter un son »), de l'attente avec Praxis, de la scene de
// la pause et de la fenetre « autre appareil », avec des donnees de
// demonstration (une silhouette a la place de la camera, jamais une vraie
// personne), pour l'enseignant, l'adulte et l'enfant, en clair et en sombre.
//
// Regenerer :
//   CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-AVANT \
//     flutter test test/features/salle/avant_salle_r12_capture_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/pause_seance/port_pause_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/passage_second_appareil.dart';
import 'package:rewayah_academy/features/salle/scene_pause.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/harnais.dart' show FauxServiceVideo;
import '../../support/salle_chrono.dart';
import 'entree_1c_test.dart'
    show
        MoteurLentEntree,
        Personne,
        adulte,
        enfant,
        monterEntree,
        personnes,
        t1280,
        t390;

const Size _t768 = Size(768, 1024);
const Size _t1440 = Size(1440, 900);
const List<Size> _quatre = <Size>[t390, _t768, t1280, _t1440];

/// Une personne de demonstration a la place de la camera.
class _ImageDemo extends StatelessWidget {
  const _ImageDemo();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFF6B5B95), Color(0xFF2E2547)],
      ),
    ),
    child: Center(child: Icon(Icons.person, size: 96, color: Colors.white70)),
  );
}

const List<AppareilEssai> _appareils = <AppareilEssai>[
  AppareilEssai(id: 'c1', libelle: 'camera2 1, facing front', camera: true),
  AppareilEssai(id: 'c2', libelle: 'camera2 0, facing back', camera: true),
  AppareilEssai(id: 'm1', libelle: 'Micro integre', camera: false),
  AppareilEssai(id: 'm2', libelle: 'Casque Bluetooth', camera: false),
];

FauxEssaiMateriel _essai() => FauxEssaiMateriel(
  imageDemo: const _ImageDemo(),
  liste: _appareils,
  premiersParDefaut: true,
);

/// Un essai que le navigateur refuse.
class _EssaiRefuse extends FauxEssaiMateriel {
  _EssaiRefuse() : super(liste: _appareils);

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) =>
      Future<PistesEssai>.error(const EssaiImpossible(EchecEssai.refus));
}

/// Un essai dont la camera seule est refusee (le micro marche).
class _CameraRefusee extends FauxEssaiMateriel {
  _CameraRefusee() : super(liste: _appareils);

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async {
    final FaussesPistesEssai p = FaussesPistesEssai(
      avecCamera: false,
      cameraRefusee: true,
    );
    ouvertes.add(p);
    return p;
  }
}

/// Un essai qui n'a pas encore ouvert.
class _EssaiEnCours extends FauxEssaiMateriel {
  _EssaiEnCours() : super(liste: _appareils);

  final Completer<void> porte = Completer<void>();

  @override
  Future<PistesEssai> ouvrir({String? cameraId, String? microId}) async {
    await porte.future;
    return super.ouvrir(cameraId: cameraId, microId: microId);
  }
}

class _SonDemo implements SonDeTest {
  @override
  Future<void> jouer() async {}
}

String _n(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

/// L'avant-salle de T-20 a T-5 dans la vraie salle, ancre du serveur imposee.
Future<void> _avantSalle(
  WidgetTester tester, {
  required Personne personne,
  required FauxEssaiMateriel essai,
  Size taille = t390,
  ThemeMode theme = ThemeMode.light,
  bool horsLigne = false,
}) async {
  // Un arbre neuf a chaque etat : sinon l'etat de l'essai d'avant reste.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  final DateTime serveur = DateTime.now().toUtc();
  await monterEntree(
    tester,
    personne: personne,
    moteur: MoteurLentEntree(essai),
    essai: essai,
    taille: taille,
    theme: theme,
    video: FauxServiceVideo(
      motifARefuser: MotifRefusSalle.acces,
      detailARefuser: DetailRefusSalle(
        motif: MotifServeurSalle.pasEncoreOuverte,
        ouvertureUtc: serveur.add(const Duration(minutes: 12)),
      ),
    ),
    autres: <Override>[
      sonDeTestProvider.overrideWithValue(_SonDemo()),
      ancreServeurMesureeProvider.overrideWith(
        (Ref _) async =>
            AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
      ),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    ],
  );
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _basculer(WidgetTester tester, String cle) async {
  final Finder f = find.descendant(
    of: find.byKey(ValueKey<String>(cle)),
    matching: find.byType(Switch),
  );
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  setUp(masquerRubanDebug);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('R-12 : captures de l avant-salle', skip: sautSansCapture, () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      final String mode = theme == ThemeMode.light ? 'clair' : 'sombre';
      for (final Personne p in personnes) {
        for (final Size taille in _quatre) {
          testWidgets('a1 apercu ${_n(taille)} ${p.nom} $mode', (
            WidgetTester tester,
          ) async {
            await _avantSalle(
              tester,
              personne: p,
              essai: _essai(),
              taille: taille,
              theme: theme,
            );
            await capturerVue(
              tester,
              '${_n(taille)}-${p.nom}-$mode-a1-avant-salle',
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    for (final Size taille in <Size>[t390, t1280]) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String mode = theme == ThemeMode.light ? 'clair' : 'sombre';
        final String base = '${_n(taille)}-adulte-$mode';
        testWidgets(
          'a2 camera fermee, a3 micro coupe, a4 on vous entend $base',
          (WidgetTester tester) async {
            final FauxEssaiMateriel essai = _essai();
            await _avantSalle(
              tester,
              personne: adulte,
              essai: essai,
              taille: taille,
              theme: theme,
            );
            await _basculer(tester, 'avant-salle-interrupteur-camera');
            await capturerVue(tester, '$base-a2-camera-fermee');
            await _basculer(tester, 'avant-salle-interrupteur-camera');
            essai.ouvertes.single.entendre = 0.55;
            await tester.pump();
            await tester.ensureVisible(
              find.byKey(const ValueKey<String>('avant-salle-son')),
            );
            await tester.tap(
              find.byKey(const ValueKey<String>('avant-salle-son')),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 200));
            await capturerVue(tester, '$base-a4-entendu-et-son');
            await _basculer(tester, 'avant-salle-interrupteur-micro');
            await capturerVue(tester, '$base-a3-micro-coupe');
          },
        );

        testWidgets('a5 refus, a6 camera refusee, a7 chargement, a8 hors ligne '
            '$base', (WidgetTester tester) async {
          await _avantSalle(
            tester,
            personne: adulte,
            essai: _EssaiRefuse(),
            taille: taille,
            theme: theme,
          );
          await capturerVue(tester, '$base-a5-refus');
          await _avantSalle(
            tester,
            personne: adulte,
            essai: _CameraRefusee(),
            taille: taille,
            theme: theme,
          );
          await capturerVue(tester, '$base-a6-camera-refusee');
          final _EssaiEnCours lent = _EssaiEnCours();
          await _avantSalle(
            tester,
            personne: adulte,
            essai: lent,
            taille: taille,
            theme: theme,
          );
          await capturerVue(tester, '$base-a7-chargement');
          lent.porte.complete();
          await _avantSalle(
            tester,
            personne: adulte,
            essai: _essai(),
            taille: taille,
            theme: theme,
            horsLigne: true,
          );
          await capturerVue(tester, '$base-a8-hors-ligne');
        });
      }
    }

    // L'enfant tutoye, camera fermee et refus.
    testWidgets('a2 enfant camera fermee 390', (WidgetTester tester) async {
      await _avantSalle(tester, personne: enfant, essai: _essai());
      await _basculer(tester, 'avant-salle-interrupteur-camera');
      await capturerVue(tester, '390x844-enfant-clair-a2-camera-fermee');
    });
    testWidgets('a5 enfant refus 390', (WidgetTester tester) async {
      await _avantSalle(tester, personne: enfant, essai: _EssaiRefuse());
      await capturerVue(tester, '390x844-enfant-clair-a5-refus');
    });

    // Praxis dans l'attente de l'entree.
    for (final Personne p in personnes) {
      for (final Size taille in _quatre) {
        for (final ThemeMode theme in <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          final String mode = theme == ThemeMode.light ? 'clair' : 'sombre';
          testWidgets('b1 attente avec Praxis ${_n(taille)} ${p.nom} $mode', (
            WidgetTester tester,
          ) async {
            final FauxEssaiMateriel essai = _essai();
            await monterEntree(
              tester,
              personne: p,
              moteur: MoteurLentEntree(essai),
              essai: essai,
              taille: taille,
              theme: theme,
            );
            await tester.pump(const Duration(milliseconds: 400));
            await capturerVue(
              tester,
              '${_n(taille)}-${p.nom}-$mode-b1-attente-praxis',
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });

  group('L17 : captures de la pause', skip: sautSansCapture, () {
    Future<void> scene(
      WidgetTester tester,
      Size taille, {
      required Duration reste,
      ThemeMode theme = ThemeMode.light,
      bool priere = false,
      bool tutoie = false,
    }) async {
      fixerVueCapture(tester, taille, 1);
      final DateTime serveur = DateTime.now().toUtc();
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ScenePause(
                repriseUtc: serveur.add(reste),
                priere: priere,
                tutoie: tutoie,
              ),
            ),
          ),
          themeMode: theme,
          interfaceMode: tutoie ? InterfaceMode.enfant : InterfaceMode.standard,
          surcharges: <Override>[
            ancreServeurMesureeProvider.overrideWith(
              (Ref _) async =>
                  AncreServeur(serveurUtc: serveur, appareil: DateTime.now()),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      final String mode = theme == ThemeMode.light ? 'clair' : 'sombre';
      for (final Size taille in _quatre) {
        for (final (String nom, bool tutoie) in <(String, bool)>[
          ('adulte', false),
          ('enfant', true),
        ]) {
          testWidgets('c1 pause ${_n(taille)} $nom $mode', (
            WidgetTester tester,
          ) async {
            await scene(
              tester,
              taille,
              reste: const Duration(minutes: 7, seconds: 12),
              theme: theme,
              tutoie: tutoie,
            );
            await capturerVue(
              tester,
              '${_n(taille)}-$nom-$mode-c1-scene-pause',
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
      for (final Size taille in <Size>[t390, t1280]) {
        testWidgets('c2 pause de priere, c3 derniere minute, c4 reprise '
            '${_n(taille)} $mode', (WidgetTester tester) async {
          final String base = '${_n(taille)}-adulte-$mode';
          await scene(
            tester,
            taille,
            reste: const Duration(minutes: 8),
            theme: theme,
            priere: true,
          );
          await capturerVue(tester, '$base-c2-pause-priere');
          await scene(
            tester,
            taille,
            reste: const Duration(seconds: 45),
            theme: theme,
          );
          await capturerVue(tester, '$base-c3-derniere-minute');
          await scene(
            tester,
            taille,
            reste: const Duration(seconds: -3),
            theme: theme,
          );
          await capturerVue(tester, '$base-c4-reprise');
        });
      }
    }

    // La vraie salle de l'enseignant, la pause en cours.
    for (final Size taille in _quatre) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String mode = theme == ThemeMode.light ? 'clair' : 'sombre';
        testWidgets('c5 salle de l enseignant en pause ${_n(taille)} $mode', (
          WidgetTester tester,
        ) async {
          final DateTime maintenant = DateTime.now().toUtc();
          await monterSalleChrono(
            tester,
            role: 'teacher',
            taille: taille,
            theme: theme,
            pause: () => PauseSeance(
              statut: StatutPause.enCours,
              dureePrevueMinutes: 10,
              debutUtc: maintenant.subtract(const Duration(minutes: 2)),
              peutPiloter: true,
            ),
            autres: <Override>[
              ancreServeurMesureeProvider.overrideWith(
                (Ref _) async => AncreServeur(
                  serveurUtc: maintenant,
                  appareil: DateTime.now(),
                ),
              ),
            ],
          );
          await tester.pump(const Duration(milliseconds: 500));
          await capturerVue(
            tester,
            '${_n(taille)}-enseignant-$mode-c5-salle-en-pause',
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group(
    'L17 : captures de la fenetre de l autre appareil',
    skip: sautSansCapture,
    () {
      for (final Size taille in <Size>[t390, t1280]) {
        for (final ThemeMode theme in <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          final String mode = theme == ThemeMode.light ? 'clair' : 'sombre';
          testWidgets('d1 fenetre ${_n(taille)} $mode', (
            WidgetTester tester,
          ) async {
            fixerVueCapture(tester, taille, 1);
            await tester.pumpWidget(
              hoteCapture(
                Scaffold(
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: DialogueAutreAppareil(
                          libelle: 'Chrome · Android',
                          onAccepter: () {},
                          onRefuser: () {},
                        ),
                      ),
                    ),
                  ),
                ),
                themeMode: theme,
              ),
            );
            await tester.pump();
            await capturerVue(tester, '${_n(taille)}-adulte-$mode-d1-fenetre');
          });
        }
      }
    },
  );
}
