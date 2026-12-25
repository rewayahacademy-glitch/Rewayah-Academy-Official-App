// En classe, ou un cours individuel sur demande. La classe est le choix par
// defaut partout.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../finance/montant.dart';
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

/// Le choix du cours tel que la direction le lit. Le nom est le code du
/// serveur ; un eleve deja dans une classe n'en a pas (`null` : rien a dire).
enum ChoixCours {
  /// A choisi la classe.
  classe,

  /// A choisi le cours individuel.
  individuel,

  /// N'a pas encore choisi.
  aucun;

  /// Lit un code ; inconnu, absent ou sans objet, c'est `null`.
  static ChoixCours? depuisSql(Object? code) =>
      values.where((ChoixCours c) => c.name == code).firstOrNull;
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

  /// Le prix du mois montre ce jour-la ; `null` pour un eleve mineur, a qui le
  /// serveur ne dit aucun prix.
  final int? prixMineur;

  /// Lit la demande, ou `null` si la reponse n'a pas la forme attendue.
  static DemandeIndividuelle? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? id = json['id'];
    final Object? duree = json['duree_minutes'];
    final Object? seances = json['seances_semaine'];
    final Object? prix = json['prix_mineur'];
    if (id is! String || duree is! int || seances is! int) {
      return null;
    }
    return DemandeIndividuelle(
      id: id,
      dureeMinutes: duree,
      seancesSemaine: seances,
      prixMineur: prix is int ? prix : null,
    );
  }
}

/// Ce que la direction a accorde a un eleve (prix special, bourse, acces
/// offert) : les prix que sa famille paiera, calcules par le serveur comme la
/// mensualite. Jamais un calcul d'ecran.
@immutable
class PrixAccorde {
  /// Cree le prix accorde.
  const PrixAccorde({
    required this.classe,
    required this.individuel,
    required this.offert,
    required this.dernierMois,
  });

  /// Le mois en classe.
  final Montant classe;

  /// Le mois en cours individuel.
  final Montant individuel;

  /// Vrai quand rien n'est a payer.
  final bool offert;

  /// Le dernier mois a ce prix ; ensuite, le prix public.
  final DateTime dernierMois;

  /// Lit l'accord, ou `null` : rien d'accorde, ou une reponse illisible.
  static PrixAccorde? depuisJson(Object? json) {
    if (json is! Map) return null;
    final Object? classe = json['classe_mineur'];
    final Object? individuel = json['individuel_mineur'];
    final Object? devise = json['devise'];
    final DateTime? mois = DateTime.tryParse('${json['dernier_mois']}');
    if (classe is! int || individuel is! int || classe < 0 || individuel < 0) {
      return null;
    }
    if (devise is! String || devise.isEmpty || mois == null) return null;
    return PrixAccorde(
      classe: Montant(classe, devise),
      individuel: Montant(individuel, devise),
      offert: json['offert'] == true,
      dernierMois: mois,
    );
  }
}

/// Le choix d'un eleve, sa demande individuelle en cours, celles qui sont
/// fermees et le prix que la direction lui a accorde.
typedef FormatEleve = ({
  FormatCours format,
  DemandeIndividuelle? demande,
  PrixAccorde? accorde,
  Set<String> fermees,

  /// Faux : ni la famille ni l'eleve n'a encore choisi entre la classe et le
  /// cours individuel.
  bool aChoisi,
});

/// Les choix lus dans la reponse de `formats_cours_foyer()`, par eleve.
Map<String, FormatEleve> formatsDepuisJson(Object? reponse) =>
    <String, FormatEleve>{
      if (reponse is List)
        for (final Object? l in reponse)
          if (l is Map && l['eleve_id'] is String)
            l['eleve_id'] as String: (
              format: FormatCours.depuisSql(l['format']),
              demande: DemandeIndividuelle.depuisJson(l['demande']),
              accorde: PrixAccorde.depuisJson(l['prix_accorde']),
              fermees: <String>{
                if (l['demandes_fermees'] case final List<Object?> ids)
                  ...ids.whereType<String>(),
              },
              aChoisi: l['a_choisi'] != false,
            ),
    };

/// L'offre que la famille a sous les yeux quand elle envoie : le serveur refuse
/// si elle n'est plus celle d'aujourd'hui. `prixMineur` est le prix public ;
/// `null` quand l'ecran n'en montre aucun (version des magasins).
typedef OffreLue = ({
  int dureeMinutes,
  int seancesSemaine,
  int? prixMineur,

  /// Le prix accorde a l'eleve (`mineur` nul : aucun) et le dernier
  /// mois ou il vaut ; `null` quand l'ecran ne
  /// l'a pas lu ou n'en montre pas : le serveur ne compare alors rien.
  ({int? mineur, DateTime? fin})? accorde,
});

/// Le choix de la famille : le lire, le changer, demander un cours individuel.
abstract interface class PortFormatCours {
  /// Le choix de chaque eleve du foyer.
  Future<Map<String, FormatEleve>> lire();

  /// Retient un choix. Ne demande rien a la direction.
  Future<void> choisir({required String eleveId, required FormatCours format});

  /// Envoie la demande : les jours et l'heure de la famille, et l'offre [lue].
  /// [cle] rend l'envoi idempotent.
  Future<ChoixVitrine> demander({
    required String eleveId,
    required String fuseau,
    required String cle,
    required VoeuVitrine voeu,
    required OffreLue lue,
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
