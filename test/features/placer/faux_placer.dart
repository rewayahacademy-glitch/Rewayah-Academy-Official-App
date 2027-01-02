// Le port du placement, en memoire : les reponses ont la forme exacte du
// serveur (`20261226402710`), des prenoms inventes.
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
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
};

Map<String, Object?> enseignant(
  String prenom, {
  String etat = 'libre',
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
  'classes': classes,
  'minutes': minutes,
  'attente': attente,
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

  @override
  Future<PageAPlacer> elevesAPlacer({int depuis = 0}) async {
    if (echec case final Exception e) {
      echec = null;
      throw e;
    }
    return PageAPlacer.depuisJson(liste);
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
  }) => _geste('proposer $eleve $enseignant ${_h(creneaux)}', cle);

  @override
  Future<ReponseGeste> placerChez(
    String eleve,
    String enseignant, {
    required String cle,
    required String motif,
    List<HeureCours>? creneaux,
    String? fuseau,
  }) => _geste('placer $eleve $enseignant ${_h(creneaux)}', cle);

  @override
  Future<ReponseGeste> retirerProposition(String id, {required String cle}) =>
      _geste('retirer $id', cle);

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
