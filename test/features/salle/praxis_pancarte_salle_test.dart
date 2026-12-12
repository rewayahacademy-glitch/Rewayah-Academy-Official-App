// PRAXIS-PANCARTE (directeur, 11/12/2026) : dans la vraie salle, seul,
// Praxis tient la pancarte avec la phrase de la spec de la salle (§6) ; il la
// baisse quand quelqu'un arrive (la grille est la tout de suite) ; « premier
// arrive » ne se dit plus quand quelqu'un est deja venu ; pas de pancarte sans
// phrase validee.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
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
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';
import 'package:rewayah_academy/core/widgets/grille_visages.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../../capture/outil_capture.dart'
    show chargerPolicesDuDepot, fixerVueCapture, hoteCapture;
import '../../support/harnais.dart';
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

ParticipantSalle _enseignant({required bool local}) => ParticipantSalle(
  identite: 't1',
  nom: 'Omar',
  role: 'teacher',
  estLocal: local,
  micro: true,
  camera: true,
  parle: false,
  qualite: QualiteLien.bonne,
);

const ParticipantSalle _eleve = ParticipantSalle(
  identite: 'e0',
  nom: 'Yasmine',
  role: 'student',
  estLocal: true,
  micro: true,
  camera: true,
  parle: false,
  qualite: QualiteLien.bonne,
);

/// Monte la salle, seul dedans ; rend le faux moteur.
Future<FauxMoteurSalle> _seul(
  WidgetTester tester, {
  required String role,
  required Size taille,
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, 1);
  final bool enseignant = role == 'teacher';
  final FauxMoteurSalle moteur = FauxMoteurSalle()
    ..avecImage.addAll(<String>['t1', 'e0']);
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: 's1'),
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            SessionState(
              resolue: true,
              role: enseignant ? AppRole.teacher : AppRole.student,
              profileId: enseignant ? 't1' : 'e0',
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
        serviceVideoProvider.overrideWithValue(
          FauxServiceVideo(acces0: _acces(role)),
        ),
        moteurSalleProvider.overrideWithValue(moteur),
        servicePresenceProvider.overrideWithValue(FauxServicePresence()),
        portAnnonceObservationEnfantProvider.overrideWithValue(
          FauxAnnonceObservationEnfant(observe: false),
        ),
        portAnnonceObservationProvider.overrideWithValue(
          FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
        ),
      ],
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(<ParticipantSalle>[
    if (enseignant) _enseignant(local: true) else _eleve,
  ]);
  await tester.pumpAndSettle();
  return moteur;
}

void main() {
  // Les vraies polices : la pancarte se mesure comme a l'ecran.
  setUpAll(chargerPolicesDuDepot);
  const Size telephone = Size(390, 844);
  const Size bureau = Size(1280, 800);

  testWidgets('eleve seul : premier arrive, l enseignant arrive bientot', (
    WidgetTester tester,
  ) async {
    await _seul(tester, role: 'student', taille: bureau);
    expect(find.byType(PraxisPancarte), findsOneWidget);
    expect(find.text(t.salle.pancarte.premierArrive), findsOneWidget);
    expect(find.text(t.salle.pancarte.enseignantBientot), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('enseignant seul : ses eleves ne sont pas encore en classe', (
    WidgetTester tester,
  ) async {
    for (final Size taille in <Size>[telephone, bureau]) {
      await _seul(tester, role: 'teacher', taille: taille);
      expect(find.text(t.salle.pancarte.elevesPasEncore), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('quelqu un arrive : la grille tout de suite, Praxis baisse la '
      'pancarte, puis plus de « premier arrive »', (WidgetTester tester) async {
    final FauxMoteurSalle moteur = await _seul(
      tester,
      role: 'student',
      taille: bureau,
    );
    moteur.publier(<ParticipantSalle>[_enseignant(local: false), _eleve]);
    await tester.pump();
    await tester.pump();
    // La grille est montee des maintenant ; Praxis, par-dessus, s'en va.
    expect(find.byKey(GrilleVisages.cle), findsOneWidget);
    final Iterable<PraxisPancarte> partant = tester.widgetList<PraxisPancarte>(
      find.byType(PraxisPancarte),
    );
    expect(partant, hasLength(1));
    expect(partant.single.presente, isFalse);
    await tester.pumpAndSettle();
    expect(find.byType(PraxisPancarte), findsNothing);
    // L'enseignant ressort : l'eleve est seul, mais plus le premier.
    moteur.publier(const <ParticipantSalle>[_eleve]);
    await tester.pumpAndSettle();
    expect(find.text(t.salle.pancarte.enseignantBientot), findsOneWidget);
    expect(find.text(t.salle.pancarte.premierArrive), findsNothing);
  });

  testWidgets('reduire les animations : Praxis part d un coup', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final FauxMoteurSalle moteur = await _seul(
      tester,
      role: 'student',
      taille: bureau,
    );
    expect(find.byType(PraxisPancarte), findsOneWidget);
    moteur.publier(<ParticipantSalle>[_enseignant(local: false), _eleve]);
    await tester.pump();
    await tester.pump();
    expect(find.byType(PraxisPancarte), findsNothing);
  });
}
