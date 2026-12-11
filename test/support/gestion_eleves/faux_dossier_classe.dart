// CL-E3 : un faux port du dossier d'une classe, pour les tests qui ouvrent la
// fiche d'une classe. Il rend un dossier construit a partir d'une ligne, et
// garde les gestes recus.

import 'package:rewayah_academy/core/gestion_eleves/dossier_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Le JSON minimal d'un dossier (`dossier_classe`).
Map<String, Object?> dossierJson({
  required String id,
  String libelle = 'Classe test',
  String phase = 'active',
  String type = 'adulte',
  int effectif = 1,
  int capacite = 6,
  Map<String, Object?>? enseignant = const <String, Object?>{
    'id': 'ens-1',
    'prenom': 'Yusuf',
    'nom': 'Exemple',
  },
  List<Map<String, Object?>> aReprogrammer = const <Map<String, Object?>>[],
  List<Map<String, Object?>> aVenir = const <Map<String, Object?>>[],
  List<Map<String, Object?>> journal = const <Map<String, Object?>>[],
  bool gerer = true,
}) => <String, Object?>{
  'classe': <String, Object?>{
    'id': id,
    'libelle': libelle,
    'numero': 1,
    'phase': phase,
    'signaux': <String>[],
    'type': type,
    'genre': 'femmes',
    'mixte': false,
    'effectif': effectif,
    'capacite': capacite,
    'fuseau': 'Asia/Riyadh',
    'creneaux': <Map<String, Object?>>[
      <String, Object?>{'jour': 2, 'heure': 18, 'duree': 60},
    ],
    'enseignant': enseignant,
  },
  'eleves': <Object?>[],
  'enseignant': enseignant,
  'seances': <String, Object?>{
    'aReprogrammer': aReprogrammer,
    'aVenir': aVenir,
    'passees': <Object?>[],
  },
  'reglages': <String, Object?>{
    'capacite': capacite,
    'nom': libelle,
    'langue': 'francais',
  },
  'journal': <String, Object?>{'gestes': journal, 'mouvements': <Object?>[]},
  'droits': <String, Object?>{
    'placer': gerer,
    'transferer': gerer,
    'gerer': gerer,
    'voirEleves': true,
  },
};

/// Un geste recu par le faux.
typedef GesteRecu = ({String nom, String cible, Object? valeur, String motif});

/// Le faux port.
class FauxDossierClasse implements PortDossierClasse {
  /// Cree le faux ; [dossiers] : le JSON rendu par classe.
  FauxDossierClasse(this.dossiers, {this.refus});

  /// Le JSON de chaque classe connue.
  final Map<String, Map<String, Object?>> dossiers;

  /// Le code de refus a rendre a tout geste, quand il est pose.
  String? refus;

  /// Les gestes recus.
  final List<GesteRecu> gestes = <GesteRecu>[];

  /// Le nombre de lectures.
  int lectures = 0;

  Future<ReponseGeste> _geste(
    String nom,
    String cible,
    Object? valeur,
    String motif,
  ) async {
    gestes.add((nom: nom, cible: cible, valeur: valeur, motif: motif));
    final String? code = refus;
    if (code != null) throw GesteRefuse(code);
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<DossierClasse?> lire(String classe) async {
    lectures++;
    return DossierClasse.depuisJson(dossiers[classe]);
  }

  @override
  Future<ReponseGeste> reglerClasse(
    String classe,
    ChangementsClasse changements, {
    required String motif,
    required String cle,
  }) => _geste('regler_classe', classe, changements.versJson(), motif);

  @override
  Future<ReponseGeste> fermerClasse(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  }) async {
    final ReponseGeste r = await _geste(
      'fermer_classe',
      classe,
      nature.valeurSql,
      motif,
    );
    final Map<String, Object?>? d = dossiers[classe];
    if (d != null) {
      dossiers[classe] = <String, Object?>{
        ...d,
        'classe': <String, Object?>{
          ...(d['classe']! as Map<String, Object?>),
          'phase': 'fermee',
        },
      };
    }
    return r;
  }

  @override
  Future<ReponseGeste> fixerDateSeance(
    String report,
    DateTime debut, {
    required String cle,
    String? motif,
  }) => _geste('fixer_date_seance', report, debut, motif ?? '');
}
