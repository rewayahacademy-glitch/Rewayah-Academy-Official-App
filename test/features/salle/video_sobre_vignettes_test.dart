// VIDEO-SOBRE (directeur, 30/11 et 03/12/2026, regle 7) : « support ou
// tableau a l'ecran : les vignettes montrent l'avatar ou la photo, avec le
// halo actuel de la parole, jamais la video elle-meme. »
//
// Le vrai cadre de la salle (`SceneClasse.cadreHorsGrille`, celui du ruban,
// de la vignette et de la capsule), nourri par le faux moteur du harnais qui
// a une image pour chacun : la scene video decide seule si l'image est
// montree. Le moteur, lui, se desabonne de la meme piste
// (`test/core/video/video_sobre_test.dart`).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/video/video_sobre.dart';
import 'package:rewayah_academy/core/widgets/cadre_visage.dart';
import 'package:rewayah_academy/features/salle/scene_classe.dart';
import 'package:rewayah_academy/features/salle/vue_salle.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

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
  String role, {
  bool local = false,
  bool parle = false,
}) => ParticipantSalle(
  identite: id,
  nom: id,
  role: role,
  estLocal: local,
  micro: true,
  camera: true,
  parle: parle,
  qualite: QualiteLien.bonne,
);

/// Monte les cadres de t1, e1 et e2 (e2 parle) vus par [role], sous
/// [scene] ; le faux moteur a une image pour chacun.
Future<void> _monter(
  WidgetTester tester, {
  required String role,
  required SceneVideo scene,
}) async {
  fixerVueCapture(tester, const Size(1000, 400), 1);
  final bool enseignant = role == 'teacher';
  final List<ParticipantSalle> liste = <ParticipantSalle>[
    _personne('t1', 'teacher', local: enseignant),
    _personne('e1', 'student', local: !enseignant),
    _personne('e2', 'student', parle: true),
  ];
  final VueSalle vue = VueSalle.depuis(
    materielPret: true,
    acces: _acces(role),
    etatMoteur: EtatSalle.connecte,
    participants: liste,
    qualite: QualiteLien.bonne,
  );
  final FauxMoteurSalle moteur = FauxMoteurSalle()
    ..avecImage.addAll(<String>['t1', 'e1', 'e2']);
  await tester.pumpWidget(
    hoteCapture(
      Scaffold(
        body: Row(
          children: <Widget>[
            for (final String id in <String>['t1', 'e1', 'e2'])
              SizedBox(
                width: 240,
                height: 180,
                child: SceneClasse.cadreHorsGrille(vue, id, sceneVideo: scene),
              ),
          ],
        ),
      ),
      surcharges: <Override>[moteurSalleProvider.overrideWithValue(moteur)],
    ),
  );
  await stabiliser(tester);
}

CadreVisage _cadre(WidgetTester tester, String id) => tester
    .widgetList<CadreVisage>(find.byType(CadreVisage))
    .singleWhere((CadreVisage c) => c.personneId == id);

/// L'anneau de parole (le halo) du cadre de [id].
double _anneau(WidgetTester tester, String id) => tester
    .widget<AnimatedOpacity>(
      find.descendant(
        of: find.byWidget(_cadre(tester, id)),
        matching: find.byKey(CadreVisage.cleAnneau),
      ),
    )
    .opacity;

const SceneVideo _support = SceneVideo(partage: true, vignettesSeulement: true);

void main() {
  testWidgets('enseignant, support a l\'ecran : avatar et halo des eleves, '
      'jamais leur video', (WidgetTester tester) async {
    await _monter(tester, role: 'teacher', scene: _support);
    expect(tester.takeException(), isNull);
    expect(_cadre(tester, 'e1').image, isNull);
    expect(_cadre(tester, 'e2').image, isNull);
    // e2 parle : le halo de la parole reste, sans l'image.
    expect(_cadre(tester, 'e2').parle, isTrue);
    expect(_anneau(tester, 'e2'), 1);
    expect(_anneau(tester, 'e1'), 0);
    // Sa propre image reste la sienne (sa camera, s'il l'a rallumee).
    expect(_cadre(tester, 't1').image, isNotNull);
  });

  testWidgets('enseignant, la grille des visages : les eleves en video', (
    WidgetTester tester,
  ) async {
    await _monter(tester, role: 'teacher', scene: SceneVideo.ordinaire);
    expect(_cadre(tester, 'e1').image, isNotNull);
    expect(_cadre(tester, 'e2').image, isNotNull);
  });

  testWidgets('support a l\'ecran et parole donnee a e2 : sa video seule', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      role: 'teacher',
      scene: const SceneVideo(
        partage: true,
        vignettesSeulement: true,
        paroleDonnee: 'e2',
      ),
    );
    expect(_cadre(tester, 'e2').image, isNotNull);
    expect(_cadre(tester, 'e1').image, isNull);
  });

  // L16 (regle 7 du directeur, 30/11 ; ordre du pilote du 11/12/2026) : un
  // document a l'ecran, l'eleve ne recoit la video de personne.
  testWidgets('eleve, support a l\'ecran : l\'enseignant et le camarade qui '
      'parle en avatar, le halo garde', (WidgetTester tester) async {
    await _monter(tester, role: 'student', scene: _support);
    expect(_cadre(tester, 't1').image, isNull);
    expect(_cadre(tester, 'e2').image, isNull);
    expect(_anneau(tester, 'e2'), 1);
  });
}
