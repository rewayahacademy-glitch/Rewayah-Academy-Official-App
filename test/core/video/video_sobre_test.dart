// LA politique video de la salle, cas par cas.
//
// Chaque cas est prouve a la frontiere du SDK : une piste que personne ne doit
// recevoir est DESABONNEE (`desabonner`, qui envoie au serveur
// `UpdateSubscription(subscribe: false)` dans le moteur), une camera coupee
// l'est par `mettreEnSourdine` (plus aucune image ne part, la capture continue
// : la reprise ne redemande jamais la camera). Le son n'est jamais touche.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/video_camarades.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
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

/// Une camera que le navigateur refuse de rouvrir, a la demande.
class _CameraQuiRefuse implements CameraLocale {
  @override
  bool allumee = true;

  bool refuse = false;

  int reprises = 0;

  @override
  Future<void> mettreEnSourdine() async => allumee = false;

  @override
  Future<void> arreterCapture() async {}

  @override
  Future<void> eteindre() async => allumee = false;

  @override
  Future<void> reprendre() async {
    reprises++;
    if (refuse) throw StateError('NotAllowedError');
    allumee = true;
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

/// Une fausse camera locale, comme le SDK : la sourdine garde la capture ;
/// la reprise ne refait un `getUserMedia` que si la capture est arretee.
class _Camera implements CameraLocale {
  _Camera({this.allumee = true}) : capture = allumee;

  @override
  bool allumee;

  /// La capture tourne (le voyant de la camera est allume).
  bool capture;

  /// Les `getUserMedia` (chacun peut rouvrir une invite).
  int getUserMedia = 0;

  final List<bool> appels = <bool>[];

  @override
  Future<void> mettreEnSourdine() async {
    appels.add(false);
    allumee = false;
  }

  @override
  Future<void> arreterCapture() async => capture = false;

  @override
  Future<void> eteindre() async {
    appels.add(false);
    allumee = false;
    capture = false;
  }

  @override
  Future<void> reprendre() async {
    appels.add(true);
    if (!capture) {
      getUserMedia++;
      capture = true;
    }
    allumee = true;
  }
}

/// L'acces d'un [role] qui publie son image.
AccesSalle _acces(String role, {String jeton = 'jeton.signe'}) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: jeton,
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: const CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: true,
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

/// Une camera dont la reprise attend une invite qui ne vient jamais
/// (getUserMedia sans geste, autorisation « une seule fois »).
class _CameraBloquee implements CameraLocale {
  @override
  bool allumee = true;

  final Completer<void> invite = Completer<void>();

  bool repriseLancee = false;

  @override
  Future<void> mettreEnSourdine() async => allumee = false;

  @override
  Future<void> arreterCapture() async {}

  @override
  Future<void> eteindre() async => allumee = false;

  @override
  Future<void> reprendre() {
    repriseLancee = true;
    return invite.future;
  }
}

/// Le SDK vu de la camera ET du micro : une seule file de publication
/// (`_publishRunner` de livekit_client 2.12.0) ; un getUserMedia y attend
/// une invite qui ne vient jamais.
class _SdkAUneFile implements CameraLocale {
  Future<void> _file = Future<void>.value();

  @override
  bool allumee = true;

  bool capture = true;

  int getUserMedia = 0;

  /// Simule un SDK qui arreterait la capture a chaque sourdine (le defaut
  /// `stopCameraCaptureOnMute: true`, contre-epreuve).
  bool arreteALaSourdine = false;

  /// Vrai : un getUserMedia attend une invite qui ne vient jamais ; faux :
  /// la personne a deja accorde la camera, il aboutit.
  bool inviteBloquee = true;

  /// Contre-epreuve : un arret de capture qui resterait bloque dans la file.
  bool arretBloque = false;

  /// Tout ce que le SDK a recu, dans l'ordre.
  final List<String> journal = <String>[];

  Future<void> _passer(Future<void> Function() t) {
    final Future<void> suite = _file.then((_) => t());
    _file = suite.catchError((Object _) {});
    return suite;
  }

  @override
  Future<void> mettreEnSourdine() => _passer(() async {
    journal.add('sourdine');
    allumee = false;
    if (arreteALaSourdine) capture = false;
  });

  @override
  Future<void> arreterCapture() => _passer(() async {
    journal.add('arret de la capture');
    if (arretBloque) await Completer<void>().future;
    capture = false;
  });

  @override
  Future<void> reprendre() => _passer(() async {
    if (!capture) {
      journal.add('getUserMedia');
      getUserMedia++;
      if (inviteBloquee) await Completer<void>().future;
      capture = true;
    } else {
      journal.add('sourdine levee');
    }
    allumee = true;
  });

  @override
  Future<void> eteindre() => _passer(() async {
    journal.add('eteindre');
    allumee = false;
    capture = false;
  });

  /// Le geste du micro, dans la meme file ; il tient la file jusqu'a
  /// [jusqua] (la publication d'un micro qui prend son temps).
  Future<void> micro({Future<void>? jusqua}) => _passer(() async {
    journal.add('micro');
    if (jusqua != null) await jusqua;
  });
}

/// Le SDK au plus pres ([PorteCameraSdk]) : Chrome ou Firefox.
class _Porte implements PorteCameraSdk {
  _Porte({this.firefox = false});

  /// Firefox (`skipStopForTrackMute`) : une sourdine n'arrete jamais la
  /// capture, meme demandee.
  final bool firefox;

  @override
  bool publiee = true;

  @override
  bool muette = false;

  @override
  bool captureActive = true;

  @override
  bool captureFigee = false;

  final List<String> journal = <String>[];

  @override
  Future<void> regler({
    required bool allumee,
    required bool garderCapture,
  }) async {
    if (allumee) {
      journal.add(garderCapture ? 'sourdine levee' : 'getUserMedia');
      if (!garderCapture) {
        captureActive = true;
        captureFigee = false;
      }
      publiee = true;
      muette = false;
      return;
    }
    final bool dejaMuette = muette;
    journal.add(garderCapture ? 'sourdine' : 'sourdine avec arret');
    muette = true;
    // livekit_client 2.12.0 : une piste deja muette n'est pas touchee ;
    // Firefox n'arrete jamais la capture a la sourdine.
    if (!garderCapture && !dejaMuette && !firefox) captureActive = false;
  }

  @override
  Future<void> retirer() async {
    journal.add('retiree');
    publiee = false;
    captureActive = false;
  }
}

/// Laisse passer les microtaches et les futures immediats.
Future<void> _laisser() async {
  for (int i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('qui recoit quelle video', () {
    test('point 3 : en entretien, la video recue est haute des deux cotes, '
        'sauf repli du reseau', () {
      for (final (String moi, String autre) in <(String, String)>[
        ('candidat', 'intervieweur'),
        ('intervieweur', 'candidat'),
        // Metadonnees absentes : le role de l'autre est inconnu.
        ('candidat', ''),
        ('intervieweur', ''),
      ]) {
        expect(
          qualiteVideoRecue(
            roleLocal: moi,
            roleDistant: autre,
            identite: 'x',
            parole: null,
          ),
          QualiteVideoRecue.haute,
          reason: '$moi regarde $autre',
        );
        expect(
          qualiteVideoRecue(
            roleLocal: moi,
            roleDistant: autre,
            identite: 'x',
            parole: null,
            plafond: QualiteVideoRecue.basse,
          ),
          QualiteVideoRecue.basse,
          reason: 'lien mediocre',
        );
        expect(
          qualiteVideoRecue(
            roleLocal: moi,
            roleDistant: autre,
            identite: 'x',
            parole: null,
            plafond: QualiteVideoRecue.aucune,
          ),
          QualiteVideoRecue.aucune,
          reason: 'lien perdu ou audio seul',
        );
        expect(
          qualiteVideoRecue(
            roleLocal: moi,
            roleDistant: autre,
            identite: 'x',
            parole: null,
            horsEcran: true,
          ),
          QualiteVideoRecue.aucune,
          reason: 'hors de l\'ecran',
        );
      }
      // Hors entretien, rien ne change : le controleur voit un eleve en
      // couche basse.
      expect(
        qualiteVideoRecue(
          roleLocal: 'masked_controller',
          roleDistant: 'student',
          identite: 'e1',
          parole: null,
        ),
        QualiteVideoRecue.basse,
      );
    });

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
      // Un document a l'ecran, l'eleve ne recoit la video de personne, pas meme
      // celle de l'enseignant qui aurait rallume sa camera.
      expect(_recues(eleve), isEmpty);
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
        'chez l\'enseignant et le tuteur, support a l\'ecran ou non ; chez '
        'l\'eleve, rien quand le support est a l\'ecran (L16)', () async {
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
        // Un document a l'ecran, l'eleve ne recoit aucune video ; la grille des
        // visages garde l'enseignant et le recitant.
        expect(
          _recues(eleve),
          scene.vignettesSeulement
              ? <String, QualiteVideoRecue>{}
              : <String, QualiteVideoRecue>{'t1': _h, 'e3': _h},
        );
        final List<_Piste> tuteur = await _vue(
          'guardian_observer',
          scene: scene,
          recitant: 'e3',
        );
        // Un parent en visite ne recoit pas la camera d'un autre eleve, meme
        // quand il recite.
        expect(_recues(tuteur), <String, QualiteVideoRecue>{'t1': _h});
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
      // L'eleve qui ne parle pas garde sa camera.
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

    test('point 4 : une reprise qui echoue leve la coupure tout de suite, '
        'et rien n\'est retente aux changements de scene suivants', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _CameraQuiRefuse camera = _CameraQuiRefuse();
      await pilote.appliquer(
        roleLocal: 'teacher',
        partage: true,
        horsEcran: false,
        camera: camera,
      );
      camera.refuse = true;
      expect(
        await pilote.appliquer(
          roleLocal: 'teacher',
          partage: false,
          horsEcran: false,
          camera: camera,
        ),
        IssueCameraSobre.echouee,
      );
      expect(pilote.coupeeAuto, isFalse);
      expect(pilote.raison, isNull);
      expect(pilote.erreurReprise, isA<StateError>());
      expect(camera.reprises, 1);
      // Les scenes suivantes (meme une ou le navigateur accepterait) : la
      // camera reste eteinte, la personne la rallume d'un geste.
      camera.refuse = false;
      for (final bool partage in <bool>[false, true, false, false]) {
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
      expect(camera.reprises, 1);
      expect(camera.allumee, isFalse);
    });

    test('point 4 : une coupure de partage suivie d\'une reprise ne fait '
        'aucun getUserMedia ; hors de l\'ecran non plus', () async {
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final _Camera camera = _Camera();
      for (final ({bool partage, bool horsEcran}) coupure
          in <({bool partage, bool horsEcran})>[
            (partage: true, horsEcran: false),
            (partage: false, horsEcran: true),
            (partage: true, horsEcran: true),
          ]) {
        expect(
          await pilote.appliquer(
            roleLocal: 'teacher',
            partage: coupure.partage,
            horsEcran: coupure.horsEcran,
            camera: camera,
          ),
          IssueCameraSobre.coupee,
        );
        expect(camera.allumee, isFalse, reason: 'aucune image ne part');
        expect(camera.capture, isTrue, reason: 'la capture continue');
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
      }
      expect(camera.getUserMedia, 0);
    });

    test('point 4 : la reprise du SDK leve la sourdine sans getUserMedia '
        'tant que la capture tourne', () {
      expect(
        repriseCamera(publiee: true, muette: true, captureActive: true),
        RepriseCameraSdk.leverSourdine,
      );
      expect(
        repriseCamera(publiee: true, muette: true, captureActive: false),
        RepriseCameraSdk.ouvrirCapture,
      );
      expect(
        repriseCamera(publiee: false, muette: true, captureActive: false),
        RepriseCameraSdk.ouvrirCapture,
      );
      expect(
        repriseCamera(publiee: true, muette: false, captureActive: true),
        RepriseCameraSdk.rien,
      );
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

  test('un jeton neuf est retenu des qu\'il est recu, meme si la connexion '
      'echoue ensuite', () async {
    final LiveKitSessionProvider moteur = LiveKitSessionProvider();
    moteur.brancherPourTest(
      acces: _acces('student'),
      camera: _CameraBloquee(),
      pistes: () => const <PisteDistante>[],
    );
    int demandes = 0;
    moteur.sourceJeton = () async {
      demandes++;
      return _acces('student', jeton: 'jeton.neuf.$demandes');
    };
    // LiveKit refuse le premier jeton (401) : on en demande un neuf.
    final AccesSalle? neuf = await moteur.jetonApresRefusPourTest(perime: true);
    expect(neuf?.jeton, 'jeton.neuf.1');
    // Cet essai echoue sur le reseau : le suivant repart du jeton neuf.
    final AccesSalle? suivant = await moteur.jetonApresRefusPourTest();
    expect(suivant?.jeton, 'jeton.neuf.1');
    expect(demandes, 1);
  });

  group('le parent en visite, dans le moteur', () {
    test('avant de connaitre l\'enfant, aucun eleve ; ensuite le sien seul ; '
        'la sortie oublie l\'enfant', () async {
      final LiveKitSessionProvider moteur = LiveKitSessionProvider();
      final List<_Piste> pistes = _salle();
      moteur.brancherPourTest(
        acces: _acces('guardian_observer'),
        camera: _CameraBloquee(),
        pistes: () => pistes,
      );
      moteur.reglerSceneVideo(const SceneVideo(paroleDonnee: 'e1'));
      await _laisser();
      expect(_recues(pistes), <String, QualiteVideoRecue>{'t1': _h});
      moteur.reglerSceneVideo(
        const SceneVideo(paroleDonnee: 'e1', enfantObserve: 'e2'),
      );
      await _laisser();
      expect(_recues(pistes), <String, QualiteVideoRecue>{'t1': _h, 'e2': _b});
      _sonIntact(pistes);
      await moteur.quitter();
      expect(moteur.sceneVideo.enfantObserve, isNull);
    });
  });

  group('la voix d\'abord, deux files (revue du pilote du 04/12)', () {
    late LiveKitSessionProvider moteur;
    late List<_Piste> pistes;

    setUp(() {
      moteur = LiveKitSessionProvider();
      pistes = _salle();
    });

    tearDown(() => moteur.quitter());

    /// La camera de l'enseignant coupee par un partage, puis sa reprise
    /// bloquee dans la file de la camera.
    Future<_CameraBloquee> repriseBloquee() async {
      final _CameraBloquee camera = _CameraBloquee();
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: camera,
        pistes: () => pistes,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await _laisser();
      expect(camera.allumee, isFalse);
      moteur.reglerSceneVideo(SceneVideo.ordinaire);
      await _laisser();
      expect(camera.repriseLancee, isTrue);
      expect(camera.invite.isCompleted, isFalse);
      return camera;
    }

    test('envoi engorge : la camera se coupe, « excellente » ne la rend pas, '
        'la rallumer non plus ; la liaison saine la rend', () async {
      final _Camera camera = _Camera();
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: camera,
        pistes: () => pistes,
      );
      final List<QualiteLien> dites = <QualiteLien>[];
      final StreamSubscription<QualiteLien> ecoute = moteur.qualite.listen(
        dites.add,
      );
      addTearDown(ecoute.cancel);
      final DateTime t0 = DateTime(2027);
      DateTime a(int s) => t0.add(Duration(seconds: s));

      moteur
        ..prendreQualite(QualiteLien.excellente)
        ..mesurerEnvoiPourTest(allerRetour: 8.5, a: a(0));
      await _laisser();
      expect(camera.allumee, isFalse);
      expect(dites.last, QualiteLien.mediocre);
      _sonIntact(pistes);

      // LiveKit repete « excellente » : rien ne se perd, tout s'empile.
      for (int i = 0; i < 20; i++) {
        moteur.prendreQualite(QualiteLien.excellente);
      }
      await _laisser();
      expect(camera.allumee, isFalse);
      expect(dites, everyElement(isNot(QualiteLien.perdue)));
      expect(dites.last, QualiteLien.mediocre);

      await moteur.reglerCamera(actif: true);
      moteur.mesurerEnvoiPourTest(allerRetour: 8.5, a: a(2));
      await _laisser();
      expect(camera.allumee, isFalse);

      for (int s = 4; s <= 16; s += 2) {
        moteur.mesurerEnvoiPourTest(allerRetour: 0.3, a: a(s));
      }
      moteur.prendreQualite(QualiteLien.excellente);
      await _laisser();
      expect(camera.allumee, isTrue);
      expect(dites.last, QualiteLien.excellente);
    });

    test('envoi engorge puis illisible : apres 30 s, LiveKit juge et l\'image '
        'revient', () async {
      final _Camera camera = _Camera();
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: camera,
        pistes: () => pistes,
      );
      final DateTime t0 = DateTime(2027);
      moteur
        ..prendreQualite(QualiteLien.excellente)
        ..mesurerEnvoiPourTest(allerRetour: 8.5, a: t0);
      await _laisser();
      expect(camera.allumee, isFalse);
      for (int s = 2; s <= 32; s += 2) {
        moteur.mesurerEnvoiPourTest(
          allerRetour: null,
          a: t0.add(Duration(seconds: s)),
        );
      }
      moteur.prendreQualite(QualiteLien.excellente);
      await _laisser();
      expect(camera.allumee, isTrue);
    });

    test('point 1 : une reprise de camera bloquee, puis un lien perdu : le '
        'desabonnement part sans attendre', () async {
      await repriseBloquee();
      expect(_recues(pistes), isNotEmpty);
      await moteur.mesurerLienPourTest(QualiteLien.perdue);
      await _laisser();
      expect(_recues(pistes), isEmpty);
      _sonIntact(pistes);
    });

    test('point 1 : une reprise de camera bloquee, puis un lien mediocre : '
        'la couche basse part sans attendre', () async {
      // Chez l'eleve : l'enseignant est recu en haute.
      final _CameraBloquee camera = _CameraBloquee();
      moteur.brancherPourTest(
        acces: _acces('student'),
        camera: camera,
        pistes: () => pistes,
      );
      moteur.reglerSceneVideo(const SceneVideo(salleAffichee: false));
      await _laisser();
      moteur.reglerSceneVideo(SceneVideo.ordinaire);
      await _laisser();
      expect(camera.repriseLancee, isTrue);
      expect(_recues(pistes)['t1'], QualiteVideoRecue.haute);
      await moteur.mesurerLienPourTest(QualiteLien.mediocre);
      await _laisser();
      expect(_recues(pistes)['t1'], QualiteVideoRecue.basse);
      _sonIntact(pistes);
    });

    test('point 1 : une reprise de camera bloquee, puis « audio seul » : '
        'plus aucune video recue, sans attendre', () async {
      await repriseBloquee();
      await moteur.reglerAudioSeul(actif: true);
      await _laisser();
      expect(_recues(pistes), isEmpty);
      _sonIntact(pistes);
    });

    test('point 2 : une invite camera ouverte ne retient jamais les '
        'abonnements ; un document a l\'ecran desabonne les eleves tout de '
        'suite', () async {
      await repriseBloquee();
      expect(_recues(pistes).keys, containsAll(<String>['e1', 'e2']));
      moteur.reglerSceneVideo(
        const SceneVideo(partage: true, vignettesSeulement: true),
      );
      await _laisser();
      expect(_recues(pistes), <String, QualiteVideoRecue>{'t1': _h});
      _sonIntact(pistes);
    });

    test('point 4 : apres une coupure de partage, la reprise ne refait aucun '
        'getUserMedia, et le micro n\'attend jamais la camera', () async {
      final _SdkAUneFile sdk = _SdkAUneFile();
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: sdk,
        pistes: () => pistes,
      );
      for (int i = 0; i < 3; i++) {
        moteur.reglerSceneVideo(const SceneVideo(partage: true));
        await _laisser();
        expect(sdk.allumee, isFalse);
        moteur.reglerSceneVideo(SceneVideo.ordinaire);
        await _laisser();
        expect(sdk.allumee, isTrue);
      }
      expect(sdk.getUserMedia, 0);
      bool microPasse = false;
      unawaited(sdk.micro().then((_) => microPasse = true));
      await _laisser();
      expect(microPasse, isTrue);
    });

    test('point 4, contre-epreuve du faux SDK : une sourdine qui arreterait '
        'la capture ferait attendre le micro derriere la camera', () async {
      final _SdkAUneFile sdk = _SdkAUneFile()..arreteALaSourdine = true;
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: sdk,
        pistes: () => pistes,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await _laisser();
      moteur.reglerSceneVideo(SceneVideo.ordinaire);
      await _laisser();
      expect(sdk.getUserMedia, 1);
      bool microPasse = false;
      unawaited(sdk.micro().then((_) => microPasse = true));
      await _laisser();
      expect(microPasse, isFalse);
    });

    test('point 4 : une reprise qui echoue dans le moteur n\'est plus '
        'retentee, et l\'ecran recoit la phrase de l\'echec', () async {
      final _CameraQuiRefuse camera = _CameraQuiRefuse()..refuse = true;
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: camera,
        pistes: () => pistes,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await _laisser();
      expect(moteur.raisonCoupureCamera, RaisonCoupureCamera.partage);
      moteur.reglerSceneVideo(SceneVideo.ordinaire);
      await _laisser();
      expect(camera.reprises, 1);
      expect(moteur.raisonCoupureCamera, isNull);
      expect(moteur.erreurCameraEntree, contains('NotAllowedError'));
      // Les scenes suivantes ne relancent rien.
      camera.refuse = false;
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await _laisser();
      moteur.reglerSceneVideo(SceneVideo.ordinaire);
      await _laisser();
      expect(camera.reprises, 1);
      expect(camera.allumee, isFalse);
    });
  });

  group('le voyant dit la verite : 2 minutes au plus (pilote, 04/12)', () {
    late LiveKitSessionProvider moteur;

    setUp(() => moteur = LiveKitSessionProvider());

    tearDown(() => moteur.quitter());

    /// Une coupure de partage tenue [duree], puis la fin du partage.
    Future<_SdkAUneFile> coupure(WidgetTester tester, Duration duree) async {
      final _SdkAUneFile sdk = _SdkAUneFile()..inviteBloquee = false;
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: sdk,
        pistes: _salle,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await tester.pump();
      expect(sdk.allumee, isFalse, reason: 'aucune image ne part');
      await tester.pump(duree);
      await tester.pump();
      return sdk;
    }

    Future<void> finDuPartage(WidgetTester tester) async {
      moteur.reglerSceneVideo(SceneVideo.ordinaire);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('avant 2 minutes : la capture tourne, la reprise ne fait '
        'aucun getUserMedia', (WidgetTester tester) async {
      final _SdkAUneFile sdk = await coupure(
        tester,
        AppDelais.coupureSansArretMax - const Duration(seconds: 1),
      );
      expect(sdk.capture, isTrue, reason: 'voyant encore allume');
      await finDuPartage(tester);
      expect(sdk.allumee, isTrue);
      expect(sdk.getUserMedia, 0);
      expect(sdk.journal, <String>['sourdine', 'sourdine levee']);
      // Le minuteur est tombe avec la coupure : rien ne s'arrete apres.
      await tester.pump(AppDelais.coupureSansArretMax);
      expect(sdk.capture, isTrue);
    });

    testWidgets('apres 2 minutes : la capture s\'arrete (voyant eteint) ; '
        'a la fin du partage, rien ne la rouvre sans geste ; le geste la '
        'rouvre', (WidgetTester tester) async {
      final _SdkAUneFile sdk = await coupure(
        tester,
        AppDelais.coupureSansArretMax + const Duration(seconds: 1),
      );
      expect(sdk.capture, isFalse, reason: 'voyant eteint');
      expect(sdk.allumee, isFalse, reason: 'image toujours non envoyee');
      expect(
        moteur.raisonCoupureCamera,
        RaisonCoupureCamera.partage,
        reason: 'la coupure tient toujours',
      );
      await finDuPartage(tester);
      expect(sdk.getUserMedia, 0, reason: 'jamais sans geste');
      expect(sdk.allumee, isFalse);
      expect(moteur.raisonCoupureCamera, RaisonCoupureCamera.aRallumer);
      // Ni le retour sur la page, ni un autre changement de scene.
      moteur.reglerSceneVideo(const SceneVideo(salleAffichee: false));
      await tester.pump();
      await finDuPartage(tester);
      expect(sdk.getUserMedia, 0);
      // Le geste de la personne : la camera repart.
      await moteur.reglerCamera(actif: true);
      await tester.pump();
      expect(sdk.getUserMedia, 1);
      expect(sdk.allumee, isTrue);
      expect(moteur.raisonCoupureCamera, isNull);
    });

    testWidgets('apres 2 minutes, contre-epreuve : une capture seulement en '
        'sourdine (moins de 2 minutes) reprend seule, sans geste', (
      WidgetTester tester,
    ) async {
      final _SdkAUneFile sdk = await coupure(
        tester,
        AppDelais.coupureSansArretMax - const Duration(seconds: 1),
      );
      await finDuPartage(tester);
      expect(sdk.allumee, isTrue);
      expect(moteur.raisonCoupureCamera, isNull);
    });

    testWidgets('le micro n\'est jamais touche : ni par la coupure, ni par '
        'l\'arret de la capture, ni par la reprise ; il passe tout de suite', (
      WidgetTester tester,
    ) async {
      final _SdkAUneFile sdk = await coupure(
        tester,
        AppDelais.coupureSansArretMax + const Duration(seconds: 1),
      );
      bool microPasse = false;
      unawaited(sdk.micro().then((_) => microPasse = true));
      await tester.pump();
      expect(microPasse, isTrue);
      await finDuPartage(tester);
      // Apres l'arret, la fin du partage ne fait aucun getUserMedia : le
      // micro passe encore aussitot.
      bool microApres = false;
      unawaited(sdk.micro().then((_) => microApres = true));
      await tester.pump();
      expect(microApres, isTrue);
      expect(sdk.journal, <String>[
        'sourdine',
        'arret de la capture',
        'micro',
        'micro',
      ]);
    });

    testWidgets('avant 2 minutes, contre-epreuve : la meme coupure tenue '
        'deux secondes de plus arrete la capture', (WidgetTester tester) async {
      final _SdkAUneFile sdk = await coupure(
        tester,
        AppDelais.coupureSansArretMax - const Duration(seconds: 1),
      );
      expect(sdk.capture, isTrue);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(sdk.capture, isFalse);
    });

    testWidgets('apres 2 minutes, contre-epreuve : rallumee d\'un geste '
        'pendant le partage, la camera garde sa capture', (
      WidgetTester tester,
    ) async {
      final _SdkAUneFile sdk = await coupure(
        tester,
        const Duration(seconds: 30),
      );
      await moteur.reglerCamera(actif: true);
      await tester.pump(AppDelais.coupureSansArretMax);
      await tester.pump();
      expect(sdk.allumee, isTrue);
      expect(sdk.capture, isTrue);
      expect(sdk.getUserMedia, 0);
      expect(sdk.journal, <String>['sourdine', 'sourdine levee']);
    });

    testWidgets('le micro, contre-epreuve : un arret de capture qui resterait '
        'bloque dans la file du SDK retiendrait le micro (le test le '
        'verrait)', (WidgetTester tester) async {
      final _SdkAUneFile sdk = _SdkAUneFile()
        ..inviteBloquee = false
        ..arretBloque = true;
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: sdk,
        pistes: _salle,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await tester.pump();
      await tester.pump(
        AppDelais.coupureSansArretMax + const Duration(seconds: 1),
      );
      bool microPasse = false;
      unawaited(sdk.micro().then((_) => microPasse = true));
      await tester.pump();
      expect(microPasse, isFalse);
      await moteur.quitter();
      await tester.pump(const Duration(minutes: 1));
    });

    testWidgets('une reprise qui echoue avant 2 minutes ne se retente pas, '
        'et l\'ecran recoit la cause', (WidgetTester tester) async {
      final _CameraQuiRefuse camera = _CameraQuiRefuse();
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: camera,
        pistes: _salle,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await tester.pump(const Duration(seconds: 30));
      camera.refuse = true;
      await finDuPartage(tester);
      expect(camera.reprises, 1);
      expect(moteur.erreurCameraEntree, contains('NotAllowedError'));
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await tester.pump();
      await finDuPartage(tester);
      expect(camera.reprises, 1);
    });

    testWidgets('point 6 : un arret du pendant une reconnexion est rejoue au '
        'retour du lien', (WidgetTester tester) async {
      final _SdkAUneFile sdk = _SdkAUneFile()..inviteBloquee = false;
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: sdk,
        pistes: _salle,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await tester.pump();
      moteur.poserEtatPourTest(EtatSalle.reconnexion);
      await tester.pump(
        AppDelais.coupureSansArretMax + const Duration(seconds: 1),
      );
      expect(sdk.capture, isTrue, reason: 'la tache est retenue');
      moteur.poserEtatPourTest(EtatSalle.retabli);
      await tester.pump();
      await tester.pump();
      expect(sdk.capture, isFalse, reason: 'rejouee au retour');
      expect(sdk.journal, <String>['sourdine', 'arret de la capture']);
    });

    testWidgets('point 6, contre-epreuve : le lien rouvert avant 2 minutes, '
        'rien n\'est arrete', (WidgetTester tester) async {
      final _SdkAUneFile sdk = _SdkAUneFile()..inviteBloquee = false;
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: sdk,
        pistes: _salle,
      );
      moteur.reglerSceneVideo(const SceneVideo(partage: true));
      await tester.pump();
      moteur.poserEtatPourTest(EtatSalle.reconnexion);
      await tester.pump(const Duration(seconds: 30));
      moteur.poserEtatPourTest(EtatSalle.retabli);
      await tester.pump();
      await tester.pump();
      expect(sdk.capture, isTrue);
      expect(sdk.journal, <String>['sourdine']);
      await moteur.quitter();
    });
  });

  group('revue adverse du 04/12 (points 1 a 4)', () {
    late LiveKitSessionProvider moteur;

    setUp(() => moteur = LiveKitSessionProvider());

    tearDown(() => moteur.quitter());

    Future<void> scene(WidgetTester tester, SceneVideo s) async {
      moteur.reglerSceneVideo(s);
      await tester.pump();
      await tester.pump();
    }

    const SceneVideo horsEcran = SceneVideo(salleAffichee: false);

    testWidgets('point 1 : l\'eleve eteint pendant que le micro tient la '
        'file ; la salle passe hors de l\'ecran puis revient : la camera '
        'reste eteinte', (WidgetTester tester) async {
      final _SdkAUneFile sdk = _SdkAUneFile()..inviteBloquee = false;
      moteur.brancherPourTest(
        acces: _acces('student'),
        camera: sdk,
        pistes: _salle,
      );
      final Completer<void> microPublie = Completer<void>();
      unawaited(sdk.micro(jusqua: microPublie.future));
      unawaited(moteur.reglerCamera(actif: false));
      await tester.pump();
      expect(sdk.allumee, isTrue, reason: 'le SDK n\'a pas encore eteint');
      await scene(tester, horsEcran);
      await scene(tester, SceneVideo.ordinaire);
      microPublie.complete();
      await tester.pump();
      await tester.pump();
      expect(sdk.allumee, isFalse);
      expect(sdk.capture, isFalse, reason: 'voyant eteint');
      expect(sdk.getUserMedia, 0);
      expect(sdk.journal, <String>['micro', 'eteindre']);
      // Et plus tard, d'autres allers-retours : jamais rallumee sans geste.
      await scene(tester, horsEcran);
      await scene(tester, SceneVideo.ordinaire);
      expect(sdk.allumee, isFalse);
      expect(sdk.journal, <String>['micro', 'eteindre']);
    });

    testWidgets('point 1, contre-epreuve : sans l\'etat voulu (le SDK '
        'eteint sans que le pilote le sache), la coupure automatique '
        'rallume la camera', (WidgetTester tester) async {
      final _SdkAUneFile sdk = _SdkAUneFile()..inviteBloquee = false;
      moteur.brancherPourTest(
        acces: _acces('student'),
        camera: sdk,
        pistes: _salle,
      );
      final Completer<void> microPublie = Completer<void>();
      unawaited(sdk.micro(jusqua: microPublie.future));
      unawaited(sdk.eteindre());
      await tester.pump();
      await scene(tester, horsEcran);
      await scene(tester, SceneVideo.ordinaire);
      microPublie.complete();
      for (int i = 0; i < 6; i++) {
        await tester.pump();
      }
      expect(sdk.allumee, isTrue, reason: 'le defaut de la revue');
      expect(sdk.getUserMedia, 1);
    });

    test('point 1 : un geste pendant que la coupure attend le SDK fait '
        'foi (numero du geste relu apres l\'attente)', () async {
      final _SdkAUneFile sdk = _SdkAUneFile()..inviteBloquee = false;
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      final Completer<void> microPublie = Completer<void>();
      unawaited(sdk.micro(jusqua: microPublie.future));
      final Future<IssueCameraSobre> coupure = pilote.appliquer(
        roleLocal: 'student',
        partage: false,
        horsEcran: true,
        camera: sdk,
      );
      pilote.geste(allumee: false, partage: false);
      unawaited(sdk.eteindre());
      microPublie.complete();
      expect(await coupure, IssueCameraSobre.rien);
      expect(pilote.coupeeAuto, isFalse);
      expect(
        await pilote.appliquer(
          roleLocal: 'student',
          partage: false,
          horsEcran: false,
          camera: sdk,
        ),
        IssueCameraSobre.rien,
      );
      expect(sdk.allumee, isFalse);
      expect(sdk.getUserMedia, 0);
    });

    test('point 1, contre-epreuve : sans geste, la meme coupure est la '
        'notre et la camera revient', () async {
      final _SdkAUneFile sdk = _SdkAUneFile()..inviteBloquee = false;
      final PiloteCameraSobre pilote = PiloteCameraSobre();
      expect(
        await pilote.appliquer(
          roleLocal: 'student',
          partage: false,
          horsEcran: true,
          camera: sdk,
        ),
        IssueCameraSobre.coupee,
      );
      expect(
        await pilote.appliquer(
          roleLocal: 'student',
          partage: false,
          horsEcran: false,
          camera: sdk,
        ),
        IssueCameraSobre.rendue,
      );
      expect(sdk.allumee, isTrue);
    });

    /// Une coupure de partage, puis le repli du reseau, puis la fin du
    /// partage (coupure levee sans reprise), puis le lien qui revient.
    Future<_SdkAUneFile> repliPendantCoupure(
      WidgetTester tester, {
      Duration avantLeRetour = Duration.zero,
    }) async {
      final _SdkAUneFile sdk = _SdkAUneFile();
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: sdk,
        pistes: _salle,
      );
      await scene(tester, const SceneVideo(partage: true));
      expect(sdk.journal, <String>['sourdine']);
      unawaited(moteur.mesurerLienPourTest(QualiteLien.mediocre));
      await tester.pump();
      await scene(tester, SceneVideo.ordinaire);
      expect(sdk.allumee, isFalse, reason: 'le repli tient encore');
      if (avantLeRetour > Duration.zero) await tester.pump(avantLeRetour);
      for (int i = 0; i < 4; i++) {
        unawaited(moteur.mesurerLienPourTest(QualiteLien.excellente));
        await tester.pump();
        await tester.pump();
      }
      return sdk;
    }

    testWidgets('point 2 : a la fin du repli, une capture qui tourne encore '
        'n\'est que sortie de sourdine : aucun getUserMedia, le micro '
        'passe', (WidgetTester tester) async {
      final _SdkAUneFile sdk = await repliPendantCoupure(tester);
      expect(sdk.allumee, isTrue);
      expect(sdk.getUserMedia, 0);
      expect(sdk.journal, <String>['sourdine', 'sourdine levee']);
      bool microPasse = false;
      unawaited(sdk.micro().then((_) => microPasse = true));
      await tester.pump();
      expect(microPasse, isTrue);
    });

    testWidgets('point 2, et revue finale point 1 : capture arretee apres '
        '2 minutes, le retour du lien ne la rouvre pas sans geste ; le '
        'micro passe aussitot', (WidgetTester tester) async {
      final _SdkAUneFile sdk = await repliPendantCoupure(
        tester,
        avantLeRetour:
            AppDelais.coupureSansArretMax + const Duration(seconds: 1),
      );
      expect(sdk.journal, <String>['sourdine', 'arret de la capture']);
      expect(sdk.getUserMedia, 0);
      expect(moteur.raisonCoupureCamera, RaisonCoupureCamera.aRallumer);
      bool microPasse = false;
      unawaited(sdk.micro().then((_) => microPasse = true));
      await tester.pump();
      expect(microPasse, isTrue);
    });

    /// Une camera allumee, eteinte par le repli, puis le lien qui revient
    /// pendant que la file de la camera est occupee ([occupee]).
    Future<void> retourPendantFileOccupee(
      WidgetTester tester,
      CameraLocale camera,
      Completer<void> occupee,
    ) async {
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: camera,
        pistes: _salle,
      );
      unawaited(moteur.mesurerLienPourTest(QualiteLien.mediocre));
      await tester.pump();
      expect(camera.allumee, isFalse, reason: 'le repli l\'eteint');
      unawaited(moteur.fileCameraPourTest(() => occupee.future));
      await tester.pump();
      for (int i = 0; i < 4; i++) {
        unawaited(moteur.mesurerLienPourTest(QualiteLien.excellente));
        await tester.pump();
      }
    }

    testWidgets('point 5 (revue finale) : la personne eteint pendant que la '
        'file est occupee ; a son tour, la reprise relit tout et la camera '
        'reste eteinte', (WidgetTester tester) async {
      final _Camera camera = _Camera();
      final Completer<void> occupee = Completer<void>();
      await retourPendantFileOccupee(tester, camera, occupee);
      await moteur.reglerCamera(actif: false);
      occupee.complete();
      await tester.pump();
      await tester.pump();
      expect(camera.allumee, isFalse);
      expect(camera.getUserMedia, 0);
    });

    testWidgets('point 5, contre-epreuve : sans geste, la meme reprise rend '
        'la camera a son tour', (WidgetTester tester) async {
      final _Camera camera = _Camera();
      final Completer<void> occupee = Completer<void>();
      await retourPendantFileOccupee(tester, camera, occupee);
      expect(camera.allumee, isFalse, reason: 'la file est occupee');
      occupee.complete();
      await tester.pump();
      await tester.pump();
      expect(camera.allumee, isTrue);
    });

    testWidgets('point 5 : la salle remplacee pendant l\'attente, '
        'l\'ancienne camera n\'est jamais touchee', (
      WidgetTester tester,
    ) async {
      final _Camera ancienne = _Camera();
      final Completer<void> occupee = Completer<void>();
      await retourPendantFileOccupee(tester, ancienne, occupee);
      final List<bool> avant = List<bool>.of(ancienne.appels);
      final _Camera neuve = _Camera(allumee: false);
      moteur.brancherPourTest(
        acces: _acces('teacher'),
        camera: neuve,
        pistes: _salle,
      );
      occupee.complete();
      await tester.pump();
      await tester.pump();
      expect(ancienne.appels, avant);
      expect(ancienne.allumee, isFalse);
      expect(neuve.appels, <bool>[true], reason: 'la camera courante');
    });

    test(
      'point 3 : une capture figee par le systeme (veille iOS) est '
      'rouverte ; une capture vivante n\'est que sortie de sourdine',
      () async {
        final _Porte figee = _Porte()
          ..muette = true
          ..captureFigee = true;
        await CameraSobreSdk(figee).reprendre();
        expect(figee.journal, <String>['getUserMedia']);
        expect(figee.captureFigee, isFalse);
        // Contre-epreuve : la meme piste, capture vivante.
        final _Porte vivante = _Porte()..muette = true;
        await CameraSobreSdk(vivante).reprendre();
        expect(vivante.journal, <String>['sourdine levee']);
        expect(
          repriseCamera(
            publiee: true,
            muette: true,
            captureActive: true,
            captureFigee: true,
          ),
          RepriseCameraSdk.ouvrirCapture,
        );
      },
    );

    test('point 4 : sur Firefox, eteindre arrete la capture (voyant '
        'eteint), et la reprise la recree', () async {
      final _Porte firefox = _Porte(firefox: true);
      final CameraSobreSdk camera = CameraSobreSdk(firefox);
      await camera.eteindre();
      expect(firefox.captureActive, isFalse, reason: 'voyant eteint');
      expect(firefox.journal, <String>['sourdine avec arret', 'retiree']);
      await camera.reprendre();
      expect(camera.allumee, isTrue);
      // Contre-epreuve : le faux simule bien Firefox, la sourdine seule
      // laisse le voyant allume.
      final _Porte seule = _Porte(firefox: true);
      await seule.regler(allumee: false, garderCapture: false);
      expect(seule.captureActive, isTrue);
    });

    test('point 4 : eteindre une camera deja en sourdine (coupure '
        'automatique) arrete aussi sa capture ; sur Chrome, une camera '
        'allumee s\'arrete sans retrait', () async {
      final _Porte enSourdine = _Porte()..muette = true;
      await CameraSobreSdk(enSourdine).eteindre();
      expect(enSourdine.captureActive, isFalse);
      expect(enSourdine.journal.last, 'retiree');
      final _Porte chrome = _Porte();
      await CameraSobreSdk(chrome).eteindre();
      expect(chrome.captureActive, isFalse);
      expect(chrome.journal, <String>['sourdine avec arret']);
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
