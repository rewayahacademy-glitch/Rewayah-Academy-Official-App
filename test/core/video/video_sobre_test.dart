// VIDEO-SOBRE (directeur, 30/11 et 03/12/2026,
// `docs/current/DECISION-VIDEO-SOBRE-2026-11-30.md`) : LA politique video de
// la salle, cas par cas.
//
// Chaque cas est prouve a la frontiere du SDK : une piste que personne ne
// doit recevoir est DESABONNEE (`desabonner`, qui envoie au serveur
// `UpdateSubscription(subscribe: false)` dans le moteur), une camera coupee
// l'est par `regler(allumee: false)` (la capture s'arrete). Le son n'est
// jamais touche.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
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

  /// La couche recue : haute par defaut, comme dans le SDK.
  @override
  QualiteVideoRecue qualite = QualiteVideoRecue.haute;

  /// Le nombre de couches demandees au serveur.
  int reglages = 0;

  @override
  Future<void> abonner() async => abonnee = true;

  @override
  Future<void> desabonner() async {
    desabonnements++;
    abonnee = false;
  }

  @override
  Future<void> reglerQualite(QualiteVideoRecue q) async {
    reglages++;
    qualite = q;
  }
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
        if (p.estVideo && p.abonnee) p.identite: p.qualite,
    };

void _sonIntact(List<_Piste> pistes) {
  for (final _Piste p in pistes.where((_Piste p) => !p.estVideo)) {
    expect(p.abonnee, isTrue, reason: 'son de ${p.identite} coupe');
    expect(p.desabonnements, 0);
    expect(p.reglages, 0);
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
/// Une camera que le navigateur refuse de rouvrir, a la demande.
class _CameraQuiRefuse implements CameraLocale {
  @override
  bool allumee = true;

  bool refuse = false;

  @override
  Future<void> regler({required bool allumee}) async {
    if (allumee && refuse) throw StateError('permission redemandee');
    this.allumee = allumee;
  }
}

/// Un lecteur qui compte ses naissances et ses dessins.
class _Lecteur extends StatefulWidget {
  const _Lecteur({required this.compte, super.key});

  final ({int naissances, int dessins}) Function(bool naissance) compte;

  @override
  State<_Lecteur> createState() => _LecteurEtat();
}

class _LecteurEtat extends State<_Lecteur> {
  @override
  void initState() {
    super.initState();
    widget.compte(true);
  }

  @override
  Widget build(BuildContext context) {
    widget.compte(false);
    return const SizedBox.expand();
  }
}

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

  group(
    'la camera rendue apres une reconnexion complete (PR 804, point 2)',
    () {
      test('la coupure finit pendant que la salle se rouvre : la coupure est '
          'levee, et la reprise rendra la camera', () async {
        final PiloteCameraSobre pilote = PiloteCameraSobre();
        final _Camera avant = _Camera();
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: true,
          horsEcran: false,
          camera: avant,
        );
        expect(pilote.raison, RaisonCoupureCamera.partage);
        // Plus de salle (reprise complete en cours), le partage est fini.
        expect(
          await pilote.appliquer(
            roleLocal: 'teacher',
            partage: false,
            horsEcran: false,
            camera: null,
          ),
          IssueCameraSobre.renduePlusTard,
        );
        expect(pilote.coupeeAuto, isFalse);
        expect(pilote.raison, isNull);
      });

      test('la coupure tient encore sans salle : rien n\'est leve ; la salle '
          'neuve, partage fini, rend la camera', () async {
        final PiloteCameraSobre pilote = PiloteCameraSobre();
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: true,
          camera: _Camera(),
        );
        expect(
          await pilote.appliquer(
            roleLocal: 'teacher',
            partage: false,
            horsEcran: true,
            camera: null,
          ),
          IssueCameraSobre.rien,
        );
        expect(pilote.coupeeAuto, isTrue);
        // La salle neuve : sa camera est fermee, la coupure est finie.
        final _Camera neuve = _Camera(allumee: false);
        expect(
          await pilote.appliquer(
            roleLocal: 'teacher',
            partage: false,
            horsEcran: false,
            camera: neuve,
          ),
          IssueCameraSobre.rendue,
        );
        expect(neuve.appels, <bool>[true]);
        expect(pilote.raison, isNull);
      });
    },
  );

  group('la file et le lien (PR 804, points 1 et 4)', () {
    test('deux applications ne se croisent jamais', () async {
      final List<String> journal = <String>[];
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: () async {},
      );
      Future<void> tache(String nom) async {
        journal.add('debut $nom');
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        journal.add('fin $nom');
      }

      await Future.wait(<Future<void>>[
        c.faire(() => tache('a')),
        c.faire(() => tache('b')),
        c.faire(() => tache('c')),
      ]);
      expect(journal, <String>[
        'debut a',
        'fin a',
        'debut b',
        'fin b',
        'debut c',
        'fin c',
      ]);
    });

    test('une tache en echec ne bloque pas la file', () async {
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: () async {},
      );
      bool suivante = false;
      // L'erreur est captee : elle ne remonte pas, la file continue.
      await c.faire(() async => throw StateError('camera refusee'));
      await c.faire(() async => suivante = true);
      expect(suivante, isTrue);
    });

    testWidgets('une tache qui ne finit jamais garde la file 30 s au plus, '
        'puis la file continue', (WidgetTester tester) async {
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: () async {},
      );
      bool suivante = false;
      unawaited(c.faire(() => Completer<void>().future));
      unawaited(c.faire(() async => suivante = true));
      await tester.pump(const Duration(seconds: 9));
      // Le delai de 8 s n'annule pas la tache : rien ne la croise.
      expect(suivante, isFalse);
      await tester.pump(const Duration(seconds: 20));
      expect(suivante, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(suivante, isTrue);
    });

    testWidgets('une tache finie a 12 s, la scene changee a 9 s : rien ne se '
        'croise, et l\'etat final suit la scene', (WidgetTester tester) async {
      // La camera : une rouverture lente (permission) qui finit a 12 s.
      bool partage = false;
      bool camera = false;
      int enCours = 0;
      int croisements = 0;
      Future<void> appliquer({Duration? duree}) async {
        enCours++;
        if (enCours > 1) croisements++;
        final bool voulue = !partage;
        if (duree != null) await Future<void>.delayed(duree);
        camera = voulue;
        enCours--;
      }

      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: appliquer,
      );
      unawaited(c.faire(() => appliquer(duree: const Duration(seconds: 12))));
      await tester.pump(const Duration(seconds: 9));
      // La scene change : partage, la camera doit etre coupee.
      partage = true;
      unawaited(c.faire(appliquer));
      await tester.pump(const Duration(seconds: 2));
      expect(camera, isFalse, reason: 'la lente n\'a pas fini');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump();
      // La lente a rouvert a 12 s, puis la file a relu la scene.
      expect(camera, isFalse);
      expect(croisements, 0);
    });

    testWidgets('une camera qui echoue toujours a 10 s, sans changement de '
        'scene : aucune relecture, aucune boucle', (WidgetTester tester) async {
      int essais = 0;
      Future<void> appliquer() async {
        essais++;
        await Future<void>.delayed(const Duration(seconds: 10));
        throw StateError('NotReadableError');
      }

      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: appliquer,
      );
      unawaited(c.faire(appliquer));
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(seconds: 10));
      }
      expect(essais, 1);
    });

    testWidgets('la scene change pendant une tache longue : une seule '
        'relecture', (WidgetTester tester) async {
      int lectures = 0;
      Future<void> appliquer({Duration duree = Duration.zero}) async {
        lectures++;
        await Future<void>.delayed(duree);
      }

      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: appliquer,
      );
      unawaited(c.faire(() => appliquer(duree: const Duration(seconds: 10))));
      await tester.pump(const Duration(seconds: 5));
      // La scene change et son application attend la fin de la longue.
      c.changement();
      unawaited(c.faire(appliquer));
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 30));
      expect(lectures, 2, reason: 'la longue, puis une seule relecture');

      // Un changement du lien seul (aucune tache posee) : une relecture.
      lectures = 0;
      unawaited(c.faire(() => appliquer(duree: const Duration(seconds: 10))));
      await tester.pump(const Duration(seconds: 5));
      c.changement();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 30));
      expect(lectures, 2);
    });

    testWidgets('une voix qui leve : la politique est appliquee quand meme', (
      WidgetTester tester,
    ) async {
      int toutes = 0;
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: () async => toutes++,
      );
      await c.voixDAbord(() async => throw StateError('NotAllowedError'));
      expect(toutes, 1);
    });

    testWidgets('une voix qui ne finit jamais : apres 8 s, la politique est '
        'appliquee', (WidgetTester tester) async {
      int toutes = 0;
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: () async => toutes++,
      );
      unawaited(c.voixDAbord(() => Completer<void>().future));
      await tester.pump(const Duration(seconds: 7));
      expect(toutes, 0);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(toutes, 1);
    });

    test('deux reprises de la voix entrelacees : rien ne passe avant la fin '
        'des deux, et une seule application', () async {
      final List<String> journal = <String>[];
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => true,
        appliquerTout: () async => journal.add('tout'),
      );
      final Completer<void> premiere = Completer<void>();
      final Completer<void> seconde = Completer<void>();
      final Future<void> a = c.voixDAbord(() => premiere.future);
      final Future<void> b = c.voixDAbord(() => seconde.future);
      unawaited(c.faire(() async => journal.add('camera')));
      unawaited(c.lienRouvert());
      premiere.complete();
      await a;
      await Future<void>.delayed(Duration.zero);
      expect(journal, isEmpty, reason: 'la seconde voix tourne encore');
      seconde.complete();
      await b;
      expect(journal, <String>['tout']);
    });

    test('reprise sans geste, camera coupee par le pilote, micro voulu : le '
        'micro d\'abord, la camera ensuite', () async {
      // Le chemin de `_connecterSansGeste` : `retabli` est pose (le lien se
      // rouvre, une application attendait), puis la voix (son, micro), et
      // seulement apres, la camera rendue par le pilote.
      final List<String> journal = <String>[];
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _Camera camera = _Camera();
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: false,
        horsEcran: true,
        camera: camera,
      );
      expect(pilote.coupeeAuto, isTrue);
      camera.appels.clear();
      bool ouvert = false;
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => ouvert,
        appliquerTout: () async {
          final IssueCameraSobre issue = await pilote.appliquer(
            roleLocal: 'teacher',
            partage: false,
            horsEcran: false,
            camera: camera,
          );
          if (issue == IssueCameraSobre.rendue) journal.add('camera');
        },
      );
      // Pendant la reconnexion : retenue.
      await c.faire(c.appliquerTout);
      expect(c.enAttente, isTrue);
      await c.voixDAbord(() async {
        ouvert = true;
        // `_poser(retabli)` : le lien rouvert ne passe pas avant la voix.
        unawaited(c.lienRouvert());
        // Une camera publiee pendant ce temps ne passe pas non plus.
        unawaited(c.faire(c.appliquerTout));
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        journal.add('son');
        await Future<void>.delayed(Duration.zero);
        journal.add('micro');
      });
      expect(journal, <String>['son', 'micro', 'camera']);
      expect(camera.appels, <bool>[true]);
    });

    test('pendant une reconnexion, ni camera ni abonnements ; tout passe au '
        'retour du lien', () async {
      bool ouvert = false;
      int toutes = 0;
      int touches = 0;
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => ouvert,
        appliquerTout: () async => toutes++,
      );
      await c.faire(() async => touches++);
      await c.faire(() async => touches++);
      expect(touches, 0);
      expect(c.enAttente, isTrue);
      ouvert = true;
      await c.lienRouvert();
      expect(toutes, 1);
      expect(c.enAttente, isFalse);
      // Rien n'attendait plus : un second retour du lien ne refait rien.
      await c.lienRouvert();
      expect(toutes, 1);
    });

    test(
      'retour au premier plan : la voix d\'abord, la video ensuite',
      () async {
        final List<String> journal = <String>[];
        final Completer<void> voix = Completer<void>();
        final CoordinationSobre c = CoordinationSobre(
          lienOuvert: () => true,
          appliquerTout: () async => journal.add('video'),
        );
        final Future<void> retour = c.auRetour(() {
          journal.add('voix lancee');
          return voix.future;
        });
        // La voix part tout de suite, sans attendre la video.
        expect(journal, <String>['voix lancee']);
        await Future<void>.delayed(Duration.zero);
        expect(journal, <String>['voix lancee']);
        voix.complete();
        await retour;
        expect(journal, <String>['voix lancee', 'video']);
      },
    );

    test('retour au premier plan pendant une reconnexion : la voix reprend, '
        'la video attend le lien', () async {
      bool ouvert = false;
      final List<String> journal = <String>[];
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => ouvert,
        appliquerTout: () async => journal.add('video'),
      );
      await c.auRetour(() async => journal.add('voix'));
      expect(journal, <String>['voix']);
      ouvert = true;
      await c.lienRouvert();
      expect(journal, <String>['voix', 'video']);
    });

    test('un refus de rouvrir garde la coupure : la prochaine application '
        'reessaie', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _CameraQuiRefuse camera = _CameraQuiRefuse();
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: true,
        horsEcran: false,
        camera: camera,
      );
      camera.refuse = true;
      await expectLater(
        pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
          camera: camera,
        ),
        throwsStateError,
      );
      expect(pilote.coupeeAuto, isTrue);
      camera.refuse = false;
      expect(
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
          camera: camera,
        ),
        IssueCameraSobre.rendue,
      );
      expect(pilote.coupeeAuto, isFalse);
      expect(camera.allumee, isTrue);
    });

    test('la sortie oublie ce qui attendait', () async {
      final CoordinationSobre c = CoordinationSobre(
        lienOuvert: () => false,
        appliquerTout: () async {},
      );
      await c.faire(() async {});
      c.remettre();
      expect(c.enAttente, isFalse);
    });
  });

  group('le moteur (PR 804, points 3 et 5)', () {
    test('basse demande la couche LOW du SDK, haute la couche HIGH', () {
      expect(qualiteSdk(QualiteVideoRecue.basse), lk.VideoQuality.LOW);
      expect(qualiteSdk(QualiteVideoRecue.haute), lk.VideoQuality.HIGH);
      expect(qualiteDuSdk(lk.VideoQuality.LOW), QualiteVideoRecue.basse);
      expect(qualiteDuSdk(lk.VideoQuality.HIGH), QualiteVideoRecue.haute);
      expect(qualiteDuSdk(lk.VideoQuality.MEDIUM), QualiteVideoRecue.haute);
    });

    test('la scene posee est tenue, et la sortie de la salle la remet a '
        'l\'ordinaire', () async {
      final LiveKitSessionProvider moteur = LiveKitSessionProvider();
      expect(moteur, isA<VideoSobreDeLaSalle>());
      const SceneVideo partage = SceneVideo(
        partage: true,
        vignettesSeulement: true,
      );
      moteur.reglerSceneVideo(partage);
      expect(moteur.sceneVideo, partage);
      await moteur.quitter();
      expect(moteur.sceneVideo, SceneVideo.ordinaire);
      expect(moteur.raisonCoupureCamera, isNull);
    });

    test('sans salle, premier plan et arriere-plan ne touchent rien', () async {
      final LiveKitSessionProvider moteur = LiveKitSessionProvider();
      moteur
        ..premierPlan(visible: false)
        ..premierPlan(visible: true);
      await Future<void>.delayed(Duration.zero);
      expect(moteur.raisonCoupureCamera, isNull);
      expect(moteur.sceneVideo, SceneVideo.ordinaire);
    });
  });

  group('le rendu video garde (revue de la PR 806)', () {
    test('deux appels pour la meme piste rendent le meme widget ; une piste '
        'neuve, un rendu neuf ; le depart et la sortie oublient', () {
      final CacheRendus<Object> cache = CacheRendus<Object>();
      final Object piste = Object();
      int crees = 0;
      Widget creer() {
        crees++;
        return SizedBox.expand(key: ValueKey<int>(crees));
      }

      final Widget a = cache.rendu('e1', piste, creer);
      final Widget b = cache.rendu('e1', piste, creer);
      expect(identical(a, b), isTrue);
      expect(crees, 1);

      final Widget c = cache.rendu('e1', Object(), creer);
      expect(identical(a, c), isFalse);
      expect(crees, 2);

      cache.rendu('e2', piste, creer);
      expect(cache.taille, 2);
      cache.oublier('e1');
      expect(cache.taille, 1);
      cache.vider();
      expect(cache.taille, 0);
    });
  });

  group('le rendu garde dans le moteur et a l\'ecran (revue des PR 804 et '
      '806)', () {
    test('la sortie de la salle et la fermeture de la salle seule vident les '
        'rendus', () async {
      final LiveKitSessionProvider moteur = LiveKitSessionProvider();
      moteur.rendusGardes.rendu('e1', Object(), () => const SizedBox());
      expect(moteur.rendusGardes.taille, 1);
      await moteur.fermerSalleSeule();
      expect(moteur.rendusGardes.taille, 0);
      moteur.rendusGardes.rendu('e1', Object(), () => const SizedBox());
      await moteur.quitter();
      expect(moteur.rendusGardes.taille, 0);
    });

    testWidgets('un changement de theme ne refait ni la naissance ni le '
        'dessin du lecteur', (WidgetTester tester) async {
      final CacheRendus<Object> cache = CacheRendus<Object>();
      final Object piste = Object();
      int naissances = 0;
      int dessins = 0;
      ({int naissances, int dessins}) compter(bool naissance) {
        if (naissance) {
          naissances++;
        } else {
          dessins++;
        }
        return (naissances: naissances, dessins: dessins);
      }

      // Le meme chemin que l'ecran : chaque dessin redemande le rendu.
      Widget salle(Brightness clarte) => Directionality(
        textDirection: TextDirection.ltr,
        child: AnimatedTheme(
          data: ThemeData(brightness: clarte),
          child: Builder(
            builder: (BuildContext context) {
              Theme.of(context);
              return cache.rendu(
                'e1',
                piste,
                () => _Lecteur(
                  key: const ValueKey<String>('sid-e1'),
                  compte: compter,
                ),
              );
            },
          ),
        ),
      );

      await tester.pumpWidget(salle(Brightness.light));
      await tester.pumpWidget(salle(Brightness.dark));
      // Toute l'animation du theme : une douzaine d'images.
      for (int i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(naissances, 1);
      expect(dessins, 1);
    });
  });
}
