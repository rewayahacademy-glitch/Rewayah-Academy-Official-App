import 'package:supabase_flutter/supabase_flutter.dart';

import '../capacites/creation_classe_supabase.dart' show genreClasseSql;
import '../capacites/port_enseignants_classe.dart' show GenreClasse;
import '../offres/affectation_refusee.dart';
import 'creneaux_classe.dart';

/// L'adaptateur des creneaux d'une Classe (`ajouter_creneau_classe_admin`,
/// `modifier_creneau_classe_admin`, `retirer_creneau_classe_admin`,
/// `regler_genre_classe_admin`, lecture de `groupe_creneaux` sous la
/// politique de la direction).
class CreneauxClasseSupabase implements ServiceCreneauxClasse {
  /// Cree l'adaptateur.
  const CreneauxClasseSupabase(this._client);

  final SupabaseClient _client;

  /// Un refus du predicat (P0001, chevauchement 23P01) arrive en
  /// [AffectationRefusee], un refus du geste en [CreneauRefuse], jamais avec
  /// le texte SQL ; les autres erreurs (droit, reseau) passent telles
  /// quelles.
  Future<T> _traduire<T>(Future<T> Function() appel) async {
    try {
      return await appel();
    } on PostgrestException catch (e) {
      final String message = e.message;
      final MotifRefusCreneau? geste =
          message.startsWith('RechargerPourModifier')
          ? MotifRefusCreneau.rechargerApplication
          : message.startsWith('DernierCreneau')
          ? MotifRefusCreneau.dernier
          : message.startsWith('CreneauExistant')
          ? MotifRefusCreneau.existant
          : message.startsWith('CreneauIntrouvable')
          ? MotifRefusCreneau.introuvable
          : message.startsWith('ClasseIndisponible')
          ? MotifRefusCreneau.classeFermee
          : message.startsWith('MixiteTrancheHorsLimite')
          ? MotifRefusCreneau.mixteTranche
          : null;
      if (geste != null) throw CreneauRefuse(geste);
      final MotifRefusAffectation? motif = motifRefusDeplacementClasse(
        code: e.code,
        message: message,
      );
      if (motif == null) rethrow;
      throw AffectationRefusee.depuis(motif, e.details);
    }
  }

  /// PGRST202 et 42883 : la fonction n'est pas encore installee sur le serveur.
  static bool _absente(PostgrestException e) =>
      e.code == 'PGRST202' || e.code == '42883';

  @override
  Future<int> ajouter({
    required String groupeId,
    required int jour,
    required int heure,
    int minute = 0,
    String? fuseau,
    String? fuseauClasse,
  }) => _traduire<int>(() async {
    if (fuseau != null) {
      try {
        // RESTES-CL R-08 : la variante a la minute (ecrite apres l'ancienne).
        final int? n = await _client.rpc<int?>(
          'ajouter_creneau_classe_fuseau',
          params: <String, dynamic>{
            'p_groupe_id': groupeId,
            'p_weekday': jour,
            'p_hour_local': heure,
            'p_duree_minutes': null,
            'p_fuseau': fuseau,
            'p_minute_local': minute,
          },
        );
        return n ?? 0;
      } on PostgrestException catch (e) {
        if (!_absente(e)) rethrow;
        // Serveur pas encore a jour : une minute ne peut pas etre posee.
        if (minute != 0) {
          throw const CreneauRefuse(MotifRefusCreneau.conversionIndisponible);
        }
        try {
          final int? n = await _client.rpc<int?>(
            'ajouter_creneau_classe_fuseau',
            params: <String, dynamic>{
              'p_groupe_id': groupeId,
              'p_weekday': jour,
              'p_hour_local': heure,
              'p_duree_minutes': null,
              'p_fuseau': fuseau,
            },
          );
          return n ?? 0;
        } on PostgrestException catch (e2) {
          if (!_absente(e2)) rethrow;
        }
        // Serveur pas encore a jour : l'ancienne fonction lit l'heure dans le
        // fuseau de la Classe ; elle n'est appelee que si c'est le fuseau saisi.
        if (fuseauClasse != null && fuseau != fuseauClasse) {
          throw const CreneauRefuse(MotifRefusCreneau.conversionIndisponible);
        }
      }
    }
    final int? n = await _client.rpc<int?>(
      'ajouter_creneau_classe_admin',
      params: <String, dynamic>{
        'p_groupe_id': groupeId,
        'p_weekday': jour,
        'p_hour_local': heure,
        if (minute != 0) ...<String, dynamic>{
          'p_duree_minutes': null,
          'p_minute_local': minute,
        },
      },
    );
    return n ?? 0;
  });

  @override
  Future<List<CreneauClasse>> lister(String groupeId) async {
    final List<Map<String, dynamic>> lignes = await _client
        .from('groupe_creneaux')
        .select('weekday, hour_local, minute_local, duree_minutes')
        .eq('groupe_id', groupeId)
        .order('weekday')
        .order('hour_local');
    return <CreneauClasse>[
      for (final Map<String, dynamic> l in lignes)
        (
          jour: (l['weekday'] as num).toInt(),
          heure: (l['hour_local'] as num).toInt(),
          minute: (l['minute_local'] as num?)?.toInt() ?? 0,
          duree: (l['duree_minutes'] as num?)?.toInt(),
        ),
    ];
  }

  @override
  Future<int> modifier({
    required String groupeId,
    required CreneauClasse ancien,
    required CreneauClasse nouveau,
    required String motif,
    String? fuseau,
    String? fuseauClasse,
  }) => _traduire<int>(() async {
    if (fuseau != null) {
      try {
        // RESTES-CL R-08 : la variante a la minute (ecrite apres l'ancienne).
        final int? n = await _client.rpc<int?>(
          'modifier_creneau_classe_fuseau',
          params: <String, dynamic>{
            'p_groupe_id': groupeId,
            'p_weekday': ancien.jour,
            'p_hour_local': ancien.heure,
            'p_nouveau_weekday': nouveau.jour,
            'p_nouvelle_heure': nouveau.heure,
            'p_nouvelle_duree': nouveau.duree,
            'p_motif': motif,
            'p_fuseau': fuseau,
            'p_nouvelle_minute': nouveau.minute,
          },
        );
        return n ?? 0;
      } on PostgrestException catch (e) {
        if (!_absente(e)) rethrow;
        // Serveur pas encore a jour : l'heure pleine d'avant seulement ; une
        // minute (ou un creneau qui en avait une) ne peut pas etre posee.
        if (nouveau.minute != 0 || ancien.minute != 0) {
          throw const CreneauRefuse(MotifRefusCreneau.conversionIndisponible);
        }
        try {
          final int? n = await _client.rpc<int?>(
            'modifier_creneau_classe_fuseau',
            params: <String, dynamic>{
              'p_groupe_id': groupeId,
              'p_weekday': ancien.jour,
              'p_hour_local': ancien.heure,
              'p_nouveau_weekday': nouveau.jour,
              'p_nouvelle_heure': nouveau.heure,
              'p_nouvelle_duree': nouveau.duree,
              'p_motif': motif,
              'p_fuseau': fuseau,
            },
          );
          return n ?? 0;
        } on PostgrestException catch (e2) {
          if (!_absente(e2)) rethrow;
        }
        // La duree seule ne deplace aucune heure : l'ancienne fonction sait.
        final bool memeHeure =
            ancien.jour == nouveau.jour && ancien.heure == nouveau.heure;
        if (!memeHeure && fuseauClasse != null && fuseau != fuseauClasse) {
          throw const CreneauRefuse(MotifRefusCreneau.conversionIndisponible);
        }
      }
    }
    final int? n = await _client.rpc<int?>(
      'modifier_creneau_classe_admin',
      params: <String, dynamic>{
        'p_groupe_id': groupeId,
        'p_weekday': ancien.jour,
        'p_hour_local': ancien.heure,
        'p_nouveau_weekday': nouveau.jour,
        'p_nouvelle_heure': nouveau.heure,
        'p_nouvelle_duree': nouveau.duree,
        'p_motif': motif,
        if (nouveau.minute != 0 || ancien.minute != 0)
          'p_nouvelle_minute': nouveau.minute,
      },
    );
    return n ?? 0;
  });

  @override
  Future<int> retirer({
    required String groupeId,
    required CreneauClasse creneau,
    required String motif,
  }) => _traduire<int>(() async {
    final int? n = await _client.rpc<int?>(
      'retirer_creneau_classe_admin',
      params: <String, dynamic>{
        'p_groupe_id': groupeId,
        'p_weekday': creneau.jour,
        'p_hour_local': creneau.heure,
        'p_motif': motif,
      },
    );
    return n ?? 0;
  });

  @override
  Future<void> reglerGenre({
    required String groupeId,
    required GenreClasse genre,
    required String motif,
  }) => _traduire<void>(
    () => _client.rpc<void>(
      'regler_genre_classe_admin',
      params: <String, dynamic>{
        'p_groupe_id': groupeId,
        'p_genre': genreClasseSql(genre),
        'p_motif': motif,
      },
    ),
  );
}
