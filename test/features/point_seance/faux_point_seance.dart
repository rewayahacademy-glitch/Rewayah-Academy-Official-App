// Un faux port pour les tests et les captures (donnees de demonstration).

import 'package:rewayah_academy/core/point_seance/passage_cahier.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';

/// La page d'un point a faire : la page 14 notee par la salle (le point
/// precedent s'etait arrete page 12), Aicha tiree, Bilal et Chams « A suivi »,
/// Dalia absente.
Map<String, Object?> pointAFaireBrut({bool envoye = false, int? page = 14}) =>
    <String, Object?>{
      'session_id': 's1',
      'groupe_id': 'g1',
      'classe': 'An-Nour',
      'debut': '2026-11-12T17:00:00Z',
      'fin': '2026-11-12T18:00:00Z',
      'tenue': true,
      'envoye': envoye,
      'peut_envoyer': true,
      'envoye_le': envoye ? '2026-11-12T18:05:00Z' : null,
      'modifiable_jusqua': envoye ? '2026-11-13T18:05:00Z' : null,
      'eleve_tire': 'e1',
      'note': envoye ? 'Bilal confond ba et ta.' : null,
      'page_arret': page,
      'page_salle': !envoye && page != null,
      'page_depart': 12,
      'eleves': <Object?>[
        <String, Object?>{
          'student_id': 'e1',
          'prenom': 'Aïcha',
          'etape': 'Les lettres',
          'tire': true,
          'reponse': envoye ? 'acquis' : null,
        },
        <String, Object?>{
          'student_id': 'e2',
          'prenom': 'Bilal',
          'etape': 'Les lettres',
          'tire': false,
          'reponse': envoye ? 'a_renforcer' : 'a_suivi',
        },
        <String, Object?>{
          'student_id': 'e3',
          'prenom': 'Chams',
          'etape': 'Les voyelles',
          'tire': false,
          'reponse': 'a_suivi',
        },
      ],
      'hors_point': <Object?>[
        <String, Object?>{
          'student_id': 'e4',
          'prenom': 'Dalia',
          'presence': 'absente',
        },
      ],
    };

/// Le meme point avec Aicha pour seule presente.
Map<String, Object?> pointUnSeulPresent({bool envoye = false}) {
  final Map<String, Object?> brut = pointAFaireBrut(envoye: envoye);
  return <String, Object?>{
    ...brut,
    'eleves': <Object?>[(brut['eleves']! as List<Object?>).first],
  };
}

/// La meme seance quand personne n'est reste assez longtemps ; [partiel] : Dalia
/// est restee dix minutes ; [closeLe] : l'ancien cahier l'avait deja close.
Map<String, Object?> pointSansPresent({
  bool partiel = false,
  String? closeLe,
}) => <String, Object?>{
  ...pointAFaireBrut(page: null),
  'eleve_tire': null,
  'close_le': closeLe,
  'peut_envoyer': closeLe == null,
  'eleves': const <Object?>[],
  'a_ajouter': <Object?>[
    if (partiel) <String, Object?>{'student_id': 'e4', 'prenom': 'Dalia'},
  ],
  'hors_point': <Object?>[
    <String, Object?>{
      'student_id': 'e4',
      'prenom': 'Dalia',
      'presence': partiel ? 'partielle' : 'absente',
    },
    <String, Object?>{
      'student_id': 'e5',
      'prenom': 'Elias',
      'presence': 'excusee',
    },
  ],
};

/// L'historique d'un eleve « A renforcer » ; [academie] : avec la note, le
/// tirage et « deux de suite » (enseignant, direction).
Map<String, Object?> historiqueBrut({bool academie = false}) =>
    <String, Object?>{
      'eleve_id': 'e2',
      'lecteur': academie ? 'academie' : 'famille',
      'synthese': <String, Object?>{
        'etape': 'Les lettres',
        'points': 4,
        'acquis': 2,
        'a_renforcer': true,
        'a_renforcer_depuis': '2026-11-12T17:00:00Z',
        'travail': 'cible',
        if (academie) 'deux_de_suite': true,
      },
      'seances': <Object?>[
        <String, Object?>{
          'session_id': 's4',
          'debut': '2026-11-12T17:00:00Z',
          'presence': 'presente',
          'point': true,
          'reponse': 'a_renforcer',
          'travail': 'cible',
          'page_arret': 14,
          if (academie) 'tire': true,
          if (academie) 'note': 'Bilal confond ba et ta.',
        },
        <String, Object?>{
          'session_id': 's3',
          'debut': '2026-11-10T17:00:00Z',
          'presence': 'absente',
          'point': true,
        },
        <String, Object?>{
          'session_id': 's2',
          'debut': '2026-11-07T17:00:00Z',
          'presence': 'presente',
          'point': true,
          'reponse': 'a_renforcer',
          'travail': 'cible',
        },
        <String, Object?>{
          'session_id': 's1',
          'debut': '2026-11-05T17:00:00Z',
          'presence': 'presente',
          'point': true,
          'reponse': 'a_suivi',
          'travail': 'relire',
        },
      ],
    };

/// Un faux port : rend ce qu'on lui donne, garde ce qu'on lui envoie.
class FauxPointSeance implements PortPointSeance {
  /// Cree le faux.
  FauxPointSeance({
    this.point,
    this.historiqueRendu,
    this.etatsRendus = const EtatsPoints(),
    this.erreurListe = false,
    this.erreurLecture = false,
    this.refus,
  });

  /// La page rendue (brute, comme le serveur).
  Map<String, Object?>? point;

  /// L'historique rendu (brut) ; nul : le serveur ne l'ouvre pas.
  Map<String, Object?>? historiqueRendu;

  /// La regle et l'etat des seances recentes.
  EtatsPoints etatsRendus;

  /// La lecture de l'etat des points echoue.
  bool erreurListe;

  /// La lecture echoue.
  bool erreurLecture;

  /// Le refus leve a l'envoi.
  RefusPoint? refus;

  /// Le serveur recoit l'envoi, mais sa reponse se perd (une fois par envoi).
  bool reponsePerdue = false;

  /// Chaque appel d'envoi, reussi ou non.
  final List<({String? envoi, bool correction})> essais =
      <({String? envoi, bool correction})>[];

  /// Les identifiants deja recus.
  final Set<String> recus = <String>{};

  /// Les envois recus.
  final List<Map<String, ReponsePoint>> envois = <Map<String, ReponsePoint>>[];

  /// Les passages et les remarques du dernier appel.
  Map<String, List<PassageCahier>> passagesRecus =
      const <String, List<PassageCahier>>{};

  /// Voir [passagesRecus].
  Map<String, Set<RemarquePoint>> remarquesRecues =
      const <String, Set<RemarquePoint>>{};

  /// Les notes recues.
  final List<String?> notes = <String?>[];

  /// Les pages d'arret recues.
  final List<int?> pages = <int?>[];

  /// Le refus leve quand la presence se corrige.
  RefusPoint? refusPresence;

  /// La presence est corrigee, mais la reponse se perd.
  bool presencePerdue = false;

  /// Les presences corrigees : l'eleve et son motif.
  final List<(String, String)> presences = <(String, String)>[];

  @override
  Future<void> corrigerPresence(
    String seanceId, {
    required String eleveId,
    required String motif,
  }) async {
    if (refusPresence != null) throw EchecPointSeance(refusPresence!);
    presences.add((eleveId, motif));
    // Comme le serveur : il passe des absents aux presents.
    final Map<String, Object?> brut = point!;
    final Map<Object?, Object?> lui = (brut['hors_point']! as List<Object?>)
        .cast<Map<Object?, Object?>>()
        .firstWhere((Map<Object?, Object?> h) => h['student_id'] == eleveId);
    point = <String, Object?>{
      ...brut,
      'eleves': <Object?>[
        ...brut['eleves']! as List<Object?>,
        <String, Object?>{
          'student_id': eleveId,
          'prenom': lui['prenom'],
          'tire': false,
          'reponse': 'a_suivi',
        },
      ],
      'hors_point': <Object?>[
        for (final Object? h in brut['hors_point']! as List<Object?>)
          if (!identical(h, lui)) h,
      ],
    };
    if (presencePerdue) throw const EchecPointSeance(RefusPoint.reseau);
  }

  @override
  Future<PointSeance?> lire(String seanceId) async {
    if (erreurLecture) throw StateError('lecture');
    if (refus == RefusPoint.reseau) {
      throw const EchecPointSeance(RefusPoint.reseau);
    }
    return PointSeance.depuisLecture(point);
  }

  @override
  Future<PointSeance?> envoyer(
    String seanceId,
    Map<String, ReponsePoint> reponses, {
    String? note,
    int? pageArret,
    String? envoiId,
    bool correction = false,
    Map<String, List<PassageCahier>> passages =
        const <String, List<PassageCahier>>{},
    Map<String, Set<RemarquePoint>> remarques =
        const <String, Set<RemarquePoint>>{},
  }) async {
    passagesRecus = passages;
    remarquesRecues = remarques;
    essais.add((envoi: envoiId, correction: correction));
    if (reponsePerdue && envoiId != null && !recus.contains(envoiId)) {
      recus.add(envoiId);
      _recevoir(reponses, note, pageArret);
      throw const EchecPointSeance(RefusPoint.reseau);
    }
    // Comme le serveur : le meme envoi ne compte qu'une fois.
    if (envoiId != null && recus.contains(envoiId)) {
      return PointSeance.depuisLecture(point);
    }
    if (refus != null) throw EchecPointSeance(refus!);
    if (envoiId != null) recus.add(envoiId);
    _recevoir(reponses, note, pageArret);
    return PointSeance.depuisLecture(point);
  }

  void _recevoir(Map<String, ReponsePoint> reponses, String? note, int? page) {
    envois.add(Map<String, ReponsePoint>.of(reponses));
    notes.add(note);
    pages.add(page);
    point = pointAFaireBrut(envoye: true, page: page);
  }

  @override
  Future<List<PointAFaire>> aFaire() async => const <PointAFaire>[];

  @override
  Future<EtatsPoints> etats() async {
    if (erreurListe) throw StateError('etats des points');
    return etatsRendus;
  }

  @override
  Future<HistoriqueSeances?> historique(String eleveId) async {
    if (erreurLecture) throw StateError('lecture');
    return HistoriqueSeances.depuisLecture(historiqueRendu);
  }
}
