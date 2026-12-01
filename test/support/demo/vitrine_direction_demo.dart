// Un port factice de la vitrine cote direction (VT-D). Les tests lui donnent
// les lignes, la vitrine (le JSON exact de la projection serveur) et le sort
// d'un placement ; il ne calcule rien.
import 'package:rewayah_academy/core/gestion_eleves/port_vitrine_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// La vitrine d'un eleve telle que le serveur la rend : la MEME forme pour la
/// famille (`vitrine_pour_eleve`) et pour la direction
/// (`apercu_vitrine_eleve`).
Map<String, Object?> vitrineJson({
  List<Map<String, Object?>> cartes = const <Map<String, Object?>>[],
  List<Map<String, Object?>> prerequis = const <Map<String, Object?>>[],
  bool fin = true,
  String? curseur,
}) => <String, Object?>{
  'version': 1,
  'sujet': <String, Object?>{
    'prenom': 'Yasmine',
    'type_public': 'enfant',
    'fuseau': 'Europe/Paris',
    'voeu': <String, Object?>{'mode': 'aucun', 'creneaux': <Object?>[]},
    'prerequis': prerequis,
  },
  'cartes': cartes,
  'suite': <String, Object?>{
    'code': cartes.isEmpty
        ? 'AUCUN_CRENEAU_PUBLIE'
        : 'VOEU_PERSONNALISE_POSSIBLE',
  },
  'page': <String, Object?>{
    'taille': 12,
    'fin': fin,
    'curseur_suivant': curseur,
  },
};

/// Une carte de la projection.
Map<String, Object?> carteJson(
  String jeton, {
  String etat = 'place',
  bool conseillee = true,
  int jour = 1,
  int heure = 18,
  String? titre,
}) => <String, Object?>{
  'carte': jeton,
  'etat': etat,
  'conseillee': conseillee,
  'creneaux': <Object?>[
    <String, Object?>{
      'jour': jour,
      'heure': heure,
      'minute': 0,
      'duree': 60,
      'varie_selon_saison': false,
    },
  ],
  'langue': 'francais',
  'cote': 'femmes',
  'enseignant': titre == null ? null : <String, Object?>{'titre_public': titre},
  'raisons': <Object?>[],
};

/// Une ligne de la file des choix de classe.
Map<String, Object?> choixJson(
  String demande, {
  String prenom = 'Yasmine',
  String classe = 'Filles du lundi',
  bool peutPlacer = true,
  bool dejaEnClasse = false,
}) => <String, Object?>{
  'demande_id': demande,
  'cree_le': '2026-11-30T10:00:00Z',
  'eleve': <String, Object?>{
    'id': 'eleve-$demande',
    'prenom': prenom,
    'nom': 'Exemple',
    'type_public': 'enfant',
  },
  'classe': <String, Object?>{
    'id': 'classe-$demande',
    'libelle': classe,
    'numero': null,
    'effectif': 3,
    'seuil_max': 5,
  },
  'jours': <Object?>[1],
  'heures_locales': <Object?>[18],
  'fuseau': 'Europe/Paris',
  'deja_en_classe': dejaEnClasse,
  'peut_placer': peutPlacer,
};

/// Le port factice.
/// VT-CARTES-E : une carte de la vitrine d'un profil, au format du serveur
/// (`vitrine_profil_direction`) : la carte de la famille, plus `offre` et
/// `groupe`. Valeurs fictives.
Map<String, Object?> carteProfilJson(
  String id, {
  String sorte = 'cellule',
  List<int> jours = const <int>[2, 4, 6],
  int heure = 17,
  int? enseignants = 8,
  String cote = 'filles',
  String? offre,
  String? groupe,
}) => <String, Object?>{
  'carte': id,
  'sorte': sorte,
  'etat': 'place',
  'conseillee': false,
  'langue': 'francais',
  'cote': cote,
  'nb_enseignants': enseignants,
  'creneaux': <Map<String, Object?>>[
    for (final int j in jours)
      <String, Object?>{
        'jour': j,
        'heure': heure,
        'minute': 0,
        'duree': 60,
        'varie_selon_saison': false,
      },
  ],
  'offre': offre,
  'groupe': groupe,
};

class VitrineDirectionFausse implements PortVitrineDirection {
  /// Cree le port.
  VitrineDirectionFausse({
    List<Map<String, Object?>> lignes = const <Map<String, Object?>>[],
    Map<String, Object?>? vitrine,
    this.refus,
    this.erreurFile = false,
    this.erreurPlacement = false,
    this.branche = false,
    this.actif = false,
    List<Map<String, Object?>>? cartesProfil,
    this.erreurProfil = false,
    this.tailleProfil = 24,
  }) : cartesProfil =
           cartesProfil ??
           <Map<String, Object?>>[
             carteProfilJson(
               'k-classe',
               sorte: 'classe',
               heure: 18,
               enseignants: null,
               groupe: 'g1',
             ),
             carteProfilJson('k-offre', sorte: 'offre', offre: 'o1'),
             carteProfilJson('k-cellule', jours: <int>[1, 3, 5], heure: 19),
           ],
       _lignes = List<Map<String, Object?>>.of(lignes),
       _vitrine = vitrine ?? vitrineJson();

  final List<Map<String, Object?>> _lignes;
  final Map<String, Object?> _vitrine;

  /// Le serveur sait placer directement.
  final bool branche;

  /// Le reglage est allume.
  bool actif;

  /// Un refus de la porte du placement (code), ou `null` : le placement reussit.
  final GesteRefuse? refus;

  /// La lecture de la file echoue.
  bool erreurFile;

  /// L'ecriture n'aboutit pas (reseau).
  bool erreurPlacement;

  /// Les demandes placees (identifiant, cle).
  final List<(String, String)> places = <(String, String)>[];

  /// Les apercus demandes (eleve).
  final List<String> apercus = <String>[];

  /// Les reglages demandes.
  final List<bool> reglages_ = <bool>[];

  /// Les cartes de la vitrine d'un profil, dans l'ordre du serveur.
  List<Map<String, Object?>> cartesProfil;

  /// La lecture de la vitrine d'un profil echoue.
  bool erreurProfil;

  /// Le nombre de cartes par page.
  final int tailleProfil;

  /// Les profils lus, avec leur curseur.
  final List<(ProfilVitrine, String?)> profils = <(ProfilVitrine, String?)>[];

  @override
  Future<PageVitrineDirection> vitrineProfil(
    ProfilVitrine profil, {
    String? curseur,
  }) async {
    profils.add((profil, curseur));
    if (erreurProfil) throw StateError('profil');
    final int debut = curseur == null ? 0 : int.parse(curseur);
    final int fin = (debut + tailleProfil).clamp(0, cartesProfil.length);
    return PageVitrineDirection.depuisJson(<String, Object?>{
      'cartes': cartesProfil.sublist(debut, fin),
      'page': <String, Object?>{
        'fin': fin >= cartesProfil.length,
        'curseur_suivant': '$fin',
      },
    });
  }

  @override
  Future<FileChoixClasse> file({int decalage = 0, int taille = 50}) async {
    if (erreurFile) throw StateError('file');
    return FileChoixClasse.depuisJson(<String, Object?>{
      'total': _lignes.length,
      'lignes': _lignes,
      'page': const <String, Object?>{'fin': true},
    });
  }

  @override
  Future<ReponseGeste> placer(
    String demande, {
    required String motif,
    required String cle,
  }) async {
    if (erreurPlacement) throw StateError('reseau');
    if (refus != null) throw refus!;
    places.add((demande, cle));
    _lignes.removeWhere((Map<String, Object?> l) => l['demande_id'] == demande);
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ApercuVitrine> apercu(String eleve, {String? curseur}) async {
    apercus.add(eleve);
    return ApercuVitrine.depuisJson(_vitrine);
  }

  @override
  Future<ReglagesVitrine> reglages() async => ReglagesVitrine(
    placementDirectFamille: actif,
    placementDirectBranche: branche,
    cartesMax: 24,
  );

  @override
  Future<ReponseGeste> reglerPlacementDirect(
    bool actif, {
    required String motif,
    required String cle,
  }) async {
    reglages_.add(actif);
    if (!branche && actif) throw const GesteRefuse('non_branche');
    this.actif = actif;
    return const ReponseGeste(ok: true, code: 'fait');
  }
}
