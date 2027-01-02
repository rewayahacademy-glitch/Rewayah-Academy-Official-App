/// Placer un eleve : les lectures et les gestes, un seul port pour la
/// direction, l'enseignant et la famille. Le serveur decide de tout.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../gestion_eleves/reponse_geste.dart';
import 'modele_placer.dart';
import 'modele_reunir.dart';

/// Les lectures et les gestes du placement.
abstract interface class PortPlacer {
  /// Direction : ceux qui attendent, par pages. Sans [enseignants], la liste
  /// vient seule, tout de suite.
  Future<PageAPlacer> elevesAPlacer({
    int depuis = 0,
    int taille = 12,
    bool enseignants = true,
  });

  /// Direction : ceux qui pourraient enseigner a [eleve], a ses heures ou a
  /// celles de [creneaux].
  Future<ChoixEnseignant> enseignantsPour(
    String eleve, {
    List<HeureCours>? creneaux,
    String? fuseau,
  });

  /// Direction : la journee de [enseignant], l'eleve dedans.
  Future<List<JourJournee>> journee(
    String enseignant,
    String eleve, {
    List<HeureCours>? creneaux,
    String? fuseau,
  });

  /// Direction : propose l'eleve ; l'enseignant repond.
  Future<ReponseGeste> proposer(
    String eleve,
    String enseignant, {
    required String cle,
    List<HeureCours>? creneaux,
    String? fuseau,
  });

  /// Direction : place l'eleve tout de suite (accord deja donne).
  Future<ReponseGeste> placerChez(
    String eleve,
    String enseignant, {
    required String cle,
    required String motif,
    List<HeureCours>? creneaux,
    String? fuseau,
  });

  /// Direction : cree la classe de l'eleve, qui attend son enseignant.
  Future<ReponseGeste> placerSansEnseignant(
    String eleve, {
    required String cle,
    List<HeureCours>? creneaux,
    String? fuseau,
  });

  /// Direction : retire une proposition sans reponse.
  Future<ReponseGeste> retirerProposition(String id, {required String cle});

  /// Direction : defait un placement.
  Future<ReponseGeste> annulerPlacement(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  });

  /// Direction : note la deuxieme langue d'un eleve ; « aucune » s'il n'en a
  /// pas.
  Future<ReponseGeste> noterDeuxiemeLangue(
    String eleve,
    String langue, {
    required String cle,
  });

  /// Enseignant : les eleves qu'on lui propose.
  Future<List<EleveRecu>> mesElevesProposes();

  /// Enseignant : accepte, ou dit pourquoi non.
  Future<ReponseGeste> repondre(
    String id, {
    required bool accepte,
    String? raison,
    String? mot,
  });

  /// Famille : l'enseignant de l'eleve, ou `null` s'il attend.
  Future<EnseignantDeLEleve?> enseignantDe(String eleve);

  /// Direction : ceux qui pourraient etre ensemble, et les demandes posees aux
  /// familles.
  Future<Reunions> reunions();

  /// Direction : reunit [classes] et [eleves] dans [cible]. Si l'heure change,
  /// chaque famille repond d'abord.
  Future<ReponseGeste> reunir(
    String cible, {
    required List<String> classes,
    required List<String> eleves,
    required String motif,
    required String cle,
  });

  /// Direction : retire une demande posee aux familles.
  Future<ReponseGeste> retirerReunion(String id, {required String cle});

  /// Direction : ce que l'application a place seule.
  Future<PlacementsAutomatiques> placementsAutomatiques();

  /// Famille : les autres heures qu'on lui demande.
  Future<List<AutreHeureDemandee>> mesAutresHeures();

  /// Famille : accepte l'autre heure, ou garde la sienne.
  Future<ReponseGeste> repondreAutreHeure(
    String id,
    String eleve, {
    required bool accepte,
  });
}

/// Le port employe par l'application.
final Provider<PortPlacer> portPlacerProvider = Provider<PortPlacer>(
  (Ref ref) => PlacerSupabase(Supabase.instance.client),
);

/// Les eleves proposes a l'enseignant connecte.
final FutureProvider<List<EleveRecu>> mesElevesProposesProvider =
    FutureProvider.autoDispose<List<EleveRecu>>(
      (Ref ref) => ref.watch(portPlacerProvider).mesElevesProposes(),
    );

/// Les autres heures demandees a la famille connectee.
final FutureProvider<List<AutreHeureDemandee>> mesAutresHeuresProvider =
    FutureProvider.autoDispose<List<AutreHeureDemandee>>(
      (Ref ref) => ref.watch(portPlacerProvider).mesAutresHeures(),
    );

/// L'enseignant d'un eleve, lu par sa famille.
final FutureProviderFamily<EnseignantDeLEleve?, String>
enseignantDeLEleveProvider = FutureProvider.autoDispose
    .family<EnseignantDeLEleve?, String>(
      (Ref ref, String eleve) =>
          ref.watch(portPlacerProvider).enseignantDe(eleve),
    );

/// L'adaptateur.
class PlacerSupabase implements PortPlacer {
  const PlacerSupabase(this._client);

  final SupabaseClient _client;

  static List<Map<String, Object?>>? _json(List<HeureCours>? c) => c == null
      ? null
      : <Map<String, Object?>>[for (final HeureCours h in c) h.versJson()];

  Future<Object?> _lire(String nom, Map<String, Object?> params) =>
      _client.rpc<Object?>(nom, params: params);

  @override
  Future<PageAPlacer> elevesAPlacer({
    int depuis = 0,
    int taille = 12,
    bool enseignants = true,
  }) async {
    final Object? r = await _lire('eleves_a_placer', <String, Object?>{
      'p_depuis': depuis,
      'p_taille': taille,
      'p_enseignants': enseignants,
    });
    if (r is! Map) throw const FormatException('eleves_a_placer illisible');
    return PageAPlacer.depuisJson(r);
  }

  @override
  Future<ChoixEnseignant> enseignantsPour(
    String eleve, {
    List<HeureCours>? creneaux,
    String? fuseau,
  }) async {
    final Object? r = await _lire('enseignants_pour_eleve', <String, Object?>{
      'p_eleve': eleve,
      'p_creneaux': _json(creneaux),
      'p_fuseau': fuseau,
    });
    if (r is! Map) {
      throw const FormatException('enseignants_pour_eleve illisible');
    }
    return ChoixEnseignant.depuisJson(r);
  }

  @override
  Future<List<JourJournee>> journee(
    String enseignant,
    String eleve, {
    List<HeureCours>? creneaux,
    String? fuseau,
  }) async {
    final Object? r = await _lire(
      'journee_enseignant_avec_eleve',
      <String, Object?>{
        'p_enseignant': enseignant,
        'p_eleve': eleve,
        'p_creneaux': _json(creneaux),
        'p_fuseau': fuseau,
      },
    );
    if (r is! Map || r['jours'] is! List) {
      throw const FormatException('journee_enseignant_avec_eleve illisible');
    }
    return JourJournee.liste(r['jours']);
  }

  @override
  Future<ReponseGeste> proposer(
    String eleve,
    String enseignant, {
    required String cle,
    List<HeureCours>? creneaux,
    String? fuseau,
  }) => appelerGeste(_client, 'proposer_eleve', <String, Object?>{
    'p_eleve': eleve,
    'p_enseignant': enseignant,
    'p_creneaux': _json(creneaux),
    'p_fuseau': fuseau,
    'p_motif': null,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> placerChez(
    String eleve,
    String enseignant, {
    required String cle,
    required String motif,
    List<HeureCours>? creneaux,
    String? fuseau,
  }) => appelerGeste(_client, 'placer_chez_enseignant', <String, Object?>{
    'p_eleve': eleve,
    'p_enseignant': enseignant,
    'p_creneaux': _json(creneaux),
    'p_fuseau': fuseau,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> placerSansEnseignant(
    String eleve, {
    required String cle,
    List<HeureCours>? creneaux,
    String? fuseau,
  }) => appelerGeste(_client, 'placer_sans_enseignant', <String, Object?>{
    'p_eleve': eleve,
    'p_creneaux': _json(creneaux),
    'p_fuseau': fuseau,
    'p_motif': null,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retirerProposition(String id, {required String cle}) =>
      appelerGeste(_client, 'annuler_proposition_eleve', <String, Object?>{
        'p_proposition': id,
        'p_motif': null,
        'p_cle': cle,
      });

  @override
  Future<ReponseGeste> annulerPlacement(
    String eleve,
    String classe, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'annuler_placement_eleve', <String, Object?>{
    'p_eleve': eleve,
    'p_classe': classe,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> noterDeuxiemeLangue(
    String eleve,
    String langue, {
    required String cle,
  }) => appelerGeste(_client, 'noter_langue_secours', <String, Object?>{
    'p_eleve': eleve,
    'p_langue': langue,
    'p_motif': null,
    'p_cle': cle,
  });

  @override
  Future<List<EleveRecu>> mesElevesProposes() async {
    final Object? r = await _lire(
      'mes_eleves_proposes',
      const <String, Object?>{},
    );
    if (r is! List) {
      throw const FormatException('mes_eleves_proposes illisible');
    }
    return EleveRecu.liste(r);
  }

  @override
  Future<ReponseGeste> repondre(
    String id, {
    required bool accepte,
    String? raison,
    String? mot,
  }) => appelerGeste(_client, 'repondre_proposition_eleve', <String, Object?>{
    'p_proposition': id,
    'p_accepte': accepte,
    'p_raison': raison,
    'p_mot': mot,
  });

  @override
  Future<EnseignantDeLEleve?> enseignantDe(String eleve) async =>
      EnseignantDeLEleve.depuisJson(
        await _lire('enseignant_de_mon_eleve', <String, Object?>{
          'p_eleve': eleve,
        }),
      );

  /// Un serveur d'avant ne connait pas encore cette lecture : rien a montrer.
  Future<T> _siConnue<T>(String nom, T Function(Object?) lire, T sans) async {
    try {
      return lire(await _lire(nom, const <String, Object?>{}));
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return sans;
      rethrow;
    }
  }

  @override
  Future<Reunions> reunions() =>
      _siConnue('reunions_possibles', Reunions.depuisJson, const Reunions());

  @override
  Future<ReponseGeste> reunir(
    String cible, {
    required List<String> classes,
    required List<String> eleves,
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'reunir_eleves', <String, Object?>{
    'p_cible': cible,
    'p_classes': classes,
    'p_eleves': eleves,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retirerReunion(String id, {required String cle}) =>
      appelerGeste(_client, 'annuler_reunion', <String, Object?>{
        'p_reunion': id,
        'p_motif': null,
        'p_cle': cle,
      });

  @override
  Future<PlacementsAutomatiques> placementsAutomatiques() => _siConnue(
    'placements_automatiques',
    PlacementsAutomatiques.depuisJson,
    const PlacementsAutomatiques(),
  );

  @override
  Future<List<AutreHeureDemandee>> mesAutresHeures() => _siConnue(
    'mes_reunions_proposees',
    AutreHeureDemandee.liste,
    const <AutreHeureDemandee>[],
  );

  @override
  Future<ReponseGeste> repondreAutreHeure(
    String id,
    String eleve, {
    required bool accepte,
  }) => appelerGeste(_client, 'repondre_reunion', <String, Object?>{
    'p_reunion': id,
    'p_eleve': eleve,
    'p_accepte': accepte,
  });
}
