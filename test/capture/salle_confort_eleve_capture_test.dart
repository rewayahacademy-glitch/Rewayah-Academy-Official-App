// SALLE-CONFORT-ELEVE : captures AVANT / APRES de la salle de l'eleve (page
// presentee, camera allumee) : la barre avec ses commandes, puis le repos
// (vignette rangee, commandes effacees : la languette reste-t-elle ?).
// Saute sans CAPTURE_DIR ; le prefixe du nom (`CAPTURE_PHASE`) dit AVANT ou
// APRES.
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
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
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../support/harnais.dart';
import '../support/mushaf_15l.dart'
    show chargerPoliceMadina15, surchargesMadina15;
import '../support/scene_salle.dart' show commandesVisibles;
import '../teaching_core/e/faux/faux_classe.dart';
import 'outil_capture.dart';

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
  await tester.pump(const Duration(milliseconds: 600));
  moteur.publier(_classeEleve(cameraEleve: cameraEleve));
  moteur.publierQualite(QualiteLien.bonne);
  await tester.pump(const Duration(milliseconds: 600));
  moteur.publierContenu(
    ContenuPresente(
      page: 42,
      sourate: 2,
      verset: 255,
      presentePar: 't1',
      emisLe: DateTime.now(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
  if (!commandesVisibles(tester)) {
    await tester.tapAt(const Offset(AppSpacing.xs, 160));
    await tester.pump(const Duration(milliseconds: 600));
  }
  return moteur;
}

void main() {
  final String phase = Platform.environment['CAPTURE_PHASE'] ?? 'apres';
  group('Capture : SALLE-CONFORT-ELEVE', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    // L'echec du basculement (phrase vraie, bouton qui reste) : apres seulement.
    for (final (String nom, Size taille) in <(String, Size)>[
      ('320', const Size(320, 568)),
      ('390', const Size(390, 844)),
    ]) {
      testWidgets('$nom : echec du basculement', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = await _monterEleve(
          tester,
          taille: taille,
        );
        moteur.echecChangerCamera = const EchecChangerCamera();
        await tester.tap(
          find.byKey(const ValueKey<String>('bouton-changer-camera')),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await capturerVue(tester, 'apres-$nom-clair-3-echec');
        await tester.pump(const Duration(seconds: 10));
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }
    for (final (String nom, Size taille) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1024', const Size(1024, 1366)),
    ]) {
      for (final ThemeMode theme in const <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String ton = theme == ThemeMode.light ? 'clair' : 'sombre';
        testWidgets('$nom $ton : la barre', (WidgetTester tester) async {
          await _monterEleve(tester, taille: taille, theme: theme);
          await capturerVue(tester, '$phase-$nom-$ton-1-barre');
          await tester.pump(const Duration(seconds: 1));
        }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
        testWidgets('$nom $ton : au repos, vignette rangee', (
          WidgetTester tester,
        ) async {
          await _monterEleve(tester, taille: taille, theme: theme);
          await tester.timedDrag(
            _vignette,
            Offset(taille.width * 0.4, 0),
            const Duration(seconds: 1),
          );
          await tester.pumpAndSettle();
          await tester.pump(
            AppMouvement.ileMention + const Duration(seconds: 1),
          );
          await tester.pumpAndSettle();
          await tester.pump(
            AppMouvement.masquageSalle + const Duration(seconds: 1),
          );
          await tester.pumpAndSettle();
          await capturerVue(tester, '$phase-$nom-$ton-2-repos');
          await tester.pump(const Duration(seconds: 1));
        }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
      }
    }
  });
}
