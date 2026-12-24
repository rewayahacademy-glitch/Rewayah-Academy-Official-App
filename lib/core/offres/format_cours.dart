// En classe, ou un cours individuel sur demande. La classe est le choix par
// defaut partout.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vitrine.dart';

/// Comment un eleve suit ses cours. Le nom est le code du serveur.
enum FormatCours {
  /// Avec quelques autres eleves.
  classe,

  /// Seul avec l'enseignant, sur demande.
  individuel;

  /// Lit un code ; inconnu ou absent, c'est la classe.
  static FormatCours depuisSql(Object? code) =>
      code == individuel.name ? individuel : classe;
}

/// Une demande individuelle envoyee, telle que la famille l'a lue.
@immutable
class DemandeIndividuelle {
  /// Cree la demande.
  const DemandeIndividuelle({
    required this.id,
    required this.dureeMinutes,
    required this.seancesSemaine,
    required this.prixMineur,
  });

  /// L'identifiant de la demande.
  final String id;

  /// La duree d'une seance, le jour de la demande.
  final int dureeMinutes;

  /// Les seances par semaine.
  final int seancesSemaine;

  /// Le prix du mois montre ce jour-la.
  final int prixMineur;

  /// Lit la demande, ou `null` si la reponse n'a pas la forme attendue.
  static DemandeIndividuelle? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    final Object? duree = json['duree_minutes'];
    final Object? seances = json['seances_semaine'];
    final Object? prix = json['prix_mineur'];
    if (id is! String || duree is! int || seances is! int || prix is! int) {
      return null;
    }
    return DemandeIndividuelle(
      id: id,
      dureeMinutes: duree,
      seancesSemaine: seances,
      prixMineur: prix,
    );
  }
}

/// Le choix d'un eleve et sa demande individuelle en cours.
typedef FormatEleve = ({FormatCours format, DemandeIndividuelle? demande});

/// Les choix lus dans la reponse de `formats_cours_foyer()`, par eleve.
Map<String, FormatEleve> formatsDepuisJson(Object? reponse) =>
    <String, FormatEleve>{
      if (reponse is List)
        for (final Object? l in reponse)
          if (l is Map && l['eleve_id'] is String)
            l['eleve_id'] as String: (
              format: FormatCours.depuisSql(l['format']),
              demande: DemandeIndividuelle.depuisJson(l['demande']),
            ),
    };

/// Le choix de la famille : le lire, le changer, demander un cours individuel.
abstract interface class PortFormatCours {
  /// Le choix de chaque eleve du foyer.
  Future<Map<String, FormatEleve>> lire();

  /// Retient un choix. Ne demande rien a la direction.
  Future<void> choisir({required String eleveId, required FormatCours format});

  /// Envoie la demande : les jours et l'heure de la famille. [cle] rend
  /// l'envoi idempotent.
  Future<ChoixVitrine> demander({
    required String eleveId,
    required String fuseau,
    required String cle,
    required VoeuVitrine voeu,
  });
}

/// Le port employe par l'application ; `null` : seule la classe se propose.
final Provider<PortFormatCours?> portFormatCoursProvider =
    Provider<PortFormatCours?>((Ref _) => null);

/// Les choix du foyer. Pas lus, chaque eleve est en classe, comme avant.
final FutureProvider<Map<String, FormatEleve>> formatsFoyerProvider =
    FutureProvider<Map<String, FormatEleve>>((Ref ref) async {
      final PortFormatCours? port = ref.watch(portFormatCoursProvider);
      if (port == null) return const <String, FormatEleve>{};
      try {
        return await port.lire();
      } on Object {
        return const <String, FormatEleve>{};
      }
    });
