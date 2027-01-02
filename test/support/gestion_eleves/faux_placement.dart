import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Un faux du placement : il note chaque geste recu.
class FauxPlacement implements PortPlacement {
  /// Cree le faux.
  FauxPlacement();

  /// Les gestes recus, dans l'ordre : `nom` et ses parametres.
  final List<({String geste, Map<String, Object?> params})> gestes =
      <({String geste, Map<String, Object?> params})>[];

  /// Une erreur a lever a chaque geste.
  Exception? erreurGeste;

  bool sansDisponibilite = false;

  /// Ce que devient le cours en cours (`maintenant`, `tenue`, `occupe`).
  String? seanceEnCours;

  /// Jusqu'a quand le nomme peut entrer.
  DateTime? peutEntrerJusqua;

  /// Le resultat des gestes groupes.
  ResultatPlacements resultat = const ResultatPlacements(
    ok: true,
    code: 'fait',
    lignes: <LignePlacement>[],
  );

  /// Le reglage de mixite.
  bool mixite = false;

  /// La reponse de `relancer_eleves_a_placer` ; nulle : toutes les familles
  /// sont prevenues.
  ReponseGeste? reponseRelance;

  ReponseGeste _fait(String geste, Map<String, Object?> params) {
    gestes.add((geste: geste, params: params));
    if (erreurGeste != null) throw erreurGeste!;
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> placer(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) async => _fait('placer', <String, Object?>{
    'eleve': eleve,
    'classe': classe,
    'cle': cle,
  });

  @override
  Future<ResultatPlacements> accepterEtPlacer(
    String demande,
    int version,
    List<PlacementApprenant> placements, {
    required String motif,
    required String cle,
  }) async {
    _fait('accepterEtPlacer', <String, Object?>{
      'demande': demande,
      'version': version,
      'placements': <Map<String, Object?>>[
        for (final PlacementApprenant p in placements) p.versJson(),
      ],
      'cle': cle,
    });
    return resultat;
  }

  @override
  Future<ResultatPlacements> placerPlusieurs(
    List<PlacementEleve> placements, {
    required String motif,
    required String cle,
  }) async {
    _fait('placerPlusieurs', <String, Object?>{
      'placements': <Map<String, Object?>>[
        for (final PlacementEleve p in placements) p.versJson(),
      ],
      'cle': cle,
    });
    return resultat;
  }

  @override
  Future<ReponseGeste> retirerDeClasse(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) async => _fait('retirerDeClasse', <String, Object?>{
    'eleve': eleve,
    'classe': classe,
  });

  @override
  Future<ReponseGeste> enregistrerDepart(
    String eleve,
    DateTime dateEffet,
    NatureDepart nature, {
    required String motif,
    required String cle,
  }) async => _fait('enregistrerDepart', <String, Object?>{
    'eleve': eleve,
    'nature': nature.code,
  });

  @override
  Future<ReponseGeste> annulerDepart(
    String eleve, {
    required String motif,
    required String cle,
  }) async => _fait('annulerDepart', <String, Object?>{'eleve': eleve});

  @override
  Future<bool> mixiteEnfants() async => mixite;

  @override
  Future<ReponseGeste> reglerMixiteEnfants(
    bool active, {
    required String motif,
    required String cle,
  }) async {
    mixite = active;
    return _fait('reglerMixite', <String, Object?>{'active': active});
  }

  /// Le reglage de la photo obligatoire.
  bool photo = true;

  /// Une erreur a lever a la lecture des reglages.
  Exception? erreurLecture;

  @override
  Future<ReglagesPlacement> reglagesPlacement() async {
    if (erreurLecture != null) throw erreurLecture!;
    return (mixiteEnfants: mixite, photoEnfantObligatoire: photo);
  }

  @override
  Future<ReponseGeste> reglerPhotoEnfantObligatoire(
    bool valeur, {
    required String motif,
    required String cle,
  }) async {
    final ReponseGeste r = _fait('reglerPhoto', <String, Object?>{
      'valeur': valeur,
      'motif': motif,
      'cle': cle,
    });
    photo = valeur;
    return r;
  }

  @override
  Future<ReponseGeste> changerEnseignantClasse(
    String classe,
    String enseignant, {
    required String motif,
    required String cle,
  }) async {
    final ReponseGeste r = _fait('changerEnseignant', <String, Object?>{
      'classe': classe,
      'enseignant': enseignant,
      'motif': motif,
      'cle': cle,
    });
    return ReponseGeste(
      ok: r.ok,
      code: r.code,
      donnees: <String, Object?>{
        'sansDisponibilite': sansDisponibilite,
        'seanceEnCours': seanceEnCours,
        'peutEntrerJusqua': peutEntrerJusqua?.toIso8601String(),
      },
    );
  }

  @override
  Future<ReponseGeste> relancerAPlacer(
    List<String> eleves, {
    required String cle,
    String? motif,
  }) async {
    _fait('relancerAPlacer', <String, Object?>{
      'eleves': eleves,
      'motif': motif,
      'cle': cle,
    });
    return reponseRelance ??
        ReponseGeste(
          ok: true,
          code: 'fait',
          params: <String, Object?>{'n': eleves.length},
          donnees: <String, Object?>{
            'relances': eleves.length,
            'refus': const <Object?>[],
          },
        );
  }
}
