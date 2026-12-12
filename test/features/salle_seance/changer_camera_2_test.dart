// CHANGER-CAMERA, partie 2 : « Changer de camera » dans le menu « Plus » de
// la salle (CAM-01 a CAM-03, CAM-06) et le basculement du moteur (CAM-02).
//
// Le basculement reel (la camera arriere d'un iPad) n'est pas prouve ici :
// il ne l'est qu'essaye sur un vrai appareil.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_bibliotheque_salle.dart'
    show PanneauBibliothequeSalle;
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart'
    show chargerPoliceMadina15, surchargesMadina15;
import '../../support/scene_salle.dart' show commandesVisibles;
import '../../teaching_core/e/faux/faux_classe.dart';

AccesSalle _acces() => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: 'teacher',
  capacites: const CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: true,
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle _personne(String id, String role, bool local, bool camera) =>
    ParticipantSalle(
      identite: id,
      nom: '',
      role: role,
      estLocal: local,
      micro: false,
      camera: camera,
      parle: false,
      qualite: QualiteLien.bonne,
    );

List<Override> _surcharges(FauxMoteurSalle moteur) => <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(
      const SessionState(
        resolue: true,
        role: AppRole.teacher,
        profileId: 't1',
        accountStatus: AccountStatus.active,
        lectureProfil: LectureProfil.presente,
      ),
    ),
  ),
  servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
  serviceVideoProvider.overrideWithValue(FauxServiceVideo(acces0: _acces())),
  moteurSalleProvider.overrideWithValue(moteur),
  servicePresenceProvider.overrideWithValue(
    FauxServicePresence(lignes: const <PresenceParticipant>[]),
  ),
  portAnnonceObservationEnfantProvider.overrideWithValue(
    FauxAnnonceObservationEnfant(observe: false),
  ),
  portAnnonceObservationProvider.overrideWithValue(
    FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
  ),
  ...surchargesMadina15(page: 42),
  pageCoranProvider.overrideWith(
    (Ref _, int n) async => PageCoran(
      numero: n,
      versets: <VersetCoran>[
        VersetCoran(
          sourateNumero: 2,
          numero: 255,
          texte: 'verset',
          pageNumero: n,
        ),
      ],
    ),
  ),
];

/// La salle de l'enseignant au telephone (390 x 844), la camera ouverte ou non.
Future<FauxMoteurSalle> monterSalleCamera(
  WidgetTester tester, {
  required bool cameraOuverte,
  Size taille = const Size(390, 844),
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = FauxMoteurSalle();
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: 's1'),
      surcharges: _surcharges(moteur),
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(<ParticipantSalle>[
    _personne('t1', 'teacher', true, cameraOuverte),
    _personne('e1', 'student', false, false),
  ]);
  moteur.publierQualite(QualiteLien.bonne);
  await tester.pumpAndSettle();
  await moteur.presenterContenu(
    ContenuPresente(
      page: 42,
      sourate: 2,
      verset: 255,
      presentePar: 't1',
      emisLe: DateTime.now(),
    ),
  );
  await tester.pumpAndSettle();
  return moteur;
}

/// Ouvre le menu « Plus » (le tiroir de la barre, au toucher).
Future<void> ouvrirMenuPlus(WidgetTester tester) async {
  if (!commandesVisibles(tester)) {
    await tester.tapAt(const Offset(10, 120));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(TelephonePleinEcran.cleCommandesToucher));
  await tester.pumpAndSettle();
}

void _plateforme(TargetPlatform p) {
  debugDefaultTargetPlatformOverride = p;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

/// iPad couche : la Bibliotheque (touche B) porte la ligne.
Future<void> ouvrirBibliothequeOrdinateur(WidgetTester tester) async {
  if (find.byKey(PanneauBibliothequeSalle.cle).evaluate().isEmpty) {
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pumpAndSettle();
  }
}

/// La taille d'un iPad couche.
const Size iPadCouche = Size(1194, 834);

final Finder _ligne = find.byKey(TiroirCommandesTelephone.cleChangerCamera);

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('CHANGER-CAMERA-2, menu Plus', () {
    testWidgets('CAM-01 : camera ouverte, telephone : la ligne est la', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.iOS);
      await monterSalleCamera(tester, cameraOuverte: true);
      await ouvrirMenuPlus(tester);
      expect(_ligne, findsOneWidget);
      expect(find.text(t.salle.seance.commandes.changerCamera), findsOneWidget);
    });

    testWidgets('CAM-02 : la toucher bascule la camera, elle reste ouverte', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.iOS);
      final FauxMoteurSalle moteur = await monterSalleCamera(
        tester,
        cameraOuverte: true,
      );
      await ouvrirMenuPlus(tester);
      await tester.tap(_ligne);
      await tester.pumpAndSettle();
      expect(moteur.changementsCamera, 1);
      // Aucune demande de fermeture ni de reouverture : la piste reste.
      expect(moteur.cameraDemandee, isEmpty);
      expect(_ligne, findsOneWidget);
      expect(
        find.text(t.salle.seance.commandes.changerCameraEchec),
        findsNothing,
      );
    });

    testWidgets('CAM-03 : camera fermee, la ligne n\'est pas proposee', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.iOS);
      await monterSalleCamera(tester, cameraOuverte: false);
      await ouvrirMenuPlus(tester);
      expect(_ligne, findsNothing);
    });

    testWidgets('ordinateur : rien n\'est ajoute', (WidgetTester tester) async {
      _plateforme(TargetPlatform.macOS);
      await monterSalleCamera(tester, cameraOuverte: true);
      await ouvrirMenuPlus(tester);
      expect(_ligne, findsNothing);
    });

    testWidgets('CAM-06 : un echec dit une phrase vraie, la ligne reste', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.iOS);
      final FauxMoteurSalle moteur = await monterSalleCamera(
        tester,
        cameraOuverte: true,
      );
      moteur.echecChangerCamera = const EchecChangerCamera();
      await ouvrirMenuPlus(tester);
      await tester.tap(_ligne);
      await tester.pumpAndSettle();
      expect(moteur.changementsCamera, 1);
      expect(
        find.text(t.salle.seance.commandes.changerCameraEchec),
        findsOneWidget,
      );
      // La ligne reste : on peut reessayer.
      expect(_ligne, findsOneWidget);
    });

    testWidgets('CAM-06 : la camera perdue le dit aussi', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.android);
      final FauxMoteurSalle moteur = await monterSalleCamera(
        tester,
        cameraOuverte: true,
      );
      moteur.echecChangerCamera = const EchecChangerCamera(cameraPerdue: true);
      await ouvrirMenuPlus(tester);
      await tester.tap(_ligne);
      await tester.pumpAndSettle();
      expect(
        find.text(t.salle.seance.commandes.changerCameraPerdue),
        findsOneWidget,
      );
    });
  });

  group('CHANGER-CAMERA-2, iPad couche', () {
    testWidgets('iPad couche : la ligne est dans la Bibliotheque et bascule', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.iOS);
      final FauxMoteurSalle moteur = await monterSalleCamera(
        tester,
        cameraOuverte: true,
        taille: iPadCouche,
      );
      await ouvrirBibliothequeOrdinateur(tester);
      expect(find.byKey(PanneauBibliothequeSalle.cle), findsOneWidget);
      expect(_ligne, findsOneWidget);
      await tester.tap(_ligne);
      await tester.pumpAndSettle();
      expect(moteur.changementsCamera, 1);
    });

    testWidgets('iPad couche, camera fermee : pas de ligne', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.iOS);
      await monterSalleCamera(tester, cameraOuverte: false, taille: iPadCouche);
      await ouvrirBibliothequeOrdinateur(tester);
      expect(find.byKey(PanneauBibliothequeSalle.cle), findsOneWidget);
      expect(_ligne, findsNothing);
    });

    testWidgets('vrai ordinateur : rien ne change', (
      WidgetTester tester,
    ) async {
      _plateforme(TargetPlatform.macOS);
      await monterSalleCamera(tester, cameraOuverte: true, taille: iPadCouche);
      await ouvrirBibliothequeOrdinateur(tester);
      expect(find.byKey(PanneauBibliothequeSalle.cle), findsOneWidget);
      expect(_ligne, findsNothing);
    });
  });

  group('CHANGER-CAMERA-2, basculerCamera (CAM-02, CAM-06)', () {
    test('bascule de l\'avant vers l\'arriere, et inversement', () async {
      final List<bool> poses = <bool>[];
      expect(
        await basculerCamera(
          arriereActuel: false,
          poser: (bool a) async => poses.add(a),
        ),
        isTrue,
      );
      expect(
        await basculerCamera(
          arriereActuel: true,
          poser: (bool a) async => poses.add(a),
        ),
        isFalse,
      );
      expect(poses, <bool>[true, false]);
    });

    test('un echec rouvre la camera precedente', () async {
      final List<bool> poses = <bool>[];
      await expectLater(
        basculerCamera(
          arriereActuel: false,
          poser: (bool a) async {
            poses.add(a);
            if (a) throw StateError('refus');
          },
        ),
        throwsA(
          isA<EchecChangerCamera>().having(
            (EchecChangerCamera e) => e.cameraPerdue,
            'cameraPerdue',
            isFalse,
          ),
        ),
      );
      // L'arriere a echoue, l'avant est remise.
      expect(poses, <bool>[true, false]);
    });

    test(
      'si l\'ancienne ne revient pas non plus, la camera est perdue',
      () async {
        await expectLater(
          basculerCamera(
            arriereActuel: false,
            poser: (bool a) async => throw StateError('refus'),
          ),
          throwsA(
            isA<EchecChangerCamera>().having(
              (EchecChangerCamera e) => e.cameraPerdue,
              'cameraPerdue',
              isTrue,
            ),
          ),
        );
      },
    );
  });
}
