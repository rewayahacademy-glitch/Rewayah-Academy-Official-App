// La salle d'un cours montee sur moteur et ports fictifs, pour les tests et les
// captures de la direction. Aucune personne reelle.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/tc_observation/port_visite_observation.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../../teaching_core/e/faux/faux_classe.dart';
import '../admin_planning/session_direction.dart';
import 'faux_cours.dart';

class FauxGestesDirection implements PortGestesSalle {
  final List<(String, GesteSalle)> faits = <(String, GesteSalle)>[];

  @override
  Future<bool> appliquer(
    String seanceId,
    String eleveId,
    GesteSalle geste,
  ) async {
    faits.add((eleveId, geste));
    return true;
  }

  @override
  Future<List<EleveSorti>> sortis(String seanceId) async =>
      const <EleveSorti>[];

  @override
  Future<void> terminerRecitation(String seanceId, {String? eleveId}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AccesSalle accesDirection(String role) => AccesSalle(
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
    peutModerer: role == 'teacher',
    peutIntervenir: true,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle personneDeLaSalle(
  String identite,
  String nom,
  String role, {
  bool local = false,
}) => ParticipantSalle(
  identite: identite,
  nom: nom,
  role: role,
  estLocal: local,
  micro: !local,
  camera: false,
  parle: false,
  qualite: QualiteLien.bonne,
);

typedef MondeSalle = ({
  FauxCoursDirect port,
  FausseVisite visite,
  FauxServiceVideo video,
  FauxMoteurSalle moteur,
  FauxGestesDirection gestes,
});

Future<void> laisser(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<MondeSalle> monterSalleDirection(
  WidgetTester tester, {
  CoursDirect? cours,
  String jeton = 'admin_visible',
  AppRole role = AppRole.admin,
  FauxServiceVideo? video,
  Size taille = const Size(1280, 800),
  double echelle = 1,
  bool enseignant = true,
  List<Override> surcharges = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final MondeSalle m = (
    port: FauxCoursDirect(cours: <CoursDirect>[cours ?? coursFictif()]),
    visite: FausseVisite(),
    video: video ?? FauxServiceVideo(acces0: accesDirection(jeton)),
    moteur: FauxMoteurSalle(),
    gestes: FauxGestesDirection(),
  );
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.salle,
      echelle: echelle,
      surcharges: <Override>[
        portCoursDirectProvider.overrideWithValue(m.port),
        portVisiteObservationProvider.overrideWithValue(m.visite),
        portGestesSalleProvider.overrideWithValue(m.gestes),
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            SessionState(
              resolue: true,
              role: role,
              profileId: 'moi',
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        // Le routeur n'ouvre la salle qu'une fois la session lue.
        sessionProvider.overrideWith(() => SessionPlanning(role)),
        // Aucun micro sur cette machine.
        servicePreVolProvider.overrideWithValue(
          FauxServicePreVol(microDisponible: role != AppRole.admin),
        ),
        essaiMaterielProvider.overrideWithValue(FauxEssaiMateriel()),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        serviceVideoProvider.overrideWithValue(m.video),
        moteurSalleProvider.overrideWithValue(m.moteur),
        servicePresenceProvider.overrideWithValue(FauxServicePresence()),
        portAnnonceObservationEnfantProvider.overrideWithValue(
          FauxAnnonceObservationEnfant(observe: false),
        ),
        portAnnonceObservationProvider.overrideWithValue(
          FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
        ),
        serviceEnseignantProvider.overrideWithValue(FauxServiceEnseignant()),
        ...surcharges,
      ],
      routes: <RouteBase>[
        GoRoute(
          path: Routes.salle,
          builder: (BuildContext _, GoRouterState _) => SallePage(
            seanceId: 's-1',
            groupeId: 'g-s-1',
            verifierAvantEntree: role == AppRole.admin,
            retour: '/origine',
          ),
        ),
        GoRoute(
          path: '/origine',
          builder: (BuildContext _, GoRouterState _) => const Text('origine'),
        ),
      ],
    ),
  );
  await laisser(tester);
  if (m.moteur.entrees.isNotEmpty) {
    m.moteur.publier(<ParticipantSalle>[
      personneDeLaSalle('moi', 'Direction', jeton, local: true),
      if (enseignant) personneDeLaSalle('e-a', 'Idris A.', 'teacher'),
      personneDeLaSalle('l-1', 'Salim B.', 'student'),
    ]);
    await laisser(tester);
  }
  return m;
}

Finder cle(String cle) => find.byKey(ValueKey<String>(cle));

Future<void> appuyer(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.tap(cible);
  await laisser(tester);
}

CoursDirect coursSansEnseignant() =>
    coursFictif(present: false, personneDepuisMinute: 5, peutDonner: true);
