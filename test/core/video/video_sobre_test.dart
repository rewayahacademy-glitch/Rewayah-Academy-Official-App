// VIDEO-SOBRE (directeur, 30/11 et 03/12/2026,
// `docs/current/DECISION-VIDEO-SOBRE-2026-11-30.md`) : LA politique video de
// la salle, cas par cas.
//
// Chaque cas est prouve a la frontiere du SDK : une piste que personne ne
// doit recevoir est DESABONNEE (`desabonner`, qui envoie au serveur
// `UpdateSubscription(subscribe: false)` dans le moteur), une camera coupee
// l'est par `regler(allumee: false)` (la capture s'arrete). Le son n'est
// jamais touche.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/video_camarades.dart';
import 'package:rewayah_academy/core/video/video_sobre.dart';

class _Piste implements PisteDistante {
  _Piste(this.identite, this.role, {this.estVideo = true});

  @override
  final String identite;

  @override
  final String role;

  @override
  final bool estVideo;

  @override
  bool abonnee = true;

  int desabonnements = 0;
  QualiteVideoRecue? qualite;

  @override
  Future<void> abonner() async => abonnee = true;

  @override
  Future<void> desabonner() async {
    desabonnements++;
    abonnee = false;
  }

  @override
  Future<void> reglerQualite(QualiteVideoRecue q) async => qualite = q;
}

/// L'enseignant t1 et six eleves e1 a e6, chacun camera et micro.
List<_Piste> _salle() => <_Piste>[
  _Piste('t1', 'teacher'),
  _Piste('t1', 'teacher', estVideo: false),
  for (int i = 1; i <= 6; i++) ...<_Piste>[
    _Piste('e$i', 'student'),
    _Piste('e$i', 'student', estVideo: false),
  ],
];

/// Les videos recues, avec leur couche.
Map<String, QualiteVideoRecue> _recues(List<_Piste> pistes) =>
    <String, QualiteVideoRecue>{
      for (final _Piste p in pistes)
        if (p.estVideo && p.abonnee) p.identite: p.qualite!,
    };

void _sonIntact(List<_Piste> pistes) {
  for (final _Piste p in pistes.where((_Piste p) => !p.estVideo)) {
    expect(p.abonnee, isTrue, reason: 'son de ${p.identite} coupe');
    expect(p.desabonnements, 0);
    expect(p.qualite, isNull);
  }
}

/// Aligne la salle vue de [roleLocal] (identite [moi] retiree), comme le
/// moteur : [scene], le [recitant] du serveur, le [plafond] du repli.
Future<List<_Piste>> _vue(
  String roleLocal, {
  String moi = '',
  SceneVideo scene = SceneVideo.ordinaire,
  String? recitant,
  bool arrierePlan = false,
  QualiteVideoRecue plafond = QualiteVideoRecue.haute,
}) async {
  final List<_Piste> pistes = _salle()
      .where((_Piste p) => p.identite != moi)
      .toList();
  await accorderAbonnementsVideo(
    qualite: (PisteDistante p) => qualiteVideoRecue(
      roleLocal: roleLocal,
      roleDistant: p.role,
      identite: p.identite,
      parole: aLaParole(recitant: recitant, paroleDonnee: scene.paroleDonnee),
      vignettesSeulement: scene.vignettesSeulement,
      horsEcran: arrierePlan || !scene.salleAffichee,
      plafond: plafond,
    ),
    pistes: pistes,
  );
  _sonIntact(pistes);
  return pistes;
}

const QualiteVideoRecue _h = QualiteVideoRecue.haute;
const QualiteVideoRecue _b = QualiteVideoRecue.basse;

/// Une fausse camera locale.
class _Camera implements CameraLocale {
  _Camera({this.allumee = true});

  @override
  bool allumee;

  final List<bool> appels = <bool>[];

  @override
  Future<void> regler({required bool allumee}) async {
    appels.add(allumee);
    this.allumee = allumee;
  }
}

void main() {
  group('qui recoit quelle video', () {
    test('rien de special : l\'eleve voit l\'enseignant ; l\'enseignant voit '
        'les eleves en couche basse', () async {
      final List<_Piste> eleve = await _vue('student', moi: 'e1');
      expect(_recues(eleve), <String, QualiteVideoRecue>{'t1': _h});
      expect(
        eleve.where((_Piste p) => p.estVideo && !p.abonnee),
        hasLength(5),
        reason: 'les cinq camarades sont desabonnes',
      );

      final List<_Piste> enseignant = await _vue('teacher', moi: 't1');
      expect(_recues(enseignant), <String, QualiteVideoRecue>{
        for (int i = 1; i <= 6; i++) 'e$i': _b,
      });
    });

    test('support partage a l\'ecran : vignettes seulement, aucune video '
        'd\'eleve recue, chez l\'enseignant comme chez l\'eleve', () async {
      const SceneVideo partage = SceneVideo(
        partage: true,
        vignettesSeulement: true,
      );
      final List<_Piste> enseignant = await _vue(
        'teacher',
        moi: 't1',
        scene: partage,
      );
      expect(_recues(enseignant), isEmpty);
      expect(
        enseignant.where((_Piste p) => p.estVideo && p.desabonnements == 1),
        hasLength(6),
      );
      final List<_Piste> eleve = await _vue(
        'student',
        moi: 'e1',
        scene: partage,
      );
      // L'enseignant a coupe sa camera (pilote) ; s'il la rallume, elle est
      // recue : c'est son choix.
      expect(_recues(eleve), <String, QualiteVideoRecue>{'t1': _h});
    });

    test('support partage, mais la grille des visages demandee a l\'ecran : '
        'l\'enseignant revoit les eleves en couche basse', () async {
      final List<_Piste> enseignant = await _vue(
        'teacher',
        moi: 't1',
        scene: const SceneVideo(partage: true),
      );
      expect(_recues(enseignant).values.toSet(), <QualiteVideoRecue>{_b});
      expect(_recues(enseignant), hasLength(6));
    });

    test('tableau blanc : comme le support (la scene ne distingue pas)', () {
      // Le tableau ouvert est une forme du partage (`salle_page.dart` :
      // `partage = presentee != null || tableau`).
      expect(
        qualiteVideoRecue(
          roleLocal: 'teacher',
          roleDistant: 'student',
          identite: 'e2',
          parole: null,
          vignettesSeulement: true,
        ),
        QualiteVideoRecue.aucune,
      );
    });

    test('faire reciter : seule la video du recitant (et de l\'enseignant), '
        'chez tous, support a l\'ecran ou non', () async {
      for (final SceneVideo scene in const <SceneVideo>[
        SceneVideo.ordinaire,
        SceneVideo(partage: true, vignettesSeulement: true),
      ]) {
        final List<_Piste> enseignant = await _vue(
          'teacher',
          moi: 't1',
          scene: scene,
          recitant: 'e3',
        );
        expect(_recues(enseignant), <String, QualiteVideoRecue>{'e3': _h});
        final List<_Piste> eleve = await _vue(
          'student',
          moi: 'e1',
          scene: scene,
          recitant: 'e3',
        );
        expect(_recues(eleve), <String, QualiteVideoRecue>{'t1': _h, 'e3': _h});
        final List<_Piste> tuteur = await _vue(
          'guardian_observer',
          scene: scene,
          recitant: 'e3',
        );
        expect(_recues(tuteur), <String, QualiteVideoRecue>{
          't1': _h,
          'e3': _h,
        });
      }
    });

    test(
      'main levee acceptee (parole donnee) : comme une recitation',
      () async {
        const SceneVideo parole = SceneVideo(paroleDonnee: 'e4');
        final List<_Piste> enseignant = await _vue(
          'teacher',
          moi: 't1',
          scene: parole,
        );
        expect(_recues(enseignant), <String, QualiteVideoRecue>{'e4': _h});
        final List<_Piste> eleve = await _vue(
          'student',
          moi: 'e1',
          scene: parole,
        );
        expect(_recues(eleve), <String, QualiteVideoRecue>{'t1': _h, 'e4': _h});
      },
    );

    test('la recitation du serveur passe avant la parole donnee', () {
      expect(aLaParole(recitant: 'e2', paroleDonnee: 'e4'), 'e2');
      expect(aLaParole(recitant: ' ', paroleDonnee: 'e4'), 'e4');
      expect(aLaParole(recitant: null, paroleDonnee: ''), isNull);
    });

    test('application en arriere-plan ou autre ecran : aucune video recue, '
        'le son reste', () async {
      final List<_Piste> cache = await _vue(
        'teacher',
        moi: 't1',
        arrierePlan: true,
        recitant: 'e2',
      );
      expect(_recues(cache), isEmpty);
      final List<_Piste> ailleurs = await _vue(
        'student',
        moi: 'e1',
        scene: const SceneVideo(salleAffichee: false),
      );
      expect(_recues(ailleurs), isEmpty);
    });

    test(
      'le repli du reseau plafonne : couche basse, puis plus rien',
      () async {
        final List<_Piste> mediocre = await _vue(
          'student',
          moi: 'e1',
          recitant: 'e2',
          plafond: _b,
        );
        expect(_recues(mediocre), <String, QualiteVideoRecue>{
          't1': _b,
          'e2': _b,
        });
        final List<_Piste> perdu = await _vue(
          'student',
          moi: 'e1',
          plafond: QualiteVideoRecue.aucune,
        );
        expect(_recues(perdu), isEmpty);
      },
    );

    test('l\'ecran lit la meme regle (videoRecue)', () {
      expect(
        videoRecue(
          regardEleve: false,
          local: false,
          roleDistant: 'student',
          identite: 'e2',
          recitant: null,
          scene: const SceneVideo(partage: true, vignettesSeulement: true),
        ),
        isFalse,
      );
      expect(
        videoRecue(
          regardEleve: false,
          local: false,
          roleDistant: 'student',
          identite: 'e2',
          recitant: null,
          scene: const SceneVideo(paroleDonnee: 'e2', vignettesSeulement: true),
        ),
        isTrue,
      );
      // Sa propre image reste toujours la sienne.
      expect(
        videoRecue(
          regardEleve: true,
          local: true,
          roleDistant: 'student',
          identite: 'e1',
          recitant: null,
          scene: const SceneVideo(partage: true, vignettesSeulement: true),
        ),
        isTrue,
      );
    });
  });

  group('la camera locale', () {
    test('la regle', () {
      expect(
        coupureCamera(roleLocal: 'teacher', partage: false, horsEcran: false),
        isNull,
      );
      expect(
        coupureCamera(roleLocal: 'teacher', partage: true, horsEcran: false),
        RaisonCoupureCamera.partage,
      );
      expect(
        coupureCamera(
          roleLocal: 'teacher',
          partage: true,
          horsEcran: false,
          rallumeeParGeste: true,
        ),
        isNull,
      );
      // L'eleve qui ne parle pas garde sa camera (arbitrage du 03/12).
      expect(
        coupureCamera(roleLocal: 'student', partage: true, horsEcran: false),
        isNull,
      );
      for (final String role in <String>['teacher', 'student']) {
        expect(
          coupureCamera(roleLocal: role, partage: false, horsEcran: true),
          RaisonCoupureCamera.horsEcran,
        );
      }
    });

    test('support partage : la camera de l\'enseignant s\'eteint, puis se '
        'rallume a la fin du partage', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _Camera camera = _Camera();
      expect(
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: true,
          horsEcran: false,
          camera: camera,
        ),
        IssueCameraSobre.coupee,
      );
      expect(camera.allumee, isFalse);
      expect(pilote.raison, RaisonCoupureCamera.partage);
      // La meme scene, redite : rien ne bouge.
      expect(
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: true,
          horsEcran: false,
          camera: camera,
        ),
        IssueCameraSobre.rien,
      );
      expect(
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
          camera: camera,
        ),
        IssueCameraSobre.rendue,
      );
      expect(camera.allumee, isTrue);
      expect(camera.appels, <bool>[false, true]);
      expect(pilote.raison, isNull);
    });

    test(
      'l\'enseignant rallume sa camera pendant le partage : elle reste '
      'allumee jusqu\'a la fin de ce partage, puis le suivant la coupe',
      () async {
        final PiloteCameraSobre pilote = PiloteCameraSobre();
        final _Camera camera = _Camera();
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: true,
          horsEcran: false,
          camera: camera,
        );
        // Son geste (le moteur l'appelle depuis `reglerCamera`).
        pilote.geste(allumee: true, partage: true);
        camera.allumee = true;
        expect(pilote.raison, isNull);
        expect(
          await pilote.appliquer(
            roleLocal: 'teacher',
            partage: true,
            horsEcran: false,
            camera: camera,
          ),
          IssueCameraSobre.rien,
        );
        expect(camera.allumee, isTrue);
        // Fin du partage, puis un nouveau partage : coupee a nouveau.
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
          camera: camera,
        );
        expect(
          await pilote.appliquer(
            roleLocal: 'teacher',
            partage: true,
            horsEcran: false,
            camera: camera,
          ),
          IssueCameraSobre.coupee,
        );
        expect(camera.allumee, isFalse);
      },
    );

    test('une camera fermee par la personne n\'est jamais rallumee', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _Camera camera = _Camera(allumee: false);
      for (final bool partage in <bool>[true, false]) {
        expect(
          await pilote.appliquer(
            roleLocal: 'teacher',
            partage: partage,
            horsEcran: false,
            camera: camera,
          ),
          IssueCameraSobre.rien,
        );
      }
      expect(camera.appels, isEmpty);
      // Coupee par le pilote, puis eteinte par l'enseignant : elle reste
      // eteinte a la fin du partage.
      camera.allumee = true;
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: true,
        horsEcran: false,
        camera: camera,
      );
      pilote.geste(allumee: false, partage: true);
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: false,
        horsEcran: false,
        camera: camera,
      );
      expect(camera.allumee, isFalse);
    });

    test('arriere-plan : la camera de l\'eleve s\'arrete et revient au '
        'retour', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _Camera camera = _Camera();
      expect(
        await pilote.appliquer(
          roleLocal: 'student',
          partage: false,
          horsEcran: true,
          camera: camera,
        ),
        IssueCameraSobre.coupee,
      );
      expect(camera.allumee, isFalse);
      expect(pilote.raison, RaisonCoupureCamera.horsEcran);
      expect(
        await pilote.appliquer(
          roleLocal: 'student',
          partage: false,
          horsEcran: false,
          camera: camera,
        ),
        IssueCameraSobre.rendue,
      );
      expect(camera.allumee, isTrue);
    });

    test('arriere-plan pendant un partage : au retour, la camera de '
        'l\'enseignant reste coupee pour le partage', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _Camera camera = _Camera();
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: true,
        horsEcran: true,
        camera: camera,
      );
      expect(pilote.raison, RaisonCoupureCamera.horsEcran);
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: true,
        horsEcran: false,
        camera: camera,
      );
      expect(camera.allumee, isFalse);
      expect(pilote.raison, RaisonCoupureCamera.partage);
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: false,
        horsEcran: false,
        camera: camera,
      );
      expect(camera.allumee, isTrue);
    });

    test('fin de coupure en « audio seul » ou pendant un repli : rendue plus '
        'tard par le moteur, jamais ici', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _Camera camera = _Camera();
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: true,
        horsEcran: false,
        camera: camera,
      );
      expect(
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
          camera: camera,
          reouverturePermise: false,
        ),
        IssueCameraSobre.renduePlusTard,
      );
      expect(camera.allumee, isFalse);
      expect(pilote.coupeeAuto, isFalse);
    });

    test('le repli voulait rouvrir pendant un partage : refuse, et le pilote '
        'la rendra', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      expect(
        pilote.rouvertureVoulue(
          roleLocal: 'teacher',
          partage: true,
          horsEcran: false,
        ),
        isFalse,
      );
      expect(pilote.coupeeAuto, isTrue);
      final _Camera camera = _Camera(allumee: false);
      expect(
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
          camera: camera,
        ),
        IssueCameraSobre.rendue,
      );
      expect(camera.allumee, isTrue);
      expect(
        PiloteCameraSobre().rouvertureVoulue(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
        ),
        isTrue,
      );
    });

    test('la sortie oublie tout', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: true,
        horsEcran: false,
        camera: _Camera(),
      );
      pilote.remettre();
      expect(pilote.coupeeAuto, isFalse);
      expect(pilote.raison, isNull);
      expect(pilote.rallumeePendantPartage, isFalse);
    });
  });
}
