// Le port du placement, en memoire : les reponses ont la forme exacte du
// serveur (`20261226402710`), des prenoms inventes.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/placer/modele_placer.dart';
import 'package:rewayah_academy/core/placer/port_placer.dart';

List<Map<String, Object?>> heures(
  List<int> jours,
  int h, [
  int m = 0,
  int duree = 30,
]) => <Map<String, Object?>>[
  for (final int j in jours)
    <String, Object?>{'jour': j, 'heure': h, 'minute': m, 'duree': duree},
];

Map<String, Object?> yacine({bool complet = true}) => <String, Object?>{
  'id': 'yacine',
  'prenom': 'Yacine',
  'nom': complet ? 'Exemple' : null,
  'genre': 'male',
  'age': 8,
  'adulte': false,
  'niveau': 'debut_lettres',
};

Map<String, Object?> voeu(
  List<int> jours,
  int h,
  int m, {
  String? code,
  String format = 'groupe',
}) => <String, Object?>{
  'code': code,
  'demande': 'd1',
  'format': format,
  'fuseau': 'Europe/Paris',
  'fuseau_academie': 'Asia/Riyadh',
  'creneaux': heures(jours, h, m),
  'academie': heures(jours, h + 2, m),
  'langue': 'poular',
  'langues': <String>['poular', 'francais'],
  'a_demander': const <String>[],
  'base': <String, Object?>{'fuseau': 'Europe/Paris', 'heure': h},
};

Map<String, Object?> enseignant(
  String prenom, {
  String etat = 'libre',
  bool seconde = false,
  int classes = 2,
  int minutes = 225,
  int? attente,
  int? avant,
  int? apres,
  int? finit,
  int? commence,
  Map<String, Object?>? refus,
  List<Map<String, Object?>>? autre,
  List<Map<String, Object?>>? autreAcademie,
}) => <String, Object?>{
  'id': prenom.toLowerCase(),
  'prenom': prenom,
  'nom': 'Exemple',
  'genre': 'male',
  'fuseau': 'Africa/Conakry',
  'etat': etat,
  'langue': seconde ? 'francais' : 'poular',
  'seconde': seconde,
  'classes': classes,
  'minutes': minutes,
  'attente': attente,
  'longue': (attente ?? 0) > 30,
  'avant': avant,
  'apres': apres,
  'finit_a': finit,
  'commence_a': commence,
  'refus': refus,
  'autre_heure': autre == null
      ? null
      : <String, Object?>{'creneaux': autre, 'academie': autreAcademie},
};

Map<String, Object?> cours(
  int debut,
  int fin,
  String prenom, {
  bool nouveau = false,
}) => <String, Object?>{
  'debut': debut,
  'fin': fin,
  'classe': 'Classe',
  'nouveau': nouveau,
  'eleves': <Object?>[
    <String, Object?>{'id': prenom.toLowerCase(), 'prenom': prenom},
  ],
};

List<Map<String, Object?>> journees({int decalage = 0}) =>
    <Map<String, Object?>>[
      for (final int j in <int>[3, 5, 7])
        <String, Object?>{
          'jour': j,
          'attente_longue': 30,
          'libre_jusqua': 1350 + decalage,
          'cours': <Object?>[
            cours(1200 + decalage, 1245 + decalage, 'Adam'),
            cours(1260 + decalage, 1290 + decalage, 'Ilyes'),
            cours(1305 + decalage, 1335 + decalage, 'Yacine', nouveau: true),
          ],
        },
    ];

final Map<String, Object?> salimEnseigne = enseignant(
  'Salim',
  attente: 15,
  avant: 15,
  finit: 1290,
);

/// Une classe creee sans enseignant, deux eleves dedans.
Map<String, Object?> classeQuiAttend() => <String, Object?>{
  'id': 'g7',
  'libelle': 'Al-Fajr',
  'eleves': <Object?>[
    <String, Object?>{...yacine(), 'id': 'adam', 'prenom': 'Adam'},
    <String, Object?>{...yacine(), 'id': 'ilyes', 'prenom': 'Ilyes'},
  ],
};

/// Ceux qui attendent : un libre, personne de libre, une proposition, sans
/// heures, et une classe qui attend son enseignant.
Map<String, Object?> listeAPlacer() => <String, Object?>{
  'total': 6,
  'suite': null,
  'eleves': <Object?>[
    <String, Object?>{
      'eleve': yacine(),
      'voeu': voeu(<int>[3, 5, 7], 19, 45),
      'proposition': null,
      'enseignant': salimEnseigne,
    },
    <String, Object?>{
      'eleve': <String, Object?>{
        ...yacine(),
        'id': 'ines',
        'prenom': 'Inès',
        'genre': 'female',
        'age': 10,
      },
      'voeu': voeu(<int>[1, 3, 6], 17, 0),
      'proposition': null,
      'enseignant': null,
    },
    <String, Object?>{
      'eleve': <String, Object?>{
        ...yacine(),
        'id': 'bilal',
        'prenom': 'Bilal',
        'age': 12,
      },
      'voeu': voeu(<int>[2, 4, 6], 18, 30),
      'proposition': <String, Object?>{
        'id': 'p1',
        'enseignant': enseignant('Omar'),
        'voeu': voeu(<int>[2, 4, 6], 18, 30),
        'perimee': false,
      },
      'enseignant': null,
    },
    <String, Object?>{
      'eleve': <String, Object?>{
        ...yacine(),
        'id': 'zayd',
        'prenom': 'Zayd',
        'adulte': true,
      },
      'voeu': <String, Object?>{
        ...voeu(<int>[1], 18, 0, code: 'creneau_manquant'),
        'creneaux': null,
        'academie': null,
      },
      'proposition': null,
      'enseignant': null,
    },
    <String, Object?>{
      'eleve': <String, Object?>{...yacine(), 'id': 'adam', 'prenom': 'Adam'},
      'voeu': voeu(<int>[2, 4], 16, 0),
      'classe': classeQuiAttend(),
      'proposition': null,
      'enseignant': enseignant('Idris', attente: 15, avant: 15, finit: 1080),
    },
    <String, Object?>{
      'eleve': <String, Object?>{
        ...yacine(),
        'id': 'sara',
        'prenom': 'Sara',
        'genre': 'female',
      },
      'voeu': voeu(<int>[5, 6, 7], 20, 0),
      'proposition': null,
      'classe_proposee': <String, Object?>{
        'id': 'g3',
        'libelle': 'Al-Asr',
        'places': 3,
        'conseillee': true,
        'langue': 'francais',
        'seconde': true,
        'enseignant': null,
        'eleves': <Object?>[
          <String, Object?>{
            ...yacine(),
            'id': 'amina',
            'prenom': 'Amina',
            'genre': 'female',
          },
          <String, Object?>{
            ...yacine(),
            'id': 'khadija',
            'prenom': 'Khadija',
            'genre': 'female',
          },
        ],
        'academie': heures(<int>[5, 6, 7], 22),
      },
      'enseignant': null,
    },
  ],
};

/// Un eleve et ses enseignants possibles.
Map<String, Object?> choixEnseignant({
  Map<String, Object?>? proposition,
  Map<String, Object?>? classe,
  String? empechement,
}) => <String, Object?>{
  'code': null,
  'eleve': yacine(),
  'voeu': voeu(<int>[3, 5, 7], 20, 15),
  'proposition': proposition,
  'classe': classe,
  'empechement': empechement,
  'total': 4,
  'enseignants': proposition != null
      ? const <Object?>[]
      : <Object?>[
          enseignant('Idris', attente: 15, avant: 15, finit: 1320),
          enseignant(
            'Salim',
            attente: 90,
            avant: 90,
            finit: 1245,
            autre: heures(<int>[3, 5, 7], 19),
            autreAcademie: heures(<int>[3, 5, 7], 21),
          ),
          enseignant(
            'Omar',
            seconde: true,
            classes: 0,
            minutes: 0,
            refus: <String, Object?>{'raison': 'autre', 'mot': 'Je voyage.'},
          ),
          enseignant('Hamza', etat: 'classes_pleines', classes: 3),
        ],
  'classes': <Object?>[
    <String, Object?>{
      'id': 'g1',
      'libelle': 'Zubayr',
      'places': 4,
      'choisie': true,
      'conseillee': true,
      'reserves': <Object?>['NIVEAU_ELOIGNE'],
      'eleves': <Object?>[
        <String, Object?>{...yacine(), 'id': 'adam', 'prenom': 'Adam'},
      ],
      'enseignant': enseignant('Idris'),
      'academie': heures(<int>[3, 5, 7], 21, 30),
    },
    <String, Object?>{
      'id': 'g2',
      'libelle': 'Anas',
      'places': 2,
      'langue': 'english',
      'hors_langue': true,
      'reserves': const <Object?>[],
      'eleves': <Object?>[
        <String, Object?>{...yacine(), 'id': 'bilal', 'prenom': 'Bilal'},
      ],
      'academie': heures(<int>[3, 5, 7], 22, 15),
    },
  ],
};

/// Le placement sur un faux serveur, sans photo.
List<Override> surchargesPlacer(FauxPlacer port) => <Override>[
  portPlacerProvider.overrideWithValue(port),
  photoPersonneProvider.overrideWith((_, _) async => null),
];

class FauxPlacer implements PortPlacer {
  FauxPlacer({
    this.liste = const <String, Object?>{'total': 0, 'eleves': <Object?>[]},
    this.choix = const <String, Object?>{'code': 'introuvable'},
    this.recus = const <Object?>[],
    this.trouve,
  });

  Map<String, Object?> liste;
  Map<String, Object?> choix;
  List<Object?> recus;
  Map<String, Object?>? trouve;

  /// Les gestes recus, en clair.
  final List<String> gestes = <String>[];

  /// Les heures vues a l'ecran, rendues avec chaque geste de la direction.
  final List<Object?> vus = <Object?>[];

  /// Les cles recues, dans l'ordre.
  final List<String> cles = <String>[];

  /// L'echec du prochain geste.
  Exception? echec;

  Map<String, Object?> donnees = const <String, Object?>{};

  Future<ReponseGeste> _geste(String g, [String? cle]) async {
    gestes.add(g);
    if (cle != null) cles.add(cle);
    final Exception? e = echec;
    if (e != null) {
      echec = null;
      throw e;
    }
    return ReponseGeste(ok: true, code: 'fait', donnees: donnees);
  }

  static String _h(List<HeureCours>? c) => c == null
      ? 'demande'
      : c.map((HeureCours h) => '${h.jour}:${h.heure}:${h.minute}').join(',');

  /// Les lots d'enseignants cherches, dans l'ordre.
  final List<int> lots = <int>[];

  /// Vrai : la recherche des enseignants echoue, la liste reste.
  bool rechercheEnPanne = false;

  @override
  Future<PageAPlacer> elevesAPlacer({
    int depuis = 0,
    int taille = 12,
    bool enseignants = true,
  }) async {
    if (echec case final Exception e) {
      echec = null;
      throw e;
    }
    if (enseignants) {
      lots.add(depuis);
      if (rechercheEnPanne) throw Exception('recherche');
    }
    return PageAPlacer.depuisJson(<String, Object?>{
      ...liste,
      'cherche': enseignants,
      'eleves': <Object?>[
        for (final Object? e
            in (liste['eleves']! as List<Object?>).skip(depuis).take(taille))
          <String, Object?>{
            ...e! as Map<String, Object?>,
            if (!enseignants) 'enseignant': null,
          },
      ],
    });
  }

  @override
  Future<ChoixEnseignant> enseignantsPour(
    String eleve, {
    List<HeureCours>? creneaux,
    String? fuseau,
  }) async {
    gestes.add('lire $eleve ${_h(creneaux)}');
    return ChoixEnseignant.depuisJson(<String, Object?>{
      ...choix,
      if (creneaux != null)
        'voeu': <String, Object?>{
          ...choix['voeu']! as Map<String, Object?>,
          'code': null,
          'creneaux': <Object?>[
            for (final HeureCours h in creneaux) h.versJson(),
          ],
          'academie': <Object?>[
            for (final HeureCours h in creneaux)
              HeureCours(h.jour, h.heure + 2, h.minute, h.duree).versJson(),
          ],
        },
    });
  }

  @override
  Future<List<JourJournee>> journee(
    String enseignant,
    String eleve, {
    List<HeureCours>? creneaux,
    String? fuseau,
  }) async => JourJournee.liste(journees());

  @override
  Future<ReponseGeste> proposer(
    String eleve,
    String enseignant, {
    required String cle,
    List<HeureCours>? creneaux,
    String? fuseau,
    Object? vu,
  }) {
    vus.add(vu);
    return _geste('proposer $eleve $enseignant ${_h(creneaux)}', cle);
  }

  @override
  Future<ReponseGeste> placerChez(
    String eleve,
    String enseignant, {
    required String cle,
    required String motif,
    List<HeureCours>? creneaux,
    String? fuseau,
    Object? vu,
  }) {
    vus.add(vu);
    return _geste('placer $eleve $enseignant ${_h(creneaux)}', cle);
  }

  @override
  Future<ReponseGeste> placerSansEnseignant(
    String eleve, {
    required String cle,
    List<HeureCours>? creneaux,
    String? fuseau,
    Object? vu,
  }) {
    vus.add(vu);
    return _geste('sans enseignant $eleve ${_h(creneaux)}', cle);
  }

  @override
  Future<ReponseGeste> retirerProposition(String id, {required String cle}) =>
      _geste('retirer $id', cle);

  @override
  Future<ReponseGeste> noterDeuxiemeLangue(
    String eleve,
    String langue, {
    required String cle,
  }) => _geste('langue $eleve $langue', cle);

  @override
  Future<ReponseGeste> annulerPlacement(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => _geste('annuler $eleve $classe', cle);

  @override
  Future<List<EleveRecu>> mesElevesProposes() async => EleveRecu.liste(recus);

  @override
  Future<ReponseGeste> repondre(
    String id, {
    required bool accepte,
    String? raison,
    String? mot,
  }) async {
    final ReponseGeste r = await _geste(
      'repondre $id ${accepte ? 'oui' : 'non $raison ${mot ?? ''}'}'.trim(),
    );
    recus = const <Object?>[];
    return r;
  }

  @override
  Future<EnseignantDeLEleve?> enseignantDe(String eleve) async =>
      EnseignantDeLEleve.depuisJson(trouve);
}
