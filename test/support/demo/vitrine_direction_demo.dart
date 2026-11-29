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
  }) : _lignes = List<Map<String, Object?>>.of(lignes),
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
