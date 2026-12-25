// Copie de celui de `salle_ruban_telephone_test.dart`, sans le dupliquer dans
// les tests neufs.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/commandes_masquables.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/profil/service_profil_enseignant.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../capture/outil_capture.dart';
import '../teaching_core/e/faux/faux_classe.dart';
import 'faux_essai.dart';
import 'harnais.dart';
import 'mushaf_15l.dart' show surchargesMadina15;

const String seanceScene = 's1';

/// L'acces rendu par le serveur pour [role] (les tests d'entree le tiennent).
AccesSalle accesScene(
  String role, {
  bool differee = false,
  bool moderer = false,
}) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: role == 'teacher' || role == 'student',
    peutPublierVideo: role == 'teacher' || role == 'student',
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: role == 'masked_controller',
    // La capacite de conduire (arrivees et departs dans la barre), donnee par
    // le serveur ; faux par defaut (tests anciens).
    peutModerer: moderer,
  ),
  publicationDifferee: differee,
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

String profilScene(String role) => switch (role) {
  'teacher' => 't1',
  'guardian_observer' => 'g1',
  'masked_controller' => 'c1',
  _ => 'e1',
};

ParticipantSalle _personneScene(
  String id,
  String role, {
  required bool local,
  bool camera = true,
  bool micro = false,
}) => ParticipantSalle(
  identite: id,
  nom: '',
  role: role,
  estLocal: local,
  micro: micro,
  camera: camera,
  parle: false,
  qualite: QualiteLien.bonne,
);

PresenceParticipant _ligneScene(String id, String prenom, String role) =>
    PresenceParticipant(
      seanceId: seanceScene,
      profilId: id,
      role: role,
      prenom: prenom,
      identifiantImmuable: 'RA-26-$id',
      etat: EtatPresence.presente,
      consolide: false,
      entreLe: DateTime.now(),
    );

List<Override> surchargesScene(
  String role,
  FauxMoteurSalle moteur, {
  bool differee = false,
  InterfaceMode mode = InterfaceMode.standard,
  // L'attente de l'entree ouvre l'essai des l'arrivee ; un test peut aussi
  // tenir le pre-vol ou le jeton pour regarder chaque etape.
  EssaiMateriel? essai,
  ServicePreVol? preVol,
  ServiceVideo? video,
  bool moderer = false,
}) => <Override>[
  essaiMaterielProvider.overrideWithValue(essai ?? FauxEssaiMateriel()),
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(
      SessionState(
        resolue: true,
        role: switch (role) {
          'teacher' => AppRole.teacher,
          'guardian_observer' => AppRole.guardian,
          'masked_controller' => AppRole.controller,
          _ => AppRole.student,
        },
        profileId: profilScene(role),
        accountStatus: AccountStatus.active,
        lectureProfil: LectureProfil.presente,
        interfaceMode: mode,
      ),
    ),
  ),
  servicePreVolProvider.overrideWithValue(preVol ?? FauxServicePreVol()),
  serviceVideoProvider.overrideWithValue(
    video ??
        FauxServiceVideo(
          acces0: accesScene(role, differee: differee, moderer: moderer),
        ),
  ),
  moteurSalleProvider.overrideWithValue(moteur),
  servicePresenceProvider.overrideWithValue(
    FauxServicePresence(
      lignes: <PresenceParticipant>[
        _ligneScene('t1', 'Amina', 'teacher'),
        _ligneScene('e1', 'Yasmine', 'student'),
        _ligneScene('e2', 'Ilyes', 'student'),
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

/// La classe : l'enseignant, deux eleves, et la personne devant l'ecran.
List<ParticipantSalle> classeScene(
  String role, {
  bool seul = false,
  bool? cameraMoi,
  bool microMoi = false,
}) {
  final String moi = profilScene(role);
  return <ParticipantSalle>[
    if (!seul) ...<ParticipantSalle>[
      _personneScene(
        't1',
        'teacher',
        local: moi == 't1',
        camera: moi == 't1' ? (cameraMoi ?? true) : true,
        micro: moi == 't1' && microMoi,
      ),
      _personneScene(
        'e1',
        'student',
        local: moi == 'e1',
        camera: moi == 'e1' ? (cameraMoi ?? true) : true,
        micro: moi == 'e1' && microMoi,
      ),
      _personneScene('e2', 'student', local: false),
    ],
    if (seul || (moi != 't1' && moi != 'e1'))
      _personneScene(moi, role, local: true, camera: seul || role == 'student'),
  ];
}

Future<FauxMoteurSalle> monterScene(
  WidgetTester tester, {
  required String role,
  Size taille = const Size(390, 844),
  ThemeMode theme = ThemeMode.light,
  bool document = true,
  bool seul = false,
  bool cameraSeul = true,
  bool differee = false,
  bool mouvementReduit = false,
  bool? cameraMoi,
  bool microMoi = false,
  InterfaceMode mode = InterfaceMode.standard,
  bool moderer = false,
}) async {
  fixerVueCapture(tester, taille, 1);
  if (mouvementReduit) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final FauxMoteurSalle moteur = FauxMoteurSalle()
    ..avecImage.addAll(<String>['t1', 'e1', 'e2', 'g1', 'c1']);
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: seanceScene),
      surcharges: surchargesScene(
        role,
        moteur,
        differee: differee,
        mode: mode,
        moderer: moderer,
      ),
      themeMode: theme,
      interfaceMode: mode,
    ),
  );
  await tester.pumpAndSettle();
  final List<ParticipantSalle> classe = seul
      ? <ParticipantSalle>[
          _personneScene(
            profilScene(role),
            role,
            local: true,
            camera: cameraSeul,
          ),
        ]
      : classeScene(role, cameraMoi: cameraMoi, microMoi: microMoi);
  moteur.publier(classe);
  moteur.publierQualite(QualiteLien.bonne);
  await tester.pumpAndSettle();
  if (document) await presenterScene(tester, moteur);
  return moteur;
}

ContenuPresente get page42Scene => ContenuPresente(
  page: 42,
  sourate: 2,
  verset: 255,
  presentePar: 't1',
  emisLe: DateTime.now(),
);

Future<void> presenterScene(WidgetTester tester, FauxMoteurSalle moteur) async {
  moteur.publierContenu(page42Scene);
  await tester.pumpAndSettle();
}

/// Vrai quand les commandes masquables de la salle sont visibles (SALLE-1B : un
/// toucher sur la page les EFFACE quand elles le sont, au lieu de les
/// rappeler ; les tests qui « ramenent les commandes » ne touchent donc que
/// lorsqu'elles sont cachees).
bool commandesVisibles(WidgetTester tester) {
  final Finder zone = find.byKey(CommandesMasquables.commandesKey);
  if (zone.evaluate().isEmpty) return false;
  bool visibles = true;
  zone.evaluate().first.visitAncestorElements((Element a) {
    if (a.widget is AnimatedOpacity) {
      visibles = (a.widget as AnimatedOpacity).opacity > 0;
      return false;
    }
    return true;
  });
  return visibles;
}

/// Ramene les commandes masquees d'un toucher sur la page, en [ou].
///
/// Jamais `pumpAndSettle` ici : il avance tant que l'ecran bouge, et sur une
/// machine chargee une animation de la salle peut le tenir plus longtemps que
/// [AppMouvement.masquageSalle]. Les commandes se cachent alors de nouveau avant
/// le geste suivant, qui ne fait que les ramener. L'attente est donc fixe et
/// plus courte que ce delai.
Future<void> ramenerCommandes(WidgetTester tester, Offset ou) async {
  await tester.tapAt(ou);
  await tester.pump();
  await tester.pump(AppMouvement.masquageSalle ~/ 4);
  expect(commandesVisibles(tester), isTrue, reason: 'le toucher les ramene');
}
