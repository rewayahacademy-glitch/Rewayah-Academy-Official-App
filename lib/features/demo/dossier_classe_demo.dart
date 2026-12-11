// CL-E3 : le dossier d'une classe en demonstration. La lecture est tiree des
// classes fictives (`groupesProvider` surcharge par la demonstration) ; les
// gestes repondent « indisponible » (`CapaciteIndisponible`), comme les
// autres services admin de la demonstration : aucun faux succes. Jamais en
// production (garde de `mode_demonstration.dart`).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../core/admin/service_groupes.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/gestion_eleves/dossier_classe.dart';
import '../../core/gestion_eleves/reponse_geste.dart';

/// Le JSON de `dossier_classe` pour une classe de l'ancienne liste : la ligne
/// de la classe, aucune seance, aucun geste au journal.
Map<String, Object?> dossierJsonDeGroupe(GroupeAdmin g, {bool gerer = true}) {
  final Map<String, Object?>? enseignant = g.teacherId.isEmpty
      ? null
      : <String, Object?>{
          'id': g.teacherId,
          'prenom': g.teacherPrenom,
          'nom': g.teacherNom,
        };
  return <String, Object?>{
    'classe': <String, Object?>{
      'id': g.id,
      'libelle': g.libelle,
      'numero': 1,
      'phase': !g.actif
          ? 'fermee'
          : enseignant == null
          ? 'sans_enseignant'
          : 'active',
      'signaux': <String>[],
      'type': g.type.valeurSql,
      'genre': 'indetermine',
      'mixte': false,
      'effectif': g.nombreMembres,
      'capacite': g.seuilMax,
      'fuseau': g.creneau.fuseau,
      'creneaux': <Map<String, Object?>>[
        <String, Object?>{
          'jour': g.creneau.jour,
          'heure': g.creneau.heure,
          'minute': g.creneau.minute,
          'duree': 60,
        },
      ],
      'enseignant': enseignant,
    },
    'eleves': <Object?>[],
    'enseignant': enseignant,
    'seances': <String, Object?>{
      'aReprogrammer': <Object?>[],
      'aVenir': <Object?>[],
      'passees': <Object?>[],
    },
    'reglages': <String, Object?>{'capacite': g.seuilMax, 'nom': g.libelle},
    'journal': <String, Object?>{
      'gestes': <Object?>[],
      'mouvements': <Object?>[],
    },
    'droits': <String, Object?>{
      'placer': gerer,
      'transferer': gerer,
      'gerer': gerer,
      'voirEleves': true,
    },
  };
}

/// Le dossier de demonstration : lu des classes fictives.
class DossierClasseDemo implements PortDossierClasse {
  /// Cree le port ; [classes] rend les classes fictives.
  const DossierClasseDemo(this.classes);

  /// Les classes fictives.
  final Future<List<GroupeAdmin>> Function() classes;

  static Future<Never> _indisponible() =>
      Future<Never>.error(const CapaciteIndisponible('AD-BR-DEMO'));

  @override
  Future<DossierClasse?> lire(String classe) async {
    final GroupeAdmin? g = (await classes())
        .where((GroupeAdmin x) => x.id == classe)
        .firstOrNull;
    return g == null ? null : DossierClasse.depuisJson(dossierJsonDeGroupe(g));
  }

  @override
  Future<ReponseGeste> reglerClasse(
    String classe,
    ChangementsClasse changements, {
    required String motif,
    required String cle,
  }) => _indisponible();

  @override
  Future<ReponseGeste> fermerClasse(
    String classe,
    NatureFermeture nature, {
    required String motif,
    required String cle,
  }) => _indisponible();

  @override
  Future<ReponseGeste> fixerDateSeance(
    String report,
    DateTime debut, {
    required String cle,
    String? motif,
  }) => _indisponible();
}

/// La surcharge de la demonstration (et des tests qui montent l'ancienne
/// liste) : le dossier relit `groupesProvider`.
Override portDossierDepuisGroupes() => portDossierClasseProvider.overrideWith(
  (Ref ref) => DossierClasseDemo(() => ref.read(groupesProvider.future)),
);
