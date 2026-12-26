// CAMARADES : « la vraie video, c'est seulement celui qui recite ; sinon on ne
// voit que sa photo. »
//
// La regle du moteur, sans SDK : un eleve ne s'abonne qu'a la camera de
// l'enseignant et a celle du camarade qui recite ; le son n'est jamais
// desabonne. L'enseignant et le controleur recoivent les eleves en couche
// basse, et seulement celui qui a la parole quand quelqu'un l'a
// (`test/core/video/video_sobre_test.dart` pour tous les cas de LA politique).

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/video_camarades.dart';
import 'package:rewayah_academy/core/video/video_sobre.dart';

/// Une fausse piste distante : elle retient ce que la regle lui demande.
class _Piste implements PisteDistante {
  _Piste(this.identite, this.role, {this.estVideo = true, this.abonnee = true});

  @override
  final String identite;

  @override
  final String role;

  @override
  final bool estVideo;

  @override
  bool abonnee;

  int abonnements = 0;
  int desabonnements = 0;

  /// La couche recue : haute par defaut, comme dans le SDK.
  @override
  QualiteVideoRecue qualite = QualiteVideoRecue.haute;

  /// Le nombre de couches demandees au serveur.
  int reglages = 0;

  @override
  Future<void> abonner() async {
    abonnements++;
    abonnee = true;
  }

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

  @override
  String toString() => '$identite/${estVideo ? 'video' : 'son'}';
}

/// La salle vue d'un appareil : l'enseignant, trois eleves, chacun avec son
/// micro et sa camera, tous recus (abonnement automatique de LiveKit).
List<_Piste> _salle() => <_Piste>[
  _Piste('t1', 'teacher'),
  _Piste('t1', 'teacher', estVideo: false),
  for (final String e in <String>['e2', 'e3', 'e4']) ...<_Piste>[
    _Piste(e, 'student'),
    _Piste(e, 'student', estVideo: false),
  ],
];

Set<String> _videosRecues(List<_Piste> pistes) => <String>{
  for (final _Piste p in pistes)
    if (p.estVideo && p.abonnee) p.identite,
};

void _sonIntact(List<_Piste> pistes) {
  for (final _Piste p in pistes.where((_Piste p) => !p.estVideo)) {
    expect(p.desabonnements, 0, reason: 'le son de $p a ete desabonne');
    expect(p.abonnee, isTrue, reason: 'le son de $p n\'est plus recu');
    expect(p.reglages, 0, reason: 'le son de $p a ete touche');
  }
}

/// Aligne [pistes] comme le moteur : LA politique, vue de [roleLocal].
Future<void> _aligner(
  List<_Piste> pistes, {
  required String roleLocal,
  String? recitant,
  String? enfantObserve,
  bool videoSuspendue = false,
}) => accorderAbonnementsVideo(
  qualite: (PisteDistante p) => qualiteVideoRecue(
    roleLocal: roleLocal,
    roleDistant: p.role,
    identite: p.identite,
    parole: recitant,
    enfantObserve: enfantObserve,
    plafond: videoSuspendue
        ? QualiteVideoRecue.aucune
        : QualiteVideoRecue.haute,
  ),
  pistes: pistes,
);

void main() {
  group('la regle', () {
    test('chez un eleve : soi, l\'enseignant et le recitant seulement', () {
      bool voit(String role, String id, {bool local = false, String? r}) =>
          videoRecue(
            regardEleve: true,
            local: local,
            roleDistant: role,
            identite: id,
            recitant: r,
          );
      expect(voit('student', 'e1', local: true), isTrue);
      expect(voit('teacher', 't1'), isTrue);
      expect(voit('student', 'e2'), isFalse);
      expect(voit('student', 'e2', r: 'e2'), isTrue);
      expect(voit('student', 'e3', r: 'e2'), isFalse);
      // Un role illisible n'ouvre rien : seul l'enseignant signe passe.
      expect(voit('', 'x'), isFalse);
      expect(voit('student', 'e2', r: ''), isFalse);
    });

    test('ailleurs : tous les eleves, sauf quand l\'un d\'eux a la parole', () {
      bool voit(String id, {bool local = false, String? r}) => videoRecue(
        regardEleve: false,
        local: local,
        roleDistant: 'student',
        identite: id,
        recitant: r,
      );
      expect(voit('e2'), isTrue);
      expect(voit('e2', local: true), isTrue);
      expect(voit('e2', r: 'e2'), isTrue);
      expect(voit('e3', r: 'e2'), isFalse);
    });

    test('le recitant est lu dans les metadonnees du serveur', () {
      expect(
        recitantDesMetadonnees(
          '{"recitation":{"recitant":"e2","depuis":1731400000000},"x":1}',
        ),
        'e2',
      );
      expect(recitantDesMetadonnees(null), isNull);
      expect(recitantDesMetadonnees(''), isNull);
      expect(recitantDesMetadonnees('{"x":1}'), isNull);
      expect(recitantDesMetadonnees('{"recitation":null}'), isNull);
      expect(recitantDesMetadonnees('{"recitation":{"recitant":" "}}'), isNull);
      expect(recitantDesMetadonnees('pas du json'), isNull);
      expect(recitantDesMetadonnees('[1,2]'), isNull);
    });
  });

  group('les abonnements d\'un eleve', () {
    test('aucune recitation : l\'enseignant seul, aucun camarade', () async {
      final List<_Piste> pistes = _salle();
      await _aligner(pistes, roleLocal: 'student');
      expect(_videosRecues(pistes), <String>{'t1'});
      _sonIntact(pistes);
    });

    test('un camarade recite : lui et l\'enseignant', () async {
      final List<_Piste> pistes = _salle();
      await _aligner(pistes, roleLocal: 'student', recitant: 'e3');
      expect(_videosRecues(pistes), <String>{'t1', 'e3'});
      _sonIntact(pistes);
    });

    test('changement de recitant, puis fin de la recitation', () async {
      final List<_Piste> pistes = _salle();
      await _aligner(pistes, roleLocal: 'student');
      expect(_videosRecues(pistes), <String>{'t1'});
      await _aligner(pistes, roleLocal: 'student', recitant: 'e2');
      expect(_videosRecues(pistes), <String>{'t1', 'e2'});
      await _aligner(pistes, roleLocal: 'student', recitant: 'e4');
      expect(_videosRecues(pistes), <String>{'t1', 'e4'});
      await _aligner(pistes, roleLocal: 'student');
      expect(_videosRecues(pistes), <String>{'t1'});
      _sonIntact(pistes);
    });

    test(
      'image suspendue (audio seul, lien perdu) : rien n\'est rabonne',
      () async {
        final List<_Piste> pistes = <_Piste>[
          _Piste('t1', 'teacher', abonnee: false),
          _Piste('e2', 'student', abonnee: false),
          _Piste('e2', 'student', estVideo: false),
        ];
        await _aligner(
          pistes,
          roleLocal: 'student',
          recitant: 'e2',
          videoSuspendue: true,
        );
        expect(_videosRecues(pistes), isEmpty);
        _sonIntact(pistes);
      },
    );

    test('une piste deja dans le bon etat n\'est pas touchee', () async {
      final List<_Piste> pistes = _salle();
      await _aligner(pistes, roleLocal: 'student');
      final Map<String, int> apresPremier = <String, int>{
        for (final _Piste p in pistes) '$p': p.reglages,
      };
      await _aligner(pistes, roleLocal: 'student');
      for (final _Piste p in pistes) {
        expect(p.desabonnements, lessThanOrEqualTo(1));
        expect(p.abonnements, 0);
        // La camera de l'enseignant est deja en couche haute : aucune
        // demande au serveur, ni au premier passage ni au second.
        expect(p.reglages, apresPremier['$p'], reason: '$p');
        expect(p.reglages, 0, reason: '$p');
      }
    });

    test('une couche deja bonne n\'est jamais redemandee', () async {
      final List<_Piste> pistes = _salle();
      await _aligner(pistes, roleLocal: 'teacher');
      final int premier = pistes.fold(0, (int n, _Piste p) => n + p.reglages);
      // Trois eleves passes en basse : trois demandes, pas une de plus.
      expect(premier, 3);
      await _aligner(pistes, roleLocal: 'teacher');
      expect(pistes.fold(0, (int n, _Piste p) => n + p.reglages), premier);
    });
  });

  // MANDAT-OBS : le parent en visite voit l'enseignant et SON enfant. Les autres
  // cameras ne sont pas seulement cachees : son appareil ne les recoit pas.
  group('le parent en visite', () {
    const String parent = 'guardian_observer';

    Future<Map<String, QualiteVideoRecue>> recues({
      String? enfant,
      String? recitant,
    }) async {
      final List<_Piste> pistes = _salle();
      await _aligner(
        pistes,
        roleLocal: parent,
        enfantObserve: enfant,
        recitant: recitant,
      );
      _sonIntact(pistes);
      return <String, QualiteVideoRecue>{
        for (final _Piste p in pistes)
          if (p.estVideo && p.abonnee) p.identite: p.qualite,
      };
    }

    test('l\'enseignant et son enfant, aucun autre', () async {
      expect(await recues(enfant: 'e3'), <String, QualiteVideoRecue>{
        't1': QualiteVideoRecue.haute,
        'e3': QualiteVideoRecue.basse,
      });
    });

    test('un camarade recite : sa camera n\'est pas recue', () async {
      expect(
        await recues(enfant: 'e3', recitant: 'e2'),
        <String, QualiteVideoRecue>{
          't1': QualiteVideoRecue.haute,
          'e3': QualiteVideoRecue.basse,
        },
      );
    });

    test('son enfant recite : en haute', () async {
      expect(
        await recues(enfant: 'e3', recitant: 'e3'),
        <String, QualiteVideoRecue>{
          't1': QualiteVideoRecue.haute,
          'e3': QualiteVideoRecue.haute,
        },
      );
    });

    test('enfant inconnu, vide ou absent : aucune camera d\'eleve', () async {
      for (final String? enfant in <String?>[null, '', 'e9']) {
        expect(
          await recues(enfant: enfant, recitant: 'e2'),
          <String, QualiteVideoRecue>{'t1': QualiteVideoRecue.haute},
          reason: '$enfant',
        );
      }
    });

    test('un role illisible ou un autre adulte n\'est jamais recu', () {
      for (final String role in <String>['', 'admin_visible', parent]) {
        for (final String identite in <String>['x', 'e3', '']) {
          expect(
            qualiteVideoRecue(
              roleLocal: parent,
              roleDistant: role,
              identite: identite,
              parole: identite,
              enfantObserve: 'e3',
            ),
            QualiteVideoRecue.aucune,
            reason: '$role/$identite',
          );
        }
      }
    });
  });

  group('l\'enseignant et le controleur (VIDEO-SOBRE, 03/12/2026)', () {
    for (final String role in <String>[
      'teacher',
      'masked_controller',
      'admin_masked',
    ]) {
      test('$role : les eleves en couche basse', () async {
        final List<_Piste> pistes = _salle();
        await _aligner(pistes, roleLocal: role);
        expect(_videosRecues(pistes), <String>{'t1', 'e2', 'e3', 'e4'});
        for (final _Piste p in pistes.where((_Piste p) => p.estVideo)) {
          expect(
            p.qualite,
            p.role == 'teacher'
                ? QualiteVideoRecue.haute
                : QualiteVideoRecue.basse,
            reason: '$p',
          );
        }
        _sonIntact(pistes);
      });

      test('$role : un eleve recite, lui seul (et l\'enseignant)', () async {
        final List<_Piste> pistes = _salle();
        await _aligner(pistes, roleLocal: role, recitant: 'e2');
        expect(_videosRecues(pistes), <String>{'t1', 'e2'});
        expect(
          pistes.firstWhere((_Piste p) => p.identite == 'e2').qualite,
          QualiteVideoRecue.haute,
        );
        _sonIntact(pistes);
      });
    }
  });
}
