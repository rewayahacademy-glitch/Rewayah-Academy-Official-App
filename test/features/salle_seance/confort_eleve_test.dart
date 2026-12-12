// SALLE-CONFORT-ELEVE (pilote, 12/12/2026, sur delegation du directeur : « il
// faut juste penser a l'utilisateur final, a son confort ») :
// 1. la languette de la vignette de l'enseignant rangee reste visible au
//    bord quand les commandes s'effacent (SALLE-ELEVE, point 7) ;
// 2. l'eleve change de camera depuis sa barre, a cote de sa camera, sur
//    telephone et tablette (iOS, Android), camera ouverte seulement.
//
// Le basculement reel n'est prouve qu'avec un faux moteur, jamais sur un
// vrai appareil.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart'
    show BoutonChangerCamera;
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart'
    show chargerPoliceMadina15, surchargesMadina15;
import '../../support/scene_salle.dart' show commandesVisibles;
import '../../teaching_core/e/faux/faux_classe.dart';

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle _personne(
  String id,
  String role,
  bool local, {
  bool camera = false,
}) => ParticipantSalle(
  identite: id,
  nom: '',
  role: role,
  estLocal: local,
  micro: false,
  camera: camera,
  parle: false,
  qualite: QualiteLien.bonne,
);

PresenceParticipant _ligne(String id, String prenom, String role) =>
    PresenceParticipant(
      seanceId: 's1',
      profilId: id,
      role: role,
      prenom: prenom,
      identifiantImmuable: 'RA-26-$id',
      etat: EtatPresence.presente,
      consolide: false,
      entreLe: DateTime.now(),
    );

/// SALLE-ELEVE : la memoire « indication deja vue » ; `null` : le stockage du
/// harnais (illisible, donc aucune indication).
StockagePreferences? _stockage;

List<Override> _surcharges(FauxMoteurSalle moteur, FauxServiceVideo video) =>
    <Override>[
      if (_stockage case final StockagePreferences s)
        stockagePreferencesProvider.overrideWithValue(s),
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(
          const SessionState(
            resolue: true,
            role: AppRole.student,
            profileId: 'e1',
            accountStatus: AccountStatus.active,
            lectureProfil: LectureProfil.presente,
          ),
        ),
      ),
      servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
      serviceVideoProvider.overrideWithValue(video),
      moteurSalleProvider.overrideWithValue(moteur),
      servicePresenceProvider.overrideWithValue(
        FauxServicePresence(
          lignes: <PresenceParticipant>[
            _ligne('t1', 'Amina', 'teacher'),
            _ligne('e1', 'Yasmine', 'student'),
          ],
        ),
      ),
      portAnnonceObservationEnfantProvider.overrideWithValue(
        FauxAnnonceObservationEnfant(observe: false),
      ),
      portAnnonceObservationProvider.overrideWithValue(
        FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
      ),
      ...surchargesMadina15(page: 42),
      profilEnseignantParIdProvider.overrideWith(
        (Ref _, String id) async => id == 't1'
            ? const ProfilEnseignant(
                prenom: 'Amina',
                identifiant: 'RA-26-t1',
                titre: 'sayyida',
              )
            : null,
      ),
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

final Finder _vignette = find.byKey(VignetteAimantee.cle);
final Finder _languette = find.byKey(VignetteAimantee.cleLanguette);
final Finder _bouton = find.byKey(BoutonChangerCamera.cle);

List<ParticipantSalle> _classeEleve({required bool cameraEleve}) =>
    <ParticipantSalle>[
      _personne('t1', 'teacher', false, camera: true),
      _personne('e1', 'student', true, camera: cameraEleve),
    ];

Future<FauxMoteurSalle> _monterEleve(
  WidgetTester tester, {
  bool cameraEleve = true,
  Size taille = const Size(390, 844),
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = FauxMoteurSalle();
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: 's1'),
      surcharges: _surcharges(
        moteur,
        FauxServiceVideo(acces0: _acces('student')),
      ),
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(_classeEleve(cameraEleve: cameraEleve));
  moteur.publierQualite(QualiteLien.bonne);
  await tester.pumpAndSettle();
  moteur.publierContenu(
    ContenuPresente(
      page: 42,
      sourate: 2,
      verset: 255,
      presentePar: 't1',
      emisLe: DateTime.now(),
    ),
  );
  await tester.pumpAndSettle();
  if (!commandesVisibles(tester)) {
    await tester.tapAt(const Offset(AppSpacing.xs, 160));
    await tester.pumpAndSettle();
  }
  return moteur;
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
  });
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('SALLE-CONFORT-ELEVE, la languette', () {
    testWidgets('rangee, elle reste visible apres le delai des commandes', (
      WidgetTester tester,
    ) async {
      await _monterEleve(tester);
      await tester.timedDrag(
        _vignette,
        const Offset(150, 0),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(_languette, findsOneWidget);
      await tester.pump(AppMouvement.ileMention + const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.pump(
        AppMouvement.masquageSalle + const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(commandesVisibles(tester), isFalse);
      expect(_languette.hitTestable(), findsOneWidget);
      // Elle ne pousse ni ne rétrécit la page.
      final Rect page = tester.getRect(find.byKey(TelephonePleinEcran.clePage));
      expect(page.width, 390);
      // Un toucher la ramene : la vignette revient.
      await tester.tap(_languette);
      await tester.pumpAndSettle();
      expect(_vignette, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('depliee, la vignette s efface toujours avec les commandes', (
      WidgetTester tester,
    ) async {
      await _monterEleve(tester);
      await tester.pump(AppMouvement.ileMention + const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.pump(
        AppMouvement.masquageSalle + const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(_vignette.hitTestable(), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('SALLE-CONFORT-ELEVE, changer de camera', () {
    testWidgets(
      'camera ouverte (iOS) : le bouton est la, a cote de la camera',
      (WidgetTester tester) async {
        await _monterEleve(tester);
        expect(_bouton, findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp(t.salle.seance.commandes.changerCamera)),
          findsWidgets,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('camera ouverte (Android) : le bouton est la', (
      WidgetTester tester,
    ) async {
      await _monterEleve(tester);
      expect(_bouton, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('camera fermee : pas de bouton', (WidgetTester tester) async {
      await _monterEleve(tester, cameraEleve: false);
      expect(_bouton, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('ordinateur : pas de bouton', (WidgetTester tester) async {
      await _monterEleve(tester);
      expect(_bouton, findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('le toucher bascule la camera, elle reste ouverte', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await _monterEleve(tester);
      await tester.tap(_bouton);
      await tester.pumpAndSettle();
      expect(moteur.changementsCamera, 1);
      expect(moteur.cameraDemandee, isEmpty);
      expect(_bouton, findsOneWidget);
      expect(find.byKey(BoutonChangerCamera.cleEchec), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('un echec dit la phrase, le bouton reste', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await _monterEleve(tester);
      moteur.echecChangerCamera = const EchecChangerCamera();
      await tester.tap(_bouton);
      await tester.pumpAndSettle();
      expect(moteur.changementsCamera, 1);
      expect(
        find.text(t.salle.seance.commandes.changerCameraEchec),
        findsOneWidget,
      );
      expect(_bouton, findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('320 : le bouton tient dans la barre, sans debordement', (
      WidgetTester tester,
    ) async {
      await _monterEleve(tester, taille: const Size(320, 568));
      expect(_bouton, findsOneWidget);
      final Rect r = tester.getRect(_bouton);
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
